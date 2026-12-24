import 'package:flutter/material.dart';

import '../core/recorder.dart';
import '../theme.dart';
import 'list_page.dart';
import 'measure_page.dart';
import 'recording_page.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _tab = 0;
  final _list = GlobalKey<ListPageState>();

  @override
  void initState() {
    super.initState();
    // 기록이 돌고 있는 채로 앱을 다시 열면 기록 중 화면으로 바로 간다.
    if (Recorder.i.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecordingPage())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        // 측정 탭은 보일 때만 마이크를 쓴다(탭을 옮기면 화면을 내린다).
        child: _tab == 0 ? const MeasurePage() : ListPage(key: _list),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: C.nav, border: Border(top: BorderSide(color: C.navBorder))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: Row(children: [
              _item(0, Icons.graphic_eq_rounded, '측정'),
              _item(1, Icons.description_outlined, '기록'),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, IconData icon, String label) {
    final on = _tab == i;
    final c = on ? C.amber : const Color(0xFFA2AAA9);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = i),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: c),
            const SizedBox(width: 7),
            Text(label, style: TextStyle(color: c, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Container(width: 48, height: 3, decoration: BoxDecoration(color: on ? C.amber : Colors.transparent, borderRadius: BorderRadius.circular(3))),
        ]),
      ),
    );
  }
}
