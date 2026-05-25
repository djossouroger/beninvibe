import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/services/cloudinary_cleanup_service.dart';

final followingCacheProvider =
    StateNotifierProvider<FollowingStateCacheController, Map<String, bool>>(
  (ref) {
    final controller = FollowingStateCacheController(
      ref.watch(currentUserProvider)?.uid,
    );
    ref.listen<User?>(currentUserProvider, (_, next) {
      controller.resetForUser(next?.uid);
    });
    return controller;
  },
);

class FollowingStateCacheController extends StateNotifier<Map<String, bool>> {
  FollowingStateCacheController(this._currentUid) : super(const {});

  String? _currentUid;

  void setFollowingState(String targetUid, bool isFollowing) {
    if (state[targetUid] == isFollowing) return;
    state = {...state, targetUid: isFollowing};
  }

  void resetForUser(String? nextUid) {
    if (_currentUid == nextUid) return;
    _currentUid = nextUid;
    state = const {};
  }
}

final profileIsFollowingProvider =
    StreamProvider.family<bool, String>((ref, targetUid) {
  return ref.read(profileRepositoryProvider).isFollowingStream(targetUid);
});

final profileIsFollowedByProvider =
    StreamProvider.family<bool, String>((ref, otherUid) {
  return ref.read(profileRepositoryProvider).isFollowedByStream(otherUid);
});

class ProfileRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final CloudinaryCleanupService _cloudinaryCleanupService =
      CloudinaryCleanupService();

  static const String _cloudName = 'dlpanhjnh';
  static const String _imageUploadPreset = 'beninvibe_images';

  String? get _uidOrNull => _auth.currentUser?.uid;

  String _requireUid() {
    final uid = _uidOrNull;
    if (uid == null || uid.isEmpty) {
      throw Exception('Connexion requise');
    }
    return uid;
  }

  Stream<bool> isFollowingStream(String targetUid) {
    final uid = _uidOrNull;
    if (uid == null || targetUid == uid) {
      return Stream.value(false);
    }

    return _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<bool> isFollowedByStream(String otherUid) {
    final uid = _uidOrNull;
    if (uid == null || otherUid == uid) {
      return Stream.value(false);
    }

    return _db
        .collection('users')
        .doc(uid)
        .collection('followers')
        .doc(otherUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Future<bool> toggleFollow(String targetUid) async {
    final uid = _uidOrNull;
    if (uid == null || targetUid == uid) return false;

    final currentUserRef = _db.collection('users').doc(uid);
    final targetUserRef = _db.collection('users').doc(targetUid);
    final followingRef = currentUserRef.collection('following').doc(targetUid);
    final followerRef = targetUserRef.collection('followers').doc(uid);
    final user = _auth.currentUser;
    final displayName = (user?.displayName ?? '').trim();
    final emailName = (user?.email ?? '').split('@').first.trim();
    final username = displayName.isNotEmpty
        ? displayName
        : (emailName.isNotEmpty ? emailName : 'utilisateur');

    final currentUserDoc = await currentUserRef.get();
    if (!currentUserDoc.exists) {
      await currentUserRef.set({
        'uid': uid,
        'email': user?.email ?? '',
        'username': username,
        'phone': user?.phoneNumber ?? '',
        'avatarUrl': user?.photoURL ?? '',
        'avatarPublicId': '',
        'avatarResourceType': 'image',
        'bio': '',
        'followersCount': 0,
        'followingCount': 0,
        'videosCount': 0,
        'coins': 0,
        'totalEarnings': 0,
        'videoQuality': 'normal',
        'pointsParrainage': 0,
        'referralCode': uid,
        'isAdmin': false,
        'isVerified': false,
        'isBlocked': false,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    return _db.runTransaction((transaction) async {
      final existing = await transaction.get(followingRef);

      if (existing.exists) {
        transaction.delete(followingRef);
        transaction.delete(followerRef);
        transaction.update(currentUserRef, {
          'followingCount': FieldValue.increment(-1),
        });
        transaction.update(targetUserRef, {
          'followersCount': FieldValue.increment(-1),
        });
        return false;
      }

      transaction.set(followingRef, {
        'followerId': uid,
        'followingId': targetUid,
        'uid': targetUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(followerRef, {
        'followerId': uid,
        'followingId': targetUid,
        'uid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(currentUserRef, {
        'followingCount': FieldValue.increment(1),
      });
      transaction.update(targetUserRef, {
        'followersCount': FieldValue.increment(1),
      });
      return true;
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> publishedVideosStream(
      String uid) {
    return _db
        .collection('videos')
        .where('uid', isEqualTo: uid)
        .where('isActive', isEqualTo: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> draftsStream() {
    final uid = _uidOrNull;
    if (uid == null) {
      return const Stream.empty();
    }
    return _db.collection('drafts').where('uid', isEqualTo: uid).snapshots();
  }

  Future<Map<String, String>> uploadAvatar(XFile imageFile) async {
    final data = await _uploadAvatarWithPreset(
      imageFile: imageFile,
      preset: _imageUploadPreset,
    );

    return {
      'avatarUrl': data['secure_url'] as String,
      'avatarPublicId': (data['public_id'] ?? '').toString(),
      'avatarResourceType': 'image',
    };
  }

  Future<Map<String, dynamic>> _uploadAvatarWithPreset({
    required XFile imageFile,
    required String preset,
  }) async {
    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', url);
    request.fields['upload_preset'] = preset;

    final bytes = await imageFile.readAsBytes();
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: imageFile.name.isNotEmpty
            ? imageFile.name
            : 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
      ),
    );

    final response = await request.send();
    final body = await response.stream.bytesToString();
    final data = json.decode(body) as Map<String, dynamic>;

    if (response.statusCode != 200) {
      final error =
          (data['error']?['message'] ?? 'Upload avatar impossible').toString();
      throw Exception('$error (preset: $preset)');
    }

    return data;
  }

  Future<void> updateProfile({
    required String username,
    required String bio,
    required String phone,
    String? avatarUrl,
    String? avatarPublicId,
    String? avatarResourceType,
  }) async {
    final payload = <String, dynamic>{
      'username': username.trim(),
      'bio': bio.trim(),
      'phone': phone.trim(),
    };
    if (avatarUrl != null) {
      payload['avatarUrl'] = avatarUrl;
    }
    if (avatarPublicId != null) {
      payload['avatarPublicId'] = avatarPublicId;
    }
    if (avatarResourceType != null) {
      payload['avatarResourceType'] = avatarResourceType;
    }

    final uid = _requireUid();
    await _db.collection('users').doc(uid).update(payload);
    await _syncPublicIdentity(
      username: username.trim(),
      avatarUrl: avatarUrl,
    );
  }

  Future<void> removeAvatar() async {
    final uid = _requireUid();
    final userRef = _db.collection('users').doc(uid);
    final userDoc = await userRef.get();
    final data = userDoc.data() ?? {};

    await userRef.update({
      'avatarUrl': '',
      'avatarPublicId': '',
      'avatarResourceType': 'image',
    });
    await _syncPublicIdentity(
      username: (data['username'] ?? '').toString(),
      avatarUrl: '',
    );
    await _cloudinaryCleanupService.deleteAsset(
      publicId: (data['avatarPublicId'] ?? '').toString(),
      resourceType: (data['avatarResourceType'] ?? 'image').toString(),
    );
  }

  Future<void> replaceAvatar({
    required String username,
    required String bio,
    required String phone,
    required XFile imageFile,
  }) async {
    final uid = _requireUid();
    final userRef = _db.collection('users').doc(uid);
    final currentUserDoc = await userRef.get();
    final currentData = currentUserDoc.data() ?? {};
    final uploaded = await uploadAvatar(imageFile);

    await updateProfile(
      username: username,
      bio: bio,
      phone: phone,
      avatarUrl: uploaded['avatarUrl'],
      avatarPublicId: uploaded['avatarPublicId'],
      avatarResourceType: uploaded['avatarResourceType'],
    );

    await _cloudinaryCleanupService.deleteAsset(
      publicId: (currentData['avatarPublicId'] ?? '').toString(),
      resourceType: (currentData['avatarResourceType'] ?? 'image').toString(),
    );
  }

  Future<void> _syncPublicIdentity({
    required String username,
    required String? avatarUrl,
  }) async {
    final uid = _requireUid();
    final normalizedUsername = username.trim();
    final normalizedAvatar = (avatarUrl ?? '').trim();
    final videos =
        await _db.collection('videos').where('uid', isEqualTo: uid).get();
    final annonces = await _db
        .collection('annonces')
        .where('auteurId', isEqualTo: uid)
        .get();

    final batch = _db.batch();
    for (final doc in videos.docs) {
      batch.update(doc.reference, {
        'username': normalizedUsername,
        'avatarUrl': normalizedAvatar,
      });
    }

    for (final doc in annonces.docs) {
      batch.update(doc.reference, {
        'auteurUsername': normalizedUsername,
        'auteurAvatarUrl': normalizedAvatar,
        'sellerName': normalizedUsername.isEmpty
            ? 'Boutique locale'
            : '@$normalizedUsername',
      });
    }

    await batch.commit();
  }
}

final profileRepositoryProvider = Provider((ref) => ProfileRepository());
