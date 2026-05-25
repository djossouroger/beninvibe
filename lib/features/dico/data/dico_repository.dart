import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../../../core/services/bvibe_intelligence_scoring.dart';

class DicoLanguageStats {
  const DicoLanguageStats({
    required this.code,
    required this.contributorsCount,
    required this.translationsCount,
    required this.audiosCount,
    required this.contentsCount,
    required this.weeklyGrowthRate,
    required this.communityRating,
    required this.engagementRate,
    required this.score,
  });

  final String code;
  final int contributorsCount;
  final int translationsCount;
  final int audiosCount;
  final int contentsCount;
  final double weeklyGrowthRate;
  final double communityRating;
  final double engagementRate;
  final double score;

  factory DicoLanguageStats.fromMap(String code, Map<String, dynamic> data) {
    final contributors = data['contributorIds'];
    final translations = _asInt(data['translationsValidated']) +
        _asInt(data['translationsSubmitted']);
    final activeUsers = contributors is List ? contributors.length : 0;
    final contents = _asInt(data['contentsCount']);
    final weeklyGrowthRate = _asDouble(data['weeklyGrowthRate']);
    final communityRating = _asDouble(data['communityRating']);
    final engagementRate = _asDouble(data['engagementRate']);
    final score = const BvibeIntelligenceScoring().languageScore(
      LanguageScoringSignals(
        contributors: activeUsers,
        translations: translations,
        activeUsers: activeUsers,
        contents: contents,
        weeklyGrowthRate: weeklyGrowthRate,
        communityRating: communityRating,
        engagementRate: engagementRate,
      ),
    );

    return DicoLanguageStats(
      code: code,
      contributorsCount: activeUsers,
      translationsCount: translations,
      audiosCount: _asInt(data['audiosAdded']),
      contentsCount: contents,
      weeklyGrowthRate: weeklyGrowthRate,
      communityRating: communityRating,
      engagementRate: engagementRate,
      score: score,
    );
  }
}

class DicoRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _audioUploadPreset = 'beninvibe_audio';
  static const String _languageStatsCollection = 'dicoLanguageStats';
  static const String _contributorStatsCollection = 'dicoContributorStats';

  Stream<List<Map<String, dynamic>>> entriesStream(String language) {
    Query<Map<String, dynamic>> query = _db
        .collection(AppConstants.dicoVibeCollection)
        .where('statut', isEqualTo: 'valide')
        .orderBy('createdAt', descending: true);

    if (language != 'tout') {
      query = query.where('langue', isEqualTo: language);
    }

    return query.snapshots().map(
          (snap) =>
              snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList(),
        );
  }

  Stream<List<DicoLanguageStats>> languageStatsStream() {
    return _db.collection(_languageStatsCollection).snapshots().map((snap) {
      final stats = snap.docs
          .map((doc) => DicoLanguageStats.fromMap(doc.id, doc.data()))
          .toList();
      stats.sort((a, b) => b.score.compareTo(a.score));
      return stats;
    });
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      entriesForModerationStream() {
    return _db
        .collection(AppConstants.dicoVibeCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs);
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
      throw Exception(
          (data['error']?['message'] ?? 'Upload audio impossible').toString());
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

    final languageCode = langue.trim().toLowerCase();
    final entryRef = _db.collection(AppConstants.dicoVibeCollection).doc();
    final languageRef =
        _db.collection(_languageStatsCollection).doc(languageCode);
    final contributorRef =
        _db.collection(_contributorStatsCollection).doc(user.uid);
    final points = const BvibeIntelligenceScoring().contributorPoints(
      ContributorScoringSignals(
        translationsAdded: 1,
        localAudiosAdded: audioUrl.trim().isEmpty ? 0 : 1,
      ),
    );

    final batch = _db.batch();
    batch.set(entryRef, {
      'mot': trimmedMot,
      'traduction': trimmedTraduction,
      'langue': languageCode,
      'audioUrl': audioUrl,
      'audioDurationMs': audioDurationMs,
      'auteurId': user.uid,
      'statut': statut,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      languageRef,
      {
        'code': languageCode,
        'translationsSubmitted': FieldValue.increment(1),
        'audiosAdded': FieldValue.increment(audioUrl.trim().isEmpty ? 0 : 1),
        'contributorIds': FieldValue.arrayUnion([user.uid]),
        'lastActivityAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      contributorRef,
      {
        'uid': user.uid,
        'points': FieldValue.increment(points),
        'translationsAdded': FieldValue.increment(1),
        'localAudiosAdded':
            FieldValue.increment(audioUrl.trim().isEmpty ? 0 : 1),
        'languages': FieldValue.arrayUnion([languageCode]),
        'lastContributionAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> updateEntryStatus({
    required String entryId,
    required String statut,
  }) async {
    final entryRef =
        _db.collection(AppConstants.dicoVibeCollection).doc(entryId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(entryRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final previousStatus = (data['statut'] ?? '').toString();
      final languageCode =
          (data['langue'] ?? '').toString().trim().toLowerCase();
      final authorId = (data['auteurId'] ?? '').toString();

      transaction.update(entryRef, {
        'statut': statut,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': _auth.currentUser?.uid,
      });

      if (previousStatus == 'valide' ||
          statut != 'valide' ||
          languageCode.isEmpty) {
        return;
      }

      transaction.set(
        _db.collection(_languageStatsCollection).doc(languageCode),
        {
          'translationsValidated': FieldValue.increment(1),
          'lastValidationAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (authorId.isNotEmpty) {
        transaction.set(
          _db.collection(_contributorStatsCollection).doc(authorId),
          {
            'validatedCorrections': FieldValue.increment(1),
            'points': FieldValue.increment(
              const BvibeIntelligenceScoring().contributorPoints(
                const ContributorScoringSignals(validatedCorrections: 1),
              ),
            ),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
    });
  }
}

final dicoRepositoryProvider = Provider((ref) => DicoRepository());

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse((value ?? '0').toString()) ?? 0;
}

double _asDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse((value ?? '0').toString()) ?? 0;
}
