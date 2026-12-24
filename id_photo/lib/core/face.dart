import 'dart:math' as math;
import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'geometry.dart';

/// 얼굴 인식(구글 ML Kit, 폰 안에서만 처리, 서버 없음).
class FaceFinder {
  FaceFinder({bool accurate = true})
      : _d = FaceDetector(
          options: FaceDetectorOptions(
            enableContours: true,
            enableLandmarks: true,
            enableClassification: true,
            performanceMode: accurate ? FaceDetectorMode.accurate : FaceDetectorMode.fast,
            minFaceSize: 0.12,
          ),
        );
  final FaceDetector _d;

  Future<List<Face>> detect(InputImage i) => _d.processImage(i);
  Future<void> close() => _d.close();

  /// 가장 큰 얼굴 하나를 고른다. 얼굴이 없으면 null.
  static Face? biggest(List<Face> faces) {
    if (faces.isEmpty) return null;
    return faces.reduce((a, b) => a.boundingBox.width * a.boundingBox.height >= b.boundingBox.width * b.boundingBox.height ? a : b);
  }

  /// 이미지 좌표계(위가 위인 상태)의 수치로 바꾼다. 윤곽·눈 위치가 없으면 null.
  static FaceMeasure? measure(Face f) {
    final le = f.landmarks[FaceLandmarkType.leftEye]?.position;
    final re = f.landmarks[FaceLandmarkType.rightEye]?.position;
    final contour = f.contours[FaceContourType.face]?.points;
    if (le == null || re == null) return null;
    final chin = (contour != null && contour.isNotEmpty) ? contour.map((p) => p.y).reduce(math.max).toDouble() : f.boundingBox.bottom;
    return FaceMeasure(
      eyeX: (le.x + re.x) / 2,
      eyeY: (le.y + re.y) / 2,
      chinY: chin,
      box: f.boundingBox,
      yaw: f.headEulerAngleY ?? 0,
      pitch: f.headEulerAngleX ?? 0,
      roll: f.headEulerAngleZ ?? 0,
      leftEyeOpen: f.leftEyeOpenProbability,
      rightEyeOpen: f.rightEyeOpenProbability,
      smiling: f.smilingProbability,
    );
  }
}

/// 좌우를 뒤집은 좌표(앞 카메라 미리보기용).
FaceMeasure mirrored(FaceMeasure f, double width) => FaceMeasure(
      eyeX: width - f.eyeX,
      eyeY: f.eyeY,
      chinY: f.chinY,
      box: Rect.fromLTRB(width - f.box.right, f.box.top, width - f.box.left, f.box.bottom),
      yaw: -f.yaw,
      pitch: f.pitch,
      roll: -f.roll,
      leftEyeOpen: f.rightEyeOpen,
      rightEyeOpen: f.leftEyeOpen,
      smiling: f.smiling,
    );
