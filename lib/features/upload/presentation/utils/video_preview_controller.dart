import 'package:video_player/video_player.dart';
import 'package:image_picker/image_picker.dart';

import 'video_preview_controller_stub.dart'
    if (dart.library.io) 'video_preview_controller_io.dart'
    if (dart.library.html) 'video_preview_controller_web.dart' as platform;

Future<VideoPlayerController> createVideoPreviewController(XFile file) {
  return platform.createVideoPreviewController(file);
}
