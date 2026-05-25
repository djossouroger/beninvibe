import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> launchMapsSearch({
  required String query,
}) async {
  final trimmed = query.trim();
  if (trimmed.isEmpty) {
    throw Exception('Adresse introuvable');
  }

  final encodedQuery = Uri.encodeComponent(trimmed);
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=$encodedQuery',
  );

  const mode = kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication;

  if (!await launchUrl(uri, mode: mode)) {
    throw Exception('Ouverture de Google Maps impossible');
  }
}
