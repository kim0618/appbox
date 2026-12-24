import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import 'settings.dart';

/// 시험용 가짜 소리: flutter build apk --debug --dart-define=FAKE_MIC=true
/// 에뮬레이터에 마이크 소리가 안 들어와서 쓴다. 출시판에서는 항상 꺼짐.
const fakeMic = !kReleaseMode && bool.fromEnvironment('FAKE_MIC');

/// 마이크 PCM → 0.1초마다 dB. 녹음 파일은 만들지 않는다.
/// 값 = 20·log10(RMS, 16비트 단위) + 보정. 인증 측정기가 아닌 참고값.
/// 마이크 소스는 VOICE_RECOGNITION: 안드로이드 호환성 규정상 자동 음량 조절·잡음 제거가 꺼진 소스.
class DbSource {
  DbSource(this.calibration);
  final double Function() calibration;

  final _rec = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  Timer? _fake;
  final _buf = BytesBuilder(copy: false);

  Future<void> open(void Function(double db) onDb) async {
    if (fakeMic) {
      final r = math.Random();
      var k = 0;
      _fake = Timer.periodic(const Duration(milliseconds: 100), (_) {
        k++;
        final thump = (k % 450) < 6 ? 22.0 : 0.0; // 45초마다 쿵
        onDb((36 + r.nextDouble() * 6 + thump + calibration()).clamp(0, 120).toDouble());
      });
      return;
    }
    final s = await _rec.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 16000,
      numChannels: 1,
      autoGain: false,
      echoCancel: false,
      noiseSuppress: false,
      androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.voiceRecognition, manageBluetooth: false),
    ));
    _sub = s.listen((data) {
      _buf.add(data);
      if (_buf.length < 3200) return; // 0.1초(1600샘플)
      onDb((pcmDb(_buf.takeBytes()) + calibration()).clamp(0, 120).toDouble());
    });
  }

  Future<void> close() async {
    _fake?.cancel();
    _fake = null;
    if (_sub != null) {
      await _sub!.cancel();
      _sub = null;
      await _rec.stop();
    }
  }

  Future<void> dispose() async {
    await close();
    await _rec.dispose();
  }
}

/// 16비트 PCM 묶음의 dB(보정 전).
double pcmDb(Uint8List bytes) {
  final bd = ByteData.sublistView(bytes);
  final n = bytes.length ~/ 2;
  var sum = 0.0;
  for (var k = 0; k < n; k++) {
    final v = bd.getInt16(k * 2, Endian.little).toDouble();
    sum += v * v;
  }
  final rms = math.sqrt(sum / math.max(n, 1));
  return 20 * math.log(math.max(rms, 1)) / math.ln10;
}

/// 측정 화면용 마이크. 기록 중에는 기록 서비스가 마이크를 쓰므로 열지 않는다.
class MicMeter {
  MicMeter._();
  static final MicMeter i = MicMeter._();

  final _src = DbSource(() => Settings.i.calibration);
  final _out = StreamController<double>.broadcast();
  bool _open = false;

  Stream<double> get stream => _out.stream;

  /// 권한이 없으면 묻는다.
  Future<bool> hasPermission() async {
    if (fakeMic) return true;
    return (await Permission.microphone.request()).isGranted;
  }

  /// "다시 묻지 않음"으로 거부된 상태면 true(앱 설정에서 켜야 함).
  Future<bool> blocked() async => (await Permission.microphone.status).isPermanentlyDenied;

  Future<void> openSettings() => openAppSettings();

  Future<bool> acquire() async {
    if (_open) return true;
    if (!await hasPermission()) return false;
    await _src.open(_out.add);
    _open = true;
    return true;
  }

  Future<void> release() async {
    if (!_open) return;
    _open = false;
    await _src.close();
  }
}

/// dB 여러 개의 에너지 평균(산술 평균이 아님). 0(측정 안 된 칸)은 뺀다.
double energyMean(Iterable<double> dbs) {
  var s = 0.0, n = 0;
  for (final d in dbs) {
    if (d <= 0) continue;
    s += math.pow(10, d / 10);
    n++;
  }
  return n == 0 ? 0 : 10 * math.log(s / n) / math.ln10;
}
