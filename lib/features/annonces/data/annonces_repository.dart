import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';

class AnnoncesRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<List<Map<String, dynamic>>> annoncesStream() {
    final query = _db
        .collection(AppConstants.annoncesCollection)
        .where('statut', isEqualTo: 'active')
        .orderBy('createdAt', descending: true);

    return query.snapshots().map((snap) {
      for (final doc in snap.docs) {
        final data = doc.data();
        final expiry = data['boostExpiryDate'];
        final expiresAt = expiry is Timestamp ? expiry.toDate() : null;
        if (data['isBoosted'] == true &&
            expiresAt != null &&
            expiresAt.isBefore(DateTime.now())) {
          unawaited(doc.reference.update({
            'isBoosted': false,
            'updatedAt': FieldValue.serverTimestamp(),
          }));
        }
      }

      final annonces = snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
      annonces.sort((a, b) {
        final aBoosted = _isBoostActive(a) ? 1 : 0;
        final bBoosted = _isBoostActive(b) ? 1 : 0;
        final boostCompare = bBoosted.compareTo(aBoosted);
        if (boostCompare != 0) return boostCompare;

        final aDate = _asDateTime(a['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = _asDateTime(b['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return annonces;
    });
  }

  Future<void> updateAnnonce({
    required String annonceId,
    required String title,
    required String description,
    required int price,
    required String category,
    required String city,
    required String district,
    required String whatsapp,
  }) async {
    await _db
        .collection(AppConstants.annoncesCollection)
        .doc(annonceId)
        .update({
          'titre': title.trim(),
          'description': description.trim(),
          'prix': price,
          'categorie': category.toLowerCase(),
          'ville': city.trim(),
          'quartier': district.trim(),
          'whatsapp': whatsapp.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteAnnonce(String annonceId) async {
    final uid = _auth.currentUser?.uid;
    final docRef = _db.collection(AppConstants.annoncesCollection).doc(annonceId);
    final snapshot = await docRef.get();
    if (!snapshot.exists) return;

    final data = snapshot.data() ?? {};
    final ownerUid = (data['auteurId'] ?? '').toString();
    if (uid == null || ownerUid != uid) {
      throw Exception('Suppression non autorisee');
    }

    await docRef.delete();
  }
}

final annoncesRepositoryProvider = Provider((ref) => AnnoncesRepository());

bool _isBoostActive(Map<String, dynamic> annonce) {
  if (annonce['isBoosted'] != true) return false;
  final expiry = _asDateTime(annonce['boostExpiryDate']);
  if (expiry == null) return true;
  return expiry.isAfter(DateTime.now());
}

DateTime? _asDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
