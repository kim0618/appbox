import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mask.dart';

/// 설정과 최근 저장 목록. 모두 폰 안에만 둔다.
class Store {
  static const album = '모자이크';
  static late SharedPreferences _p;
  static late Directory _dir;
  static List<File> recent = [];

  static Effect effect = Effect.mosaic;
  static int level = 3;
  static bool autoFaces = true;
  static bool saveToGallery = true;

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    _dir = Directory('${(await getApplicationDocumentsDirectory()).path}/saved')..createSync(recursive: true);
    effect = Effect.values[(_p.getInt('effect') ?? 0).clamp(0, Effect.values.length - 1)];
    level = _p.getInt('level') ?? 3;
    autoFaces = _p.getBool('autoFaces') ?? true;
    saveToGallery = _p.getBool('saveToGallery') ?? true;
    _scan();
  }

  /// 시험용: 저장 폴더와 목록을 직접 정한다.
  static void debugSet(String dir) {
    _dir = Directory(dir)..createSync(recursive: true);
    _scan();
  }

  static void _scan() {
    recent = _dir.listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  static Future<void> savePrefs() async {
    await _p.setInt('effect', effect.index);
    await _p.setInt('level', level);
    await _p.setBool('autoFaces', autoFaces);
    await _p.setBool('saveToGallery', saveToGallery);
  }

  /// 앱 안에 저장하고, 켜져 있으면 사진첩 "모자이크" 앨범에도 넣는다. 사진첩 저장 실패는 false.
  static Future<(File, bool)> save(Uint8List jpg) async {
    final f = File('${_dir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await f.writeAsBytes(jpg);
    _scan();
    var ok = true;
    if (saveToGallery) {
      try {
        if (!await Gal.hasPermission(toAlbum: true)) await Gal.requestPermission(toAlbum: true);
        await Gal.putImage(f.path, album: album);
      } catch (_) {
        ok = false;
      }
    }
    return (f, ok);
  }

  static Future<void> delete(File f) async {
    if (await f.exists()) await f.delete();
    _scan();
  }
}
