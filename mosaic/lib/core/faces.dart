import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// 얼굴 찾기(구글 ML Kit, 폰 안에서만 처리, 사진이 밖으로 나가지 않음).
/// 단체 사진 뒤쪽의 작은 얼굴까지 잡도록 최소 크기를 작게 둔다.
Future<List<Rect>> findFaces(String path) async {
  final d = FaceDetector(options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate, minFaceSize: 0.03));
  try {
    final faces = await d.processImage(InputImage.fromFilePath(path));
    final boxes = faces.map((f) => f.boundingBox).toList()..sort((a, b) => a.left.compareTo(b.left));
    return boxes;
  } finally {
    await d.close();
  }
}
