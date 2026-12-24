import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:timestampcam/core/compose.dart';
import 'package:timestampcam/core/stamp.dart';

void main() {
  test('날짜·시각 한국식 표시', () {
    final t = DateTime(2026, 12, 23, 15, 4, 9);
    expect(fmtDate(t), '2026.12.23');
    expect(fmtWeekday(t), '수');
    expect(fmtWeekday(t, long: true), '수요일');
    expect(fmtTime(t), '15:04');
    expect(fmtTime(t, seconds: true), '15:04:09');
    expect(fmtTime(t, hour12: true), '오후 3:04');
    expect(fmtTime(DateTime(2026, 1, 1, 0, 5), hour12: true), '오전 12:05');
  });

  test('주소 다듬기: 나라 이름 빼기, 번지 빼기', () {
    expect(tidyAddress('대한민국 서울특별시 중구 세종대로 110', AddressMode.full), '서울특별시 중구 세종대로 110');
    expect(tidyAddress('대한민국 서울특별시 중구 세종대로 110', AddressMode.noNumber), '서울특별시 중구 세종대로');
    expect(tidyAddress('경기도 성남시 분당구 정자동 178-1', AddressMode.noNumber), '경기도 성남시 분당구 정자동');
    expect(tidyAddress('강원특별자치도 평창군 대관령면 산 12', AddressMode.noNumber), '강원특별자치도 평창군 대관령면');
  });

  test('스탬프 설정 저장·복원', () {
    const o = StampOptions(style: StampStyle.table, size: 2, seconds: true, addressMode: AddressMode.manual, manualAddress: '101동 현장');
    final r = StampOptions.fromJson(o.toJson());
    expect(r.style, StampStyle.table);
    expect(r.size, 2);
    expect(r.seconds, true);
    expect(r.addressMode, AddressMode.manual);
    expect(r.manualAddress, '101동 현장');
  });

  test('사진 정보 촬영 시각 읽기', () {
    expect(parseExifTime('2026:12:23 15:04:05'), DateTime(2026, 12, 23, 15, 4, 5));
    expect(parseExifTime('0000:00:00 00:00:00'), isNull);
    expect(parseExifTime(null), isNull);
  });

  testWidgets('세로로 돌려 찍힌 사진(회전 정보 6)도 바로 세워서 아래에 스탬프', (t) async {
    // 가로 80×40으로 저장되고 "90도 돌려 보라"는 정보가 붙은 사진 = 실제로는 세로 40×80
    final src = img.Image(width: 80, height: 40);
    img.fill(src, color: img.ColorRgb8(30, 120, 200));
    src.exif.imageIfd.orientation = 6;
    src.exif.exifIfd[0x9003] = img.IfdValueAscii('2026:12:23 09:30:00');
    final jpg = Uint8List.fromList(img.encodeJpg(src, quality: 95));
    final m = readMeta(jpg);
    expect((m.width, m.height), (40, 80));
    expect(m.taken, DateTime(2026, 12, 23, 9, 30));

    final out = await t.runAsync(() => stampPhoto(jpg, StampContent(time: DateTime(2026, 12, 23, 9, 30), memo: '시험'),
        const StampOptions(style: StampStyle.band, size: 2), meta: m));
    final d = img.decodeJpg(out!)!;
    expect((d.width, d.height), (40, 80));
    // 위쪽은 원래 파란색, 맨 아래는 어두운 띠
    final top = d.getPixel(20, 5), bottom = d.getPixel(20, 78);
    expect(top.b > 150, isTrue);
    expect(bottom.b < 120, isTrue);
  });

  testWidgets('큰 사진도 스탬프 칸만 그려서 합성', (t) async {
    final jpg = File('test/fixtures/meal.jpg').readAsBytesSync();
    final m = readMeta(jpg);
    final layer = await t.runAsync(() => renderStampLayer(StampPainter(StampContent(time: DateTime(2026, 12, 23, 12, 40), address: '서울특별시 마포구 월드컵북로 396', memo: '점심 식단'), const StampOptions()), m.width, m.height));
    // 사진 전체가 아니라 아래쪽 일부만
    expect(layer!.y > m.height * .6, isTrue);
    expect(layer.rgba.length, layer.w * layer.h * 4);
  });
}
