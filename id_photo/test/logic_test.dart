import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:idphoto/core/geometry.dart';
import 'package:idphoto/core/imaging.dart';
import 'package:idphoto/core/specs.dart';
import 'package:image/image.dart' as img;

/// test/fixtures/portrait.jpg(1624×2024)에서 눈으로 잰 얼굴 위치.
const portraitFace = FaceMeasure(eyeX: 810, eyeY: 780, chinY: 1253, box: Rect.fromLTRB(487, 447, 1100, 1260), smiling: .95, leftEyeOpen: .9, rightEyeOpen: .9);

void main() {
  test('자동 자르기: 머리 길이가 기준 가운데(34mm), 정수리는 위에서 3mm, 얼굴은 가운데', () {
    final r = autoCrop(passport, portraitFace, const Size(1624, 2024));
    expect(r.fits, isTrue);
    expect(headMm(passport, portraitFace, r.rect), closeTo(34, .01));
    expect(crownFromTopMm(passport, portraitFace, r.rect), closeTo(3, .01));
    expect(centerOffsetMm(passport, portraitFace, r.rect), closeTo(0, .01));
    expect(r.rect.width / r.rect.height, closeTo(35 / 45, 1e-9));
  });

  test('위 여백이 모자라면 머리를 키워(36mm까지) 맞추고, 그래도 안 되면 실패', () {
    // 정수리가 사진 맨 위에 붙은 경우
    const f = FaceMeasure(eyeX: 500, eyeY: 300, chinY: 600, box: Rect.fromLTRB(300, 50, 700, 610));
    final r = autoCrop(passport, f, const Size(1000, 1400));
    expect(r.fits, isFalse);
    expect(r.rect.top, greaterThanOrEqualTo(0));
    // 조금만 모자란 경우는 키워서 통과
    const g = FaceMeasure(eyeX: 500, eyeY: 300, chinY: 556, box: Rect.fromLTRB(300, 40, 700, 566)); // 정수리 44px: 34mm면 위가 1px 모자람
    final r2 = autoCrop(passport, g, const Size(1000, 1400));
    expect(r2.fits, isTrue);
    final h = headMm(passport, g, r2.rect);
    expect(h, greaterThan(34));
    expect(h, lessThanOrEqualTo(36));
  });

  test('손으로 옮기기·키우기는 비율 유지, 사진 밖으로 못 나감', () {
    const size = Size(1000, 1300);
    final r = Rect.fromLTWH(100, 100, 350, 450);
    final moved = adjustCrop(r, size, move: const Offset(-500, -500));
    expect(moved.left, 0);
    expect(moved.top, 0);
    final big = adjustCrop(r, size, scale: 10);
    expect(big.width / big.height, closeTo(35 / 45, 1e-9));
    expect(big.height, lessThanOrEqualTo(1300));
    expect(big.width, lessThanOrEqualTo(1000));
  });

  test('점검: 웃는 얼굴은 표정 주의, 회색 배경은 통과 아님, 판단 못 하는 건 직접 확인', () {
    final r = autoCrop(passport, portraitFace, const Size(1624, 2024));
    const grey = ImageStats(bgMean: 92, bgStd: 4, bgSat: .02, bgLeft: 92, bgRight: 91, faceMean: 150, faceLeft: 150, faceRight: 148);
    final c = runChecks(passport, portraitFace, r.rect, grey, fits: true, img: const Size(1624, 2024));
    CheckItem by(String t) => c.firstWhere((e) => e.title == t);
    expect(by('머리 길이').state, CheckState.pass);
    expect(by('표정').state, CheckState.warn);
    expect(by('눈').state, CheckState.pass);
    expect(by('배경').state, CheckState.fail);
    expect(by('화질').state, CheckState.pass);
    expect(by('안경·머리카락').state, CheckState.manual);
    const white = ImageStats(bgMean: 235, bgStd: 6, bgSat: .03, bgLeft: 236, bgRight: 233, faceMean: 150, faceLeft: 150, faceRight: 140);
    final c2 = runChecks(passport, portraitFace, r.rect, white, fits: true, img: const Size(1624, 2024));
    expect(c2.firstWhere((e) => e.title == '배경').state, CheckState.pass);
    expect(c2.firstWhere((e) => e.title == '그림자·조명').state, CheckState.pass);
    // 얼굴 한쪽이 30% 어두우면 주의
    const half = ImageStats(bgMean: 235, bgStd: 6, bgSat: .03, bgLeft: 236, bgRight: 233, faceMean: 120, faceLeft: 150, faceRight: 100);
    expect(runChecks(passport, portraitFace, r.rect, half, fits: true).firstWhere((e) => e.title == '그림자·조명').state, CheckState.warn);
  });

  test('화질: 잘린 틀이 제출 파일(531px)보다 작으면 실패', () {
    const tiny = FaceMeasure(eyeX: 100, eyeY: 120, chinY: 200, box: Rect.fromLTRB(60, 60, 140, 205));
    final r = autoCrop(passport, tiny, const Size(400, 500));
    const s = ImageStats(bgMean: 235, bgStd: 6, bgSat: .03, bgLeft: 236, bgRight: 233, faceMean: 150, faceLeft: 150, faceRight: 150);
    expect(runChecks(passport, tiny, r.rect, s, fits: r.fits).firstWhere((e) => e.title == '화질').state, CheckState.fail);
  });

  test('실제 사진: 바로 세우기 → 제출 파일 413×531, 200KB 이하 → 인화 배치 1800×1200', () {
    final bytes = File('test/fixtures/portrait.jpg').readAsBytesSync();
    final n = normalizeJob(bytes);
    expect([n.w, n.h], [1624, 2024]);
    expect(n.small.length, n.sw * n.sh * 3);
    final r = autoCrop(passport, portraitFace, n.size);
    final online = exportOnlineJob(ExportJob(n.jpg, r.rect, passport.id));
    final o = img.decodeJpg(online)!;
    expect([o.width, o.height], [413, 531]);
    expect(online.length, lessThanOrEqualTo(maxFileKb * 1024));
    final sheet = img.decodeJpg(printSheetJob(online))!;
    expect([sheet.width, sheet.height], [1800, 1200]);
    // 배치가 종이 안에 들어감
    final l = sheetLayout(413, 531);
    expect(l.x0, greaterThan(0));
    expect(l.y0, greaterThan(0));
    // 반명함 354×472
    final rr = autoCrop(resume, portraitFace, n.size);
    final o2 = img.decodeJpg(exportOnlineJob(ExportJob(n.jpg, rr.rect, resume.id)))!;
    expect([o2.width, o2.height], [354, 472]);
    // 회색 배경 사진의 통계: 배경이 어둡게 잡힘(이 시험 사진은 위쪽을 늘려 붙여 줄무늬가 있어 고르기는 보지 않음)
    final st = measureStats(n, portraitFace, r.rect);
    expect(st.bgMean, lessThan(140));
  });

  test('회전 정보가 있는 사진도 바로 세움', () {
    final im = img.Image(width: 300, height: 200);
    img.fill(im, color: img.ColorRgb8(255, 255, 255));
    final withExif = img.encodeJpg(im..exif.imageIfd.orientation = 6);
    final n = normalizeJob(withExif);
    expect([n.w, n.h], [200, 300]);
  });

  test('저장 파일에 300dpi 기록', () {
    final im = img.Image(width: 20, height: 20);
    final b = withDpi(img.encodeJpg(im), 300);
    expect([b[13], (b[14] << 8) | b[15], (b[16] << 8) | b[17]], [1, 300, 300]);
    expect(img.decodeJpg(b), isNotNull);
  });

  test('긴 머리 사진도 흰 배경을 배경으로 잡음(머리카락을 배경으로 재지 않음)', () {
    final n = normalizeJob(File('test/fixtures/sample_portrait.jpg').readAsBytesSync());
    const f = FaceMeasure(eyeX: 553, eyeY: 731, chinY: 1245, box: Rect.fromLTRB(270, 280, 840, 1250));
    final r = autoCrop(passport, f, n.size);
    final st = measureStats(n, f, r.rect);
    expect(st.bgMean, greaterThan(230));
    expect(st.bgStd, lessThan(10));
  });

  test('폰이 정수리를 낮게 잡아 배경 칸에 머리카락이 섞여도 흰 배경으로 판정', () {
    final n = normalizeJob(File('test/fixtures/sample_portrait.jpg').readAsBytesSync());
    // 실기기에서 나온 상황 흉내: 눈·턱을 조금 다르게 잡아 정수리 추정이 실제보다 150px 아래
    const f = FaceMeasure(eyeX: 553, eyeY: 760, chinY: 1150, box: Rect.fromLTRB(270, 280, 840, 1250));
    final st = measureStats(n, f, autoCrop(passport, f, n.size).rect);
    expect(st.bgMean, greaterThan(230));
    expect(st.bgStd, lessThan(10));
  });

  test('벽 전체가 회색이면 머리카락을 빼고 재도 회색으로 판정', () {
    final im = img.Image(width: 600, height: 800);
    img.fill(im, color: img.ColorRgb8(150, 150, 150));
    img.fillCircle(im, x: 300, y: 330, radius: 200, color: img.ColorRgb8(30, 25, 20)); // 머리
    final n = normalizeJob(img.encodeJpg(im));
    const f = FaceMeasure(eyeX: 300, eyeY: 360, chinY: 520, box: Rect.fromLTRB(180, 200, 420, 530));
    final st = measureStats(n, f, autoCrop(passport, f, n.size).rect);
    expect(st.bgMean, lessThan(175));
  });
}
