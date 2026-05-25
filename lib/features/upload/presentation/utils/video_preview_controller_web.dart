import 'dart:html' as html;

import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

Future<VideoPlayerController> createVideoPreviewController(XFile file) async {
  if (file.path.trim().startsWith('blob:')) {
    return VideoPlayerController.networkUrl(Uri.parse(file.path));
  }

  final bytes = await file.readAsBytes();
  final blob = html.Blob([bytes], file.mimeType ?? 'video/mp4');
  final url = html.Url.createObjectUrlFromBlob(blob);
  return VideoPlayerController.networkUrl(Uri.parse(url));
}
