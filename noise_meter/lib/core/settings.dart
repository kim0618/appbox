import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 폰 안에만 저장되는 설정.
class Settings extends ChangeNotifier {
  Settings._();
  static final Settings i = Settings._();
  late SharedPreferences _p;

  double calibration = 0; // dB, -20 ~ +20
  int loudThreshold = 55; // 큰 소리 기준
  bool keepScreenOn = false;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    calibration = _p.getDouble('calibration') ?? 0;
    loudThreshold = _p.getInt('loudThreshold') ?? 55;
    keepScreenOn = _p.getBool('keepScreenOn') ?? false;
  }

  void setCalibration(double v) {
    calibration = (v.clamp(-20, 20) * 2).round() / 2;
    _p.setDouble('calibration', calibration);
    notifyListeners();
  }

  void setLoudThreshold(int v) {
    loudThreshold = v.clamp(40, 90);
    _p.setInt('loudThreshold', loudThreshold);
    notifyListeners();
  }

  void setKeepScreenOn(bool v) {
    keepScreenOn = v;
    _p.setBool('keepScreenOn', v);
    notifyListeners();
  }
}
