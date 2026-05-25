import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/config/app_env.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    required String username,
    required String phone,
    String referralCode = '',
  }) async {
    UserCredential credential;

    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        credential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        rethrow;
      }
    }

    await ensureUserProfile(
      credential.user!,
      email: email,
      username: username,
      phone: phone,
    );

    if (referralCode.trim().isNotEmpty) {
      await _applyReferral(
        newUser: credential.user!,
        referralCode: referralCode.trim(),
        newUsername: username.trim(),
        newEmail: email.trim(),
      );
    }

    return credential;
  }

  Future<UserCredential> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    await ensureUserProfile(
      credential.user!,
      email: email,
      username: _usernameFromEmail(email),
    );

    return credential;
  }

  Future<void> ensureUserProfile(
    User user, {
    String? email,
    String? username,
    String? phone,
    String? avatarUrl,
  }) async {
    final ref = _firestore.collection('users').doc(user.uid);
    final doc = await ref.get();
    final shouldBeAdmin = await _shouldBeAdmin(user, email: email);
    if (doc.exists && doc.data() != null) {
      if (shouldBeAdmin && doc.data()!['isAdmin'] != true) {
        await ref.set({'isAdmin': true}, SetOptions(merge: true));
      }
      return;
    }

    await ref.set({
      'uid': user.uid,
      'email': email ?? user.email ?? '',
      'username': username ?? _usernameFromEmail(email ?? user.email ?? user.uid),
      'phone': phone ?? user.phoneNumber ?? '',
      'avatarUrl': avatarUrl ?? user.photoURL ?? '',
      'avatarPublicId': '',
      'avatarResourceType': 'image',
      'bio': '',
      'coins': 0,
      'totalEarnings': 0,
      'followersCount': 0,
      'followingCount': 0,
      'videosCount': 0,
      'isAdmin': shouldBeAdmin,
      'isVerified': false,
      'isBlocked': false,
      'createdAt': FieldValue.serverTimestamp(),
      'videoQuality': 'normal',
      'pointsParrainage': 0,
      'referralCode': user.uid,
    }, SetOptions(merge: true));
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> _applyReferral({
    required User newUser,
    required String referralCode,
    required String newUsername,
    required String newEmail,
  }) async {
    final normalizedCode = referralCode.trim();
    if (normalizedCode.isEmpty || normalizedCode == newUser.uid) {
      return;
    }

    final sponsorQuery = await _firestore
        .collection('users')
        .where('referralCode', isEqualTo: normalizedCode)
        .limit(1)
        .get();
    if (sponsorQuery.docs.isEmpty) {
      return;
    }

    final sponsor = sponsorQuery.docs.first;
    final parrainageId = '${newUser.uid}_${sponsor.id}';
    final existing = await _firestore
        .collection('parrainages')
        .doc(parrainageId)
        .get();
    if (existing.exists) {
      return;
    }

    final batch = _firestore.batch();
    batch.update(sponsor.reference, {
      'pointsParrainage': FieldValue.increment(AppConstants.referralPointsReward),
    });
    batch.set(_firestore.collection('parrainages').doc(parrainageId), {
      'parrainId': sponsor.id,
      'filleulId': newUser.uid,
      'filleulUsername': newUsername,
      'filleulEmail': newEmail,
      'pointsCredites': AppConstants.referralPointsReward,
      'status': 'credited',
      'referralCodeUsed': normalizedCode,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_firestore.collection('transactions').doc(), {
      'uid': sponsor.id,
      'counterpartyUid': newUser.uid,
      'counterpartyUsername': newUsername,
      'type': 'referral_reward',
      'points': AppConstants.referralPointsReward,
      'coins': 0,
      'status': 'completed',
      'createdAt': FieldValue.serverTimestamp(),
    });
    try {
      await batch.commit();
    } catch (_) {
      // Keep registration flow alive even if referral crediting is blocked by rules.
    }
  }

  String _usernameFromEmail(String input) {
    final cleaned = input.trim();
    if (!cleaned.contains('@')) return cleaned;
    return cleaned.split('@').first;
  }

  Future<bool> _shouldBeAdmin(
    User user, {
    String? email,
  }) async {
    final candidateEmail =
        (email ?? user.email ?? '').trim().toLowerCase();

    if (AppEnv.adminUid.isNotEmpty && AppEnv.adminUid == user.uid) {
      return true;
    }

    if (AppEnv.adminEmail.isNotEmpty && AppEnv.adminEmail == candidateEmail) {
      return true;
    }

    final existingAdmins = await _firestore
        .collection('users')
        .where('isAdmin', isEqualTo: true)
        .limit(1)
        .get();
    if (existingAdmins.docs.isEmpty) {
      return true;
    }

    return false;
  }
}

final authRepositoryProvider = Provider((ref) => AuthRepository());
