import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class VideoPreloadService {
  VideoPreloadService._();

  static final Set<String> _warmedUrls = <String>{};

  static Future<void> warmUpNextVideo(
    String url, {
    int bytesToPreload = 500 * 1024,
  }) async {
    final normalizedUrl = url.trim();
    if (normalizedUrl.isEmpty || _warmedUrls.contains(normalizedUrl)) {
      return;
    }

    _warmedUrls.add(normalizedUrl);

    try {
      final response = await http
          .get(
            Uri.parse(normalizedUrl),
            headers: {
              'Range': 'bytes=0-${bytesToPreload - 1}',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode >= 400) {
        _warmedUrls.remove(normalizedUrl);
      }
    } catch (error) {
      _warmedUrls.remove(normalizedUrl);
      debugPrint('Video preload failed for $normalizedUrl: $error');
    }
  }
}
