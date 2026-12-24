import 'dart:math' as math;
import 'dart:ui';

import 'specs.dart';

/// 얼굴 인식 결과를 앱에 필요한 숫자로만 줄인 것(이미지 픽셀 좌표).
class FaceMeasure {
  const FaceMeasure({
    required this.eyeX,
    required this.eyeY,
    required this.chinY,
    required this.box,
    this.yaw = 0,
    this.pitch = 0,
    this.roll = 0,
    this.leftEyeOpen,
    this.rightEyeOpen,
    this.smiling,
  });

  /// 두 눈 가운데.
  final double eyeX, eyeY;

  /// 얼굴 윤곽 맨 아래(턱 끝).
  final double chinY;
  final Rect box;
  final double yaw, pitch, roll;
  final double? leftEyeOpen, rightEyeOpen, smiling;

  /// 사람 머리는 눈높이가 정수리~턱의 거의 가운데에 있다. 정수리(머리카락 제외)는 그만큼 위로 잡는다.
  static const crownRatio = 1.0;
  double get crownY => eyeY - (chinY - eyeY) * crownRatio;
  double get headPx => chinY - crownY;

  Map<String, dynamic> toJson() => {
        'eyeX': eyeX,
        'eyeY': eyeY,
        'chinY': chinY,
        'box': [box.left, box.top, box.right, box.bottom],
        'yaw': yaw,
        'pitch': pitch,
        'roll': roll,
        'le': leftEyeOpen,
        're': rightEyeOpen,
        'sm': smiling,
      };

  factory FaceMeasure.fromJson(Map<String, dynamic> j) {
    final b = (j['box'] as List).map((e) => (e as num).toDouble()).toList();
    double? d(String k) => (j[k] as num?)?.toDouble();
    return FaceMeasure(
      eyeX: d('eyeX')!,
      eyeY: d('eyeY')!,
      chinY: d('chinY')!,
      box: Rect.fromLTRB(b[0], b[1], b[2], b[3]),
      yaw: d('yaw') ?? 0,
      pitch: d('pitch') ?? 0,
      roll: d('roll') ?? 0,
      leftEyeOpen: d('le'),
      rightEyeOpen: d('re'),
      smiling: d('sm'),
    );
  }
}

class CropResult {
  const CropResult(this.rect, this.fits);
  final Rect rect;

  /// 사진 안에 규격 틀이 다 들어가는지(안 들어가면 더 멀리서 다시 찍어야 함).
  final bool fits;
}

bool _inside(Rect r, Size img) => r.left >= -0.5 && r.top >= -0.5 && r.right <= img.width + 0.5 && r.bottom <= img.height + 0.5;

Rect cropForHeadMm(PhotoSpec spec, FaceMeasure f, double headMm) {
  final pxPerMm = f.headPx / headMm;
  final h = spec.hMm * pxPerMm, w = spec.wMm * pxPerMm;
  final top = f.crownY - spec.crownTopMm * pxPerMm;
  return Rect.fromLTWH(f.eyeX - w / 2, top, w, h);
}

/// 머리 길이가 기준 가운데가 되게 자르고, 사진 밖으로 나가면 기준 범위 안에서 머리를 키워 다시 맞춘다.
/// 좌우로 옮기지는 않는다(얼굴이 가운데여야 하므로).
CropResult autoCrop(PhotoSpec spec, FaceMeasure f, Size img) {
  final tries = <double>[spec.headTarget];
  for (var m = spec.headTarget + 0.25; m <= spec.headMax - 0.25 + 1e-9; m += 0.25) {
    tries.add(m);
  }
  for (final m in tries) {
    final r = cropForHeadMm(spec, f, m);
    if (_inside(r, img)) return CropResult(r, true);
  }
  // 안 들어감: 가장 작은 틀을 사진 안으로 밀어 넣어 보여 주되 실패로 표시.
  final r = cropForHeadMm(spec, f, spec.headMax - 0.25);
  return CropResult(clampInto(r, img), false);
}

Rect clampInto(Rect r, Size img) {
  var w = r.width, h = r.height;
  if (w > img.width || h > img.height) {
    final k = math.min(img.width / w, img.height / h);
    w *= k;
    h *= k;
  }
  final l = r.left.clamp(0.0, img.width - w);
  final t = r.top.clamp(0.0, img.height - h);
  return Rect.fromLTWH(l, t, w, h);
}

/// 손가락으로 옮기기·키우기. 비율 유지, 사진 밖으로 못 나감.
Rect adjustCrop(Rect r, Size img, {Offset move = Offset.zero, double scale = 1}) {
  final c = r.center + move;
  final w = r.width * scale, h = r.height * scale;
  return clampInto(Rect.fromCenter(center: c, width: w, height: h), img);
}

double headMm(PhotoSpec spec, FaceMeasure f, Rect r) => f.headPx * spec.hMm / r.height;
double crownFromTopMm(PhotoSpec spec, FaceMeasure f, Rect r) => (f.crownY - r.top) * spec.hMm / r.height;
double centerOffsetMm(PhotoSpec spec, FaceMeasure f, Rect r) => (f.eyeX - r.center.dx) * spec.wMm / r.width;

/// 점검 결과 한 줄.
enum CheckState { pass, warn, fail, manual }

class CheckItem {
  const CheckItem(this.title, this.state, this.detail);
  final String title;
  final CheckState state;
  final String detail;
}

