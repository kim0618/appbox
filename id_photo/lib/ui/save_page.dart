import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/imaging.dart';
import '../core/specs.dart';
import '../core/store.dart';
import '../theme.dart';
import 'widgets.dart';

class SavePage extends StatefulWidget {
  const SavePage({super.key, required this.spec, this.online, this.saved, this.fresh = false, this.sheet});

  SavePage.fromSaved(Saved s, {Key? key}) : this(key: key, spec: s.spec, saved: s);

  final PhotoSpec spec;

  /// 온라인 제출 파일(없으면 saved에서 읽음)
  final Uint8List? online;
  final Saved? saved;

  /// 방금 만든 사진인지(전면 광고 시점)
  final bool fresh;

  /// 시험용: 미리 만든 인화 배치
  final Uint8List? sheet;
  @override
  State<SavePage> createState() => _SavePageState();
}

class _SavePageState extends State<SavePage> {
  Uint8List? _online, _sheet;
  bool _wantFile = true, _wantPrint = true, _busy = false;

  PhotoSpec get spec => widget.spec;

  @override
  void initState() {
    super.initState();
    _online = widget.online;
    _sheet = widget.sheet;
    _load();
  }

  Future<void> _load() async {
    _online ??= await widget.saved?.file.readAsBytes();
    if (mounted) setState(() {});
    if (_online != null && _sheet == null) {
      final sh = await compute(printSheetJob, _online!);
      if (mounted) setState(() => _sheet = sh);
    }
  }

  String get _stamp {
    final d = widget.saved?.at ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}_${two(d.hour)}${two(d.minute)}${two(d.second)}';
  }

  Future<List<File>> _files() async {
    final dir = await getTemporaryDirectory();
    final out = <File>[];
    if (_wantFile && _online != null) {
      final f = File('${dir.path}/${spec.name.replaceAll('·', '')}_제출용_$_stamp.jpg');
      await f.writeAsBytes(_online!, flush: true);
      out.add(f);
    }
    if (_wantPrint && _sheet != null) {
      final f = File('${dir.path}/${spec.name.replaceAll('·', '')}_인화용4x6_$_stamp.jpg');
      await f.writeAsBytes(_sheet!, flush: true);
      out.add(f);
    }
    return out;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final files = await _files();
      if (files.isEmpty) return _toast('저장할 형식을 골라 주세요');
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      for (final f in files) {
        await Gal.putImage(f.path, album: '증명사진');
      }
      _toast(files.length == 2 ? '사진첩에 2장 저장했어요' : '사진첩에 저장했어요');
      if (widget.fresh) AppAds.showInterstitialAtMilestone();
    } on GalException catch (e) {
      _toast(e.type == GalExceptionType.permissionDenied ? '사진첩 접근을 허용해 주세요' : '저장하지 못했어요');
    } catch (_) {
      _toast('저장하지 못했어요');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final files = await _files();
    if (files.isEmpty) return _toast('보낼 형식을 골라 주세요');
    await SharePlus.instance.share(ShareParams(files: [for (final f in files) XFile(f.path, mimeType: 'image/jpeg')]));
  }

  Future<void> _delete() async {
    final s = widget.saved;
    if (s == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('이 사진을 지울까요?'),
        content: const Text('앱 안의 보관본만 지워져요. 사진첩에 저장한 사진은 그대로예요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('지우기', style: TextStyle(color: C.red))),
        ],
      ),
    );
    if (ok != true) return;
    await Store.i.delete(s);
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final count = (_wantFile ? 1 : 0) + (_wantPrint ? 1 : 0);
    final kb = _online == null ? '' : ' · ${(_online!.length / 1024).round()} KB';
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Bar(
            title: '저장하기',
            onBack: widget.fresh ? () => Navigator.of(context).popUntil((r) => r.isFirst) : null,
            trailing: widget.saved == null
                ? null
                : IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded, color: C.muted), tooltip: '지우기'),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: [
              SectionHead('저장 형식', trailing: Text('$count개 선택', style: const TextStyle(fontSize: 12.5, color: C.muted, fontWeight: FontWeight.w700))),
              _Option(
                icon: Icons.insert_drive_file_outlined,
                title: spec.onlineNote != null ? '온라인 제출용 파일' : '사진 파일',
                line: 'JPG ${spec.outW} × ${spec.outH} px$kb',
                note: spec.onlineNote ?? '보관·전송용 (300dpi, ${spec.sizeLabel})',
                value: _wantFile,
                onChanged: (v) => setState(() => _wantFile = v),
              ),
              const SizedBox(height: 10),
              _Option(
                icon: Icons.print_outlined,
                title: '인화용 4×6 배치',
                line: '4×6(10×15cm) 인화지에 $sheetCols×$sheetRows장',
                note: '편의점·사진관 인화기에서 4×6으로 인화 후 재단선대로 자르기',
                value: _wantPrint,
                onChanged: (v) => setState(() => _wantPrint = v),
              ),
              const SizedBox(height: 22),
              const SectionHead('인화 미리보기', trailing: Row(children: [Text('10 × 15 cm', style: TextStyle(fontSize: 12.5, color: C.muted, fontWeight: FontWeight.w600))])),
              Container(
                decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16)),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  Board(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                      child: Column(children: [
                        AspectRatio(
                          aspectRatio: sheetW / sheetH,
                          child: Container(
                            decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .12), blurRadius: 3, offset: const Offset(0, 1))]),
                            child: _sheet == null ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))) : Image.memory(_sheet!, fit: BoxFit.fill, gaplessPlayback: true),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      const Text('한 장 크기', style: TextStyle(fontSize: 13.5, color: C.muted)),
                      const Spacer(),
                      Text(spec.sizeLabel, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, fontFeatures: tabular)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              Expanded(flex: 7, child: PrimaryButton(label: '사진첩에 저장', icon: Icons.download_rounded, busy: _busy, onTap: _save)),
              const SizedBox(width: 10),
              Expanded(flex: 4, child: SecondaryButton(label: '공유', icon: Icons.share_outlined, onTap: _share)),
            ]),
          ),
          const Padding(padding: EdgeInsets.only(bottom: 8, top: 2), child: BannerAdBox(border: C.line)),
        ]),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.title, required this.line, required this.note, required this.value, required this.onChanged});
  final IconData icon;
  final String title, line, note;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Material(
        color: C.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: value ? C.blue : Colors.transparent, width: 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(!value),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: C.paleBlue, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: C.blue, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                  const SizedBox(height: 3),
                  Text(line, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, fontFeatures: tabular)),
                  const SizedBox(height: 3),
                  Text(note, style: const TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
                ]),
              ),
              Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            ]),
          ),
        ),
      );
}
