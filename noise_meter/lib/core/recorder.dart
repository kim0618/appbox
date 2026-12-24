import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'meter.dart';
import 'records.dart';
import 'settings.dart';

// ─────────────────────────────────────────────────────────────
// 기록은 알림 서비스 안(별도 실행 공간)에서 돈다.
// 앱 화면을 닫거나 최근 앱 목록에서 지워도 서비스가 살아 있는 한 계속 잰다.
// 앱 화면은 서비스가 보내 주는 값을 보여 주기만 한다.
// ─────────────────────────────────────────────────────────────

@pragma('vm:entry-point')
void foregroundStart() => FlutterForegroundTask.setTaskHandler(RecordTask());

class RecordTask extends TaskHandler {
  Session? _s;
  double _calib = 0;
  late final DbSource _src = DbSource(() => _calib);
  final _cur = <double>[];
  int _sec = 0;
  double _now = 0;
  int _sent = 0;
  Timer? _save, _push;
  int _minutes = -1;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final id = await FlutterForegroundTask.getData<String>(key: 'rec_id');
    final start = await FlutterForegroundTask.getData<int>(key: 'rec_start');
    _calib = (await FlutterForegroundTask.getData<double>(key: 'calib')) ?? 0;
    if (id == null || start == null) {
      await FlutterForegroundTask.stopService();
      return;
    }
    _s = await Records.i.load(id) ?? Session(id: id, start: DateTime.fromMillisecondsSinceEpoch(start));
    _sec = _s!.avg.length;
    await _src.open(_onDb);
    _save = Timer.periodic(const Duration(seconds: 15), (_) => Records.i.save(_s!));
    _push = Timer.periodic(const Duration(milliseconds: 500), (_) => _sendTail());
  }

  void _onDb(double db) {
    final s = _s;
    if (s == null) return;
    _now = db;
    final idx = DateTime.now().difference(s.start).inSeconds;
    if (idx > _sec && _cur.isNotEmpty) _flush();
    if (idx > _sec) _sec = idx;
    _cur.add(db);
  }

  void _flush() {
    _s!.putSecond(_sec, energyMean(_cur).round(), _cur.reduce(math.max).round());
    _cur.clear();
  }

  void _sendTail() {
    final s = _s!;
    final n = s.avg.length;
    FlutterForegroundTask.sendDataToMain({
      't': 'tail',
      'cur': _now,
      'from': _sent,
      'avg': s.avg.sublist(math.min(_sent, n)),
      'peak': s.peak.sublist(math.min(_sent, n)),
    });
    _sent = n;
    final m = DateTime.now().difference(s.start).inMinutes;
    if (m != _minutes) {
      _minutes = m;
      FlutterForegroundTask.updateService(notificationText: '${m ~/ 60}시간 ${m % 60}분째 기록 중 · 눌러서 보기');
    }
  }

  @override
  void onReceiveData(Object data) {
    // 앱 화면이 새로 열리면 지금까지 기록 전체를 한 번 보낸다.
    if (data == 'sync' && _s != null) {
      _sent = _s!.avg.length;
      FlutterForegroundTask.sendDataToMain({'t': 'full', 'json': jsonEncode(_s!.toJson()), 'cur': _now});
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _save?.cancel();
    _push?.cancel();
    await _src.dispose();
    final s = _s;
    if (s == null) return;
    if (_cur.isNotEmpty) _flush();
    s.end = DateTime.now();
    await Records.i.save(s);
    await FlutterForegroundTask.saveData(key: 'rec_done', value: s.id);
  }
}

/// 앱 화면 쪽: 서비스를 켜고 끄며, 받은 값을 화면에 보여 준다.
class Recorder extends ChangeNotifier {
  Recorder._();
  static final Recorder i = Recorder._();

  Session? session;
  double current = 0;
  bool _listening = false;

  bool get active => session != null;

