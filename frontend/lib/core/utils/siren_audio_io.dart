import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class EmergencySirenAudio {
  Process? _winProcess;
  Timer? _fallbackTimer;
  bool _isPlaying = false;
  String _currentType = '';

  bool get isPlaying => _isPlaying;

  Future<void> start({String emergencyType = 'ambulance'}) async {
    if (_isPlaying && _currentType == emergencyType) return;
    stop();

    _isPlaying = true;
    _currentType = emergencyType;

    if (Platform.isWindows) {
      try {
        final wavPath = await _ensureSirenWav(emergencyType);
        final safePath = wavPath.replaceAll("'", "''");
        _winProcess = await Process.start(
          'powershell',
          [
            '-NoProfile',
            '-WindowStyle',
            'Hidden',
            '-Command',
            "\$p = New-Object System.Media.SoundPlayer '$safePath'; while (\$true) { \$p.PlaySync() }",
          ],
          mode: ProcessStartMode.normal,
        );
      } catch (e) {
        debugPrint('EmergencySirenAudio Windows error: $e');
        _startFallbackBeep();
      }
    } else {
      _startFallbackBeep();
    }
  }

  void _startFallbackBeep() {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.mediumImpact();
    _fallbackTimer = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (!_isPlaying) return;
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.mediumImpact();
    });
  }

  void stop() {
    _isPlaying = false;
    _currentType = '';
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    try {
      _winProcess?.kill();
    } catch (_) {}
    _winProcess = null;
  }

  void dispose() {
    stop();
  }

  /// Generates a LOUD, realistic 7.2-second 16-bit PCM WAV emergency siren in temp dir
  Future<String> _ensureSirenWav(String type) async {
    final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}vanet_siren_v2_$type.wav');
    if (await file.exists() && await file.length() > 1000) {
      return file.path;
    }

    const int sampleRate = 22050;
    const double durationSec = 7.2;
    final int numSamples = (sampleRate * durationSec).toInt();
    final int dataBytes = numSamples * 2;
    final ByteData headerAndData = ByteData(44 + dataBytes);

    // RIFF header
    headerAndData.setUint8(0, 0x52); // R
    headerAndData.setUint8(1, 0x49); // I
    headerAndData.setUint8(2, 0x46); // F
    headerAndData.setUint8(3, 0x46); // F
    headerAndData.setUint32(4, 36 + dataBytes, Endian.little);
    headerAndData.setUint8(8, 0x57); // W
    headerAndData.setUint8(9, 0x41); // A
    headerAndData.setUint8(10, 0x56); // V
    headerAndData.setUint8(11, 0x45); // E

    // fmt chunk
    headerAndData.setUint8(12, 0x66); // f
    headerAndData.setUint8(13, 0x6D); // m
    headerAndData.setUint8(14, 0x74); // t
    headerAndData.setUint8(15, 0x20); // space
    headerAndData.setUint32(16, 16, Endian.little); // PCM
    headerAndData.setUint16(20, 1, Endian.little); // Linear PCM
    headerAndData.setUint16(22, 1, Endian.little); // Mono
    headerAndData.setUint32(24, sampleRate, Endian.little);
    headerAndData.setUint32(28, sampleRate * 2, Endian.little);
    headerAndData.setUint16(32, 2, Endian.little);
    headerAndData.setUint16(34, 16, Endian.little);

    // data chunk
    headerAndData.setUint8(36, 0x64); // d
    headerAndData.setUint8(37, 0x61); // a
    headerAndData.setUint8(38, 0x74); // t
    headerAndData.setUint8(39, 0x61); // a
    headerAndData.setUint32(40, dataBytes, Endian.little);

    // Synthesize LOUD smooth continuous-phase emergency siren
    double phase = 0.0;
    const double amplitude = 0.88; // Loud, clear viva room volume

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;
      double freq;
      if (type == 'police') {
        // Classic Police Hi-Lo Yelp (fast wail sweep 680Hz <-> 1220Hz)
        final double lfo = 0.5 * (1.0 - math.cos(2.0 * math.pi * (t / 0.36)));
        freq = 680.0 + 540.0 * lfo;
      } else if (type == 'fire') {
        // Deep Fire Brigade Air-Horn Wail (520Hz <-> 900Hz)
        final double lfo = 0.5 * (1.0 - math.cos(2.0 * math.pi * (t / 0.72)));
        freq = 520.0 + 380.0 * lfo;
      } else {
        // Ambulance Two-Tone Wee-Woo (660Hz <-> 960Hz)
        final double cyclePos = (t % 0.72) / 0.72;
        freq = cyclePos < 0.5 ? 660.0 : 960.0;
      }

      phase += 2.0 * math.pi * freq / sampleRate;
      final double wave =
          0.78 * math.sin(phase) + 0.22 * math.sin(2.0 * phase);
      // Soft fade at loop edges for seamless looping
      double env = 1.0;
      if (i < 400) env = i / 400.0;
      if (i > numSamples - 400) env = (numSamples - i) / 400.0;

      final double sampleVal = wave * amplitude * env;
      final int pcm = (sampleVal * 32767.0).round().clamp(-32768, 32767);
      headerAndData.setInt16(44 + i * 2, pcm, Endian.little);
    }

    await file.writeAsBytes(headerAndData.buffer.asUint8List(), flush: true);
    return file.path;
  }
}
