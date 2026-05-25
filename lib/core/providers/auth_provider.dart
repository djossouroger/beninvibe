import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  final authRepository = ref.read(authRepositoryProvider);

  return FirebaseAuth.instance.authStateChanges().asyncMap((user) async {
    if (user == null) return null;
    try {
      await authRepository.ensureUserProfile(user);
    } catch (_) {
      // Keep the session alive even if profile sync is blocked by rules.
    }
    return user;
  });
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).valueOrNull;
});

final currentUserDocProvider =
    StreamProvider<DocumentSnapshot<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return Stream.value(null);
  }

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots();
});

final isAdminProvider = Provider<bool>((ref) {
  final doc = ref.watch(currentUserDocProvider).valueOrNull;
  return doc?.data()?['isAdmin'] == true;
});
