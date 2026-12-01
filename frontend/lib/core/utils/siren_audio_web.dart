// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';

class EmergencySirenAudio {
  html.AudioElement? _audio;
  bool _isPlaying = false;
  String _currentType = '';
  static final Map<String, String> _cachedDataUris = {};

  bool get isPlaying => _isPlaying;

  Future<void> start({String emergencyType = 'ambulance'}) async {
    if (_isPlaying && _currentType == emergencyType) return;
    stop();

    _isPlaying = true;
    _currentType = emergencyType;

    try {
      final dataUri = _cachedDataUris.putIfAbsent(
        emergencyType,
        () => _buildSirenWavDataUri(emergencyType),
      );
      final audio = html.AudioElement(dataUri)
        ..volume = 1.0 // Full loud volume
        ..loop = true; // Continuous siren (>= 7+ seconds until switched or muted)
      _audio = audio;
      await audio.play();
    } catch (_) {
      _isPlaying = false;
    }
  }

  void stop() {
    _isPlaying = false;
    _currentType = '';
    try {
      _audio?.pause();
      _audio?.currentTime = 0;
    } catch (_) {}
    _audio = null;
  }

  void dispose() {
    stop();
  }

  /// Synthesizes a LOUD, crystal-clear 7.2-second 16-bit PCM WAV emergency siren
  static String _buildSirenWavDataUri(String type) {
    const int sampleRate = 22050;
    const double durationSec = 7.2;
    final int numSamples = (sampleRate * durationSec).toInt();
    final int dataBytes = numSamples * 2;
    final ByteData buf = ByteData(44 + dataBytes);

    // RIFF header
    buf.setUint8(0, 0x52); // R
    buf.setUint8(1, 0x49); // I
    buf.setUint8(2, 0x46); // F
    buf.setUint8(3, 0x46); // F
    buf.setUint32(4, 36 + dataBytes, Endian.little);
    buf.setUint8(8, 0x57); // W
    buf.setUint8(9, 0x41); // A
    buf.setUint8(10, 0x56); // V
    buf.setUint8(11, 0x45); // E

    // fmt chunk
    buf.setUint8(12, 0x66); // f
    buf.setUint8(13, 0x6D); // m
    buf.setUint8(14, 0x74); // t
    buf.setUint8(15, 0x20); // space
    buf.setUint32(16, 16, Endian.little);
    buf.setUint16(20, 1, Endian.little); // PCM
    buf.setUint16(22, 1, Endian.little); // Mono
    buf.setUint32(24, sampleRate, Endian.little);
    buf.setUint32(28, sampleRate * 2, Endian.little);
    buf.setUint16(32, 2, Endian.little);
    buf.setUint16(34, 16, Endian.little);

    // data chunk
    buf.setUint8(36, 0x64); // d
    buf.setUint8(37, 0x61); // a
    buf.setUint8(38, 0x74); // t
    buf.setUint8(39, 0x61); // a
    buf.setUint32(40, dataBytes, Endian.little);

    double phase = 0.0;
    const double amplitude = 0.88; // Full loud clear siren

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;
      double freq;
      if (type == 'police') {
        // Fast Police Yelp Siren (680Hz <-> 1220Hz)
        final double lfo = 0.5 * (1.0 - math.cos(2.0 * math.pi * (t / 0.36)));
        freq = 680.0 + 540.0 * lfo;
      } else if (type == 'fire') {
        // Deep Fire Engine Wail Siren (520Hz <-> 900Hz)
        final double lfo = 0.5 * (1.0 - math.cos(2.0 * math.pi * (t / 0.72)));
        freq = 520.0 + 380.0 * lfo;
      } else {
        // Ambulance Two-Tone Hi-Lo Wee-Woo Siren (660Hz <-> 960Hz)
        final double cyclePos = (t % 0.72) / 0.72;
        freq = cyclePos < 0.5 ? 660.0 : 960.0;
      }

      phase += 2.0 * math.pi * freq / sampleRate;

      // Rich realistic siren waveform
      final double wave =
          0.78 * math.sin(phase) + 0.22 * math.sin(2.0 * phase);

      double env = 1.0;
      if (i < 400) env = i / 400.0;
      if (i > numSamples - 400) env = (numSamples - i) / 400.0;

      final int pcm =
          (wave * amplitude * env * 32767.0).round().clamp(-32768, 32767);
      buf.setInt16(44 + i * 2, pcm, Endian.little);
    }

    final b64 = base64Encode(buf.buffer.asUint8List());
    return 'data:audio/wav;base64,$b64';
  }
}