/// 사진 밝기 통계(0~255 밝기, 0~1 채도).
class ImageStats {
  const ImageStats({
    required this.bgMean,
    required this.bgStd,
    required this.bgSat,
    required this.bgLeft,
    required this.bgRight,
    required this.faceMean,
    required this.faceLeft,
    required this.faceRight,
  });
  final double bgMean, bgStd, bgSat, bgLeft, bgRight;
  final double faceMean, faceLeft, faceRight;
}

String _mm(double v) => (v / 10).toStringAsFixed(1);

/// 자동 점검. 판단할 수 없는 것은 "직접 확인"으로 둔다(통과로 속이지 않음).
List<CheckItem> runChecks(PhotoSpec spec, FaceMeasure f, Rect r, ImageStats s, {required bool fits, bool fromCamera = true, Size? img}) {
  final out = <CheckItem>[];
  final head = headMm(spec, f, r);
  final headOk = head >= spec.headMin - 0.05 && head <= spec.headMax + 0.05;
  out.add(CheckItem('머리 길이', headOk ? CheckState.pass : CheckState.fail,
      '${_mm(head)} cm · 기준 ${spec.headLabel}${headOk || !fits ? '' : (head < spec.headMin ? ' · 사진을 키워 맞추세요' : ' · 사진을 줄여 맞추세요')}'));

  if (!fits) {
    out.add(const CheckItem('여백', CheckState.fail, '머리 위나 어깨 아래 여백이 모자라요 · 조금 더 떨어져서 다시 찍으세요'));
  }
  final res = r.height >= spec.outH * 0.98;
  out.add(CheckItem('화질', res ? CheckState.pass : CheckState.fail,
      res ? '제출 파일 크기(${spec.outW}×${spec.outH})보다 선명' : '얼굴이 너무 작게 찍혔어요 · 조금 더 가까이서 찍으세요'));

  final front = f.yaw.abs() <= 8 && f.pitch.abs() <= 10;
  out.add(CheckItem('얼굴·어깨 정면', front ? CheckState.pass : CheckState.warn, front ? '정면' : '얼굴이 옆이나 위아래로 돌아가 있어요'));
  final level = f.roll.abs() <= 4;
  out.add(CheckItem('고개 기울기', level ? CheckState.pass : CheckState.warn, level ? '수평' : '고개가 ${f.roll.abs().round()}도 기울었어요'));

  final le = f.leftEyeOpen, re = f.rightEyeOpen;
  if (le == null || re == null) {
    out.add(const CheckItem('눈', CheckState.manual, '눈을 뜨고 정면을 보는지 직접 확인'));
  } else {
    final open = le >= 0.5 && re >= 0.5;
    out.add(CheckItem('눈', open ? CheckState.pass : CheckState.warn, open ? '눈을 뜨고 있음' : '눈을 감았거나 가늘게 떴어요'));
  }
  final sm = f.smiling;
  if (sm == null) {
    out.add(const CheckItem('표정', CheckState.manual, '입을 다문 무표정인지 직접 확인'));
  } else {
    // 얼굴 인식의 웃음 값은 입 다문 옅은 미소에도 0.4~0.6이 나와서, 이를 드러낸 웃음(0.7 이상)만 경고한다
    final neutral = sm < 0.7;
    out.add(CheckItem('표정', neutral ? CheckState.pass : CheckState.warn, neutral ? '입 다문 무표정' : '활짝 웃고 있어요 · 입을 다물고 자연스러운 표정으로'));
  }

  final white = s.bgMean >= 175 && s.bgStd <= 20 && s.bgSat <= 0.12;
  final greyish = s.bgMean >= 140 && s.bgSat <= 0.18;
  out.add(CheckItem('배경', white ? CheckState.pass : (greyish ? CheckState.warn : CheckState.fail),
      white ? '균일한 흰색' : (greyish ? '배경이 회색빛이거나 고르지 않아요 · 흰 벽에 조명을 더 비추세요' : '흰 배경이 아니에요 · 흰 벽 앞에서 찍으세요')));

  final bgEven = (s.bgLeft - s.bgRight).abs() <= 22;
  final fMax = math.max(s.faceLeft, s.faceRight);
  final faceEven = fMax <= 0 || (s.faceLeft - s.faceRight).abs() / fMax <= 0.2;
  final faceLit = s.faceMean >= 85 && s.faceMean <= 230;
  final shadowOk = bgEven && faceEven && faceLit;
  out.add(CheckItem('그림자·조명', shadowOk ? CheckState.pass : CheckState.warn,
      shadowOk ? '고르게 밝음' : (!faceLit ? (s.faceMean < 85 ? '얼굴이 어두워요 · 조명을 마주 보세요' : '얼굴이 너무 밝아요') : (!faceEven ? '얼굴 한쪽이 어두워요 · 창문이나 조명을 정면으로' : '배경 한쪽에 그림자가 있어요'))));

  if (fromCamera && img != null && f.headPx / img.height > 0.5) {
    out.add(const CheckItem('촬영 거리', CheckState.warn, '너무 가까이서 찍으면 얼굴이 실물과 다르게 보여요 · 1m쯤 떨어져서'));
  }
  out.add(const CheckItem('안경·머리카락', CheckState.manual, '안경 빛 반사, 머리카락이 눈썹·얼굴 윤곽을 가리는지 직접 확인'));
  return out;
}
