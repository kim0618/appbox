import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

enum LocState { off, denied, searching, ready, noAddress }

/// 현재 위치와 주소. 주소는 폰의 안드로이드 주소 변환 기능으로 받는다(우리 서버 없음).
class Loc extends ChangeNotifier {
  Loc._();
  static final instance = Loc._();

  LocState state = LocState.searching;
  Position? pos;
  String? address;
  Position? _geocodedAt;
  StreamSubscription<Position>? _sub;
  late final _geo = Geocoding(locale: const Locale('ko', 'KR')); // 처음 쓸 때 만든다
  bool _geocoding = false;

  double? get accuracy => pos?.accuracy;

  Future<void> start() async {
    if (_sub != null) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      _set(LocState.off);
      return;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      _set(LocState.denied);
      return;
    }
    _set(LocState.searching);
    final last = await Geolocator.getLastKnownPosition();
    if (last != null && DateTime.now().difference(last.timestamp).inMinutes < 2) _onPos(last);
    _sub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(accuracy: LocationAccuracy.best, distanceFilter: 5, intervalDuration: const Duration(seconds: 2)),
    ).listen(_onPos, onError: (_) {
      _sub = null;
      if (pos == null) _set(LocState.off);
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  /// 권한을 다시 묻거나 설정 화면을 연다.
  Future<void> fix() async {
    stop();
    if (state == LocState.off) {
      await Geolocator.openLocationSettings();
    } else if (await Geolocator.checkPermission() == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
    }
    await start();
  }

  /// 주소를 지금 다시 받기.
  Future<void> refresh() async {
    _geocodedAt = null;
    if (pos != null) await _geocode(pos!);
  }

  void _onPos(Position p) {
    pos = p;
    if (state == LocState.searching && address != null) state = LocState.ready;
    notifyListeners();
    final g = _geocodedAt;
    // 25m 넘게 움직였거나 정확도가 크게 좋아졌을 때만 주소를 다시 묻는다
    if (g == null || Geolocator.distanceBetween(g.latitude, g.longitude, p.latitude, p.longitude) > 25 || p.accuracy < g.accuracy / 2) {
      _geocode(p);
    }
  }

  Future<void> _geocode(Position p) async {
    if (_geocoding) return;
    _geocoding = true;
    try {
      final list = await _geo.placemarkFromCoordinates(p.latitude, p.longitude);
      final line = list.isEmpty ? null : (list.first.street ?? '').trim();
      if (line != null && line.isNotEmpty) {
        address = line;
        _geocodedAt = p;
        _set(LocState.ready);
      } else if (address == null) {
        _set(LocState.noAddress);
      }
    } catch (_) {
      // 인터넷이 없으면 주소를 못 받는다. 좌표는 그대로 쓸 수 있다.
      if (address == null) _set(LocState.noAddress);
    } finally {
      _geocoding = false;
    }
  }

  /// 사진첩 사진의 GPS 좌표 → 주소(한 번만).
  Future<String?> addressFor(double lat, double lon) async {
    try {
      final list = await _geo.placemarkFromCoordinates(lat, lon);
      final line = list.isEmpty ? null : list.first.street?.trim();
      return line == null || line.isEmpty ? null : line;
    } catch (_) {
      return null;
    }
  }

  void _set(LocState s) {
    state = s;
    notifyListeners();
  }

  @visibleForTesting
  void debugSet(LocState s, {String? address, double? accuracy, double lat = 37.5, double lon = 127.0}) {
    state = s;
    this.address = address;
    pos = accuracy == null
        ? null
        : Position(latitude: lat, longitude: lon, timestamp: DateTime(2026), accuracy: accuracy, altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);
    notifyListeners();
  }
}
