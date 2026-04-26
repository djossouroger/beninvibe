import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';

class AnnoncesRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<Map<String, dynamic>>> annoncesStream() {
    final query = _db
        .collection(AppConstants.annoncesCollection)
        .where('statut', isEqualTo: 'active')
        .orderBy('createdAt', descending: true);

    return query.snapshots().map(
          (snap) => snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList(),
        );
  }
}

final annoncesRepositoryProvider = Provider((ref) => AnnoncesRepository());
