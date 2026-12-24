/// 사진 규격. 숫자의 근거는 research/id_photo_specs_20261223.md.
class PhotoSpec {
  const PhotoSpec({
    required this.id,
    required this.name,
    required this.wMm,
    required this.hMm,
    required this.headMin,
    required this.headMax,
    required this.crownTopMm,
    required this.outW,
    required this.outH,
    this.onlineNote,
    required this.source,
    required this.rules,
    this.banned = const [],
  });

  final String id;
  final String name;
  final double wMm, hMm;

  /// 정수리(머리카락 제외)부터 턱까지 길이 범위(mm).
  final double headMin, headMax;

  /// 사진 위 끝에서 정수리까지(mm). 자동 자르기 기본값.
  final double crownTopMm;

  /// 300dpi 기준 파일 크기(px).
  final int outW, outH;

  /// 온라인 제출 안내(없으면 인화용만).
  final String? onlineNote;
  final String source;
  final List<String> rules;
  final List<String> banned;

  double get headTarget => (headMin + headMax) / 2;
  String get sizeLabel => '${_n(wMm)} × ${_n(hMm)} mm';
  String get headLabel => '${_cm(headMin)}~${_cm(headMax)} cm';
  static String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  static String _cm(double mm) => (mm / 10).toStringAsFixed(1);
}

const _commonRules = [
  '6개월 이내 촬영',
  '흰색 균일 배경, 테두리 없음',
  '얼굴·어깨 정면, 입 다문 무표정',
  '눈썹·얼굴 윤곽이 머리카락에 가리지 않게',
  '모자·머리띠·이어폰·컬러렌즈 안 됨',
  '안경 빛 반사 없게',
];

const passport = PhotoSpec(
  id: 'passport',
  name: '여권',
  wMm: 35,
  hMm: 45,
  headMin: 32,
  headMax: 36,
  crownTopMm: 3,
  outW: 413,
  outH: 531,
  onlineNote: '정부24·여권 온라인 신청',
  source: '외교부 여권사진 규격 안내 (2022.10 개정)',
  rules: _commonRules,
  banned: ['배경을 지우거나 흰 배경에 합성', '필터·보정한 사진', '얼굴을 가까이 찍어 크게 보임'],
);

const idCard = PhotoSpec(
  id: 'idcard',
  name: '주민등록증',
  wMm: 35,
  hMm: 45,
  headMin: 32,
  headMax: 36,
  crownTopMm: 3,
  outW: 413,
  outH: 531,
  source: '주민등록법 시행령(6개월 이내, 3.5×4.5cm, 모자 등을 쓰지 않은 상반신) · 머리 길이는 여권 기준을 따름',
  rules: ['6개월 이내 촬영', '모자 등을 쓰지 않은 상반신', '흰색 배경 원칙', '얼굴·어깨 정면, 입 다문 무표정'],
);

const license = PhotoSpec(
  id: 'license',
  name: '운전면허',
  wMm: 35,
  hMm: 45,
  headMin: 32,
  headMax: 36,
  crownTopMm: 3,
  outW: 413,
  outH: 531,
  onlineNote: '운전면허 온라인 갱신·재발급',
  source: '도로교통법 시행규칙 서식(3.5×4.5cm, 탈모 상반신, 배경 없음, 6개월 이내) · 머리 길이는 여권 기준을 따름',
  rules: ['6개월 이내 촬영', '모자를 벗은 상반신', '배경 없음(흰색)', '얼굴·어깨 정면'],
);

const resume = PhotoSpec(
  id: 'resume',
  name: '이력서·반명함',
  wMm: 30,
  hMm: 40,
  headMin: 25,
  headMax: 29,
  crownTopMm: 3,
  outW: 354,
  outH: 472,
  onlineNote: '온라인 이력서 첨부',
  source: '법정 규격 없음 · 흔히 쓰는 3×4cm',
  rules: ['단정한 정면 상반신', '밝고 고른 배경'],
);

const allSpecs = [passport, idCard, license, resume];

PhotoSpec specById(String id) => allSpecs.firstWhere((s) => s.id == id, orElse: () => passport);

/// 온라인 제출 파일 최대 용량. 옛 안내(200KB)와 새 안내(500KB)를 모두 맞춘다.
const maxFileKb = 200;
