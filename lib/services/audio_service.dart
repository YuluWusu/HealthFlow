import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../data/app_settings_store.dart';

/// Dịch vụ quản lý âm thanh của ứng dụng.
///
/// Cấu hình bật/tắt âm thanh được lưu bền vững vào bảng SQLite `app_settings`.
class AudioService extends ChangeNotifier {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;

  AudioService._internal();

  final AudioPlayer _player = AudioPlayer();
  bool _soundEnabled = true;

  bool get soundEnabled => _soundEnabled;

  Future<void> init() async {
    try {
      final saved = await AppSettingsStore.instance
          .getBool(AppSettingsStore.keySoundEnabled);
      _soundEnabled = saved ?? true;
    } catch (e) {
      debugPrint('Error init AudioService: $e');
    }
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    try {
      await AppSettingsStore.instance
          .setBool(AppSettingsStore.keySoundEnabled, enabled);
      notifyListeners();
    } catch (e) {
      debugPrint('Error saving sound setting: $e');
    }
  }

  Future<void> playTap() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/tap.mp3'), volume: 0.5);
    } catch (_) {}
  }

  Future<void> playSlide() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/slide-popup-close.mp3'), volume: 0.5);
    } catch (_) {}
  }

  Future<void> playSuccess() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/finish-success-achieve.mp3'), volume: 0.5);
    } catch (_) {}
  }

  Future<void> playDing() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/ding-notification.mp3'), volume: 0.5);
    } catch (_) {}
  }

  Future<void> playWater() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/water-drop.wav'), volume: 0.6);
    } catch (_) {}
  }

  Future<void> playSwitch() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/soft-switch.wav'), volume: 0.5);
    } catch (_) {}
  }

  Future<void> playCheckIn() async {
    if (!_soundEnabled) return;
    try {
      await _player.play(AssetSource('sounds/checkin-chime.wav'), volume: 0.55);
    } catch (_) {}
  }
}
