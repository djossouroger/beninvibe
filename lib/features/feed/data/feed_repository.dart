import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/bvibe_intelligence_scoring.dart';
import '../../../features/profile/data/profile_repository.dart';
import 'video_model.dart';

final likedVideosCacheProvider =
    StateNotifierProvider<LikeStateCacheController, Map<String, bool>>((ref) {
  final controller =
      LikeStateCacheController(ref.watch(currentUserProvider)?.uid);
  ref.listen<User?>(currentUserProvider, (_, next) {
    controller.resetForUser(next?.uid);
  });
  return controller;
});

class LikeStateCacheController extends StateNotifier<Map<String, bool>> {
  LikeStateCacheController(this._currentUid) : super(const {});

  String? _currentUid;

  void setLikeState(String videoId, bool isLiked) {
    if (state[videoId] == isLiked) return;
    state = {...state, videoId: isLiked};
  }

  void resetForUser(String? nextUid) {
    if (_currentUid == nextUid) return;
    _currentUid = nextUid;
    state = const {};
  }
}

final activeAdsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(feedRepositoryProvider).activeAdsStream();
});

final liveVideoProvider =
    StreamProvider.family<VideoModel, String>((ref, videoId) {
  return ref.read(feedRepositoryProvider).watchVideo(videoId);
});

final videoIsLikedProvider =
    StreamProvider.family<bool, String>((ref, videoId) {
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
  static const Uuid _uuid = Uuid();

  Stream<List<VideoModel>> getFeedStream({int? shuffleSeed}) {
    return _db
        .collection('videos')
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map(
      (snap) {
        final videos = snap.docs
            .where((doc) {
              final data = doc.data();
              final isAnnouncement = data['isAnnouncement'] == true;
              if (!isAnnouncement) return true;
              final isBoosted = data['isBoosted'] == true;
              if (!isBoosted) return false;
              final expiry = data['boostExpiryDate'];
              if (expiry is Timestamp) {
                return expiry.toDate().isAfter(DateTime.now());
              }
              return true;
            })
            .map(VideoModel.fromFirestore)
            .toList();

        final seed = shuffleSeed ?? DateTime.now().microsecondsSinceEpoch;
        final regularVideos = _weightedShuffle(
          videos.where((video) => !video.isAnnouncement).toList(),
          seed: seed,
          salt: 17,
        );
        final announcements = _weightedShuffle(
          videos.where((video) => video.isAnnouncement).toList(),
          seed: seed,
          salt: 53,
        );

        final mixed = <VideoModel>[];
        var announcementIndex = 0;
        for (var i = 0; i < regularVideos.length; i++) {
          mixed.add(regularVideos[i]);
          if ((i + 1) % 5 == 0 && announcementIndex < announcements.length) {
            mixed.add(announcements[announcementIndex]);
            announcementIndex++;
          }
        }
        if (mixed.isEmpty) mixed.addAll(announcements);
        return mixed;
      },
    );
  }

  List<VideoModel> _weightedShuffle(
    List<VideoModel> videos, {
    required int seed,
    required int salt,
  }) {
    if (videos.length <= 1) return videos;

    final scores = {
      for (final video in videos) video.id: _videoScore(video),
    };
    final minScore = scores.values.reduce(math.min);
    final maxScore = scores.values.reduce(math.max);
    final scoreRange = maxScore - minScore;

    final ranked = videos.map((video) {
      final random = math.Random(seed ^ video.id.hashCode ^ salt);
      final randomPart = random.nextDouble();
      final scorePart = scoreRange <= 0
          ? 0.0
          : ((scores[video.id]! - minScore) / scoreRange).clamp(0, 1);

      return _FeedRankedVideo(
        video: video,
        rank: randomPart * 0.82 + scorePart.toDouble() * 0.18,
      );
    }).toList()
      ..sort((a, b) {
        final rankCompare = b.rank.compareTo(a.rank);
        if (rankCompare != 0) return rankCompare;
        return b.video.createdAt.compareTo(a.video.createdAt);
      });

    return ranked.map((item) => item.video).toList();
  }

  double _videoScore(VideoModel video) {
    final ageInHours = DateTime.now().difference(video.createdAt).inHours;
    final interactionCount = video.likesCount +
        video.commentsCount +
        video.sharesCount +
        video.repostsCount;
    final viewBase = video.viewsCount <= 0 ? 1 : video.viewsCount;
    final engagementRate = (interactionCount / viewBase).clamp(0, 1).toDouble();

    return const BvibeIntelligenceScoring().videoRelevanceScore(
      VideoScoringSignals(
        fullViews: video.viewsCount,
        likes: video.likesCount,
        comments: video.commentsCount,
        shares: video.sharesCount,
        saves: video.repostsCount,
        averageWatchRatio: engagementRate,
        languageAffinity: video.languageCode.trim().isEmpty ? 0 : 0.25,
        geoAffinity: video.announcementCity.trim().isEmpty ? 0 : 0.15,
        ageInHours: ageInHours < 0 ? 0 : ageInHours,
      ),
    );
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

    final viewRef =
        _db.collection('videos').doc(videoId).collection('views').doc(viewerId);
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
        'createdAt': FieldValue.serverTimestamp(),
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
    final user = _auth.currentUser;
    if (user == null) return;

    final videoRef = _db.collection('videos').doc(videoId);
    final shareRef = videoRef.collection('shares').doc(user.uid);
    final userRef = _db.collection('users').doc(user.uid);

    await _db.runTransaction((transaction) async {
      final existingShare = await transaction.get(shareRef);
      if (existingShare.exists) {
        return;
      }

      transaction.set(shareRef, {
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(videoRef, {
        'sharesCount': FieldValue.increment(1),
      });
      transaction.update(userRef, {
        'coins': FieldValue.increment(AppConstants.coinsPerShare),
        'totalEarnings': FieldValue.increment(AppConstants.coinsPerShare),
      });
      transaction.set(_db.collection('transactions').doc(), {
        'uid': user.uid,
        'type': 'share_bonus',
        'videoId': videoId,
        'coins': AppConstants.coinsPerShare,
        'status': 'completed',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<Map<String, dynamic>>> activeAdsStream() {
    return _db
        .collection(AppConstants.adsCollection)
        .where('isActive', isEqualTo: true)
        .orderBy('priority', descending: true)
        .orderBy('createdAt', descending: true)
        .limit(6)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList());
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

    final senderUsername =
        (senderData['username'] ?? sender.email ?? 'user').toString();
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

class _FeedRankedVideo {
  const _FeedRankedVideo({
    required this.video,
    required this.rank,
  });

  final VideoModel video;
  final double rank;
}

final feedRepositoryProvider = Provider((ref) => FeedRepository());
