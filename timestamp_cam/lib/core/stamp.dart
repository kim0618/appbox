import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 사진에 찍을 내용.
class StampContent {
  const StampContent({required this.time, this.address, this.memo, this.lat, this.lon});
  final DateTime time;
  final String? address;
  final String? memo;
  final double? lat, lon;

  StampContent copyWith({DateTime? time, String? address, String? memo}) =>
      StampContent(time: time ?? this.time, address: address ?? this.address, memo: memo ?? this.memo, lat: lat, lon: lon);
}

enum StampStyle { basic, band, table }

extension StampStyleName on StampStyle {
  String get label => switch (this) { StampStyle.basic => '기본', StampStyle.band => '띠', StampStyle.table => '기록표' };
}

/// 주소를 어떻게 쓸지.
enum AddressMode { full, noNumber, manual }

extension AddressModeName on AddressMode {
  String get label => switch (this) { AddressMode.full => '전체 주소', AddressMode.noNumber => '번지 빼고', AddressMode.manual => '직접 입력' };
}

/// 스탬프 모양 설정(폰에 저장).
class StampOptions {
  const StampOptions({
    this.style = StampStyle.basic,
    this.size = 1,
    this.weekday = true,
    this.seconds = false,
    this.hour12 = false,
    this.address = true,
    this.coords = false,
    this.memo = true,
    this.addressMode = AddressMode.full,
    this.manualAddress = '',
  });
  final StampStyle style;

  /// 0 작게, 1 보통, 2 크게
  final int size;
  final bool weekday, seconds, hour12, address, coords, memo;
  final AddressMode addressMode;
  final String manualAddress;

  double get scale => const [.8, 1.0, 1.25][size.clamp(0, 2)];

  StampOptions copyWith({
    StampStyle? style,
    int? size,
    bool? weekday,
    bool? seconds,
    bool? hour12,
    bool? address,
    bool? coords,
    bool? memo,
    AddressMode? addressMode,
    String? manualAddress,
  }) =>
      StampOptions(
        style: style ?? this.style,
        size: size ?? this.size,
        weekday: weekday ?? this.weekday,
        seconds: seconds ?? this.seconds,
        hour12: hour12 ?? this.hour12,
        address: address ?? this.address,
        coords: coords ?? this.coords,
        memo: memo ?? this.memo,
        addressMode: addressMode ?? this.addressMode,
        manualAddress: manualAddress ?? this.manualAddress,
      );

  Map<String, Object> toJson() => {
        'style': style.index,
        'size': size,
        'weekday': weekday,
        'seconds': seconds,
        'hour12': hour12,
        'address': address,
        'coords': coords,
        'memo': memo,
        'addressMode': addressMode.index,
        'manualAddress': manualAddress,
      };

  factory StampOptions.fromJson(Map<String, dynamic> j) => StampOptions(
        style: StampStyle.values[(j['style'] as int? ?? 0).clamp(0, StampStyle.values.length - 1)],
        size: j['size'] as int? ?? 1,
        weekday: j['weekday'] as bool? ?? true,
        seconds: j['seconds'] as bool? ?? false,
        hour12: j['hour12'] as bool? ?? false,
        address: j['address'] as bool? ?? true,
        coords: j['coords'] as bool? ?? false,
        memo: j['memo'] as bool? ?? true,
        addressMode: AddressMode.values[(j['addressMode'] as int? ?? 0).clamp(0, AddressMode.values.length - 1)],
        manualAddress: j['manualAddress'] as String? ?? '',
      );
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
String _two(int v) => v.toString().padLeft(2, '0');

String fmtDate(DateTime t) => '${t.year}.${_two(t.month)}.${_two(t.day)}';
String fmtWeekday(DateTime t, {bool long = false}) => long ? '${_weekdays[t.weekday - 1]}요일' : _weekdays[t.weekday - 1];

String fmtTime(DateTime t, {bool seconds = false, bool hour12 = false}) {
  final s = seconds ? ':${_two(t.second)}' : '';
  if (!hour12) return '${_two(t.hour)}:${_two(t.minute)}$s';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${t.hour < 12 ? '오전' : '오후'} $h:${_two(t.minute)}$s';
}

String fmtCoords(double lat, double lon) =>
    '${lat.abs().toStringAsFixed(5)}°${lat >= 0 ? 'N' : 'S'}  ${lon.abs().toStringAsFixed(5)}°${lon >= 0 ? 'E' : 'W'}';

/// 기기 주소 한 줄을 사진에 쓸 모양으로.
String tidyAddress(String raw, AddressMode mode) {
  var s = raw.trim().replaceFirst(RegExp(r'^대한민국\s*'), '').replaceFirst(RegExp(r'^South Korea,?\s*'), '');
  if (mode == AddressMode.noNumber) {
    // 맨 끝의 번지·건물번호(예: 152, 152-3, 산12) 떼기
    s = s.replaceFirst(RegExp(r'\s+(산\s?)?\d+(-\d+)?(번지)?$'), '');
  }
  return s;
}

/// 사진(또는 미리보기) 크기에 맞춰 스탬프를 그린다. 미리보기와 저장 사진이 같은 비율로 그려진다.
class StampPainter {
  StampPainter(this.content, this.o);
  final StampContent content;
  final StampOptions o;

