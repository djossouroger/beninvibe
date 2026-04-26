import 'dart:typed_data';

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
  Stream<void> get onComplete => const Stream.empty();

  Future<void> play(String source) async {
    throw UnsupportedError('Audio player unavailable on this platform');
  }

  Future<void> stop() async {}

  Future<void> dispose() async {}
}

class DicoAudioRecorder {
  Future<bool> hasPermission() async => false;

  Future<void> start({required String fileName}) async {
    throw UnsupportedError('Audio recorder unavailable on this platform');
  }

  Future<DicoAudioRecording?> stop() async => null;

  Future<void> cancel() async {}

  Future<void> dispose() async {}
}
