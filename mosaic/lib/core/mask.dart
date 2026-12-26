import 'dart:ui';

/// 가리는 방식.
enum Effect { mosaic, blur, fill }

extension EffectLabel on Effect {
  String get label => switch (this) { Effect.mosaic => '모자이크', Effect.blur => '블러', Effect.fill => '가리기' };
}

/// 세기 1~5. 사진 짧은 변에 대한 비율이라 해상도가 달라도 같은 느낌으로 보인다.
double blockFraction(int level) => const [0.012, 0.02, 0.03, 0.045, 0.065][level.clamp(1, 5) - 1];
double blurFraction(int level) => const [0.006, 0.011, 0.018, 0.027, 0.04][level.clamp(1, 5) - 1];

/// 얼굴 하나. 원본 사진 좌표(위가 위인 상태).
class FaceRegion {
  FaceRegion(this.box, {this.on = true});
  final Rect box;
  bool on;

  /// 실제로 가리는 모양: 얼굴 상자를 조금 넓힌 타원(머리카락·턱선까지).
  Rect get cover {
    final c = box.center;
    return Rect.fromCenter(center: c.translate(0, -box.height * 0.04), width: box.width * 1.3, height: box.height * 1.45);
  }
}

/// 손으로 칠한 선. erase면 지우개.
class Stroke {
  Stroke({required this.width, this.erase = false, List<Offset>? points}) : points = points ?? [];
  final double width;
  final bool erase;
  final List<Offset> points;

  Path get path {
    final p = Path();
    if (points.isEmpty) return p;
    p.moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      p.lineTo(points.first.dx + 0.01, points.first.dy);
    } else {
      for (var i = 1; i < points.length - 1; i++) {
        final m = Offset((points[i].dx + points[i + 1].dx) / 2, (points[i].dy + points[i + 1].dy) / 2);
        p.quadraticBezierTo(points[i].dx, points[i].dy, m.dx, m.dy);
      }
      p.lineTo(points.last.dx, points.last.dy);
    }
    return p;
  }
}

/// 편집 상태 전체. 되돌리기는 상태 사본을 쌓는다(얼굴 켜짐 목록 + 선 개수).
class Edit {
  Edit({required this.size, List<FaceRegion>? faces}) : faces = faces ?? [];
  final Size size;
  final List<FaceRegion> faces;
  final List<Stroke> strokes = [];
  Effect effect = Effect.mosaic;
  int level = 3;
  Color fillColor = const Color(0xFF111111);

  final List<(List<bool>, int)> _history = [];

  bool get canUndo => _history.isNotEmpty;
  bool get isEmpty => faces.every((f) => !f.on) && strokes.where((s) => !s.erase).isEmpty;
  int get facesOn => faces.where((f) => f.on).length;

  void checkpoint() => _history.add(([for (final f in faces) f.on], strokes.length));

  void undo() {
    if (_history.isEmpty) return;
    final (on, n) = _history.removeLast();
    for (var i = 0; i < faces.length && i < on.length; i++) {
      faces[i].on = on[i];
    }
    if (strokes.length > n) strokes.removeRange(n, strokes.length);
  }

  /// 사진 좌표 p를 덮는 얼굴(가장 작은 것). 없으면 null.
  int? faceAt(Offset p) {
    int? best;
    for (var i = 0; i < faces.length; i++) {
      final r = faces[i].cover;
      if (!r.inflate(r.shortestSide * 0.1).contains(p)) continue;
      if (best == null || r.width * r.height < faces[best].cover.width * faces[best].cover.height) best = i;
    }
    return best;
  }

  void setAllFaces(bool on) {
    checkpoint();
    for (final f in faces) {
      f.on = on;
    }
  }
}
