import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppEnv {
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // The app can still run with hard-coded Firebase values when no .env exists.
    }
  }

  static String get adminEmail =>
      dotenv.env['BENINVIBE_ADMIN_EMAIL']?.trim().toLowerCase() ?? '';

  static String get adminUid =>
      dotenv.env['BENINVIBE_ADMIN_UID']?.trim() ?? '';

  static String get cloudinaryApiKey =>
      dotenv.env['CLOUDINARY_API_KEY']?.trim() ?? '';

  static String get cloudinaryApiSecret =>
      dotenv.env['CLOUDINARY_API_SECRET']?.trim() ?? '';
}
