import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/auth_provider.dart';
import '../../../../core/providers/playback_settings_provider.dart';
import '../../../../core/services/video_preload_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../upload/data/upload_repository.dart';
import '../../data/feed_repository.dart';
import '../../data/video_model.dart';
import 'comment_sheet.dart';

class VideoPlayerItem extends ConsumerStatefulWidget {
  final VideoModel video;
  final bool isActive;
  final bool shouldWarmNextVideo;
  final VideoModel? nextVideoToWarm;
  final VoidCallback? onAdvanceToNext;

  const VideoPlayerItem({
    super.key,
    required this.video,
    required this.isActive,
    this.shouldWarmNextVideo = false,
    this.nextVideoToWarm,
    this.onAdvanceToNext,
  });

  @override
  ConsumerState<VideoPlayerItem> createState() => _VideoPlayerItemState();
}

class _VideoPlayerItemState extends ConsumerState<VideoPlayerItem> {
  static bool _webAudioUnlocked = false;
  static bool _webNeedsAudioGesture = false;
  static bool _globalSoundEnabled = true;

  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _showControls = false;
  bool _viewRegistered = false;
  bool _isMuted = !_globalSoundEnabled;
  bool _showLanguageBadge = false;
  bool _followBusy = false;
  bool? _likedOverride;
  int? _likesCountOverride;
  bool? _followingOverride;

  @override
  void initState() {
    super.initState();
    _syncGlobalSoundPreference();
    if (widget.isActive) {
      _initVideo();
    }
    _warmNextVideoIfNeeded();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncGlobalSoundPreference();

    if (oldWidget.video.id != widget.video.id) {
      _likedOverride = null;
      _likesCountOverride = null;
      _followingOverride = null;
      _followBusy = false;
    }

    if (oldWidget.video.likesCount != widget.video.likesCount) {
      _likesCountOverride = null;
    }

    if (widget.isActive && !_initialized) {
      _initVideo();
    }

    if (widget.isActive && _controller?.value.isInitialized == true) {
      _applyVolume();
      _playVideo();
      _registerViewOnce();
    }

    if (!widget.isActive && _controller?.value.isInitialized == true) {
      _controller?.pause();
    }

    if (oldWidget.nextVideoToWarm?.id != widget.nextVideoToWarm?.id ||
        oldWidget.shouldWarmNextVideo != widget.shouldWarmNextVideo) {
      _warmNextVideoIfNeeded();
    }
  }

  void _syncGlobalSoundPreference() {
    final shouldBeMuted = !_globalSoundEnabled;
    if (_isMuted == shouldBeMuted) return;

    _isMuted = shouldBeMuted;
  }

  Future<void> _initVideo() async {
    if (_controller != null) return;

    final videoUrl = _resolveVideoUrl();
    final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
    _controller = controller;

    await controller.initialize();
    await controller.setLooping(true);
    await _applyVolume();
    if (widget.isActive) {
      await _playVideo();
      _registerViewOnce();
    }
    controller.addListener(_onVideoStateChanged);
    if (mounted) {
      setState(() => _initialized = true);
    }
  }

