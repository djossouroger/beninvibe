import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> launchWhatsApp({
  required String phone,
  required String message,
}) async {
  final normalized = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (normalized.isEmpty) {
    throw Exception('Numéro WhatsApp introuvable');
  }
  final text = Uri.encodeComponent(message.trim());
  final uri = Uri.parse('https://wa.me/$normalized?text=$text');
  const mode =
      kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication;

  if (!await launchUrl(uri, mode: mode)) {
    throw Exception('Impossible d\'ouvrir WhatsApp');
  }
}
