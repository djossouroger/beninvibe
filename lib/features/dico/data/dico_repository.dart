import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';

class DicoRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _audioUploadPreset = 'beninvibe_audio';

  Stream<List<Map<String, dynamic>>> entriesStream(String language) {
    Query<Map<String, dynamic>> query = _db
        .collection(AppConstants.dicoVibeCollection)
        .where('statut', isEqualTo: 'valide')
        .orderBy('createdAt', descending: true);

    if (language != 'tout') {
      query = query.where('langue', isEqualTo: language);
    }

    return query.snapshots().map(
          (snap) => snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList(),
        );
  }

  Future<String> uploadAudioBytes({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'audio/wav',
  }) async {
    if (bytes.isEmpty) {
      throw Exception('Le vocal enregistre est vide');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(
        'https://api.cloudinary.com/v1_1/${AppConstants.cloudinaryCloudName}/video/upload',
      ),
    );
    request.fields['upload_preset'] = _audioUploadPreset;
    request.fields['folder'] = 'beninvibe/dico_vocals';
    request.fields['resource_type'] = 'video';
    request.fields['context'] = 'mime_type=$mimeType';

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
      ),
    );

    final response = await request.send();
    final body = await response.stream.bytesToString();
    final data = json.decode(body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception((data['error']?['message'] ?? 'Upload audio impossible').toString());
    }

    return (data['secure_url'] ?? '').toString();
  }

  Future<void> submitEntry({
    required String mot,
    required String traduction,
    required String langue,
    String audioUrl = '',
    String statut = 'en_attente',
    int audioDurationMs = 0,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Connexion requise');
    }

    final trimmedMot = mot.trim();
    final trimmedTraduction = traduction.trim();
    if (trimmedMot.isEmpty || trimmedTraduction.isEmpty) {
      throw Exception('Le mot et la traduction sont obligatoires');
    }

    await _db.collection(AppConstants.dicoVibeCollection).add({
      'mot': trimmedMot,
      'traduction': trimmedTraduction,
      'langue': langue.trim().toLowerCase(),
      'audioUrl': audioUrl,
      'audioDurationMs': audioDurationMs,
      'auteurId': user.uid,
      'statut': statut,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

final dicoRepositoryProvider = Provider((ref) => DicoRepository());