  void _onVideoStateChanged() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    if (value.duration > Duration.zero &&
        value.position >= value.duration &&
        !value.isPlaying &&
        widget.isActive) {
      Future.delayed(const Duration(seconds: 5), () {
        if (!mounted || !widget.isActive) return;
        final latest = _controller?.value;
        if (latest != null &&
            latest.duration > Duration.zero &&
            latest.position >= latest.duration &&
            !latest.isPlaying) {
          widget.onAdvanceToNext?.call();
        }
      });
    }
  }

  void _registerViewOnce() {
    if (_viewRegistered) return;
    _viewRegistered = true;
    ref.read(feedRepositoryProvider).registerView(widget.video.id);
  }

  void _warmNextVideoIfNeeded() {
    if (!widget.shouldWarmNextVideo || widget.nextVideoToWarm == null) {
      return;
    }

    VideoPreloadService.warmUpNextVideo(
      _resolveVideoUrl(widget.nextVideoToWarm!),
    );
  }

  String _resolveVideoUrl([VideoModel? candidate]) {
    final video = candidate ?? widget.video;
    final settings = ref.read(playbackSettingsProvider);

    if (settings.isEcoDataEnabled &&
        (video.lowVideoUrl ?? '').trim().isNotEmpty) {
      return video.lowVideoUrl!.trim();
    }

    if (settings.defaultQuality == VideoQualityPreference.dataSaver &&
        (video.lowVideoUrl ?? '').trim().isNotEmpty) {
      return video.lowVideoUrl!.trim();
    }

    if (settings.defaultQuality == VideoQualityPreference.high &&
        (video.highVideoUrl ?? '').trim().isNotEmpty) {
      return video.highVideoUrl!.trim();
    }

    if ((video.normalVideoUrl ?? '').trim().isNotEmpty) {
      return video.normalVideoUrl!.trim();
    }

    if ((video.highVideoUrl ?? '').trim().isNotEmpty) {
      return video.highVideoUrl!.trim();
    }

    if ((video.lowVideoUrl ?? '').trim().isNotEmpty) {
      return video.lowVideoUrl!.trim();
    }

    return video.videoUrl;
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoStateChanged);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _applyVolume() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.setVolume(_isMuted ? 0 : 1);
  }

  Future<void> _playVideo() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    try {
      await controller.play();
      if (kIsWeb && !_isMuted) {
        _webAudioUnlocked = true;
        _webNeedsAudioGesture = false;
      }
    } catch (_) {
      if (!kIsWeb || _isMuted) return;

      // Browsers often block autoplay with sound until a user gesture.
      setState(() => _isMuted = true);
      _globalSoundEnabled = false;
      _webNeedsAudioGesture = true;
      await _applyVolume();
      await controller.play();
    }
  }

  Future<void> _enableSoundFromGesture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() => _isMuted = false);
    _webAudioUnlocked = true;
    _webNeedsAudioGesture = false;
    _globalSoundEnabled = true;
    await _applyVolume();
    await controller.play();
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (kIsWeb && _isMuted && _webNeedsAudioGesture) {
      _enableSoundFromGesture();
      return;
    }

    setState(() => _showControls = true);
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      _playVideo();
    }
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return n.toString();
  }

  Future<void> _sendGift() async {
    try {
      await ref.read(feedRepositoryProvider).sendGift(
            videoId: widget.video.id,
            receiverUid: widget.video.uid,
            receiverUsername: widget.video.username,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppConstants.coinsPerGift} coins envoyes a @${widget.video.username}',
          ),
          backgroundColor: AppTheme.secondary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  Future<void> _openShareSheet() async {
    final description = widget.video.description.trim();
    final shareText = description.isEmpty
        ? 'Regarde cette video sur BVibe : ${widget.video.videoUrl}'
        : '$description\n\n${widget.video.videoUrl}';
    final encodedText = Uri.encodeComponent(shareText);
    final encodedUrl = Uri.encodeComponent(widget.video.videoUrl);

    Future<void> launchExternal(String rawUrl) async {
      final uri = Uri.parse(rawUrl);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('Partage impossible');
      }
    }

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF151515),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Partager la video',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _ShareOption(
                    icon: Icons.chat_bubble_outline,
                    label: 'WhatsApp',
                    onTap: () async {
                      Navigator.pop(context);
                      await launchExternal('https://wa.me/?text=$encodedText');
                    },
                  ),
                  _ShareOption(
                    icon: Icons.send_outlined,
                    label: 'Telegram',
                    onTap: () async {
                      Navigator.pop(context);
                      await launchExternal('https://t.me/share/url?url=$encodedUrl&text=$encodedText');
                    },
                  ),
                  _ShareOption(
                    icon: Icons.facebook,
                    label: 'Facebook',
                    onTap: () async {
                      Navigator.pop(context);
                      await launchExternal('https://www.facebook.com/sharer/sharer.php?u=$encodedUrl');
                    },
                  ),
                  _ShareOption(
                    icon: Icons.link_outlined,
                    label: 'Copier le lien',
                    onTap: () async {
                      await Clipboard.setData(
                        ClipboardData(text: widget.video.videoUrl),
                      );
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Lien copie')),
                      );
                    },
                  ),
                  _ShareOption(
                    icon: Icons.more_horiz,
                    label: 'Plus',
                    onTap: () async {
                      Navigator.pop(context);
                      await Share.share(shareText);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(currentUserProvider)?.uid;
    final liveVideo = ref.watch(liveVideoProvider(widget.video.id));
    final resolvedVideo = liveVideo.valueOrNull ?? widget.video;
    final isLiked = ref.watch(videoIsLikedProvider(widget.video.id));
    final likeCache = ref.watch(likedVideosCacheProvider);
    final hasCommented = ref.watch(videoHasCommentedProvider(widget.video.id));
    final followingCache = ref.watch(followingCacheProvider);
    final isFollowing = ref.watch(videoCreatorFollowedProvider(resolvedVideo.uid));
    final isFollowedBy = ref.watch(
      videoCreatorFollowedByProvider(resolvedVideo.uid),
    );
    final isMine = currentUid == resolvedVideo.uid;
    final showFollowButton = !isMine;
    final cachedLiked = likeCache[widget.video.id];
    final effectiveIsLiked =
        _likedOverride ?? cachedLiked ?? (isLiked.valueOrNull ?? false);
    final effectiveLikesCount = _likesCountOverride ?? resolvedVideo.likesCount;
    final likeStateSettled = _likedOverride != null &&
        _likesCountOverride != null &&
        _likedOverride == (isLiked.valueOrNull ?? false) &&
        _likesCountOverride == resolvedVideo.likesCount;
    final cachedFollowing = followingCache[resolvedVideo.uid];
    final effectiveIsFollowing =
        _followingOverride ??
        cachedFollowing ??
        (isFollowing.valueOrNull ?? false);
    final relationshipLabel = effectiveIsFollowing
        ? 'Abonne'
        : ((isFollowedBy.valueOrNull ?? false) ? 'Suivre en retour' : 'Suivre');
    final username = resolvedVideo.username.trim();
    final avatarInitial = username.isEmpty ? '?' : username[0].toUpperCase();

    final liveLikedValue = isLiked.valueOrNull;
    if (liveLikedValue != null && cachedLiked != liveLikedValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(likedVideosCacheProvider.notifier)
            .setLikeState(widget.video.id, liveLikedValue);
      });
    }

    final liveFollowingValue = isFollowing.valueOrNull;
    if (liveFollowingValue != null && cachedFollowing != liveFollowingValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(followingCacheProvider.notifier)
            .setFollowingState(resolvedVideo.uid, liveFollowingValue);
      });
    }

    if (likeStateSettled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _likedOverride = null;
          _likesCountOverride = null;
        });
      });
    }

    if (widget.isActive &&
        resolvedVideo.languageCode.isNotEmpty &&
        !_showLanguageBadge) {
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && widget.isActive) {
          setState(() => _showLanguageBadge = true);
        }
      });
      Future.delayed(const Duration(milliseconds: 4200), () {
        if (mounted) {
          setState(() => _showLanguageBadge = false);
        }
      });
    }

    return GestureDetector(
      onTap: _togglePlay,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _initialized
              ? FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _controller!.value.size.width,
                    height: _controller!.value.size.height,
                    child: VideoPlayer(_controller!),
                  ),
                )
              : Container(
                  color: Colors.black,
                  child: const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 320,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
          ),
          if (_showControls)
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Icon(
                  _controller?.value.isPlaying == true
                      ? Icons.pause
                      : Icons.play_arrow,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
          if (_controller?.value.isBuffering == true)
            const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
          Positioned(
            left: 12,
            top: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (resolvedVideo.isAnnouncement)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF4F5E),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Annonce quartier',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (_showLanguageBadge && resolvedVideo.languageCode.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      '${resolvedVideo.languageCode.toUpperCase()} · ${resolvedVideo.languageExpression}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            right: 12,
            bottom: 110,
            child: Column(
              children: [
                _ActionBtn(
                  icon: effectiveIsLiked
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: effectiveIsLiked
                      ? AppTheme.primary
                      : Colors.white,
                  label: _formatCount(effectiveLikesCount),
                  onTap: () async {
                    if (!requireSignedIn(
                      context,
                      message: 'Connecte-toi pour aimer une video.',
                    )) {
                      return;
                    }
                    final previousLiked = effectiveIsLiked;
                    final previousLikesCount = effectiveLikesCount;
                    final nextLiked = !previousLiked;
                    final nextLikesCount = nextLiked
                        ? previousLikesCount + 1
                        : (previousLikesCount > 0 ? previousLikesCount - 1 : 0);

                    setState(() {
                      _likedOverride = nextLiked;
                      _likesCountOverride = nextLikesCount;
                    });
                    ref
                        .read(likedVideosCacheProvider.notifier)
                        .setLikeState(widget.video.id, nextLiked);

                    try {
                      await ref
                          .read(feedRepositoryProvider)
                          .toggleLike(widget.video.id);
                    } catch (_) {
                      if (!mounted) return;
                      setState(() {
                        _likedOverride = previousLiked;
                        _likesCountOverride = previousLikesCount;
                      });
                      ref
                          .read(likedVideosCacheProvider.notifier)
                          .setLikeState(widget.video.id, previousLiked);
                    }
                  },
                ),
                const SizedBox(height: 20),
                _ActionBtn(
                  icon: Icons.chat_bubble_outline,
                  label: _formatCount(resolvedVideo.commentsCount),
                  color: (hasCommented.valueOrNull ?? false)
                      ? AppTheme.primary
                      : Colors.white,
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => CommentSheet(videoId: widget.video.id),
                  ),
                ),
                const SizedBox(height: 20),
                _ActionBtn(
                  icon: Icons.share_outlined,
                  label: _formatCount(resolvedVideo.sharesCount),
                  onTap: () async {
                    await ref
                        .read(feedRepositoryProvider)
                        .registerShare(widget.video.id);
                    await _openShareSheet();
                  },
                ),
                const SizedBox(height: 20),
                _ActionBtn(
                  icon: Icons.repeat,
                  label: _formatCount(resolvedVideo.repostsCount),
                  onTap: isMine
                      ? null
                      : () async {
                          if (!requireSignedIn(
                            context,
                            message: 'Connecte-toi pour republier une video.',
                          )) {
                            return;
                          }
                          await ref
                              .read(uploadRepositoryProvider)
                              .repostVideo(resolvedVideo);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Video republiee'),
                              backgroundColor: AppTheme.secondary,
                            ),
                          );
                        },
                ),
                const SizedBox(height: 20),
                _ActionBtn(
                  icon: Icons.monetization_on_outlined,
                  label: isMine
                      ? 'Mes gains'
                      : '${AppConstants.coinsPerGift} coins',
                  color: AppTheme.gold,
                  onTap: isMine
                      ? null
                      : () {
                          if (!requireSignedIn(
                            context,
                            message: 'Connecte-toi pour envoyer un cadeau.',
                          )) {
                            return;
                          }
                          _sendGift();
                        },
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 84,
            bottom: 84,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => context.go('/profile/${resolvedVideo.uid}'),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppTheme.primary,
                            backgroundImage: resolvedVideo.avatarUrl.isNotEmpty
                                ? NetworkImage(resolvedVideo.avatarUrl)
                                : null,
                            child: resolvedVideo.avatarUrl.isEmpty
                                ? Text(
                                    avatarInitial,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '@${username.isEmpty ? 'utilisateur' : username}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (showFollowButton && !effectiveIsFollowing)
                      GestureDetector(
                        onTap: _followBusy
                            ? null
                            : () async {
                          if (!requireSignedIn(
                            context,
                            message: 'Connecte-toi pour suivre ce createur.',
                          )) {
                            return;
                           }
                           setState(() => _followBusy = true);
                           final previousFollowing = effectiveIsFollowing;
                           try {
                             setState(() => _followingOverride = true);
                             ref
                                 .read(followingCacheProvider.notifier)
                                 .setFollowingState(resolvedVideo.uid, true);
                             await ref
                                 .read(profileRepositoryProvider)
                                 .toggleFollow(resolvedVideo.uid);
                           } catch (error) {
                              if (!mounted) return;
                              setState(
                                () => _followingOverride = previousFollowing,
                              );
                              ref
                                  .read(followingCacheProvider.notifier)
                                  .setFollowingState(
                                    resolvedVideo.uid,
                                    previousFollowing,
                                  );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                content: Text('Suivi impossible: $error'),
                                backgroundColor: AppTheme.error,
                              ),
                            );
                          } finally {
                            if (mounted) {
                              setState(() => _followBusy = false);
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: effectiveIsFollowing
                                ? Colors.white12
                                : AppTheme.primary,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: effectiveIsFollowing
                                  ? Colors.white24
                                  : AppTheme.primary,
                            ),
                          ),
                          child: Text(
                            _followBusy ? '...' : relationshipLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (resolvedVideo.isRepost)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Contenu republie',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ),
                Text(
                  resolvedVideo.isAnnouncement &&
                          resolvedVideo.announcementTitle.trim().isNotEmpty
                      ? '${resolvedVideo.announcementTitle}\n${resolvedVideo.description}'
                      : resolvedVideo.description,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (resolvedVideo.isProductVideo &&
                    resolvedVideo.whatsappPhone.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: () => launchWhatsApp(
                        phone: resolvedVideo.whatsappPhone,
                        message: resolvedVideo.whatsappMessage.isEmpty
                            ? 'Bonjour, je viens de voir votre video sur BVibe.'
                            : resolvedVideo.whatsappMessage,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: Text(
                        resolvedVideo.ctaLabel,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    '#${resolvedVideo.category}',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: _initialized
                ? VideoProgressIndicator(
                    _controller!,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: AppTheme.primary,
                      bufferedColor: Colors.white24,
                      backgroundColor: Colors.transparent,
                    ),
                  )
                : const SizedBox(),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _ActionBtn({
    required this.icon,
    required this.label,
    this.color = Colors.white,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShareOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        width: 96,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
