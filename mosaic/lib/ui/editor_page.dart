import 'dart:async';
import 'dart:ui' as ui;

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/faces.dart';
import '../core/mask.dart';
import '../core/photo.dart';
import '../core/render.dart';
import '../core/store.dart';
import '../theme.dart';
import 'done_page.dart';

enum Tool { face, brush, erase }

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.path, this.debugPhoto, this.debugFaces, this.debugSetup});
  final String path;

  /// 시험용: 파일 대신 이 사진·얼굴로 연다(ML Kit는 시험에서 못 돈다).
  final Photo? debugPhoto;
  final List<Rect>? debugFaces;
  final void Function(EditorPageState)? debugSetup;

  @override
  State<EditorPage> createState() => EditorPageState();
}

class EditorPageState extends State<EditorPage> {
  Photo? photo;
  Edit? edit;
  ui.Image? _fx;
  int _fxToken = 0;
  Tool tool = Tool.face;
  double brush = 34; // 화면 기준 굵기(px)
  bool _finding = false;
  bool _saving = false;
  String? _error;

  final _tc = TransformationController();
  final _rev = ValueNotifier(0);
  int _pointers = 0;
  Stroke? _current;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fx?.dispose();
    if (widget.debugPhoto == null) photo?.dispose();
    _tc.dispose();
    _rev.dispose();
    super.dispose();
  }

  void _changed() {
    _rev.value++;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final p = widget.debugPhoto ?? await Photo.load(await readFile(widget.path));
      final e = Edit(size: p.size)
        ..effect = Store.effect
        ..level = Store.level;
      if (!mounted) return;
      setState(() {
        photo = p;
        edit = e;
      });
      await _updateFx();
      if (widget.debugFaces != null) {
        _setFaces(widget.debugFaces!, p);
      } else if (Store.autoFaces) {
        setState(() => _finding = true);
        try {
          _setFaces(await findFaces(widget.path), p);
        } catch (_) {
          _setFaces(const [], p);
        }
      } else {
        setState(() => tool = Tool.brush);
      }
      if (widget.debugSetup != null) {
        widget.debugSetup!(this);
        await _updateFx();
      }
      _changed();
    } catch (_) {
      if (mounted) setState(() => _error = '사진을 열지 못했어요.');
    }
  }

  void _setFaces(List<Rect> boxes, Photo p) {
    if (!mounted) return;
    final k = p.size.width / p.source.width;
    final e = edit!;
    e.faces
      ..clear()
      ..addAll(boxes.map((b) => FaceRegion(Rect.fromLTRB(b.left * k, b.top * k, b.right * k, b.bottom * k))));
    _finding = false;
    if (e.faces.isEmpty) {
      tool = Tool.brush;
      if (widget.debugFaces == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('얼굴을 못 찾았어요. 손가락으로 칠해서 가려 주세요.')));
      }
    }
    _changed();
  }

  Future<void> _updateFx() async {
    final p = photo, e = edit;
    if (p == null || e == null) return;
    final token = ++_fxToken;
    final fx = await effectImage(p.preview, e.effect, e.level);
    if (token != _fxToken || !mounted) {
      fx?.dispose();
      return;
    }
    _fx?.dispose();
    _fx = fx;
    _changed();
  }

  // ---------- 입력 ----------
  double get _zoom => _tc.value.getMaxScaleOnAxis();

  void _down(PointerDownEvent ev, double k) {
    _pointers++;
    if (tool == Tool.face || _pointers != 1) {
      _cancelStroke();
      return;
    }
    final e = edit!;
    e.checkpoint();
    _current = Stroke(width: brush / (k * _zoom), erase: tool == Tool.erase, points: [ev.localPosition / k]);
    e.strokes.add(_current!);
    _changed();
  }

  void _move(PointerMoveEvent ev, double k) {
    final s = _current;
    if (s == null) return;
    if (_pointers > 1) return _cancelStroke();
    final p = ev.localPosition / k;
    if ((p - s.points.last).distance * k < 2) return;
    s.points.add(p);
    _rev.value++;
  }

  void _up() {
    _pointers = (_pointers - 1).clamp(0, 10);
    if (_current != null) {
      _current = null;
      _changed();
    }
  }

  /// 두 손가락(확대)이 시작되면 방금 긋던 선은 없던 일로.
  void _cancelStroke() {
    if (_current == null) return;
    edit!.undo();
    _current = null;
    _changed();
  }

  void _tapFace(Offset local, double k) {
    final e = edit!;
    final i = e.faceAt(local / k);
    if (i == null) return;
    e.checkpoint();
    e.faces[i].on = !e.faces[i].on;
    _changed();
  }

  // ---------- 저장 ----------
  Future<void> _save() async {
    final p = photo, e = edit;
    if (p == null || e == null || _saving) return;
    if (e.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('아직 가린 곳이 없어요. 얼굴을 누르거나 칠해 주세요.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final jpg = await exportJpg(p, e);
      final (file, galleryOk) = await Store.save(jpg);
      Store.effect = e.effect;
      Store.level = e.level;
      await Store.savePrefs();
      if (!mounted) return;
      AppAds.showInterstitialAtMilestone();
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DonePage(file: file, galleryOk: galleryOk)));
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('저장하지 못했어요. 다시 눌러 주세요.')));
      }
    }
  }

  Future<bool> _confirmLeave() async {
    final e = edit;
    if (e == null || !e.canUndo) return true;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('편집을 그만둘까요?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: const Text('저장하지 않은 편집은 사라져요.', style: TextStyle(fontSize: 14, color: C.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('계속 편집', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('나가기', style: TextStyle(color: C.accent, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    return r ?? false;
  }

  // ---------- 화면 ----------
  @override
  Widget build(BuildContext context) {
    final e = edit;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            _TopBar(
              canUndo: e?.canUndo ?? false,
              saving: _saving,
              onClose: () async {
                if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
              },
              onUndo: () {
                e?.undo();
                _changed();
              },
              onSave: e == null ? null : _save,
            ),
            Expanded(child: _canvas()),
            if (e != null) _panel(e),
          ]),
        ),
      ),
    );
  }

  Widget _canvas() {
    final p = photo, e = edit;
    if (_error != null) return Center(child: Text(_error!, style: const TextStyle(color: C.muted)));
    if (p == null || e == null) return const Center(child: CircularProgressIndicator(color: C.accent));
    return LayoutBuilder(builder: (context, box) {
      final fit = applyBoxFit(BoxFit.contain, e.size, Size(box.maxWidth - 24, box.maxHeight - 16)).destination;
      final k = fit.width / e.size.width;
      return Stack(children: [
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _tc,
            minScale: 1,
            maxScale: 8,
            panEnabled: tool == Tool.face,
            boundaryMargin: const EdgeInsets.all(80),
            child: Center(
              child: SizedBox(
                width: fit.width,
                height: fit.height,
                child: GestureDetector(
                  onTapUp: tool == Tool.face ? (d) => _tapFace(d.localPosition, k) : null,
                  child: Listener(
                    onPointerDown: (ev) => _down(ev, k),
                    onPointerMove: (ev) => _move(ev, k),
                    onPointerUp: (_) => _up(),
                    onPointerCancel: (_) => _up(),
                    child: CustomPaint(
                      size: fit,
                      painter: _CanvasPainter(p, _fx, e, k, showFaces: tool == Tool.face, repaint: _rev),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_finding)
          const Positioned(top: 12, left: 0, right: 0, child: Center(child: _Chip(icon: Icons.face_retouching_natural, text: '얼굴 찾는 중…', spin: true))),
        if (!_finding && tool == Tool.face && e.faces.isNotEmpty)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(child: _Chip(icon: Icons.touch_app_outlined, text: '얼굴 ${e.faces.length}개 찾음 · 눌러서 켜고 끄기')),
          ),
      ]);
    });
  }

  Widget _panel(Edit e) {
    final faces = e.faces.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: const BoxDecoration(color: C.panel, border: Border(top: BorderSide(color: C.line))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Segments<Tool>(
          height: 42,
          items: [
            (Tool.face, faces > 0 ? '얼굴 $faces' : '얼굴', Icons.face_outlined),
            (Tool.brush, '칠하기', Icons.brush_outlined),
            (Tool.erase, '지우개', Icons.auto_fix_normal_outlined),
          ],
          value: tool,
          onChanged: (t) {
            setState(() => tool = t);
            _changed();
          },
        ),
        const SizedBox(height: 10),
        SizedBox(height: 36, child: tool == Tool.face ? _faceRow(e) : _brushRow()),
        const Divider(height: 18, color: C.line),
        Row(children: [
          Expanded(
            child: Segments<Effect>(
              height: 36,
              items: [for (final f in Effect.values) (f, f.label, null)],
              value: e.effect,
              onChanged: (f) {
                e.effect = f;
                _updateFx();
              },
            ),
          ),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 34,
          child: e.effect == Effect.fill
              ? Row(children: [
                  const _Label('색'),
                  for (final c in const [Color(0xFF111111), Color(0xFFFFFFFF), Color(0xFF8B7BFF)])
                    GestureDetector(
                      onTap: () {
                        e.fillColor = c;
                        _changed();
                      },
                      child: Container(
                        width: 26,
                        height: 26,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(color: e.fillColor == c ? C.accent : C.line, width: e.fillColor == c ? 2.5 : 1),
                        ),
                      ),
                    ),
                ])
              : Row(children: [
                  const _Label('세기'),
                  Expanded(
                    child: Slider(
                      value: e.level.toDouble(),
                      min: 1,
                      max: 5,
                      divisions: 4,
                      onChanged: (v) {
                        if (v.round() == e.level) return;
                        e.level = v.round();
                        _updateFx();
                      },
                    ),
                  ),
                  SizedBox(width: 18, child: Text('${e.level}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: C.muted))),
                ]),
        ),
      ]),
    );
  }

  Widget _faceRow(Edit e) {
    if (_finding) return const Align(alignment: Alignment.centerLeft, child: Text('사진에서 얼굴을 찾고 있어요.', style: TextStyle(fontSize: 13, color: C.muted)));
    if (e.faces.isEmpty) {
      return const Align(alignment: Alignment.centerLeft, child: Text('찾은 얼굴이 없어요. 칠하기로 가려 주세요.', style: TextStyle(fontSize: 13, color: C.muted)));
    }
    return Row(children: [
      Text('${e.facesOn}/${e.faces.length}개 가림', style: const TextStyle(fontSize: 13, color: C.muted)),
      const Spacer(),
      _SmallButton('모두 가리기', () {
        e.setAllFaces(true);
        _changed();
      }),
      const SizedBox(width: 6),
      _SmallButton('모두 풀기', () {
        e.setAllFaces(false);
        _changed();
      }),
    ]);
  }

  Widget _brushRow() => Row(children: [
        const _Label('굵기'),
        Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.muted, shape: BoxShape.circle)),
        Expanded(child: Slider(value: brush, min: 14, max: 90, onChanged: (v) => setState(() => brush = v))),
        Container(width: 18, height: 18, decoration: const BoxDecoration(color: C.muted, shape: BoxShape.circle)),
      ]);
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.p, this.fx, this.e, this.k, {required this.showFaces, required Listenable repaint}) : super(repaint: repaint);
  final Photo p;
  final ui.Image? fx;
  final Edit e;
  final double k; // 편집 좌표 → 화면
  final bool showFaces;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / p.preview.width);
    paintComposite(c, src: p.preview, fx: fx, edit: e, scale: p.preview.width / e.size.width);
    c.restore();
    if (!showFaces) return;
    for (final f in e.faces) {
      final r = Rect.fromLTRB(f.cover.left * k, f.cover.top * k, f.cover.right * k, f.cover.bottom * k);
      c.drawOval(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = f.on ? 2.2 : 1.5
          ..color = f.on ? C.accent : Colors.white.withValues(alpha: 0.85),
      );
      final badge = Offset(r.center.dx + r.width * 0.36, r.top + r.height * 0.14);
      final br = (r.shortestSide * 0.13).clamp(8.0, 12.0);
      c.drawCircle(badge, br, Paint()..color = f.on ? C.accent : Colors.white);
      final mark = Paint()
        ..color = f.on ? Colors.white : C.bg
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      if (f.on) {
        c.drawPath(Path()
          ..moveTo(badge.dx - br * 0.45, badge.dy)
          ..lineTo(badge.dx - br * 0.1, badge.dy + br * 0.38)
          ..lineTo(badge.dx + br * 0.48, badge.dy - br * 0.35), mark);
      } else {
        c.drawLine(badge.translate(-br * 0.45, 0), badge.translate(br * 0.45, 0), mark);
        c.drawLine(badge.translate(0, -br * 0.45), badge.translate(0, br * 0.45), mark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter o) => o.fx != fx || o.showFaces != showFaces || o.k != k;
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.canUndo, required this.saving, required this.onClose, required this.onUndo, required this.onSave});
  final bool canUndo, saving;
  final VoidCallback onClose, onUndo;
  final VoidCallback? onSave;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Row(children: [
          IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, color: C.text)),
          const Spacer(),
          IconButton(
            onPressed: canUndo ? onUndo : null,
            icon: Icon(Icons.undo_rounded, color: canUndo ? C.text : C.faint),
            tooltip: '되돌리기',
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 86,
              child: PillButton(saving ? '저장 중' : '저장', height: 38, onTap: saving ? null : onSave),
            ),
          ),
        ]),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, this.spin = false});
  final IconData icon;
  final String text;
  final bool spin;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: const Color(0xE6202228), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (spin)
            const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: C.accent))
          else
            Icon(icon, size: 15, color: C.accent),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(fontSize: 12.5, color: C.text)),
        ]),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => SizedBox(width: 40, child: Text(text, style: const TextStyle(fontSize: 13, color: C.muted)));
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}
