import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';

import '../core/records.dart';
import '../core/settings.dart';
import '../theme.dart';
import 'detail_page.dart';
import 'painters.dart';
import 'settings_page.dart';
import 'widgets.dart';

class ListPage extends StatefulWidget {
  const ListPage({super.key, this.preview});

  /// 테스트·미리보기용 기록.
  final List<Session>? preview;
  @override
  State<ListPage> createState() => ListPageState();
}

class ListPageState extends State<ListPage> {
  List<Session>? _items;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final v = widget.preview ?? await Records.i.all();
    if (mounted) setState(() => _items = v);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Column(children: [
      AppHeader(
        title: '기록',
        trailing: HeaderIcon(
          icon: Icons.settings_outlined,
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
            reload();
          },
        ),
      ),
      Expanded(
        child: items == null
            ? const SizedBox()
            : items.isEmpty
                ? const _Empty()
                : RefreshIndicator(
                    onRefresh: reload,
                    color: C.amber,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, k) => _RecordCard(
                        s: items[k],
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailPage(session: items[k])));
                          reload();
                        },
                      ),
                    ),
                  ),
      ),
      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: BannerAdBox(background: C.heroBottom, border: C.insetBorder)),
    ]);
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.s, required this.onTap});
  final Session s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final loud = s.loudEvents(Settings.i.loudThreshold).length;
    return PlainCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dateLabel(s.start), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.5)),
              const SizedBox(height: 2),
              Text('${hm(s.start)} ~ ${hm(s.endOrLast)}', style: const TextStyle(fontSize: 13, color: C.sub, fontFeatures: tabular)),
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.schedule_rounded, size: 13, color: C.muted),
                const SizedBox(width: 4),
                Text(durationLabel(s.length), style: const TextStyle(fontSize: 13, color: C.sub)),
              ]),
            ]),
          ),
          SizedBox(
            width: 112,
            height: 36,
            child: CustomPaint(painter: AreaChartPainter(values: s.downsample(40), minY: 30, maxY: 80, compact: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: C.inset, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.insetBorder)),
          child: Row(children: [
            _kv('평균', '${s.meanDb}', 'dB', C.text),
            const Spacer(),
            _kv('최대', '${s.maxDb}', 'dB', C.amber),
            const Spacer(),
            _kv('큰 소리', '$loud', '회', C.text),
          ]),
        ),
        if (s.memo.isNotEmpty) ...[
          const SizedBox(height: 9),
          Row(children: [
            const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: C.amber),
            const SizedBox(width: 6),
            Expanded(child: Text(s.memo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: C.sub))),
          ]),
        ],
      ]),
    );
  }

  Widget _kv(String k, String v, String u, Color c) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('$k ', style: const TextStyle(fontSize: 12, color: C.muted)),
        Text(v, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c, fontFeatures: tabular)),
        Text(' $u', style: const TextStyle(fontSize: 11, color: C.muted)),
      ]);
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.nights_stay_outlined, size: 40, color: C.muted),
          SizedBox(height: 12),
          Text('아직 기록이 없어요', style: TextStyle(fontSize: 16, color: C.sub)),
          SizedBox(height: 4),
          Text('측정 화면에서 기록 시작을 누르면 여기에 쌓여요', style: TextStyle(fontSize: 13, color: C.muted)),
        ]),
      );
}
