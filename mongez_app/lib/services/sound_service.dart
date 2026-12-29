import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/utils/sound_generator.dart';
import '../data/models/models.dart';

enum AlarmTone { zenBell, classicBell, digitalPulse, systemPhoneAlarm }

/// Plays 100% offline synthesized focus soundscapes and loud Pomodoro alarms.
/// Lazily allocates AudioPlayer channels for instant boot & clean tests.
class FocusSoundService {
  AudioPlayer? _ambientPlayer;
  AudioPlayer? _alarmPlayer;

  FocusSoundscape _current = FocusSoundscape.off;
  double _volume = 0.45;
  double _alarmVolume = 0.90;
  final Map<String, String> _cachedFiles = {};

  FocusSoundscape get current => _current;
  double get volume => _volume;
  double get alarmVolume => _alarmVolume;

  AudioPlayer get _ambient => _ambientPlayer ??= AudioPlayer();
  AudioPlayer get _alarm => _alarmPlayer ??= AudioPlayer();

  Future<String> _ensureWavFile(String key, Uint8List Function() generator) async {
    final existing = _cachedFiles[key];
    if (existing != null && File(existing).existsSync()) return existing;

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'mongez_audio_v2_$key.wav'));
    if (!file.existsSync()) {
      await file.writeAsBytes(generator(), flush: true);
    }
    _cachedFiles[key] = file.path;
    return file.path;
  }

  Future<void> setSoundscape(FocusSoundscape mode) async {
    _current = mode;
    try {
      await _ambientPlayer?.stop();
      if (mode == FocusSoundscape.off) return;

      late final String path;
      switch (mode) {
        case FocusSoundscape.brownNoise:
          path = await _ensureWavFile('brown', OfflineSoundGenerator.generateBrownNoise);
          break;
        case FocusSoundscape.softRain:
          path = await _ensureWavFile('rain', OfflineSoundGenerator.generateSoftRain);
          break;
        case FocusSoundscape.deepDrone:
          path = await _ensureWavFile('drone', OfflineSoundGenerator.generateDeepDrone);
          break;
        case FocusSoundscape.off:
          return;
      }

      await _ambient.setReleaseMode(ReleaseMode.loop);
      await _ambient.setVolume(_volume);
      await _ambient.play(DeviceFileSource(path));
    } catch (_) {}
  }

  Future<void> setVolume(double v) async {
    _volume = v.clamp(0.0, 1.0);
    try {
      await _ambientPlayer?.setVolume(_volume);
    } catch (_) {}
  }

  Future<void> setAlarmVolume(double v) async {
    _alarmVolume = v.clamp(0.1, 1.0);
    try {
      await _alarmPlayer?.setVolume(_alarmVolume);
    } catch (_) {}
  }

  /// Starts a loud looping Pomodoro alarm sound until stopAlarm() is called.
  Future<void> startAlarmLoop(AlarmTone tone) async {
    try {
      await _alarmPlayer?.stop();
      late final String path;
      switch (tone) {
        case AlarmTone.zenBell:
          path = await _ensureWavFile('alarm_zen', OfflineSoundGenerator.generateZenBellAlarm);
          break;
        case AlarmTone.classicBell:
          path = await _ensureWavFile('alarm_classic', OfflineSoundGenerator.generateClassicAlarm);
          break;
        case AlarmTone.digitalPulse:
          path = await _ensureWavFile('alarm_digital', OfflineSoundGenerator.generateDigitalAlarm);
          break;
        case AlarmTone.systemPhoneAlarm:
          // On non-Android desktop fallback, play classic bell loudly
          path = await _ensureWavFile('alarm_classic', OfflineSoundGenerator.generateClassicAlarm);
          break;
      }

      await _alarm.setReleaseMode(ReleaseMode.loop);
      await _alarm.setVolume(_alarmVolume);
      await _alarm.play(DeviceFileSource(path));
    } catch (_) {}
  }

  Future<void> stopAlarm() async {
    try {
      await _alarmPlayer?.stop();
    } catch (_) {}
  }

  Future<void> playCompletionChime() async {
    try {
      final path = await _ensureWavFile('chime', OfflineSoundGenerator.generateChime);
      await _alarm.setReleaseMode(ReleaseMode.stop);
      await _alarm.setVolume(_alarmVolume);
      await _alarm.play(DeviceFileSource(path));
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _ambientPlayer?.dispose();
    await _alarmPlayer?.dispose();
  }
}
