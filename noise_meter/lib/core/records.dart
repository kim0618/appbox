import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path_provider/path_provider.dart';

import 'meter.dart';

/// 큰 소리 한 번: 기준 이상이 이어진 구간.
class LoudEvent {
  LoudEvent(this.at, this.db, this.seconds);
  final DateTime at;
  final int db;
  final int seconds;
}

/// 기록 한 건. 1초마다 평균(avg)·최대(peak) dB를 정수로 쌓는다. 폰 안 파일에만 저장.
class Session {
  Session({required this.id, required this.start, this.end, List<int>? avg, List<int>? peak, this.memo = ''})
      : avg = avg ?? [],
        peak = peak ?? [];

  final String id;
  final DateTime start;
  DateTime? end;
  final List<int> avg;
  final List<int> peak;
  String memo;

  DateTime get endOrLast => end ?? start.add(Duration(seconds: avg.length));
  Duration get length => endOrLast.difference(start);

  /// idx번째 초에 값을 넣는다. 그 사이 빈 초(폰이 잠깐 멈춘 경우)는 0 = 측정 없음으로 채운다.
  void putSecond(int idx, int a, int p) {
    if (idx < avg.length) return;
    // 기록 시작 직후 첫 값이 들어오기 전 1~2초는 0 대신 첫 값으로 채운다(그래프 바닥 꺼짐 방지).
    final lead = avg.isEmpty;
    while (avg.length < idx) {
      avg.add(lead ? a : 0);
      peak.add(lead ? a : 0);
    }
    avg.add(a);
    peak.add(p);
  }
  int get maxDb => peak.isEmpty ? 0 : peak.reduce(math.max);
  int get meanDb => avg.isEmpty ? 0 : energyMean(avg.map((e) => e.toDouble())).round();

  List<LoudEvent> loudEvents(int threshold) {
    final out = <LoudEvent>[];
    var i = 0;
    while (i < peak.length) {
      if (peak[i] >= threshold) {
        var j = i, top = peak[i];
        while (j + 1 < peak.length && peak[j + 1] >= threshold) {
          j++;
          top = math.max(top, peak[j]);
        }
        out.add(LoudEvent(start.add(Duration(seconds: i)), top, j - i + 1));
        i = j + 1;
      } else {
        i++;
      }
    }
    return out;
  }

  /// 그래프용으로 n개로 줄인 값(구간 최대).
  List<double> downsample(int n) {
    if (peak.isEmpty) return const [];
    if (peak.length <= n) return peak.map((e) => e.toDouble()).toList();
    final step = peak.length / n;
    return List.generate(n, (k) {
      final a = (k * step).floor(), b = math.min(peak.length, ((k + 1) * step).ceil());
      var m = 0;
      for (var t = a; t < b; t++) {
        m = math.max(m, peak[t]);
      }
      return m.toDouble();
    });
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.millisecondsSinceEpoch,
        'end': end?.millisecondsSinceEpoch,
        'memo': memo,
        'avg': avg,
        'peak': peak,
      };

  static Session fromJson(Map<String, dynamic> j) => Session(
        id: j['id'],
        start: DateTime.fromMillisecondsSinceEpoch(j['start']),
        end: j['end'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['end']),
        memo: j['memo'] ?? '',
        avg: (j['avg'] as List).cast<int>(),
        peak: (j['peak'] as List).cast<int>(),
      );
}

class Records {
  Records._();
  static final Records i = Records._();

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/records');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  Future<void> save(Session s) async {
    final f = File('${(await _dir()).path}/${s.id}.json');
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(s.toJson()));
    await tmp.rename(f.path);
  }

  Future<Session?> load(String id) async {
    final f = File('${(await _dir()).path}/$id.json');
    if (!f.existsSync()) return null;
    try {
      return Session.fromJson(jsonDecode(await f.readAsString()));
    } catch (_) {
      return null;
    }
  }

  Future<List<Session>> all() async {
    final d = await _dir();
    final out = <Session>[];
    for (final f in d.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      try {
        out.add(Session.fromJson(jsonDecode(await f.readAsString())));
      } catch (_) {}
    }
    out.removeWhere((s) => s.avg.length < 5);
    out.sort((a, b) => b.start.compareTo(a.start));
    return out;
  }

  Future<void> delete(Session s) async {
    final f = File('${(await _dir()).path}/${s.id}.json');
    if (f.existsSync()) await f.delete();
  }
}
