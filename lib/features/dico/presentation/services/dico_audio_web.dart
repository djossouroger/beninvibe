import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

class DicoAudioRecording {
  DicoAudioRecording({
    required this.source,
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    Future<void> Function()? onDispose,
  }) : _onDispose = onDispose;

  final String source;
  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final Future<void> Function()? _onDispose;

  Future<void> dispose() async {
    await _onDispose?.call();
  }
}

class DicoAudioPlayer {
  DicoAudioPlayer() {
    _endedSubscription = _audio.onEnded.listen((_) {
      if (!_completeController.isClosed) {
        _completeController.add(null);
      }
    });
  }

  final html.AudioElement _audio = html.AudioElement()..preload = 'auto';
  final StreamController<void> _completeController =
      StreamController<void>.broadcast();
  StreamSubscription<html.Event>? _endedSubscription;

  Stream<void> get onComplete => _completeController.stream;

  Future<void> play(String source) async {
    await stop();
    _audio.muted = false;
    _audio.src = source;
    _audio.load();
    try {
      await _audio.play();
    } catch (_) {
      // HTML5 audio requires a user gesture on many browsers; caller should
      // invoke play() from a tap handler.
    }
  }

  Future<void> stop() async {
    _audio.pause();
    try {
      _audio.currentTime = 0;
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _endedSubscription?.cancel();
    _audio.pause();
    _audio.removeAttribute('src');
    _audio.load();
    await _completeController.close();
  }
}

class DicoAudioRecorder {
  static const html.EventStreamProvider<html.BlobEvent> _dataAvailableEvent =
      html.EventStreamProvider<html.BlobEvent>('dataavailable');
  static const html.EventStreamProvider<html.Event> _stopEvent =
      html.EventStreamProvider<html.Event>('stop');

  final List<html.Blob> _chunks = <html.Blob>[];
  html.MediaStream? _stream;
  html.MediaRecorder? _recorder;
  StreamSubscription<html.BlobEvent>? _dataSubscription;
  String? _currentFileName;
  String? _requestedMimeType;

  Future<bool> hasPermission() async {
    return html.window.navigator.mediaDevices != null;
  }

  Future<void> start({required String fileName}) async {
    await cancel();

    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw Exception('Micro non supporte sur ce navigateur');
    }

    _stream = await mediaDevices.getUserMedia(<String, dynamic>{
      'audio': <String, dynamic>{
        'noiseSuppression': true,
        'echoCancellation': true,
        'autoGainControl': true,
        'channelCount': 1,
      },
    });
    _requestedMimeType = _pickSupportedMimeType();
    _currentFileName = _normalizeFileName(fileName, _requestedMimeType);
    _chunks.clear();

    _recorder = _requestedMimeType == null
        ? html.MediaRecorder(_stream!)
        : html.MediaRecorder(
            _stream!,
            <String, dynamic>{'mimeType': _requestedMimeType},
          );

    _dataSubscription = _dataAvailableEvent.forTarget(_recorder!).listen((event) {
      final blob = event.data;
      if (blob != null && blob.size > 0) {
        _chunks.add(blob);
      }
    });

    _recorder!.start();
  }

  Future<DicoAudioRecording?> stop() async {
    final recorder = _recorder;
    if (recorder == null) return null;
    if (recorder.state == 'inactive') {
      await _cleanupRecorderState();
      return null;
    }

    final stopCompleter = Completer<void>();
    late final StreamSubscription<html.Event> stopSubscription;
    stopSubscription = _stopEvent.forTarget(recorder).listen((_) async {
      await stopSubscription.cancel();
      if (!stopCompleter.isCompleted) {
        stopCompleter.complete();
      }
    });

    recorder.stop();
    await stopCompleter.future;

    final effectiveMimeType = _resolveMimeType(recorder);
    final blob = html.Blob(_chunks, effectiveMimeType);
    final bytes = await _readBlobAsBytes(blob);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final fileName =
        _currentFileName ??
        'dico_voice_${DateTime.now().millisecondsSinceEpoch}.${_extensionForMimeType(effectiveMimeType)}';

    await _cleanupRecorderState();

    return DicoAudioRecording(
      source: url,
      bytes: bytes,
      fileName: fileName,
      mimeType: effectiveMimeType,
      onDispose: () async {
        html.Url.revokeObjectUrl(url);
      },
    );
  }

  Future<void> cancel() async {
    final recorder = _recorder;
    if (recorder != null && recorder.state != 'inactive') {
      recorder.stop();
    }
    await _cleanupRecorderState();
  }

  Future<void> dispose() async {
    await cancel();
  }

  Future<void> _cleanupRecorderState() async {
    await _dataSubscription?.cancel();
    _dataSubscription = null;
    _recorder = null;
    _currentFileName = null;
    _requestedMimeType = null;
    _chunks.clear();

    final stream = _stream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        track.stop();
      }
    }
    _stream = null;
  }

  String _resolveMimeType(html.MediaRecorder recorder) {
    if (_chunks.isNotEmpty) {
      final chunkType = _chunks.first.type.trim();
      if (chunkType.isNotEmpty) return chunkType;
    }

    final recorderType = (recorder.mimeType ?? '').trim();
    if (recorderType.isNotEmpty) return recorderType;

    final requestedType = (_requestedMimeType ?? '').trim();
    if (requestedType.isNotEmpty) return requestedType;

    return 'audio/webm';
  }
}

String? _pickSupportedMimeType() {
  const candidates = <String>[
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/mp4',
    'audio/ogg;codecs=opus',
    'audio/ogg',
  ];

  for (final candidate in candidates) {
    if (html.MediaRecorder.isTypeSupported(candidate)) {
      return candidate;
    }
  }
  return null;
}

String _normalizeFileName(String fileName, String? mimeType) {
  final trimmed = fileName.trim();
  if (trimmed.isEmpty) {
    return 'dico_voice_${DateTime.now().millisecondsSinceEpoch}.${_extensionForMimeType(mimeType ?? 'audio/webm')}';
  }

  final dotIndex = trimmed.lastIndexOf('.');
  final baseName = dotIndex > 0 ? trimmed.substring(0, dotIndex) : trimmed;
  return '$baseName.${_extensionForMimeType(mimeType ?? 'audio/webm')}';
}

String _extensionForMimeType(String mimeType) {
  final lower = mimeType.toLowerCase();
  if (lower.contains('mp4')) return 'm4a';
  if (lower.contains('mpeg')) return 'mp3';
  if (lower.contains('ogg')) return 'ogg';
  if (lower.contains('wav')) return 'wav';
  return 'webm';
}

Future<Uint8List> _readBlobAsBytes(html.Blob blob) {
  final completer = Completer<Uint8List>();
  final reader = html.FileReader();

  late final StreamSubscription<html.ProgressEvent> loadSubscription;
  late final StreamSubscription<html.ProgressEvent> errorSubscription;

  loadSubscription = reader.onLoadEnd.listen((_) async {
    await loadSubscription.cancel();
    await errorSubscription.cancel();
    final result = reader.result;
    if (result is Uint8List) {
      completer.complete(result);
      return;
    }
    completer.complete(Uint8List(0));
  });

  errorSubscription = reader.onError.listen((_) async {
    await loadSubscription.cancel();
    await errorSubscription.cancel();
    completer.completeError(
      Exception('Lecture du fichier audio web impossible'),
    );
  });

  reader.readAsArrayBuffer(blob);
  return completer.future;
}
