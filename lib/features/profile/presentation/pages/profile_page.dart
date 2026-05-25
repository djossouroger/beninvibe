import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/providers/auth_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../feed/data/video_model.dart';
import '../../../feed/presentation/widgets/video_player_item.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../upload/data/upload_repository.dart';

class ProfilePage extends ConsumerStatefulWidget {
  final String uid;

  const ProfilePage({super.key, required this.uid});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _showDrafts = false;
  bool _busy = false;
  bool _followBusy = false;
  bool? _followingOverride;

  void _openPublishedVideosViewer({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    required int initialIndex,
  }) {
    final videos = docs.map(VideoModel.fromFirestore).toList();
    if (videos.isEmpty) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (_) => _ProfileVideosViewer(
        videos: videos,
        initialIndex: initialIndex,
      ),
    );
  }

  void _openFollowList({
    required String title,
    required CollectionReference<Map<String, dynamic>> collection,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.82,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: collection
                        .orderBy('createdAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Erreur : ${snapshot.error}',
                            style: const TextStyle(color: AppTheme.error),
                            textAlign: TextAlign.center,
                          ),
                        );
                      }

                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.primary,
                          ),
                        );
                      }

                      final docs = snapshot.data!.docs;
                      if (docs.isEmpty) {
                        return Center(
                          child: Text(
                            'Aucun élément pour le moment',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: docs.length,
                        separatorBuilder: (_, __) =>
                            const Divider(color: Colors.white10),
                        itemBuilder: (context, index) {
                          final targetUid =
                              (docs[index].data()['uid'] ?? '').toString();

                          return FutureBuilder<
                              DocumentSnapshot<Map<String, dynamic>>>(
                            future: FirebaseFirestore.instance
                                .collection('users')
                                .doc(targetUid)
                                .get(),
                            builder: (context, userSnapshot) {
                              final userData = userSnapshot.data?.data() ?? {};
                              final username = (userData['username'] ?? '')
                                  .toString()
                                  .trim();
                              final avatarUrl =
                                  (userData['avatarUrl'] ?? '').toString();
                              final bio = (userData['bio'] ?? '').toString();
                              final initial = username.isEmpty
                                  ? '?'
                                  : username[0].toUpperCase();

                              return ListTile(
                                onTap: () {
                                  Navigator.pop(context);
                                  this.context.go('/profile/$targetUid');
                                },
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppTheme.primary,
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                                  child: avatarUrl.isEmpty
                                      ? Text(
                                          initial,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : null,
                                ),
                                title: Text(
                                  "@${username.isEmpty ? 'utilisateur' : username}",
                                  style: const TextStyle(color: Colors.white),
                                ),
                                subtitle: bio.isEmpty
                                    ? const Text(
                                        'Profil BVibe',
                                        style: TextStyle(color: Colors.white54),
                                      )
                                    : Text(
                                        bio,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white54,
                                        ),
                                      ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signOut();
      if (!mounted) return;
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Déconnexion impossible : $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAvatarActions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.white),
              title: const Text('Choisir une photo'),
              onTap: () => Navigator.pop(context, 'pick'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppTheme.error),
              title: const Text('Supprimer la photo'),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );

    if (choice == null) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (choice == 'pick') {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          imageQuality: 80,
          maxWidth: 1080,
        );
        if (image == null) return;
        final currentData = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.uid)
            .get();
        final data = currentData.data() ?? {};
        await repo.replaceAvatar(
          username: (data['username'] ?? '').toString(),
          bio: (data['bio'] ?? '').toString(),
          phone: (data['phone'] ?? '').toString(),
          imageFile: image,
        );
      }

      if (choice == 'remove') {
        await repo.removeAvatar();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Photo de profil impossible : $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showVideoActions({
    required String id,
    required Map<String, dynamic> data,
    required bool isDraft,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: Colors.white),
              title:
                  Text(isDraft ? 'Modifier le brouillon' : 'Modifier le post'),
              onTap: () async {
                Navigator.pop(context);
                await _editVideo(id: id, data: data, isDraft: isDraft);
              },
            ),
            ListTile(
              leading: Icon(
                isDraft ? Icons.publish_outlined : Icons.inventory_2_outlined,
                color: Colors.white,
              ),
              title: Text(
                isDraft ? 'Publier maintenant' : 'Mettre en brouillon',
              ),
              onTap: () async {
                Navigator.pop(context);
                setState(() => _busy = true);
                try {
                  final repo = ref.read(uploadRepositoryProvider);
                  if (isDraft) {
                    await repo.publishDraft(id);
                  } else {
                    await repo.moveVideoToDraft(id);
                  }
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppTheme.error),
              title: Text(
                  isDraft ? 'Supprimer le brouillon' : 'Supprimer le post'),
              onTap: () async {
                Navigator.pop(context);
                setState(() => _busy = true);
                try {
                  final repo = ref.read(uploadRepositoryProvider);
                  if (isDraft) {
                    await repo.deleteDraft(id);
                  } else {
                    await repo.deleteVideo(id);
                  }
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editVideo({
    required String id,
    required Map<String, dynamic> data,
    required bool isDraft,
  }) async {
    final descCtrl = TextEditingController(text: data['description'] ?? '');
    final whatsAppCtrl =
        TextEditingController(text: data['whatsappPhone'] ?? '');
    final ctaCtrl = TextEditingController(
      text: (data['ctaLabel'] ?? 'Acheter sur WhatsApp').toString(),
    );
    final messageCtrl = TextEditingController(
      text: (data['whatsappMessage'] ?? '').toString(),
    );
    final titleCtrl = TextEditingController(
      text: (data['announcementTitle'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: (data['announcementPrice'] ?? 0).toString(),
    );
    final cityCtrl = TextEditingController(
      text: (data['announcementCity'] ?? '').toString(),
    );
    final districtCtrl = TextEditingController(
      text: (data['announcementDistrict'] ?? '').toString(),
    );
    final sellerWhatsappCtrl = TextEditingController(
      text: (data['sellerWhatsapp'] ?? '').toString(),
    );
    String category = (data['category'] ?? 'Autre').toString();
    bool isProductVideo = data['isProductVideo'] == true;
    final isAnnouncement = data['isAnnouncement'] == true;
    final categories = [
      'Humour',
      'Danse',
      'Musique',
      'Lifestyle',
      'Sport',
      'Cuisine',
      'Autre',
    ];

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(isDraft ? 'Modifier le brouillon' : 'Modifier le post'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                  items: categories
                      .map((item) => DropdownMenuItem(
                            value: item,
                            child: Text(item),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setLocalState(() => category = value);
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: isProductVideo,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bouton WhatsApp'),
                  onChanged: (value) {
                    setLocalState(() => isProductVideo = value);
                  },
                ),
                if (isProductVideo) ...[
                  TextField(
                    controller: whatsAppCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Numéro WhatsApp'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctaCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Texte du bouton'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageCtrl,
                    maxLines: 3,
                    decoration:
                        const InputDecoration(labelText: 'Message pré-rempli'),
                  ),
                ],
                if (isAnnouncement) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Titre annonce'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Prix'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: districtCtrl,
                    decoration: const InputDecoration(labelText: 'Quartier'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: sellerWhatsappCtrl,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp vendeur',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (result != true) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(uploadRepositoryProvider);
      if (isDraft) {
        await repo.updateDraft(
          draftId: id,
          description: descCtrl.text,
          category: category,
          isProductVideo: isProductVideo,
          whatsappPhone: whatsAppCtrl.text,
          whatsappMessage: messageCtrl.text,
          ctaLabel: ctaCtrl.text,
          announcementTitle: titleCtrl.text,
          announcementPrice: int.tryParse(priceCtrl.text.trim()) ?? 0,
          announcementCity: cityCtrl.text,
          announcementDistrict: districtCtrl.text,
          sellerWhatsapp: sellerWhatsappCtrl.text,
        );
      } else {
        await repo.updateVideo(
          videoId: id,
          description: descCtrl.text,
          category: category,
          isProductVideo: isProductVideo,
          whatsappPhone: whatsAppCtrl.text,
          whatsappMessage: messageCtrl.text,
          ctaLabel: ctaCtrl.text,
          announcementTitle: titleCtrl.text,
          announcementPrice: int.tryParse(priceCtrl.text.trim()) ?? 0,
          announcementCity: cityCtrl.text,
          announcementDistrict: districtCtrl.text,
          sellerWhatsapp: sellerWhatsappCtrl.text,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(currentUserProvider)?.uid;
    final isMe = currentUid == widget.uid;
    final isAdmin = ref.watch(isAdminProvider);
    final followingCache = ref.watch(followingCacheProvider);
    final followingState = ref.watch(profileIsFollowingProvider(widget.uid));
    final followedByState = ref.watch(profileIsFollowedByProvider(widget.uid));
    final showFollowButton = !isMe;
    final cachedFollowing = followingCache[widget.uid];
    final isFollowing = _followingOverride ??
        cachedFollowing ??
        (followingState.valueOrNull ?? false);
    final followsYou = followedByState.valueOrNull ?? false;
    final followStateSettled = _followingOverride != null &&
        _followingOverride == (followingState.valueOrNull ?? false);
    final relationshipLabel =
        isFollowing ? 'Abonné' : (followsYou ? 'Suivre en retour' : 'Suivre');
    final relationshipIcon =
        isFollowing ? Icons.check : Icons.person_add_alt_1_outlined;

    final liveFollowingValue = followingState.valueOrNull;
    if (liveFollowingValue != null && cachedFollowing != liveFollowingValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(followingCacheProvider.notifier)
            .setFollowingState(widget.uid, liveFollowingValue);
      });
    }

    if (followStateSettled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _followingOverride = null);
      });
    }

    return Scaffold(
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(widget.uid)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return _ProfileError(message: 'Erreur profil : ${snap.error}');
          }
          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            );
          }
          if (!snap.data!.exists || snap.data!.data() == null) {
            if (isMe && FirebaseAuth.instance.currentUser != null) {
              ref
                  .read(authRepositoryProvider)
                  .ensureUserProfile(FirebaseAuth.instance.currentUser!)
                  .catchError((_) {});
              return const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              );
            }
            return const _ProfileError(message: 'Profil introuvable');
          }

          final user = snap.data!.data()!;
          final username = (user['username'] ?? '').toString().trim();
          final avatarUrl = (user['avatarUrl'] ?? '').toString().trim();
          final bio = (user['bio'] ?? '').toString();
          final avatarInitial =
              username.isEmpty ? '?' : username[0].toUpperCase();
          final publishedStream = ref
              .read(profileRepositoryProvider)
              .publishedVideosStream(widget.uid);
          final draftsStream =
              isMe ? ref.read(profileRepositoryProvider).draftsStream() : null;
          final profileMetaPills = <Widget>[];
          if (user['isVerified'] == true) {
            profileMetaPills.add(
              const _ProfileMetaPill(
                icon: Icons.verified,
                label: '',
                color: AppTheme.primary,
              ),
            );
          }
          profileMetaPills.add(
            _ProfileMetaPill(
              icon: Icons.play_arrow_rounded,
              label: "${user['videosCount'] ?? 0} contenus",
            ),
          );
          if (showFollowButton && isFollowing) {
            profileMetaPills.add(
              const _ProfileMetaPill(
                icon: Icons.check_circle_outline,
                label: 'Abonnement',
              ),
            );
          }
          if (showFollowButton && followsYou) {
            profileMetaPills.add(
              const _ProfileMetaPill(
                icon: Icons.favorite_outline,
                label: 'Te suit déjà',
              ),
            );
          }

          final profileActionButtons = <Widget>[];
          if (isMe && isAdmin) {
            profileActionButtons.add(
              ElevatedButton.icon(
                onPressed: _busy ? null : () => context.go('/admin/videos'),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('Admin'),
              ),
            );
          }
          if (isMe) {
            profileActionButtons.add(
              ElevatedButton.icon(
                onPressed: _busy ? null : () => context.go('/wallet'),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Gains'),
              ),
            );
          }
          if (showFollowButton && !isFollowing) {
            profileActionButtons.add(
              FilledButton.icon(
                onPressed: _followBusy
                    ? null
                    : () async {
                        if (!requireSignedIn(
                          context,
                          message: 'Connecte-toi pour suivre ce profil.',
                        )) {
                          return;
                        }
                        setState(() => _followBusy = true);
                        final previousFollowing = isFollowing;
                        try {
                          setState(() => _followingOverride = true);
                          ref
                              .read(followingCacheProvider.notifier)
                              .setFollowingState(widget.uid, true);
                          await ref
                              .read(profileRepositoryProvider)
                              .toggleFollow(widget.uid);
                        } catch (error) {
                          if (!mounted) return;
                          setState(
                            () => _followingOverride = previousFollowing,
                          );
                          ref
                              .read(followingCacheProvider.notifier)
                              .setFollowingState(widget.uid, previousFollowing);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Suivi impossible : $error'),
                              backgroundColor: AppTheme.error,
                            ),
                          );
                        } finally {
                          if (mounted) {
                            setState(() => _followBusy = false);
                          }
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor:
                      isFollowing ? Colors.white12 : AppTheme.primary,
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: isFollowing ? Colors.white24 : AppTheme.primary,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                icon: Icon(
                  _followBusy ? Icons.hourglass_top : relationshipIcon,
                ),
                label: Text(
                  _followBusy ? '...' : relationshipLabel,
                ),
              ),
            );
          }

          final profileStats = <Widget>[
            _StatItem(
              value: "${user['videosCount'] ?? 0}",
              label: 'Contenus',
              onTap: () => setState(() => _showDrafts = false),
            ),
            _StatItem(
              value: "${user['followersCount'] ?? 0}",
              label: 'Abonnés',
              onTap: () => _openFollowList(
                title: 'Abonnés',
                collection: FirebaseFirestore.instance
                    .collection('users')
                    .doc(widget.uid)
                    .collection('followers'),
              ),
            ),
            _StatItem(
              value: "${user['followingCount'] ?? 0}",
              label: 'Abonnements',
              onTap: () => _openFollowList(
                title: 'Abonnements',
                collection: FirebaseFirestore.instance
                    .collection('users')
                    .doc(widget.uid)
                    .collection('following'),
              ),
            ),
          ];
          if (isMe) {
            profileStats.add(
              _StatItem(
                value: "${user['coins'] ?? 0}",
                label: 'Coins',
              ),
            );
          }

          final profileModeChips = <Widget>[
            _ModeChip(
              icon: Icons.grid_view_rounded,
              label: isMe ? 'Publiées' : 'Vidéos',
              selected: !_showDrafts,
              onTap: () => setState(() => _showDrafts = false),
            ),
          ];
          if (isMe) {
            profileModeChips.add(
              _ModeChip(
                icon: Icons.lock_outline,
                label: 'Brouillons',
                selected: _showDrafts,
                onTap: () => setState(() => _showDrafts = true),
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 360,
                pinned: true,
                backgroundColor: AppTheme.background,
                actions: [
                  if (isMe)
                    IconButton(
                      icon: const Icon(Icons.settings_outlined,
                          color: Colors.white),
                      onPressed: _busy ? null : () => context.go('/settings'),
                    ),
                  if (isMe)
                    IconButton(
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.logout, color: Colors.white),
                      onPressed: _busy ? null : _logout,
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF512000),
                          Color(0xFF241106),
                          AppTheme.background,
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: isMe && !_busy ? _showAvatarActions : null,
                              child: Stack(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppTheme.primary,
                                          AppTheme.gold
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppTheme.primary
                                              .withValues(alpha: 0.28),
                                          blurRadius: 18,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: CircleAvatar(
                                      radius: 46,
                                      backgroundColor: const Color(0xFF121212),
                                      backgroundImage: avatarUrl.isNotEmpty
                                          ? NetworkImage(avatarUrl)
                                          : null,
                                      child: avatarUrl.isEmpty
                                          ? Text(
                                              avatarInitial,
                                              style: const TextStyle(
                                                fontSize: 32,
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            )
                                          : null,
                                    ),
                                  ),
                                  if (isMe)
                                    Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: Colors.black,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              "@${username.isEmpty ? 'utilisateur' : username}",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: profileMetaPills,
                            ),
                            if (bio.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: Colors.white10),
                                ),
                                child: Text(
                                  bio,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              runSpacing: 10,
                              children: profileActionButtons,
                            ),
                            if (showFollowButton && followsYou && !isFollowing)
                              const Padding(
                                padding: EdgeInsets.only(top: 10),
                                child: Text(
                                  'Cet utilisateur te suit déjà',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceAround,
                      spacing: 16,
                      runSpacing: 12,
                      children: profileStats,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: profileModeChips,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: (isMe && _showDrafts) ? draftsStream : publishedStream,
                builder: (context, vSnap) {
                  if (vSnap.hasError) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Erreur vidéos : ${vSnap.error}',
                          style: const TextStyle(color: AppTheme.error),
                        ),
                      ),
                    );
                  }
                  if (!vSnap.hasData) {
                    return const SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                              color: AppTheme.primary),
                        ),
                      ),
                    );
                  }

                  var docs = vSnap.data!.docs;
                  if (!isMe || !_showDrafts) {
                    docs = docs
                        .where((doc) => doc.data()['isActive'] == true)
                        .toList();
                  }
                  docs.sort((a, b) {
                    final aDate = (a.data()['updatedAt'] ??
                        a.data()['createdAt']) as Timestamp?;
                    final bDate = (b.data()['updatedAt'] ??
                        b.data()['createdAt']) as Timestamp?;
                    return (bDate?.toDate() ??
                            DateTime.fromMillisecondsSinceEpoch(0))
                        .compareTo(
                      aDate?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
                    );
                  });
                  if (docs.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40),
                          child: Text(
                            isMe && _showDrafts
                                ? 'Aucun brouillon'
                                : 'Aucune vidéo publiée',
                            style: const TextStyle(color: Colors.white38),
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) {
                          final doc = docs[i];
                          final v = doc.data();
                          final isDraft = isMe && _showDrafts;
                          final thumbnailUrl =
                              (v['thumbnailUrl'] ?? '').toString().trim();
                          return GestureDetector(
                            onTap: () {
                              if (isDraft) {
                                _showVideoActions(
                                  id: doc.id,
                                  data: v,
                                  isDraft: true,
                                );
                                return;
                              }

                              _openPublishedVideosViewer(
                                docs: docs,
                                initialIndex: i,
                              );
                            },
                            onLongPress: isMe && !isDraft
                                ? () => _showVideoActions(
                                      id: doc.id,
                                      data: v,
                                      isDraft: false,
                                    )
                                : null,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                thumbnailUrl.isNotEmpty
                                    ? Image.network(
                                        thumbnailUrl,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        color: AppTheme.surface,
                                        child: const Icon(
                                          Icons.video_library,
                                          color: Colors.white38,
                                        ),
                                      ),
                                if (isMe)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Icon(
                                        Icons.play_circle_outline,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  left: 4,
                                  right: 4,
                                  bottom: 4,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      if (v['isProductVideo'] == true)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.green
                                                .withValues(alpha: 0.8),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'WhatsApp',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      if (!(isMe && _showDrafts))
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.play_arrow,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                            Text(
                                              "${v['viewsCount'] ?? 0}",
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      if (isMe && _showDrafts)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black87,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Brouillon',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      if (!isDraft)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black87,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Voir',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        childCount: docs.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 2,
                        mainAxisSpacing: 2,
                        childAspectRatio: 9 / 16,
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  final String message;

  const _ProfileError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: const TextStyle(color: AppTheme.error),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final VoidCallback? onTap;

  const _StatItem({
    required this.value,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ProfileMetaPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ProfileMetaPill({
    required this.icon,
    required this.label,
    this.color = Colors.white70,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          if (label.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primary : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : Colors.white60,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white60,
                fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileVideosViewer extends StatefulWidget {
  final List<VideoModel> videos;
  final int initialIndex;

  const _ProfileVideosViewer({
    required this.videos,
    required this.initialIndex,
  });

  @override
  State<_ProfileVideosViewer> createState() => _ProfileVideosViewerState();
}

class _ProfileVideosViewerState extends State<_ProfileVideosViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: widget.videos.length,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) {
              return VideoPlayerItem(
                video: widget.videos[index],
                isActive: index == _currentIndex,
                onAdvanceToNext: () {
                  if (!_pageController.hasClients) return;
                  if (index >= widget.videos.length - 1) return;
                  _pageController.nextPage(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                  );
                },
              );
            },
          ),
          Positioned(
            top: 12,
            left: 12,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          ),
          Positioned(
            top: 18,
            right: 18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_currentIndex + 1}/${widget.videos.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
