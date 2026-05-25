import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';

import '../../../core/services/cloudinary_cleanup_service.dart';
import '../../feed/data/video_model.dart';

class UploadRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final CloudinaryCleanupService _cloudinaryCleanupService =
      CloudinaryCleanupService();

  static const String _cloudName = 'dlpanhjnh';
  static const String _uploadPreset = 'beninvibe_videos';

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Connexion requise');
    }
    return user;
  }

  Future<XFile> _prepareVideoForUpload(XFile videoFile) async {
    if (kIsWeb) return videoFile;

    final info = await VideoCompress.compressVideo(
      videoFile.path,
      quality: VideoQuality.MediumQuality,
      deleteOrigin: false,
      includeAudio: true,
    );

    final compressedPath = info?.file?.path;
    if (compressedPath == null || compressedPath.isEmpty) {
      return videoFile;
    }

    return XFile(compressedPath);
  }

  Future<Map<String, String>> uploadVideoToCloudinary(
    XFile videoFile, {
    required Function(double) onProgress,
  }) async {
    final preparedVideo = await _prepareVideoForUpload(videoFile);
    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/video/upload',
    );

    final request = http.MultipartRequest('POST', url);
    request.fields['upload_preset'] = _uploadPreset;
    request.fields['folder'] = 'beninvibe/videos';
    request.fields['resource_type'] = 'video';

    final bytes = await preparedVideo.readAsBytes();
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: preparedVideo.name.isNotEmpty
            ? preparedVideo.name
            : 'video_${DateTime.now().millisecondsSinceEpoch}.mp4',
      ),
    );

    onProgress(0.2);
    final streamedResponse = await request.send();
    final responseBody = await streamedResponse.stream.bytesToString();
    onProgress(1);

    final data = json.decode(responseBody);
    if (streamedResponse.statusCode != 200) {
      throw Exception('Erreur Cloudinary: ${data['error']?['message']}');
    }

    final videoUrl = data['secure_url'] as String;
    final publicId = data['public_id'] as String;
    final thumbnailUrl =
        'https://res.cloudinary.com/$_cloudName/video/upload/so_0/$publicId.jpg';

    return {
      'videoUrl': videoUrl,
      'thumbnailUrl': thumbnailUrl,
      'normalVideoUrl': videoUrl,
      'cloudinaryPublicId': publicId,
      'cloudinaryResourceType': 'video',
    };
  }

  Future<Map<String, dynamic>> _baseVideoPayload({
    required String videoUrl,
    required String thumbnailUrl,
    required String description,
    required String category,
    required bool isProductVideo,
    required String whatsappPhone,
    required String whatsappMessage,
    required String ctaLabel,
    required String cloudinaryPublicId,
    required String cloudinaryResourceType,
    required String uid,
    required Map<String, dynamic> userData,
    bool isAnnouncement = false,
    String announcementTitle = '',
    int announcementPrice = 0,
    String announcementCity = '',
    String announcementDistrict = '',
    String sellerWhatsapp = '',
    String languageCode = '',
    String languageExpression = '',
  }) async {
    return VideoModel(
      id: '',
      uid: uid,
      username: userData['username'] ?? '',
      avatarUrl: userData['avatarUrl'] ?? '',
      videoUrl: videoUrl,
      thumbnailUrl: thumbnailUrl,
      description: description,
      category: category,
      likesCount: 0,
      commentsCount: 0,
      sharesCount: 0,
      repostsCount: 0,
      viewsCount: 0,
      isActive: true,
      isRepost: false,
      isMonetizationEligible: true,
      isProductVideo: isProductVideo,
      whatsappPhone: whatsappPhone,
      whatsappMessage: whatsappMessage,
      ctaLabel: ctaLabel,
      cloudinaryPublicId: cloudinaryPublicId,
      cloudinaryResourceType: cloudinaryResourceType,
      normalVideoUrl: videoUrl,
      isAnnouncement: isAnnouncement,
      announcementTitle: announcementTitle,
      announcementPrice: announcementPrice,
      announcementCity: announcementCity,
      announcementDistrict: announcementDistrict,
      sellerWhatsapp: sellerWhatsapp,
      languageCode: languageCode,
      languageExpression: languageExpression,
      createdAt: DateTime.now(),
    ).toMap();
  }

  Future<void> saveVideo({
    required String videoUrl,
    required String thumbnailUrl,
    required String description,
    required String category,
    String cloudinaryPublicId = '',
    String cloudinaryResourceType = 'video',
    String whatsappPhone = '',
    String whatsappMessage = '',
    String ctaLabel = 'Acheter sur WhatsApp',
    bool isAnnouncement = false,
    String announcementTitle = '',
    int announcementPrice = 0,
    String announcementCity = '',
    String announcementDistrict = '',
    String sellerWhatsapp = '',
    String languageCode = '',
    String languageExpression = '',
    bool publishNow = true,
  }) async {
    final user = _requireUser();
    final userDoc = await _db.collection('users').doc(user.uid).get();
    final userData = userDoc.data() ??
        {
          'username': user.email?.split('@').first ?? 'user',
          'avatarUrl': '',
        };

    if (publishNow) {
      final videoRef = _db.collection('videos').doc();
      final batch = _db.batch();
      final payload = await _baseVideoPayload(
        videoUrl: videoUrl,
        thumbnailUrl: thumbnailUrl,
        description: description,
        category: category,
        isProductVideo: whatsappPhone.trim().isNotEmpty,
        whatsappPhone: whatsappPhone.trim(),
        whatsappMessage: whatsappMessage.trim(),
        ctaLabel: ctaLabel.trim().isEmpty ? 'Acheter sur WhatsApp' : ctaLabel.trim(),
        cloudinaryPublicId: cloudinaryPublicId,
        cloudinaryResourceType: cloudinaryResourceType,
        uid: user.uid,
        userData: userData,
        isAnnouncement: isAnnouncement,
        announcementTitle: announcementTitle,
        announcementPrice: announcementPrice,
        announcementCity: announcementCity,
        announcementDistrict: announcementDistrict,
        sellerWhatsapp: sellerWhatsapp,
        languageCode: languageCode,
        languageExpression: languageExpression,
      );
      payload['isBoosted'] = false;
      payload['boostExpiryDate'] = null;
      batch.set(videoRef, payload);
      if (isAnnouncement) {
        batch.set(_db.collection('annonces').doc(videoRef.id), {
          'videoId': videoRef.id,
          'titre': announcementTitle,
          'description': description,
          'prix': announcementPrice,
          'categorie': category.toLowerCase(),
          'ville': announcementCity,
          'quartier': announcementDistrict,
          'videoUrl': videoUrl,
          'thumbnailUrl': thumbnailUrl,
          'whatsapp': sellerWhatsapp.trim().isEmpty
              ? whatsappPhone.trim()
              : sellerWhatsapp.trim(),
          'auteurId': user.uid,
          'auteurUsername': userData['username'] ?? '',
          'auteurAvatarUrl': userData['avatarUrl'] ?? '',
          'sellerName': (userData['username'] ?? '').toString().trim().isEmpty
              ? 'Boutique locale'
              : '@${(userData['username'] ?? '').toString().trim()}',
          'isBoosted': false,
          'boostExpiryDate': null,
          'statut': 'active',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      batch.update(_db.collection('users').doc(user.uid), {
        'videosCount': FieldValue.increment(1),
      });
      await batch.commit();
      return;
    }

    await _db.collection('drafts').add({
      'uid': user.uid,
      'username': userData['username'] ?? '',
      'avatarUrl': userData['avatarUrl'] ?? '',
      'videoUrl': videoUrl,
      'thumbnailUrl': thumbnailUrl,
      'description': description,
      'category': category,
      'isProductVideo': whatsappPhone.trim().isNotEmpty,
      'whatsappPhone': whatsappPhone.trim(),
      'whatsappMessage': whatsappMessage.trim(),
      'ctaLabel': ctaLabel.trim().isEmpty ? 'Acheter sur WhatsApp' : ctaLabel.trim(),
      'cloudinaryPublicId': cloudinaryPublicId,
      'cloudinaryResourceType': cloudinaryResourceType,
      'normalVideoUrl': videoUrl,
      'isAnnouncement': isAnnouncement,
      'announcementTitle': announcementTitle,
      'announcementPrice': announcementPrice,
      'announcementCity': announcementCity,
      'announcementDistrict': announcementDistrict,
      'sellerWhatsapp': sellerWhatsapp.trim(),
      'languageCode': languageCode,
      'languageExpression': languageExpression,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateVideo({
    required String videoId,
    required String description,
    required String category,
    required bool isProductVideo,
    required String whatsappPhone,
    required String whatsappMessage,
    required String ctaLabel,
    String announcementTitle = '',
    int announcementPrice = 0,
    String announcementCity = '',
    String announcementDistrict = '',
    String sellerWhatsapp = '',
  }) async {
    final payload = {
      'description': description.trim(),
      'category': category,
      'isProductVideo': isProductVideo,
      'whatsappPhone': whatsappPhone.trim(),
      'whatsappMessage': whatsappMessage.trim(),
      'ctaLabel': ctaLabel.trim().isEmpty ? 'Acheter sur WhatsApp' : ctaLabel.trim(),
      'announcementTitle': announcementTitle.trim(),
      'announcementPrice': announcementPrice,
      'announcementCity': announcementCity.trim(),
      'announcementDistrict': announcementDistrict.trim(),
      'sellerWhatsapp': sellerWhatsapp.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final batch = _db.batch();
    final videoRef = _db.collection('videos').doc(videoId);
    batch.update(videoRef, payload);

    final annonceRef = _db.collection('annonces').doc(videoId);
    final annonceDoc = await annonceRef.get();
    if (annonceDoc.exists) {
      batch.update(annonceRef, {
        'titre': announcementTitle.trim(),
        'description': description.trim(),
        'prix': announcementPrice,
        'categorie': category.toLowerCase(),
        'ville': announcementCity.trim(),
        'quartier': announcementDistrict.trim(),
        'whatsapp': sellerWhatsapp.trim().isEmpty
            ? whatsappPhone.trim()
            : sellerWhatsapp.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  Future<void> deleteVideo(String videoId) async {
    final uid = _requireUser().uid;
    final videoRef = _db.collection('videos').doc(videoId);
    final videoDoc = await videoRef.get();
    final data = videoDoc.data() ?? {};

    await _deleteVideoSubcollections(videoRef);

    final batch = _db.batch();
    batch.delete(videoRef);
    batch.delete(_db.collection('annonces').doc(videoId));
    batch.update(_db.collection('users').doc(uid), {
      'videosCount': FieldValue.increment(-1),
    });
    await batch.commit();
    await _deleteCloudinaryVideoAsset(data);
  }

  Future<void> moveVideoToDraft(String videoId) async {
    final uid = _requireUser().uid;
    final videoDoc = await _db.collection('videos').doc(videoId).get();
    final data = videoDoc.data();
    if (!videoDoc.exists || data == null) return;

    final batch = _db.batch();
    batch.set(_db.collection('drafts').doc(), {
      'uid': uid,
      'username': data['username'] ?? '',
      'avatarUrl': data['avatarUrl'] ?? '',
      'videoUrl': data['videoUrl'] ?? '',
      'thumbnailUrl': data['thumbnailUrl'] ?? '',
      'description': data['description'] ?? '',
      'category': data['category'] ?? 'Autre',
      'isProductVideo': data['isProductVideo'] ?? false,
      'whatsappPhone': data['whatsappPhone'] ?? '',
      'whatsappMessage': data['whatsappMessage'] ?? '',
      'ctaLabel': data['ctaLabel'] ?? 'Acheter sur WhatsApp',
      'cloudinaryPublicId': data['cloudinaryPublicId'] ?? '',
      'cloudinaryResourceType': data['cloudinaryResourceType'] ?? 'video',
      'normalVideoUrl': data['normalVideoUrl'] ?? data['videoUrl'] ?? '',
      'isAnnouncement': data['isAnnouncement'] ?? false,
      'announcementTitle': data['announcementTitle'] ?? '',
      'announcementPrice': data['announcementPrice'] ?? 0,
      'announcementCity': data['announcementCity'] ?? '',
      'announcementDistrict': data['announcementDistrict'] ?? '',
      'sellerWhatsapp': data['sellerWhatsapp'] ?? '',
      'languageCode': data['languageCode'] ?? '',
      'languageExpression': data['languageExpression'] ?? '',
      'createdAt': data['createdAt'] ?? FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _deleteVideoSubcollections(videoDoc.reference);
    batch.delete(videoDoc.reference);
    batch.delete(_db.collection('annonces').doc(videoId));
    batch.update(_db.collection('users').doc(uid), {
      'videosCount': FieldValue.increment(-1),
    });
    await batch.commit();
  }

  Future<void> publishDraft(String draftId) async {
    final uid = _requireUser().uid;
    final draftDoc = await _db.collection('drafts').doc(draftId).get();
    final draft = draftDoc.data();
    if (!draftDoc.exists || draft == null) return;

    final videoRef = _db.collection('videos').doc();
    final batch = _db.batch();
    batch.set(videoRef, {
      'uid': uid,
      'username': draft['username'] ?? '',
      'avatarUrl': draft['avatarUrl'] ?? '',
      'videoUrl': draft['videoUrl'] ?? '',
      'thumbnailUrl': draft['thumbnailUrl'] ?? '',
      'description': draft['description'] ?? '',
      'category': draft['category'] ?? 'Autre',
      'likesCount': 0,
      'commentsCount': 0,
      'sharesCount': 0,
      'repostsCount': 0,
      'viewsCount': 0,
      'isActive': true,
      'isRepost': false,
      'isMonetizationEligible': true,
      'isProductVideo': draft['isProductVideo'] ?? false,
      'whatsappPhone': draft['whatsappPhone'] ?? '',
      'whatsappMessage': draft['whatsappMessage'] ?? '',
      'ctaLabel': draft['ctaLabel'] ?? 'Acheter sur WhatsApp',
      'cloudinaryPublicId': draft['cloudinaryPublicId'] ?? '',
      'cloudinaryResourceType': draft['cloudinaryResourceType'] ?? 'video',
      'normalVideoUrl': draft['normalVideoUrl'] ?? draft['videoUrl'] ?? '',
      'isAnnouncement': draft['isAnnouncement'] ?? false,
      'announcementTitle': draft['announcementTitle'] ?? '',
      'announcementPrice': draft['announcementPrice'] ?? 0,
      'announcementCity': draft['announcementCity'] ?? '',
      'announcementDistrict': draft['announcementDistrict'] ?? '',
      'sellerWhatsapp': draft['sellerWhatsapp'] ?? '',
      'languageCode': draft['languageCode'] ?? '',
      'languageExpression': draft['languageExpression'] ?? '',
      'originalVideoId': null,
      'originalOwnerUid': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'isBoosted': draft['isBoosted'] ?? false,
      'boostExpiryDate': draft['boostExpiryDate'],
    });
    if (draft['isAnnouncement'] == true) {
      batch.set(_db.collection('annonces').doc(videoRef.id), {
        'videoId': videoRef.id,
        'titre': draft['announcementTitle'] ?? '',
        'description': draft['description'] ?? '',
        'prix': draft['announcementPrice'] ?? 0,
        'categorie': (draft['category'] ?? 'autre').toString().toLowerCase(),
        'ville': draft['announcementCity'] ?? '',
        'quartier': draft['announcementDistrict'] ?? '',
        'videoUrl': draft['videoUrl'] ?? '',
        'thumbnailUrl': draft['thumbnailUrl'] ?? '',
        'whatsapp': draft['sellerWhatsapp'] ?? draft['whatsappPhone'] ?? '',
        'auteurId': uid,
        'auteurUsername': draft['username'] ?? '',
        'auteurAvatarUrl': draft['avatarUrl'] ?? '',
        'sellerName': (draft['username'] ?? '').toString().trim().isEmpty
            ? 'Boutique locale'
            : '@${(draft['username'] ?? '').toString().trim()}',
        'isBoosted': false,
        'boostExpiryDate': null,
        'statut': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    batch.delete(draftDoc.reference);
    batch.update(_db.collection('users').doc(uid), {
      'videosCount': FieldValue.increment(1),
    });
    await batch.commit();
  }

  Future<void> updateDraft({
    required String draftId,
    required String description,
    required String category,
    required bool isProductVideo,
    required String whatsappPhone,
    required String whatsappMessage,
    required String ctaLabel,
    String announcementTitle = '',
    int announcementPrice = 0,
    String announcementCity = '',
    String announcementDistrict = '',
    String sellerWhatsapp = '',
  }) async {
    await _db.collection('drafts').doc(draftId).update({
      'description': description.trim(),
      'category': category,
      'isProductVideo': isProductVideo,
      'whatsappPhone': whatsappPhone.trim(),
      'whatsappMessage': whatsappMessage.trim(),
      'ctaLabel': ctaLabel.trim().isEmpty ? 'Acheter sur WhatsApp' : ctaLabel.trim(),
      'announcementTitle': announcementTitle.trim(),
      'announcementPrice': announcementPrice,
      'announcementCity': announcementCity.trim(),
      'announcementDistrict': announcementDistrict.trim(),
      'sellerWhatsapp': sellerWhatsapp.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteDraft(String draftId) async {
    final draftRef = _db.collection('drafts').doc(draftId);
    final draftDoc = await draftRef.get();
    final data = draftDoc.data() ?? {};
    await draftRef.delete();
    await _deleteCloudinaryVideoAsset(data);
  }

  Future<void> repostVideo(VideoModel video) async {
    final user = _requireUser();
    final userDoc = await _db.collection('users').doc(user.uid).get();
    final userData = userDoc.data() ??
        {
          'username': user.email?.split('@').first ?? 'user',
          'avatarUrl': '',
        };

    final batch = _db.batch();
    final repostRef = _db.collection('videos').doc();
    batch.set(repostRef, {
      'uid': user.uid,
      'username': userData['username'] ?? '',
      'avatarUrl': userData['avatarUrl'] ?? '',
      'videoUrl': video.videoUrl,
      'thumbnailUrl': video.thumbnailUrl,
      'description': video.description,
      'category': video.category,
      'likesCount': 0,
      'commentsCount': 0,
      'sharesCount': 0,
      'repostsCount': 0,
      'viewsCount': 0,
      'isActive': true,
      'isRepost': true,
      'isMonetizationEligible': video.uid == user.uid,
      'isProductVideo': video.isProductVideo,
      'whatsappPhone': video.whatsappPhone,
      'whatsappMessage': video.whatsappMessage,
      'ctaLabel': video.ctaLabel,
      'cloudinaryPublicId': video.cloudinaryPublicId,
      'cloudinaryResourceType': video.cloudinaryResourceType,
      'normalVideoUrl': video.normalVideoUrl ?? video.videoUrl,
      'lowVideoUrl': video.lowVideoUrl,
      'highVideoUrl': video.highVideoUrl,
      'isAnnouncement': video.isAnnouncement,
      'announcementTitle': video.announcementTitle,
      'announcementPrice': video.announcementPrice,
      'announcementCity': video.announcementCity,
      'announcementDistrict': video.announcementDistrict,
      'sellerWhatsapp': video.sellerWhatsapp,
      'languageCode': video.languageCode,
      'languageExpression': video.languageExpression,
      'originalVideoId': video.id,
      'originalOwnerUid': video.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('users').doc(user.uid), {
      'videosCount': FieldValue.increment(1),
    });
    batch.update(_db.collection('videos').doc(video.id), {
      'repostsCount': FieldValue.increment(1),
    });
    await batch.commit();
  }

  Future<void> deleteVideoAsAdmin(String videoId) async {
    final videoRef = _db.collection('videos').doc(videoId);
    final videoDoc = await videoRef.get();
    if (!videoDoc.exists) return;

    final data = videoDoc.data() ?? {};
    final ownerUid = (data['uid'] ?? '').toString();

    await _deleteVideoSubcollections(videoRef);

    final batch = _db.batch();
    batch.delete(videoRef);
    batch.delete(_db.collection('annonces').doc(videoId));
    if (ownerUid.isNotEmpty) {
      batch.update(_db.collection('users').doc(ownerUid), {
        'videosCount': FieldValue.increment(-1),
      });
    }
    await batch.commit();
    await _deleteCloudinaryVideoAsset(data);
  }

  Future<void> _deleteVideoSubcollections(
    DocumentReference<Map<String, dynamic>> videoRef,
  ) async {
    await _deleteCollectionInBatches(videoRef.collection('likes'));
    await _deleteCollectionInBatches(videoRef.collection('views'));

    final commentsRef = videoRef.collection('comments');
    final comments = await commentsRef.get();
    for (final comment in comments.docs) {
      await _deleteCollectionInBatches(comment.reference.collection('likes'));
      await comment.reference.delete();
    }
  }

  Future<void> _deleteCollectionInBatches(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snapshot = await collection.limit(100).get();
      if (snapshot.docs.isEmpty) return;

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Future<void> _deleteCloudinaryVideoAsset(Map<String, dynamic> data) async {
    final publicId = (data['cloudinaryPublicId'] ?? '').toString();
    final resourceType = (data['cloudinaryResourceType'] ?? 'video').toString();
    if (publicId.isEmpty) return;

    final publishedRefs = await _db
        .collection('videos')
        .where('cloudinaryPublicId', isEqualTo: publicId)
        .limit(1)
        .get();
    if (publishedRefs.docs.isNotEmpty) return;

    final draftRefs = await _db
        .collection('drafts')
        .where('cloudinaryPublicId', isEqualTo: publicId)
        .limit(1)
        .get();
    if (draftRefs.docs.isNotEmpty) return;

    await _cloudinaryCleanupService.deleteAsset(
      publicId: publicId,
      resourceType: resourceType,
    );
  }
}

final uploadRepositoryProvider = Provider((ref) => UploadRepository());
