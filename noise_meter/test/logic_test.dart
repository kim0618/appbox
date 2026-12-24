import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noisemeter/core/meter.dart';
import 'package:noisemeter/core/records.dart';

void main() {
  test('에너지 평균: 같은 값은 그대로, 큰 값 쪽으로 기운다, 0은 뺀다', () {
    expect(energyMean([50, 50, 50]).round(), 50);
    expect(energyMean([40, 60]).round(), 57); // 산술 평균 50이 아님
    expect(energyMean([0, 50, 0]).round(), 50);
    expect(energyMean([]), 0);
  });

  test('PCM → dB: 무음 0, 최대 진폭 약 90', () {
    final silent = Uint8List(3200);
    expect(pcmDb(silent), 0);
    final loud = ByteData(3200);
    for (var k = 0; k < 1600; k++) {
      loud.setInt16(k * 2, k.isEven ? 32767 : -32767, Endian.little);
    }
    expect(pcmDb(loud.buffer.asUint8List()), closeTo(90.3, .1));
  });

  test('빈 초는 0으로 채우고 길이는 시작~끝 시간', () {
    final s = Session(id: '1', start: DateTime(2026, 1, 1, 23));
    s.putSecond(0, 40, 42);
    s.putSecond(3, 41, 45); // 1·2초 빔
    s.putSecond(2, 99, 99); // 지난 칸은 무시
    expect(s.avg, [40, 0, 0, 41]);
    expect(s.peak, [42, 0, 0, 45]);
    expect(s.meanDb, 41); // 0 제외
    s.end = DateTime(2026, 1, 2, 6, 30);
    expect(s.length, const Duration(hours: 7, minutes: 30));
  });

  test('putSecond: 첫 값 전 빈 칸은 0이 아니라 첫 값으로', () {
    final s = Session(id: '1', start: DateTime(2026, 1, 1));
    s.putSecond(2, 38, 44);
    expect(s.avg, [38, 38, 38]);
    expect(s.peak, [38, 38, 44]);
  });

  test('큰 소리: 기준 이상 연속 구간을 한 번으로, 최대값과 길이', () {
    final s = Session(id: '1', start: DateTime(2026, 1, 1, 2), peak: [40, 56, 60, 41, 55, 40, 70], avg: List.filled(7, 40));
    final e = s.loudEvents(55);
    expect(e.length, 3);
    expect([e[0].db, e[0].seconds, e[0].at.second], [60, 2, 1]);
    expect([e[1].db, e[1].seconds], [55, 1]);
    expect([e[2].db, e[2].seconds], [70, 1]);
  });

  test('그래프 줄이기: 구간 최대를 지킨다', () {
    final s = Session(id: '1', start: DateTime(2026), peak: [for (var k = 0; k < 1000; k++) k == 777 ? 80 : 40], avg: List.filled(1000, 40));
    final d = s.downsample(50);
    expect(d.length, 50);
    expect(d.reduce((a, b) => a > b ? a : b), 80);
  });

  test('저장 형식 왕복', () {
    final s = Session(id: '9', start: DateTime(2026, 12, 22, 23, 10), end: DateTime(2026, 12, 23, 6, 42), avg: [1, 2], peak: [3, 4], memo: '위층');
    final r = Session.fromJson(s.toJson());
    expect([r.id, r.start, r.end, r.avg, r.peak, r.memo], [s.id, s.start, s.end, s.avg, s.peak, s.memo]);
  });
}
