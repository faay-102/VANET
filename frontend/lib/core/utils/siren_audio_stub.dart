import 'dart:async';
import 'package:flutter/services.dart';

class EmergencySirenAudio {
  Timer? _timer;
  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;

  Future<void> start({String emergencyType = 'ambulance'}) async {
    if (_isPlaying) return;
    _isPlaying = true;
    SystemSound.play(SystemSoundType.alert);
    _timer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      SystemSound.play(SystemSoundType.alert);
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isPlaying = false;
  }

  void dispose() {
    stop();
  }
}
