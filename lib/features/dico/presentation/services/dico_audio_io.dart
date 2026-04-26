import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class DicoAudioRecording {
  DicoAudioRecording({
    required this.source,
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final String source;
  final Uint8List bytes;
  final String fileName;
  final String mimeType;

  Future<void> dispose() async {}
}

class DicoAudioPlayer {
  DicoAudioPlayer() {
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      if (!_completeController.isClosed) {
        _completeController.add(null);
      }
    });
  }

  final AudioPlayer _player = AudioPlayer();
  final StreamController<void> _completeController =
      StreamController<void>.broadcast();
  StreamSubscription<void>? _completeSubscription;

  Stream<void> get onComplete => _completeController.stream;

  Future<void> play(String source) async {
    await _player.stop();
    await _player.play(_buildAudioSource(source));
  }

  Future<void> stop() async {
    await _player.stop();
  }

  Future<void> dispose() async {
    await _completeSubscription?.cancel();
    await _player.dispose();
    await _completeController.close();
  }
}

class DicoAudioRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentFileName;

  Future<bool> hasPermission() {
    return _recorder.hasPermission();
  }

  Future<void> start({required String fileName}) async {
    _currentFileName = fileName;
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        numChannels: 1,
        sampleRate: 44100,
        noiseSuppress: true,
        echoCancel: true,
        autoGain: true,
      ),
      path: await _buildRecordingPath(fileName),
    );
  }

  Future<DicoAudioRecording?> stop() async {
    final path = (await _recorder.stop() ?? '').trim();
    if (path.isEmpty) {
      _currentFileName = null;
      return null;
    }

    final fileName =
        _currentFileName ??
        'dico_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
    final bytes = await XFile(
      path,
      name: fileName,
      mimeType: 'audio/wav',
    ).readAsBytes();
    _currentFileName = null;

    return DicoAudioRecording(
      source: path,
      bytes: bytes,
      fileName: fileName,
      mimeType: 'audio/wav',
    );
  }

  Future<void> cancel() async {
    _currentFileName = null;
    await _recorder.cancel();
  }

  Future<void> dispose() async {
    _currentFileName = null;
    await _recorder.dispose();
  }
}

Source _buildAudioSource(String value) {
  final trimmed = value.trim();
  final uri = Uri.tryParse(trimmed);
  final scheme = uri?.scheme.toLowerCase();
  if (kIsWeb ||
      scheme == 'http' ||
      scheme == 'https' ||
      scheme == 'blob' ||
      scheme == 'data') {
    return UrlSource(trimmed);
  }
  return DeviceFileSource(trimmed);
}

Future<String> _buildRecordingPath(String fileName) async {
  final tempDir = await getTemporaryDirectory();
  final separator = tempDir.path.contains('\\') ? '\\' : '/';
  return '${tempDir.path}$separator$fileName';
}
