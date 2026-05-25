import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';

class WalletRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _uidOrNull => _auth.currentUser?.uid;

  String _requireUid() {
    final uid = _uidOrNull;
    if (uid == null || uid.isEmpty) {
      throw Exception('Connexion requise');
    }
    return uid;
  }

  // Solde en temps réel
  Stream<Map<String, dynamic>> walletStream() {
    final uid = _uidOrNull;
    if (uid == null) {
      return Stream.value({
        'coins': 0,
        'totalEarnings': 0,
        'pointsParrainage': 0,
        'referralCode': '',
      });
    }
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data() ?? {};
      return {
        'coins': data['coins'] ?? 0,
        'totalEarnings': data['totalEarnings'] ?? 0,
        'pointsParrainage': data['pointsParrainage'] ?? 0,
        'referralCode': data['referralCode'] ?? uid,
      };
    });
  }

  // Historique transactions
  Stream<List<Map<String, dynamic>>> transactionsStream() {
    final uid = _uidOrNull;
    if (uid == null) {
      return Stream.value(const []);
    }
    return _db
        .collection('transactions')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  // Demande de retrait
  Future<void> requestWithdrawal({
    required int coins,
    required String mobileMoneyNumber,
    required String operator,
  }) async {
    final uid = _requireUid();
    final fcfa = (coins * AppConstants.coinsToFCFA).toInt();

    if (coins < AppConstants.referralConversionThreshold) {
      throw Exception(
        'Minimum ${AppConstants.referralConversionThreshold} coins pour retirer',
      );
    }

    final userDoc = await _db.collection('users').doc(uid).get();
    final currentCoins = userDoc.data()?['coins'] ?? 0;
    if (currentCoins < coins) {
      throw Exception('Solde insuffisant');
    }

    final batch = _db.batch();

    // Déduit les coins
    batch.update(_db.collection('users').doc(uid), {
      'coins': FieldValue.increment(-coins),
    });

    // Crée la transaction
    final txRef = _db.collection('transactions').doc();
    batch.set(txRef, {
      'uid': uid,
      'type': 'withdrawal',
      'coins': -coins,
      'fcfa': fcfa,
      'mobileMoneyNumber': mobileMoneyNumber,
      'operator': operator,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  Stream<List<Map<String, dynamic>>> referralsStream() {
    final uid = _uidOrNull;
    if (uid == null) {
      return Stream.value(const []);
    }
    return _db
        .collection('parrainages')
        .where('parrainId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<void> requestReferralCashout({
    required int points,
    required String mobileMoneyNumber,
    required String operator,
  }) async {
    final uid = _requireUid();
    if (points < AppConstants.referralConversionThreshold) {
      throw Exception(
        'Minimum ${AppConstants.referralConversionThreshold} points',
      );
    }

    final userRef = _db.collection('users').doc(uid);
    final userDoc = await userRef.get();
    final currentPoints = (userDoc.data()?['pointsParrainage'] ?? 0) as int;
    if (currentPoints < points) {
      throw Exception('Points insuffisants');
    }

    final fcfa = (points * AppConstants.referralPointsToFCFA).toInt();
    final batch = _db.batch();
    batch.update(userRef, {
      'pointsParrainage': FieldValue.increment(-points),
    });
    batch.set(_db.collection('transactions').doc(), {
      'uid': uid,
      'type': 'referral_cashout',
      'points': -points,
      'fcfa': fcfa,
      'mobileMoneyNumber': mobileMoneyNumber,
      'operator': operator,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}

final walletRepositoryProvider = Provider((ref) => WalletRepository());

final walletStreamProvider = StreamProvider<Map<String, dynamic>>((ref) {
  return ref.read(walletRepositoryProvider).walletStream();
});

final transactionsProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(walletRepositoryProvider).transactionsStream();
});

final referralsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(walletRepositoryProvider).referralsStream();
});
