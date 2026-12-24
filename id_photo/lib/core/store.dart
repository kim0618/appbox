import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import 'face.dart';
import 'geometry.dart';
import 'imaging.dart';
import 'specs.dart';

/// 찍거나 고른 사진 한 장을 점검할 준비가 된 상태.
class Shot {
  Shot({required this.spec, required this.n, required this.face, required this.fromCamera});
  final PhotoSpec spec;
  final Normalized n;
  final FaceMeasure face;
  final bool fromCamera;
}

class NoFaceException implements Exception {
  const NoFaceException();
  @override
  String toString() => '얼굴을 찾지 못했어요';
}

/// 사진 바이트 → 바로 세우기 → 얼굴 찾기.
Future<Shot> prepareShot(Uint8List bytes, PhotoSpec spec, {required bool fromCamera}) async {
  final n = await compute(normalizeJob, bytes);
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/shot_${DateTime.now().microsecondsSinceEpoch}.jpg');
  await f.writeAsBytes(n.jpg, flush: true);
  final finder = FaceFinder(accurate: true);
  try {
    final faces = await finder.detect(InputImage.fromFilePath(f.path));
    final face = FaceFinder.biggest(faces);
    final m = face == null ? null : FaceFinder.measure(face);
    if (m == null) throw const NoFaceException();
    return Shot(spec: spec, n: n, face: m, fromCamera: fromCamera);
  } finally {
    await finder.close();
    f.delete().ignore();
  }
}

/// 만든 사진 보관(폰 안에만). 제출 파일 jpg + 규격·날짜 json.
class Saved {
  Saved(this.id, this.specId, this.at, this.file);
  final String id;
  final String specId;
  final DateTime at;
  final File file;
  PhotoSpec get spec => specById(specId);
}

class Store {
  Store._();
  static final i = Store._();

  /// 목록이 바뀌면 홈이 다시 그린다.
  final ValueNotifier<int> version = ValueNotifier(0);

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/photos');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<Saved> add(String specId, Uint8List jpg) async {
    final d = await _dir();
    final now = DateTime.now();
    final id = now.millisecondsSinceEpoch.toString();
    final f = File('${d.path}/$id.jpg');
    await f.writeAsBytes(jpg, flush: true);
    await File('${d.path}/$id.json').writeAsString(jsonEncode({'spec': specId, 'at': now.toIso8601String()}));
    version.value++;
    return Saved(id, specId, now, f);
  }

  Future<List<Saved>> all() async {
    final d = await _dir();
    final out = <Saved>[];
    for (final e in d.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      try {
        final j = jsonDecode(await e.readAsString()) as Map<String, dynamic>;
        final id = e.uri.pathSegments.last.replaceAll('.json', '');
        final img = File('${d.path}/$id.jpg');
        if (await img.exists()) out.add(Saved(id, j['spec'] as String, DateTime.parse(j['at'] as String), img));
      } catch (_) {}
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  Future<void> delete(Saved s) async {
    final d = await _dir();
    for (final ext in ['jpg', 'json']) {
      final f = File('${d.path}/${s.id}.$ext');
      if (await f.exists()) await f.delete();
    }
    version.value++;
  }
}
