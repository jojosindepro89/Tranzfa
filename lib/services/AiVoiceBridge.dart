import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Abstraction for microphone recording so hardware recording can be tested cleanly.
abstract class AiVoiceRecorder {
  Future<bool> hasPermission();
  Future<void> startRecording();
  Future<Uint8List?> stopRecording();
  Future<void> cancelRecording();
  void dispose();
}

/// Abstraction for audio voice note playback.
abstract class AiVoicePlayer {
  Stream<bool> get playingStream;
  Future<void> playBytes(Uint8List bytes, {String? mimeType});
  Future<void> pause();
  Future<void> stop();
  void dispose();
}

/// Device implementation backed by `record` and `path_provider`.
class DeviceAiVoiceRecorder implements AiVoiceRecorder {
  AudioRecorder? _recorder;
  String? _activeFilePath;

  AudioRecorder _ensureRecorder() => _recorder ??= AudioRecorder();

  @override
  Future<bool> hasPermission() async {
    try {
      return await _ensureRecorder().hasPermission();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> startRecording() async {
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/tranzfaVoice${DateTime.now().millisecondsSinceEpoch}.m4a';
    _activeFilePath = path;
    await _ensureRecorder().start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 96000,
        sampleRate: 16000,
      ),
      path: path,
    );
  }

  @override
  Future<Uint8List?> stopRecording() async {
    final path = await _recorder?.stop() ?? _activeFilePath;
    _activeFilePath = null;
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    try {
      await file.delete();
    } catch (_) {}
    return bytes.isEmpty ? null : bytes;
  }

  @override
  Future<void> cancelRecording() async {
    try {
      await _recorder?.cancel();
    } catch (_) {}
    final path = _activeFilePath;
    _activeFilePath = null;
    if (path != null) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    try {
      _recorder?.dispose();
    } catch (_) {}
    _recorder = null;
  }
}

/// Device implementation backed by `audioplayers`.
class DeviceAiVoicePlayer implements AiVoicePlayer {
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _sub;
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    _sub = p.onPlayerStateChanged.listen(
      (state) {
        if (!_playingController.isClosed) {
          _playingController.add(state == PlayerState.playing);
        }
      },
    );
    _player = p;
    return p;
  }

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Future<void> playBytes(Uint8List bytes, {String? mimeType}) async {
    final player = _ensurePlayer();
    await player.stop();
    await player.play(BytesSource(bytes, mimeType: mimeType));
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  void dispose() {
    _sub?.cancel();
    try {
      _player?.dispose();
    } catch (_) {}
    _playingController.close();
  }
}
