import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'compose.dart';
import 'stamp.dart';

/// 찍은 사진 한 장의 기록.
class Shot {
  Shot({required this.id, required this.time, this.address, this.memo, this.inGallery = false, this.done = false});
  final String id;
  final DateTime time;
  final String? address, memo;
  bool inGallery; // 폰 사진첩에도 들어갔는지
  bool done; // 스탬프 합성까지 끝났는지(아니면 원본만 보관 중)

  File get file => File('${Store.dir}/photos/$id.jpg');
  File get raw => File('${Store.dir}/raw/$id.jpg');
  File get rawJob => File('${Store.dir}/raw/$id.json');

  Map<String, Object?> toJson() => {'id': id, 'time': time.toIso8601String(), 'address': address, 'memo': memo, 'inGallery': inGallery, 'done': done};
  factory Shot.fromJson(Map<String, dynamic> j) => Shot(
        id: j['id'] as String,
        time: DateTime.parse(j['time'] as String),
        address: j['address'] as String?,
        memo: j['memo'] as String?,
        inGallery: j['inGallery'] as bool? ?? false,
        done: j['done'] as bool? ?? false,
      );
}

/// 앱 설정.
class Prefs {
  Prefs({this.options = const StampOptions(), this.memo = '', this.saveToGallery = true, this.highQuality = true});
  StampOptions options;
  String memo; // 지금 붙일 메모(다음 사진에도 이어짐)
  bool saveToGallery;
  bool highQuality;
}

/// 사진 보관: 찍은 순간 원본부터 앱 안에 적고, 스탬프 합성·사진첩 저장은 그 뒤 차례로.
/// 중간에 앱이 꺼져도 다음 실행 때 이어서 처리한다(경쟁 앱 "찍었는데 사진이 없다" 불만 대응).
class Store {
  Store._();
  static late String dir;
  static final ValueNotifier<List<Shot>> shots = ValueNotifier([]);
  static final ValueNotifier<int> pending = ValueNotifier(0);
  static final prefs = Prefs();
  static const album = '타임스탬프';
  static Future<void> _chain = Future.value();

  static Future<void> init() async {
    dir = (await getApplicationDocumentsDirectory()).path;
    await Directory('$dir/photos').create(recursive: true);
    await Directory('$dir/raw').create(recursive: true);
    final sp = await SharedPreferences.getInstance();
    final o = sp.getString('options');
    if (o != null) {
      try {
        prefs.options = StampOptions.fromJson(jsonDecode(o) as Map<String, dynamic>);
      } catch (_) {}
    }
    prefs.memo = sp.getString('memo') ?? '';
    prefs.saveToGallery = sp.getBool('saveToGallery') ?? true;
    prefs.highQuality = sp.getBool('highQuality') ?? true;
    final f = File('$dir/shots.json');
    if (await f.exists()) {
      try {
        final list = (jsonDecode(await f.readAsString()) as List).map((e) => Shot.fromJson(e as Map<String, dynamic>)).toList();
        shots.value = list.where((s) => s.file.existsSync() || s.raw.existsSync()).toList();
      } catch (_) {}
    }
    // 지난번에 끝나지 못한 사진 이어서
    for (final s in shots.value.where((s) => !s.done || (prefs.saveToGallery && !s.inGallery))) {
      _enqueue(s, null);
    }
  }

  static Future<void> savePrefs() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('options', jsonEncode(prefs.options.toJson()));
    await sp.setString('memo', prefs.memo);
    await sp.setBool('saveToGallery', prefs.saveToGallery);
    await sp.setBool('highQuality', prefs.highQuality);
  }

  static Future<void> _write() async {
    final f = File('$dir/shots.json.tmp');
    await f.writeAsString(jsonEncode([for (final s in shots.value) s.toJson()]), flush: true);
    await f.rename('$dir/shots.json');
  }

  /// 찍은 원본을 받아 바로 보관하고 처리 순서에 넣는다. 원본이 앱 안에 적힌 뒤에 돌아온다.
  static Future<Shot> add(Uint8List jpg, StampContent content, StampOptions options) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final shot = Shot(id: id, time: content.time, address: content.address, memo: content.memo);
    await shot.raw.writeAsBytes(jpg, flush: true);
    await shot.rawJob.writeAsString(jsonEncode({
      'options': options.toJson(),
      'time': content.time.toIso8601String(),
      'address': content.address,
      'memo': content.memo,
      'lat': content.lat,
      'lon': content.lon,
    }), flush: true);
    shots.value = [shot, ...shots.value];
    await _write();
    _enqueue(shot, (content, options));
    return shot;
  }

  static void _enqueue(Shot s, (StampContent, StampOptions)? job) {
    pending.value++;
    _chain = _chain.then((_) => _process(s, job)).catchError((_) {}).whenComplete(() => pending.value--);
  }

  static Future<void> _process(Shot s, (StampContent, StampOptions)? job) async {
    if (!s.done) {
      if (!s.raw.existsSync()) return;
      var j = job;
      if (j == null) {
        final m = jsonDecode(await s.rawJob.readAsString()) as Map<String, dynamic>;
        j = (
          StampContent(
            time: DateTime.parse(m['time'] as String),
            address: m['address'] as String?,
            memo: m['memo'] as String?,
            lat: (m['lat'] as num?)?.toDouble(),
            lon: (m['lon'] as num?)?.toDouble(),
          ),
          StampOptions.fromJson(m['options'] as Map<String, dynamic>),
        );
      }
      final out = await stampPhoto(await s.raw.readAsBytes(), j.$1, j.$2);
      await s.file.writeAsBytes(out, flush: true);
      s.done = true;
      await _write();
      await s.raw.delete();
      if (s.rawJob.existsSync()) await s.rawJob.delete();
      _touch();
    }
    if (prefs.saveToGallery && !s.inGallery && s.file.existsSync()) {
      try {
        if (!await Gal.hasPermission(toAlbum: true)) await Gal.requestPermission(toAlbum: true);
        await Gal.putImage(s.file.path, album: album);
        s.inGallery = true;
        await _write();
        _touch();
      } catch (_) {
        // 사진첩 저장이 막혀도 앱 안 사본은 남는다. 다음 실행 때 다시 시도.
      }
    }
  }

  static void _touch() => shots.value = [...shots.value];

  /// 앱 안 기록에서 지운다(사진첩에 들어간 사진은 그대로).
  static Future<void> remove(Iterable<String> ids) async {
    final set = ids.toSet();
    for (final s in shots.value.where((s) => set.contains(s.id))) {
      for (final f in [s.file, s.raw, s.rawJob]) {
        if (f.existsSync()) await f.delete();
      }
    }
    shots.value = shots.value.where((s) => !set.contains(s.id)).toList();
    await _write();
  }

  /// 시험용: 파일 없이 목록만 채운다.
  @visibleForTesting
  static void debugSet(String d, List<Shot> list) {
    dir = d;
    shots.value = list;
  }
}
