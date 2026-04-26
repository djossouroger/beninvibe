import 'package:cloud_firestore/cloud_firestore.dart';

class VideoModel {
  final String id;
  final String uid;
  final String username;
  final String avatarUrl;
  final String videoUrl;
  final String thumbnailUrl;
  final String description;
  final String category;
  final int likesCount;
  final int commentsCount;
  final int sharesCount;
  final int repostsCount;
  final int viewsCount;
  final bool isActive;
  final bool isRepost;
  final bool isMonetizationEligible;
  final bool isProductVideo;
  final String whatsappPhone;
  final String whatsappMessage;
  final String ctaLabel;
  final String cloudinaryPublicId;
  final String cloudinaryResourceType;
  final String? normalVideoUrl;
  final String? lowVideoUrl;
  final String? highVideoUrl;
  final String? originalVideoId;
  final String? originalOwnerUid;
  final bool isAnnouncement;
  final String announcementTitle;
  final int announcementPrice;
  final String announcementCity;
  final String announcementDistrict;
  final String sellerWhatsapp;
  final String languageCode;
  final String languageExpression;
  final DateTime createdAt;

  const VideoModel({
    required this.id,
    required this.uid,
    required this.username,
    required this.avatarUrl,
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.description,
    required this.category,
    required this.likesCount,
    required this.commentsCount,
    required this.sharesCount,
    required this.repostsCount,
    required this.viewsCount,
    required this.isActive,
    required this.isRepost,
    required this.isMonetizationEligible,
    required this.isProductVideo,
    required this.whatsappPhone,
    required this.whatsappMessage,
    required this.ctaLabel,
    required this.cloudinaryPublicId,
    required this.cloudinaryResourceType,
    this.normalVideoUrl,
    this.lowVideoUrl,
    this.highVideoUrl,
    this.originalVideoId,
    this.originalOwnerUid,
    required this.isAnnouncement,
    required this.announcementTitle,
    required this.announcementPrice,
    required this.announcementCity,
    required this.announcementDistrict,
    required this.sellerWhatsapp,
    required this.languageCode,
    required this.languageExpression,
    required this.createdAt,
  });

  factory VideoModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VideoModel(
      id: doc.id,
      uid: data['uid'] ?? '',
      username: data['username'] ?? '',
      avatarUrl: data['avatarUrl'] ?? '',
      videoUrl: data['videoUrl'] ?? '',
      thumbnailUrl: data['thumbnailUrl'] ?? '',
      description: data['description'] ?? '',
      category: data['category'] ?? 'Autre',
      likesCount: data['likesCount'] ?? 0,
      commentsCount: data['commentsCount'] ?? 0,
      sharesCount: data['sharesCount'] ?? 0,
      repostsCount: data['repostsCount'] ?? 0,
      viewsCount: data['viewsCount'] ?? 0,
      isActive: data['isActive'] ?? true,
      isRepost: data['isRepost'] ?? false,
      isMonetizationEligible: data['isMonetizationEligible'] ?? true,
      isProductVideo: data['isProductVideo'] ?? false,
      whatsappPhone: data['whatsappPhone'] ?? '',
      whatsappMessage: data['whatsappMessage'] ?? '',
      ctaLabel: data['ctaLabel'] ?? 'Acheter sur WhatsApp',
      cloudinaryPublicId: data['cloudinaryPublicId'] ?? '',
      cloudinaryResourceType: data['cloudinaryResourceType'] ?? 'video',
      normalVideoUrl: data['normalVideoUrl'] as String?,
      lowVideoUrl: data['lowVideoUrl'] as String?,
      highVideoUrl: data['highVideoUrl'] as String?,
      originalVideoId: data['originalVideoId'] as String?,
      originalOwnerUid: data['originalOwnerUid'] as String?,
      isAnnouncement: data['isAnnouncement'] ?? false,
      announcementTitle: data['announcementTitle'] ?? '',
      announcementPrice: data['announcementPrice'] ?? 0,
      announcementCity: data['announcementCity'] ?? '',
      announcementDistrict: data['announcementDistrict'] ?? '',
      sellerWhatsapp: data['sellerWhatsapp'] ?? '',
      languageCode: data['languageCode'] ?? '',
      languageExpression: data['languageExpression'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'username': username,
        'avatarUrl': avatarUrl,
        'videoUrl': videoUrl,
        'thumbnailUrl': thumbnailUrl,
        'description': description,
        'category': category,
        'likesCount': likesCount,
        'commentsCount': commentsCount,
        'sharesCount': sharesCount,
        'repostsCount': repostsCount,
        'viewsCount': viewsCount,
        'isActive': isActive,
        'isRepost': isRepost,
        'isMonetizationEligible': isMonetizationEligible,
        'isProductVideo': isProductVideo,
        'whatsappPhone': whatsappPhone,
        'whatsappMessage': whatsappMessage,
        'ctaLabel': ctaLabel,
        'cloudinaryPublicId': cloudinaryPublicId,
        'cloudinaryResourceType': cloudinaryResourceType,
        'normalVideoUrl': normalVideoUrl ?? videoUrl,
        'lowVideoUrl': lowVideoUrl,
        'highVideoUrl': highVideoUrl,
        'originalVideoId': originalVideoId,
        'originalOwnerUid': originalOwnerUid,
        'isAnnouncement': isAnnouncement,
        'announcementTitle': announcementTitle,
        'announcementPrice': announcementPrice,
        'announcementCity': announcementCity,
        'announcementDistrict': announcementDistrict,
        'sellerWhatsapp': sellerWhatsapp,
        'languageCode': languageCode,
        'languageExpression': languageExpression,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
