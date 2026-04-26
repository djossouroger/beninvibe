import 'package:video_player/video_player.dart';

import 'video_preview_controller_stub.dart'
    if (dart.library.io) 'video_preview_controller_io.dart'
    if (dart.library.html) 'video_preview_controller_web.dart' as platform;

VideoPlayerController createVideoPreviewController(String path) {
  return platform.createVideoPreviewController(path);
}