  static void initService() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'recording',
        channelName: '소음 기록',
        channelDescription: '소음을 기록하는 동안 표시돼요.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        // 꺼진 서비스를 화면 없이 되살리면 안드로이드 14부터 마이크를 못 연다. 되살리지 않는다.
        allowAutoRestart: false,
        autoRunOnBoot: false,
      ),
    );
  }

  void _listen() {
    if (_listening) return;
    _listening = true;
    FlutterForegroundTask.addTaskDataCallback(_onData);
  }

  void _onData(Object data) {
    if (data is! Map) return;
    current = (data['cur'] as num?)?.toDouble() ?? current;
    if (data['t'] == 'full') {
      session = Session.fromJson(jsonDecode(data['json'] as String));
    } else if (data['t'] == 'tail' && session != null) {
      final from = data['from'] as int;
      final a = (data['avg'] as List).cast<int>(), p = (data['peak'] as List).cast<int>();
      for (var k = 0; k < a.length; k++) {
        if (from + k >= session!.avg.length) {
          session!.avg.add(a[k]);
          session!.peak.add(p[k]);
        }
      }
    }
    notifyListeners();
  }

  /// 앱을 열었을 때 기록이 이미 돌고 있으면 이어 붙는다.
  Future<bool> attach() async {
    if (!await FlutterForegroundTask.isRunningService) return false;
    final id = await FlutterForegroundTask.getData<String>(key: 'rec_id');
    final start = await FlutterForegroundTask.getData<int>(key: 'rec_start');
    if (id == null || start == null) return false;
    _listen();
    session ??= Session(id: id, start: DateTime.fromMillisecondsSinceEpoch(start));
    FlutterForegroundTask.sendDataToTask('sync');
    notifyListeners();
    return true;
  }

  /// 휴대폰이 서비스를 강제로 껐으면 화면 쪽 기록 상태를 정리하고 저장된 기록을 돌려준다.
  Future<Session?> checkAlive() async {
    final s = session;
    if (s == null || await FlutterForegroundTask.isRunningService) return null;
    final saved = await Records.i.load(s.id) ?? s;
    saved.end ??= saved.start.add(Duration(seconds: saved.avg.length));
    await Records.i.save(saved);
    WakelockPlus.disable();
    session = null;
    notifyListeners();
    return saved;
  }

  /// 실패하면 이유 문구를 돌려준다.
  Future<String?> start() async {
    if (active) return null;
    if (!await MicMeter.i.hasPermission()) return '마이크 권한이 필요해요.';
    if (await FlutterForegroundTask.checkNotificationPermission() != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    await MicMeter.i.release(); // 마이크는 한 곳에서만 연다
    final now = DateTime.now();
    final id = '${now.millisecondsSinceEpoch}';
    await FlutterForegroundTask.saveData(key: 'rec_id', value: id);
    await FlutterForegroundTask.saveData(key: 'rec_start', value: now.millisecondsSinceEpoch);
    await FlutterForegroundTask.saveData(key: 'calib', value: Settings.i.calibration);
    await FlutterForegroundTask.removeData(key: 'rec_done');
    _listen();
    final r = await FlutterForegroundTask.startService(
      serviceId: 301,
      serviceTypes: [ForegroundServiceTypes.microphone],
      notificationTitle: '소음 기록 중',
      notificationText: '눌러서 보기',
      callback: foregroundStart,
    );
    if (r is ServiceRequestFailure) return '기록을 시작하지 못했어요.';
    session = Session(id: id, start: now);
    current = 0;
    if (Settings.i.keepScreenOn) WakelockPlus.enable();
    notifyListeners();
    return null;
  }

  /// 서비스를 끄고, 서비스가 마지막으로 저장한 기록을 읽어 돌려준다.
  Future<Session?> stop() async {
    final s = session;
    if (s == null) return null;
    await FlutterForegroundTask.stopService();
    WakelockPlus.disable();
    Session? done;
    for (var k = 0; k < 30; k++) {
      final id = await FlutterForegroundTask.getData<String>(key: 'rec_done');
      if (id == s.id) {
        done = await Records.i.load(s.id);
        break;
      }
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (done == null) {
      // 서비스가 제때 저장하지 못했으면 화면에 있던 값으로라도 남긴다.
      done = s..end = DateTime.now();
      await Records.i.save(done);
    }
    session = null;
    notifyListeners();
    return done;
  }
}