  static const accent = Color(0xFFF26B3A);

  String? get _address {
    if (!o.address) return null;
    if (o.addressMode == AddressMode.manual) return o.manualAddress.trim().isEmpty ? null : o.manualAddress.trim();
    final a = content.address;
    if (a == null || a.isEmpty) return null;
    return tidyAddress(a, o.addressMode);
  }

  String? get _coords => o.coords && content.lat != null ? fmtCoords(content.lat!, content.lon!) : null;
  String? get _memo => o.memo && (content.memo ?? '').trim().isNotEmpty ? content.memo!.trim() : null;

  TextPainter _tp(String text, double size, {FontWeight w = FontWeight.w500, Color color = Colors.white, double? maxW, int lines = 2, bool shadow = true, double height = 1.25}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto', // 한글은 폰 기본 한글 글꼴로 이어짐
          fontSize: size,
          fontWeight: w,
          color: color,
          height: height,
          letterSpacing: 0,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
          shadows: shadow ? [Shadow(color: const Color(0x99000000), blurRadius: size * .35, offset: Offset(0, size * .05))] : null,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    );
    tp.layout(maxWidth: maxW ?? double.infinity);
    return tp;
  }

  /// 그리고, 그린 범위를 돌려준다(사진 합성 때 이 칸만 굽는다).
  Rect paint(Canvas c, Size size) => switch (o.style) {
        StampStyle.basic => _basic(c, size),
        StampStyle.band => _band(c, size),
        StampStyle.table => _table(c, size),
      };

  /// 그리지 않고 범위만.
  Rect measure(Size size) {
    final r = ui.PictureRecorder();
    final rect = paint(Canvas(r), size);
    r.endRecording().dispose();
    return rect;
  }

  double _unit(Size s) => s.shortestSide / 100 * o.scale;

