import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../data/feed_repository.dart';
import '../../data/video_model.dart';
import '../widgets/video_player_item.dart';

final feedShuffleSeedProvider = StateProvider<int>((ref) {
  return DateTime.now().millisecondsSinceEpoch;
});

final feedProvider = StreamProvider<List<VideoModel>>((ref) {
  final shuffleSeed = ref.watch(feedShuffleSeedProvider);
  return ref.read(feedRepositoryProvider).getFeedStream(
        shuffleSeed: shuffleSeed,
      );
});

class FeedPage extends ConsumerStatefulWidget {
  const FeedPage({super.key});

  @override
  ConsumerState<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends ConsumerState<FeedPage> {
  final _pageController = PageController();
  int _currentIndex = 0;
  bool _refreshingFeed = false;
  double _pullDistance = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_shuffleFeed);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openSearch() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111111),
      builder: (_) => const _SearchSheet(),
    );
  }

  Future<void> _refreshFeed() async {
    if (_refreshingFeed) return;
    setState(() {
      _refreshingFeed = true;
      _currentIndex = 0;
    });
    _shuffleFeed();
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
    if (mounted) {
      setState(() => _refreshingFeed = false);
    }
  }

  void _shuffleFeed() {
    ref.read(feedShuffleSeedProvider.notifier).state =
        DateTime.now().microsecondsSinceEpoch;
  }

  Widget _withPullRefresh(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (details) {
        if (_currentIndex != 0 || details.delta.dy <= 0) return;
        _pullDistance += details.delta.dy;
      },
      onVerticalDragEnd: (_) {
        final shouldRefresh = _currentIndex == 0 && _pullDistance > 70;
        _pullDistance = 0;
        if (shouldRefresh) {
          _refreshFeed();
        }
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(feedProvider);
    final adsAsync = ref.watch(activeAdsProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: RichText(
          text: const TextSpan(
            children: [
              TextSpan(
                text: 'B',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              TextSpan(
                text: 'vibe',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            onPressed: _openSearch,
          ),
        ],
      ),
      body: feedAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
        error: (e, _) => Center(
          child: Text(
            'Erreur : $e',
            style: const TextStyle(color: Colors.white),
          ),
        ),
        data: (videos) {
          if (videos.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(':(', style: TextStyle(fontSize: 64)),
                  SizedBox(height: 12),
                  Text(
                    'Aucune vidéo pour le moment',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
            );
          }

          return adsAsync.when(
            loading: () => _withPullRefresh(
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount: videos.length,
                onPageChanged: (value) => setState(() => _currentIndex = value),
                itemBuilder: (context, index) => VideoPlayerItem(
                  video: videos[index],
                  isActive: index == _currentIndex,
                  onAdvanceToNext: () => _goToNext(index, videos.length),
                ),
              ),
            ),
            error: (_, __) => _withPullRefresh(
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount: videos.length,
                onPageChanged: (value) => setState(() => _currentIndex = value),
                itemBuilder: (context, index) => VideoPlayerItem(
                  video: videos[index],
                  isActive: index == _currentIndex,
                  onAdvanceToNext: () => _goToNext(index, videos.length),
                ),
              ),
            ),
            data: (ads) {
              final items = _buildFeedItems(videos, ads);
              return _withPullRefresh(
                RefreshIndicator(
                  color: AppTheme.primary,
                  backgroundColor: Colors.black87,
                  notificationPredicate: (notification) {
                    return notification.metrics.axis == Axis.vertical &&
                        notification.depth == 0;
                  },
                  onRefresh: _refreshFeed,
                  child: PageView.builder(
                    controller: _pageController,
                    scrollDirection: Axis.vertical,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    onPageChanged: (value) =>
                        setState(() => _currentIndex = value),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      if (item['type'] == 'ad') {
                        return _SponsoredCard(
                            data: item['data'] as Map<String, dynamic>);
                      }
                      return VideoPlayerItem(
                        video: item['data'] as VideoModel,
                        isActive: index == _currentIndex,
                        shouldWarmNextVideo: index == _currentIndex,
                        nextVideoToWarm:
                            _findNextVideo(items, startIndex: index + 1),
                        onAdvanceToNext: () => _goToNext(index, items.length),
                      );
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<Map<String, Object>> _buildFeedItems(
    List<VideoModel> videos,
    List<Map<String, dynamic>> ads,
  ) {
    if (ads.isEmpty) {
      return videos.map((video) => {'type': 'video', 'data': video}).toList();
    }

    final items = <Map<String, Object>>[];
    var adIndex = 0;
    for (var i = 0; i < videos.length; i++) {
      items.add({'type': 'video', 'data': videos[i]});
      final shouldInsertAd = (i + 1) % 4 == 0;
      if (shouldInsertAd && adIndex < ads.length) {
        items.add({'type': 'ad', 'data': ads[adIndex]});
        adIndex++;
      }
    }
    return items;
  }

  VideoModel? _findNextVideo(
    List<Map<String, Object>> items, {
    required int startIndex,
  }) {
    for (var index = startIndex; index < items.length; index++) {
      final item = items[index];
      if (item['type'] == 'video') {
        return item['data'] as VideoModel;
      }
    }
    return null;
  }

  void _goToNext(int index, int total) {
    if (!_pageController.hasClients) return;
    if (index >= total - 1) return;
    _pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }
}

class _SponsoredCard extends StatelessWidget {
  final Map<String, dynamic> data;

  const _SponsoredCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final imageUrl = (data['imageUrl'] ?? '').toString();
    final phone = (data['whatsappPhone'] ?? '').toString();
    final message = (data['whatsappMessage'] ??
            'Bonjour, je viens de voir votre annonce sur BVibe.')
        .toString();
    final ctaLabel = (data['ctaLabel'] ?? 'Contacter sur WhatsApp').toString();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF241004), Color(0xFF090909)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: AppTheme.gold.withValues(alpha: 0.35)),
                ),
                child: const Text(
                  'Annonce locale',
                  style: TextStyle(
                    color: AppTheme.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: imageUrl.isNotEmpty
                      ? Image.network(imageUrl,
                          fit: BoxFit.cover, width: double.infinity)
                      : Container(
                          color: AppTheme.surface,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.storefront_outlined,
                            size: 72,
                            color: Colors.white38,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                (data['title'] ?? 'Promotion').toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                (data['description'] ?? '').toString(),
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: phone.isEmpty
                          ? null
                          : () =>
                              launchWhatsApp(phone: phone, message: message),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: Text(ctaLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchSheet extends StatefulWidget {
  const _SearchSheet();

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 16),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              style: const TextStyle(color: Colors.white),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Rechercher un utilisateur ou une vidéo...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF1B1B1B),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (_query.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    'Recherche des profils et des publications',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
              ),
            if (_query.isNotEmpty) ...[
              const Text(
                'Utilisateurs',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .orderBy('username')
                      .startAt([_query])
                      .endAt(['$_query\uf8ff'])
                      .limit(12)
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return ListView(
                      children: [
                        for (final doc in docs)
                          ListTile(
                            onTap: () {
                              Navigator.pop(context);
                              context.go('/profile/${doc.id}');
                            },
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.primary,
                              backgroundImage: (doc.data()['avatarUrl'] ?? '')
                                      .toString()
                                      .isNotEmpty
                                  ? NetworkImage(doc.data()['avatarUrl'])
                                  : null,
                            ),
                            title: Text(
                              '@${doc.data()['username'] ?? ''}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            subtitle: Text(
                              doc.data()['bio'] ?? '',
                              style: const TextStyle(color: Colors.white54),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        const SizedBox(height: 16),
                        const Text(
                          'Vidéos',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance
                              .collection('videos')
                              .where('isActive', isEqualTo: true)
                              .orderBy('createdAt', descending: true)
                              .limit(25)
                              .snapshots(),
                          builder: (context, videoSnap) {
                            final videoDocs =
                                (videoSnap.data?.docs ?? []).where((doc) {
                              final data = doc.data();
                              final haystack =
                                  '${data['username'] ?? ''} ${data['description'] ?? ''} ${data['category'] ?? ''}'
                                      .toLowerCase();
                              return haystack.contains(_query);
                            }).toList();

                            if (videoDocs.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Text(
                                  'Aucun résultat vidéo',
                                  style: TextStyle(color: Colors.white38),
                                ),
                              );
                            }

                            return Column(
                              children: videoDocs.map((doc) {
                                final data = doc.data();
                                return ListTile(
                                  onTap: () => Navigator.pop(context),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: (data['thumbnailUrl'] ?? '')
                                            .toString()
                                            .isNotEmpty
                                        ? Image.network(
                                            data['thumbnailUrl'],
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(
                                            width: 52,
                                            height: 52,
                                            color: Colors.white10,
                                          ),
                                  ),
                                  title: Text(
                                    '@${data['username'] ?? ''}',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    data['description'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        const TextStyle(color: Colors.white54),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
