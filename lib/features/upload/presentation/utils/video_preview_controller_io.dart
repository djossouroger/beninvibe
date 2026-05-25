import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

Future<VideoPlayerController> createVideoPreviewController(XFile file) async {
  return VideoPlayerController.file(File(file.path));
}
