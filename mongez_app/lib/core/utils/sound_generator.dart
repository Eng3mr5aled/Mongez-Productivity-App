import 'dart:math';
import 'dart:typed_data';

/// Synthesizes 100% offline WAV audio clips in pure Dart:
/// - Ambient focus loops: Brown Noise, Soft Rain, Deep Drone
/// - Loud, crisp Pomodoro Alarm tones: Zen Bell, Classic Alarm, Digital Pulse
class OfflineSoundGenerator {
  static const int _sampleRate = 22050;

  static Uint8List generateBrownNoise({int seconds = 6}) {
    final totalSamples = _sampleRate * seconds;
    final rng = Random(42);
    final raw = Float64List(totalSamples);
    double last = 0.0;
    for (int i = 0; i < totalSamples; i++) {
      final white = rng.nextDouble() * 2.0 - 1.0;
      last = (last + 0.02 * white) / 1.02;
      raw[i] = last * 3.2;
    }
    _crossfadeEdges(raw, 2000);
    return _encodePcm16Wav(raw, gain: 0.45);
  }

  static Uint8List generateSoftRain({int seconds = 6}) {
    final totalSamples = _sampleRate * seconds;
    final rng = Random(1337);
    final raw = Float64List(totalSamples);
    double b0 = 0, b1 = 0, b2 = 0;
    for (int i = 0; i < totalSamples; i++) {
      final w = rng.nextDouble() * 2.0 - 1.0;
      b0 = 0.997 * b0 + w * 0.029;
      b1 = 0.985 * b1 + w * 0.032;
      b2 = 0.950 * b2 + w * 0.048;
      final env = 0.78 + 0.22 * sin(2 * pi * i / (_sampleRate * 2.0));
      raw[i] = (b0 + b1 + b2 + w * 0.04) * env;
    }
    _crossfadeEdges(raw, 2200);
    return _encodePcm16Wav(raw, gain: 0.55);
  }

  static Uint8List generateDeepDrone({int seconds = 6}) {
    final totalSamples = _sampleRate * seconds;
    final raw = Float64List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      final swell = 0.85 + 0.15 * sin(2 * pi * t / seconds);
      raw[i] = (0.50 * sin(2 * pi * 110.0 * t) +
              0.28 * sin(2 * pi * 165.0 * t) +
              0.16 * sin(2 * pi * 220.0 * t)) *
          swell;
    }
    return _encodePcm16Wav(raw, gain: 0.30);
  }

  /// Crisp two-note soft completion chime.
  static Uint8List generateChime() {
    final totalSamples = (_sampleRate * 1.4).round();
    final raw = Float64List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      double val = 0.0;
      if (t < 0.7) {
        val += sin(2 * pi * 523.25 * t) * exp(-5.0 * t) * 0.65;
      }
      if (t >= 0.22) {
        final dt = t - 0.22;
        val += sin(2 * pi * 783.99 * dt) * exp(-4.2 * dt) * 0.65;
      }
      raw[i] = val;
    }
    return _encodePcm16Wav(raw, gain: 0.85);
  }

  /// Warm Zen Studio resonant singing-bowl double strike (loopable 3.0s).
  static Uint8List generateZenBellAlarm() {
    final totalSamples = (_sampleRate * 3.0).round();
    final raw = Float64List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      double val = 0.0;
      for (final start in [0.0, 1.35]) {
        if (t >= start) {
          final dt = t - start;
          final env = exp(-2.2 * dt);
          val += (0.55 * sin(2 * pi * 528.0 * dt) +
                  0.30 * sin(2 * pi * 1056.0 * dt) +
                  0.15 * sin(2 * pi * 1584.0 * dt)) *
              env;
        }
      }
      raw[i] = val;
    }
    return _encodePcm16Wav(raw, gain: 0.92);
  }

  /// Classic unmistakable Pomodoro mechanical double-ring alarm (loopable 2.4s).
  static Uint8List generateClassicAlarm() {
    final totalSamples = (_sampleRate * 2.4).round();
    final raw = Float64List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      final inPulse = (t >= 0.0 && t < 0.35) ||
          (t >= 0.45 && t < 0.80) ||
          (t >= 1.15 && t < 1.50) ||
          (t >= 1.60 && t < 1.95);
      if (inPulse) {
        final vibrato = 0.7 + 0.3 * sin(2 * pi * 22.0 * t);
        raw[i] = (0.60 * sin(2 * pi * 880.0 * t) +
                0.40 * sin(2 * pi * 1318.5 * t)) *
            vibrato;
      }
    }
    return _encodePcm16Wav(raw, gain: 0.95);
  }

  /// Sharp modern digital triple-beep alarm (loopable 2.0s).
  static Uint8List generateDigitalAlarm() {
    final totalSamples = (_sampleRate * 2.0).round();
    final raw = Float64List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      final beep = (t >= 0.0 && t < 0.14) ||
          (t >= 0.22 && t < 0.36) ||
          (t >= 0.44 && t < 0.58) ||
          (t >= 0.95 && t < 1.09) ||
          (t >= 1.17 && t < 1.31) ||
          (t >= 1.39 && t < 1.53);
      if (beep) {
        raw[i] = 0.70 * sin(2 * pi * 1046.5 * t) + 0.30 * sin(2 * pi * 2093.0 * t);
      }
    }
    return _encodePcm16Wav(raw, gain: 0.95);
  }

  static void _crossfadeEdges(Float64List samples, int fadeLen) {
    final n = samples.length;
    if (fadeLen * 2 >= n) return;
    for (int i = 0; i < fadeLen; i++) {
      final alpha = i / fadeLen;
      samples[i] = samples[i] * alpha + samples[n - fadeLen + i] * (1.0 - alpha);
    }
  }

  static Uint8List _encodePcm16Wav(Float64List samples, {double gain = 0.5}) {
    final dataLength = samples.length * 2;
    final buffer = ByteData(44 + dataLength);

    void writeString(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeString(0, 'RIFF');
    buffer.setUint32(4, 36 + dataLength, Endian.little);
    writeString(8, 'WAVE');
    writeString(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, _sampleRate, Endian.little);
    buffer.setUint32(28, _sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeString(36, 'data');
    buffer.setUint32(40, dataLength, Endian.little);

    int offset = 44;
    for (int i = 0; i < samples.length; i++) {
      final clamped = (samples[i] * gain).clamp(-1.0, 1.0);
      final pcm = (clamped * 32767).round();
      buffer.setInt16(offset, pcm, Endian.little);
      offset += 2;
    }

    return buffer.buffer.asUint8List();
  }
}
