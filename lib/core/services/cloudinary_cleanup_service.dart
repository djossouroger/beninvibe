import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config/app_env.dart';

class CloudinaryCleanupService {
  Future<bool> deleteAsset({
    required String publicId,
    required String resourceType,
  }) async {
    final normalizedPublicId = publicId.trim();
    final normalizedResourceType = resourceType.trim().isEmpty
        ? 'image'
        : resourceType.trim();

    if (normalizedPublicId.isEmpty ||
        AppEnv.cloudinaryApiKey.isEmpty ||
        AppEnv.cloudinaryApiSecret.isEmpty) {
      return false;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final signatureBase =
        'public_id=$normalizedPublicId&timestamp=$timestamp${AppEnv.cloudinaryApiSecret}';
    final signature = sha1.convert(utf8.encode(signatureBase)).toString();

    final response = await http.post(
      Uri.parse(
        'https://api.cloudinary.com/v1_1/dlpanhjnh/$normalizedResourceType/destroy',
      ),
      body: {
        'public_id': normalizedPublicId,
        'api_key': AppEnv.cloudinaryApiKey,
        'timestamp': '$timestamp',
        'signature': signature,
        'invalidate': 'true',
      },
    );

    return response.statusCode >= 200 && response.statusCode < 300;
  }
}
