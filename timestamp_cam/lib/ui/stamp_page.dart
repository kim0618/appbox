import 'package:flutter/material.dart';

import '../core/location.dart';
import '../core/stamp.dart';
import '../core/store.dart';
import '../theme.dart';

/// 스탬프 모양·항목·주소 설정. 바꾸는 즉시 위 미리보기와 카메라에 반영된다.
class StampPage extends StatefulWidget {
  const StampPage({super.key, this.focusAddress = false, this.debugBackground, this.debugNow});
  final bool focusAddress;
  final ImageProvider? debugBackground;
  final DateTime? debugNow;
  @override
  State<StampPage> createState() => _StampPageState();
}

class _StampPageState extends State<StampPage> {
  late final _manual = TextEditingController(text: Store.prefs.options.manualAddress);
  final _addrKey = GlobalKey();

  StampOptions get o => Store.prefs.options;

  @override
  void initState() {
    super.initState();
    Loc.instance.addListener(_redraw);
    if (widget.focusAddress) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _addrKey.currentContext;
        if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250));
      });
    }
  }

  void _redraw() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    Loc.instance.removeListener(_redraw);
    _manual.dispose();
    super.dispose();
  }

  void _set(StampOptions v) {
    setState(() => Store.prefs.options = v);
    Store.savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.instance;
    final content = StampContent(
      time: widget.debugNow ?? DateTime.now(),
      address: l.address ?? '서울특별시 중구 세종대로 110',
      memo: Store.prefs.memo.isEmpty ? '메모가 여기에 들어가요' : Store.prefs.memo,
      lat: l.pos?.latitude ?? 37.56664,
      lon: l.pos?.longitude ?? 126.97782,
    );
    // 찍은 사진에는 이미 스탬프가 박혀 있어 겹쳐 보이므로, 미리보기는 늘 스탬프 없는 예시 사진
    final ImageProvider bg = widget.debugBackground ?? const AssetImage('assets/sample.jpg');
    return Scaffold(
      appBar: const TopBar('스탬프'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        // 미리보기
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 300,
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Stack(fit: StackFit.expand, children: [
                  Image(image: bg, fit: BoxFit.cover, gaplessPlayback: true),
                  StampOverlay(content: content, options: o),
                ]),
              ),
            ),
          ),
        ),
        Group(title: '모양과 크기', children: [
          _Seg(
            label: '모양',
            values: [for (final s in StampStyle.values) s.label],
            selected: o.style.index,
            onPick: (i) => _set(o.copyWith(style: StampStyle.values[i])),
          ),
          _Seg(
            label: '글자 크기',
            values: const ['작게', '보통', '크게'],
            selected: o.size,
            onPick: (i) => _set(o.copyWith(size: i)),
          ),
        ]),
        Group(title: '보일 항목', children: [
          _Switch('요일', o.weekday, (v) => _set(o.copyWith(weekday: v))),
          _Switch('초까지', o.seconds, (v) => _set(o.copyWith(seconds: v))),
          _Switch('오전·오후로 표시', o.hour12, (v) => _set(o.copyWith(hour12: v))),
          _Switch('주소', o.address, (v) => _set(o.copyWith(address: v))),
          _Switch('위도·경도', o.coords, (v) => _set(o.copyWith(coords: v))),
          _Switch('메모', o.memo, (v) => _set(o.copyWith(memo: v))),
        ]),
        Group(title: '주소', key: _addrKey, children: [
          _Seg(
            values: [for (final m in AddressMode.values) m.label],
            selected: o.addressMode.index,
            onPick: (i) => _set(o.copyWith(addressMode: AddressMode.values[i])),
          ),
          if (o.addressMode == AddressMode.manual)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: TextField(
                controller: _manual,
                maxLength: 40,
                onChanged: (v) => _set(o.copyWith(manualAddress: v)),
                decoration: InputDecoration(
                  hintText: '예) ○○아파트 101동 1203호 현장',
                  filled: true,
                  fillColor: C.bg,
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
            )
          else
            _AutoAddress(loc: l, mode: o.addressMode),
        ]),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            '주소는 폰의 위치(GPS)로 찾아요. 실내나 건물 사이에서는 수십 m 차이가 날 수 있어요. 정확해야 하는 기록은 "직접 입력"을 쓰세요.',
            style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.45),
          ),
        ),
      ]),
    );
  }
}

class _Seg extends StatelessWidget {
  const _Seg({this.label, required this.values, required this.selected, required this.onPick});
  final String? label;
  final List<String> values;
  final int selected;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(children: [
          if (label != null) ...[Text(label!, style: const TextStyle(fontSize: 15)), const Spacer()],
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(9)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < values.length; i++)
                GestureDetector(
                  onTap: () => onPick(i),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: label == null ? 15 : 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: i == selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: i == selected ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 3, offset: Offset(0, 1))] : null,
                    ),
                    child: Text(values[i], style: TextStyle(fontSize: 13.5, fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500, color: i == selected ? C.ink : C.muted)),
                  ),
                ),
            ]),
          ),
        ]),
      );
}

class _Switch extends StatelessWidget {
  const _Switch(this.label, this.value, this.onChanged);
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 50,
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            Transform.scale(scale: .85, child: Switch(value: value, onChanged: onChanged)),
          ]),
        ),
      );
}

class _AutoAddress extends StatelessWidget {
  const _AutoAddress({required this.loc, required this.mode});
  final Loc loc;
  final AddressMode mode;
  @override
  Widget build(BuildContext context) {
    final a = loc.address;
    final String status = switch (loc.state) {
      LocState.ready => '정확도 ±${(loc.accuracy ?? 0).round()}m',
      LocState.searching => '위치 찾는 중',
      LocState.noAddress => '주소를 못 받았어요(인터넷 연결 확인)',
      LocState.denied => '위치 권한이 꺼져 있어요',
      LocState.off => '폰 위치가 꺼져 있어요',
    };
    final bad = loc.state == LocState.denied || loc.state == LocState.off;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a == null ? '아직 주소 없음' : tidyAddress(a, mode), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text(status, style: TextStyle(fontSize: 12.5, color: bad ? const Color(0xFFD0453B) : C.muted)),
          ]),
        ),
        TextButton(
          onPressed: bad ? loc.fix : loc.refresh,
          style: TextButton.styleFrom(foregroundColor: C.accentDark),
          child: Text(bad ? '켜기' : '다시 찾기'),
        ),
      ]),
    );
  }
}
