import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../features/profile/data/profile_repository.dart';
import 'video_model.dart';

final likedVideosCacheProvider =
    StateNotifierProvider<LikeStateCacheController, Map<String, bool>>((ref) {
  return LikeStateCacheController();
});

class LikeStateCacheController extends StateNotifier<Map<String, bool>> {
  LikeStateCacheController() : super(const {});

  void setLikeState(String videoId, bool isLiked) {
    if (state[videoId] == isLiked) return;
    state = {...state, videoId: isLiked};
  }
}

final activeAdsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(feedRepositoryProvider).activeAdsStream();
});

final liveVideoProvider =
    StreamProvider.family<VideoModel, String>((ref, videoId) {
  return ref.read(feedRepositoryProvider).watchVideo(videoId);
});

final videoIsLikedProvider = StreamProvider.family<bool, String>((ref, videoId) {
  final uid = ref.watch(currentUserProvider)?.uid;
  return ref.read(feedRepositoryProvider).isLikedStream(videoId, uid: uid);
});

final videoHasCommentedProvider =
    StreamProvider.family<bool, String>((ref, videoId) {
  final uid = ref.watch(currentUserProvider)?.uid;
  return ref.read(feedRepositoryProvider).hasCommentedStream(videoId, uid: uid);
});

final videoCreatorFollowedProvider =
    StreamProvider.family<bool, String>((ref, creatorUid) {
  return ref.read(profileRepositoryProvider).isFollowingStream(creatorUid);
});

final videoCreatorFollowedByProvider =
    StreamProvider.family<bool, String>((ref, creatorUid) {
  return ref.read(profileRepositoryProvider).isFollowedByStream(creatorUid);
});

class FeedRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  static const String _viewerIdKey = 'bvibe_viewer_id';
  static final Uuid _uuid = Uuid();

  Stream<List<VideoModel>> getFeedStream() {
    return _db
        .collection('videos')
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snap) => snap.docs.map(VideoModel.fromFirestore).toList());
  }

  Stream<VideoModel> watchVideo(String videoId) {
    return _db
        .collection('videos')
        .doc(videoId)
        .snapshots()
        .where((doc) => doc.exists && doc.data() != null)
        .map(VideoModel.fromFirestore);
  }

  Future<void> registerView(String videoId) async {
    final viewerId = await _resolveViewerId();
    if (viewerId.isEmpty) return;

    final viewRef = _db
        .collection('videos')
        .doc(videoId)
        .collection('views')
        .doc(viewerId);
    final existing = await viewRef.get();
    if (existing.exists) return;

    final batch = _db.batch();
    batch.set(viewRef, {
      'uid': _auth.currentUser?.uid,
      'viewerId': viewerId,
      'at': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('videos').doc(videoId), {
      'viewsCount': FieldValue.increment(1),
    });
    await batch.commit();
  }

  Future<String> _resolveViewerId() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      return uid;
    }

    final preferences = await SharedPreferences.getInstance();
    final existingViewerId = preferences.getString(_viewerIdKey);
    if (existingViewerId != null && existingViewerId.isNotEmpty) {
      return existingViewerId;
    }

    final newViewerId = 'anon_${_uuid.v4()}';
    await preferences.setString(_viewerIdKey, newViewerId);
    return newViewerId;
  }

  Future<void> toggleLike(String videoId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final videoRef = _db.collection('videos').doc(videoId);
    final likeRef = videoRef.collection('likes').doc(uid);

    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(likeRef);

      if (existing.exists) {
        transaction.delete(likeRef);
        transaction.update(videoRef, {
          'likesCount': FieldValue.increment(-1),
        });
        return;
      }

      transaction.set(likeRef, {
        'videoId': videoId,
        'userId': uid,
        'uid': uid,
        'at': FieldValue.serverTimestamp(),
      });
      transaction.update(videoRef, {
        'likesCount': FieldValue.increment(1),
      });
    });
  }

  Stream<bool> isLikedStream(String videoId, {String? uid}) {
    final resolvedUid = uid ?? _auth.currentUser?.uid;
    if (resolvedUid == null) return Stream.value(false);

    return _db
        .collection('videos')
        .doc(videoId)
        .collection('likes')
        .doc(resolvedUid)
        .snapshots()
        .map((s) => s.exists);
  }

  Stream<bool> hasCommentedStream(String videoId, {String? uid}) {
    final resolvedUid = uid ?? _auth.currentUser?.uid;
    if (resolvedUid == null) return Stream.value(false);

    return _db
        .collection('videos')
        .doc(videoId)
        .collection('comments')
        .where('uid', isEqualTo: resolvedUid)
        .limit(1)
        .snapshots()
        .map((snap) => snap.docs.isNotEmpty);
  }

  Future<void> registerShare(String videoId) async {
    if (_auth.currentUser == null) return;

    await _db.collection('videos').doc(videoId).update({
      'sharesCount': FieldValue.increment(1),
    });
  }

  Stream<List<Map<String, dynamic>>> activeAdsStream() {
    return _db
        .collection(AppConstants.adsCollection)
        .where('isActive', isEqualTo: true)
        .orderBy('priority', descending: true)
        .orderBy('createdAt', descending: true)
        .limit(12)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList());
  }

  Future<void> sendGift({
    required String videoId,
    required String receiverUid,
    required String receiverUsername,
    int coins = AppConstants.coinsPerGift,
  }) async {
    final sender = _auth.currentUser;
    if (sender == null) {
      throw Exception('Connexion requise');
    }
    if (sender.uid == receiverUid) {
      throw Exception('Impossible de t\'envoyer un cadeau');
    }

    final senderRef = _db.collection('users').doc(sender.uid);
    final receiverRef = _db.collection('users').doc(receiverUid);
    final senderDoc = await senderRef.get();
    final senderData = senderDoc.data() ?? {};
    final balance = (senderData['coins'] ?? 0) as int;
    if (balance < coins) {
      throw Exception('Solde insuffisant pour envoyer un cadeau');
    }

    final senderUsername = (senderData['username'] ?? sender.email ?? 'user').toString();
    final batch = _db.batch();
    batch.update(senderRef, {'coins': FieldValue.increment(-coins)});
    batch.update(receiverRef, {
      'coins': FieldValue.increment(coins),
      'totalEarnings': FieldValue.increment(coins),
    });
    batch.set(_db.collection('transactions').doc(), {
      'uid': sender.uid,
      'counterpartyUid': receiverUid,
      'counterpartyUsername': receiverUsername,
      'videoId': videoId,
      'type': 'gift_sent',
      'coins': -coins,
      'status': 'completed',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('transactions').doc(), {
      'uid': receiverUid,
      'counterpartyUid': sender.uid,
      'counterpartyUsername': senderUsername,
      'videoId': videoId,
      'type': 'gift_received',
      'coins': coins,
      'status': 'completed',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}

final feedRepositoryProvider = Provider((ref) => FeedRepository());
