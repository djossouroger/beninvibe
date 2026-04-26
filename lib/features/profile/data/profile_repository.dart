import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/services/cloudinary_cleanup_service.dart';

final followingCacheProvider =
    StateNotifierProvider<FollowingStateCacheController, Map<String, bool>>(
  (ref) => FollowingStateCacheController(),
);

class FollowingStateCacheController extends StateNotifier<Map<String, bool>> {
  FollowingStateCacheController() : super(const {});

  void setFollowingState(String targetUid, bool isFollowing) {
    if (state[targetUid] == isFollowing) return;
    state = {...state, targetUid: isFollowing};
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

  String get _uid => _auth.currentUser!.uid;

  Stream<bool> isFollowingStream(String targetUid) {
    if (_auth.currentUser == null || targetUid == _uid) {
      return Stream.value(false);
    }

    return _db
        .collection('users')
        .doc(_uid)
        .collection('following')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<bool> isFollowedByStream(String otherUid) {
    if (_auth.currentUser == null || otherUid == _uid) {
      return Stream.value(false);
    }

    return _db
        .collection('users')
        .doc(_uid)
        .collection('followers')
        .doc(otherUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Future<bool> toggleFollow(String targetUid) async {
    if (_auth.currentUser == null || targetUid == _uid) return false;

    final currentUserRef = _db.collection('users').doc(_uid);
    final targetUserRef = _db.collection('users').doc(targetUid);
    final followingRef = currentUserRef.collection('following').doc(targetUid);
    final followerRef = targetUserRef.collection('followers').doc(_uid);

    return _db.runTransaction((transaction) async {
      final existing = await transaction.get(followingRef);

      if (existing.exists) {
        transaction.delete(followingRef);
        transaction.delete(followerRef);
        transaction.set(currentUserRef, {
          'followingCount': FieldValue.increment(-1),
        }, SetOptions(merge: true));
        transaction.set(targetUserRef, {
          'followersCount': FieldValue.increment(-1),
        }, SetOptions(merge: true));
        return false;
      }

      transaction.set(followingRef, {
        'followerId': _uid,
        'followingId': targetUid,
        'uid': targetUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(followerRef, {
        'followerId': _uid,
        'followingId': targetUid,
        'uid': _uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(currentUserRef, {
        'followingCount': FieldValue.increment(1),
      }, SetOptions(merge: true));
      transaction.set(targetUserRef, {
        'followersCount': FieldValue.increment(1),
      }, SetOptions(merge: true));
      return true;
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> publishedVideosStream(String uid) {
    return _db.collection('videos').where('uid', isEqualTo: uid).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> draftsStream() {
    return _db.collection('drafts').where('uid', isEqualTo: _uid).snapshots();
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
      final error = (data['error']?['message'] ?? 'Upload avatar impossible')
          .toString();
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

    await _db.collection('users').doc(_uid).update(payload);
  }

  Future<void> removeAvatar() async {
    final userRef = _db.collection('users').doc(_uid);
    final userDoc = await userRef.get();
    final data = userDoc.data() ?? {};

    await userRef.update({
      'avatarUrl': '',
      'avatarPublicId': '',
      'avatarResourceType': 'image',
    });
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
    final userRef = _db.collection('users').doc(_uid);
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
}

final profileRepositoryProvider = Provider((ref) => ProfileRepository());