  Rect _basic(Canvas c, Size s) {
    final u = _unit(s);
    final m = 4.2 * u;
    final maxW = s.width - m * 2;
    final t = content.time;
    final time = _tp(fmtTime(t, seconds: o.seconds, hour12: o.hour12), 11 * u, w: FontWeight.w700, lines: 1, height: 1);
    final date = _tp(fmtDate(t), 3.9 * u, w: FontWeight.w700, lines: 1, height: 1.1);
    final wd = o.weekday ? _tp(fmtWeekday(t, long: true), 3.5 * u, lines: 1, height: 1.1) : null;
    final below = <TextPainter>[
      if (_address != null) _tp(_address!, 3.5 * u, maxW: maxW),
      if (_coords != null) _tp(_coords!, 3.0 * u, maxW: maxW, lines: 1),
      if (_memo != null) _tp(_memo!, 3.7 * u, w: FontWeight.w700, maxW: maxW),
    ];
    final gap = 1.2 * u;
    final belowH = below.fold<double>(0, (a, p) => a + p.height) + (below.isEmpty ? 0 : gap + (below.length - 1) * .5 * u);
    final top = s.height - m - belowH - time.height;
    var y = top;
    time.paint(c, Offset(m, y));
    // 시각 오른쪽: 강조 막대 + 날짜·요일
    final bx = m + time.width + 2.2 * u;
    final colH = date.height + (wd?.height ?? 0);
    final barTop = y + (time.height - colH) / 2;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, barTop, .7 * u, colH), Radius.circular(.35 * u)), Paint()..color = accent);
    date.paint(c, Offset(bx + 2 * u, barTop));
    wd?.paint(c, Offset(bx + 2 * u, barTop + date.height));
    var right = bx + 2 * u + math.max(date.width, wd?.width ?? 0);
    y += time.height + gap;
    for (final p in below) {
      p.paint(c, Offset(m, y));
      right = math.max(right, m + p.width);
      y += p.height + .5 * u;
    }
    return Rect.fromLTRB(0, top - 2 * u, math.min(s.width, right + 2 * u), s.height).intersect(Offset.zero & s);
  }

  Rect _band(Canvas c, Size s) {
    final u = _unit(s);
    final pad = 3.4 * u;
    final maxW = s.width - pad * 2 - 2.2 * u;
    final t = content.time;
    final head = '${fmtDate(t)}${o.weekday ? ' (${fmtWeekday(t)})' : ''}  ${fmtTime(t, seconds: o.seconds, hour12: o.hour12)}';
    final rows = <TextPainter>[
      _tp(head, 4.6 * u, w: FontWeight.w700, lines: 1, shadow: false),
      if (_address != null) _tp(_address!, 3.3 * u, maxW: maxW, shadow: false, color: const Color(0xFFE9E9E9)),
      if (_coords != null) _tp(_coords!, 2.9 * u, maxW: maxW, lines: 1, shadow: false, color: const Color(0xFFBDBDBD)),
      if (_memo != null) _tp(_memo!, 3.5 * u, w: FontWeight.w700, maxW: maxW, shadow: false),
    ];
    final h = rows.fold<double>(0, (a, p) => a + p.height) + (rows.length - 1) * .6 * u + pad * 2;
    final band = Rect.fromLTWH(0, s.height - h, s.width, h);
    c.drawRect(band, Paint()..color = const Color(0x9E000000));
    c.drawRect(Rect.fromLTWH(pad, band.top + pad, .7 * u, h - pad * 2), Paint()..color = accent);
    var y = band.top + pad;
    for (final p in rows) {
      p.paint(c, Offset(pad + 2.2 * u, y));
      y += p.height + .6 * u;
    }
    return band;
  }

  Rect _table(Canvas c, Size s) {
    final u = _unit(s);
    final m = 4 * u;
    final w = math.min(s.width - m * 2, 74 * u);
    final labelW = 13 * u;
    final cellPad = 1.6 * u;
    final valW = w - labelW - cellPad * 2;
    final t = content.time;
    final when = '${fmtDate(t)}${o.weekday ? ' (${fmtWeekday(t)})' : ''} ${fmtTime(t, seconds: o.seconds, hour12: o.hour12)}';
    const ink = Color(0xFF1B1B1B);
    final rows = <(String, TextPainter)>[
      ('일시', _tp(when, 3.3 * u, w: FontWeight.w700, color: ink, maxW: valW, lines: 1, shadow: false)),
      if (_address != null || _coords != null)
        ('위치', _tp([?_address, ?_coords].join('\n'), 3.1 * u, color: ink, maxW: valW, lines: 3, shadow: false)),
      if (_memo != null) ('메모', _tp(_memo!, 3.3 * u, w: FontWeight.w700, color: ink, maxW: valW, shadow: false)),
    ];
    final heights = [for (final r in rows) r.$2.height + cellPad * 2];
    final h = heights.fold<double>(0, (a, b) => a + b);
    final box = Rect.fromLTWH(m, s.height - m - h, w, h);
    c.drawRect(box, Paint()..color = const Color(0xF2FFFFFF));
    c.drawRect(Rect.fromLTWH(box.left, box.top, labelW, h), Paint()..color = const Color(0xFFF1EFEA));
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, .22 * u);
    var y = box.top;
    for (var i = 0; i < rows.length; i++) {
      final lab = _tp(rows[i].$1, 3.0 * u, w: FontWeight.w700, color: ink, lines: 1, shadow: false);
      lab.paint(c, Offset(box.left + (labelW - lab.width) / 2, y + (heights[i] - lab.height) / 2));
      rows[i].$2.paint(c, Offset(box.left + labelW + cellPad, y + cellPad));
      y += heights[i];
      if (i < rows.length - 1) c.drawLine(Offset(box.left, y), Offset(box.right, y), line);
    }
    c.drawLine(Offset(box.left + labelW, box.top), Offset(box.left + labelW, box.bottom), line);
    c.drawRect(box, line);
    // 왼쪽 위 강조 모서리
    c.drawRect(Rect.fromLTWH(box.left, box.top - .8 * u, 8 * u, .8 * u), Paint()..color = accent);
    return box.inflate(1.2 * u).intersect(Offset.zero & s);
  }
}

/// 미리보기 위에 스탬프를 덮는 위젯.
class StampOverlay extends StatelessWidget {
  const StampOverlay({super.key, required this.content, required this.options});
  final StampContent content;
  final StampOptions options;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _OverlayPainter(StampPainter(content, options)), size: Size.infinite);
}

class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.p);
  final StampPainter p;
  @override
  void paint(Canvas canvas, Size size) => p.paint(canvas, size);
  @override
  bool shouldRepaint(_OverlayPainter old) => true;
}
