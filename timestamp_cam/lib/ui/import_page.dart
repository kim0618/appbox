import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/compose.dart';
import '../core/location.dart';
import '../core/stamp.dart';
import '../core/store.dart';
import '../theme.dart';

/// 사진첩 사진에 스탬프 찍기. 시각은 사진 정보(촬영 시각)를 쓰고, 없으면 사용자가 고른다.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key, required this.path, this.debugMeta, this.debugAddress});
  final String path;
  final PhotoMeta? debugMeta;
  final String? debugAddress;
  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  Uint8List? _bytes;
  PhotoMeta? _meta;
  bool _useTaken = true;
  String? _address;
  bool _saving = false;
  final _memo = TextEditingController(text: Store.prefs.memo);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await File(widget.path).readAsBytes();
    final m = widget.debugMeta ?? readMeta(b);
    setState(() {
      _bytes = b;
      _meta = m;
      _useTaken = m.taken != null;
      _address = widget.debugAddress;
    });
    if (widget.debugMeta == null && m.lat != null) {
      final a = await Loc.instance.addressFor(m.lat!, m.lon!);
      if (mounted) setState(() => _address = a);
    }
  }

  DateTime get _time => _useTaken && _meta?.taken != null ? _meta!.taken! : DateTime.now();

  StampContent get _content => StampContent(time: _time, address: _address, memo: _memo.text.trim(), lat: _meta?.lat, lon: _meta?.lon);

  Future<void> _save() async {
    final b = _bytes;
    if (b == null || _saving) return;
    setState(() => _saving = true);
    try {
      await Store.add(b, _content, Store.prefs.options);
      if (mounted) {
        toast(context, '저장했어요');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, '저장하지 못했어요');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _meta;
    final o = Store.prefs.options;
    final noAddr = o.address && o.addressMode != AddressMode.manual && _address == null;
    return Scaffold(
      appBar: const TopBar('사진첩 사진에 찍기'),
      body: m == null
          ? const Center(child: CircularProgressIndicator(color: C.accent))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 320,
                    child: AspectRatio(
                      aspectRatio: m.width > 0 && m.height > 0 ? m.width / m.height : 3 / 4,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.memory(_bytes!, fit: BoxFit.cover, gaplessPlayback: true),
                        StampOverlay(content: _content, options: o),
                      ]),
                    ),
                  ),
                ),
              ),
              Group(title: '찍힐 시각', children: [
                _Radio(
                  title: '사진을 찍은 시각',
                  sub: m.taken == null ? '이 사진에는 촬영 시각 정보가 없어요' : '${fmtDate(m.taken!)} (${fmtWeekday(m.taken!)}) ${fmtTime(m.taken!)}',
                  on: _useTaken && m.taken != null,
                  enabled: m.taken != null,
                  onTap: () => setState(() => _useTaken = true),
                ),
                _Radio(title: '지금 시각', sub: '스탬프를 찍는 지금으로', on: !_useTaken || m.taken == null, onTap: () => setState(() => _useTaken = false)),
              ]),
              Group(title: '메모', children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _memo,
                    maxLength: 40,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: '사진 아래에 함께 찍을 말',
                      counterText: '',
                      filled: true,
                      fillColor: C.bg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ]),
              if (noAddr)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
                  child: Text(
                    '이 사진에는 위치 정보가 없어 주소가 빠져요. 주소를 넣으려면 스탬프 설정에서 "직접 입력"을 고르세요.',
                    style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.45),
                  ),
                ),
              const SizedBox(height: 20),
              MainButton(_saving ? '저장 중' : '스탬프 찍어 저장', icon: Icons.download_outlined, onTap: _saving ? null : _save),
            ]),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.title, required this.sub, required this.on, required this.onTap, this.enabled = true});
  final String title, sub;
  final bool on, enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
          child: Row(children: [
            Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, color: on ? C.accent : const Color(0xFFBDBDB8), size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: enabled ? C.ink : C.muted)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 12.5, color: C.muted)),
              ]),
            ),
          ]),
        ),
      );
}
