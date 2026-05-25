import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/providers/auth_provider.dart';
import '../../../../core/services/bvibe_intelligence_scoring.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';
import '../../../../core/utils/maps_launcher.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../../upload/data/upload_repository.dart';
import '../../data/annonces_repository.dart';
import '../widgets/business_card_widget.dart';

final annoncesFilterProvider = StateProvider<String>((ref) => 'tout');

final annoncesStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(annoncesRepositoryProvider).annoncesStream();
});

class AnnoncesPage extends ConsumerWidget {
  const AnnoncesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final annoncesAsync = ref.watch(annoncesStreamProvider);
    final selectedFilter = ref.watch(annoncesFilterProvider);
    final currentUid = ref.watch(currentUserProvider)?.uid;
    const filters = [
      _FilterOption(
          key: 'boosted', label: 'Premium', icon: Icons.rocket_launch_outlined),
      _FilterOption(key: 'tout', label: 'Tout'),
      _FilterOption(key: 'vehicules', label: 'Véhicules'),
      _FilterOption(key: 'immobilier', label: 'Immobilier'),
      _FilterOption(key: 'services', label: 'Services'),
      _FilterOption(key: 'electromenager', label: 'Maison'),
      _FilterOption(key: 'shops', label: 'Boutiques'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Annonces'),
        actions: [
          TextButton.icon(
            onPressed: () {
              if (!requireSignedIn(
                context,
                message: 'Connecte-toi pour publier une annonce.',
              )) {
                return;
              }
              context.go('/upload');
            },
            icon: const Icon(Icons.add_business_outlined,
                color: AppTheme.primary),
            label: const Text(
              'Poster',
              style: TextStyle(color: AppTheme.primary),
            ),
          ),
        ],
      ),
      body: annoncesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '$error',
              style: const TextStyle(color: AppTheme.error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (rawAnnonces) {
          final annonces = [...rawAnnonces]..sort(_compareAnnonces);
          final filtered = _filterAnnonces(annonces, selectedFilter);
          final boostedCount = annonces.where(_isBoostActive).length;
          final shops = _groupShops(annonces);

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: _AnnoncesHero(
                    boostedCount: boostedCount,
                    totalCount: annonces.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, index) {
                        final item = filters[index];
                        final selected = selectedFilter == item.key;
                        return ChoiceChip(
                          avatar: item.icon == null
                              ? null
                              : Icon(
                                  item.icon,
                                  size: 16,
                                  color:
                                      selected ? Colors.white : Colors.white70,
                                ),
                          label: Text(item.label),
                          selected: selected,
                          selectedColor: AppTheme.primary,
                          backgroundColor: Colors.white.withValues(alpha: 0.05),
                          side: BorderSide(
                            color: selected ? AppTheme.primary : Colors.white10,
                          ),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          onSelected: (_) {
                            ref.read(annoncesFilterProvider.notifier).state =
                                item.key;
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(
                    children: [
                      Text(
                        _sectionTitle(selectedFilter),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${selectedFilter == 'shops' ? shops.length : filtered.length} résultats',
                        style: const TextStyle(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
              ),
              if (selectedFilter == 'shops')
                _buildShopsSliver(
                  context: context,
                  ref: ref,
                  shops: shops,
                  currentUid: currentUid,
                )
              else
                _buildAnnoncesSliver(
                  context: context,
                  ref: ref,
                  annonces: filtered,
                  allAnnonces: annonces,
                  currentUid: currentUid,
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildShopsSliver({
    required BuildContext context,
    required WidgetRef ref,
    required List<_ShopBundle> shops,
    required String? currentUid,
  }) {
    if (shops.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: _EmptyAnnoncesState(
          message: 'Aucune boutique disponible pour le moment',
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, index) {
            if (index.isOdd) return const SizedBox(height: 16);
            final shop = shops[index ~/ 2];
            return _ShopCard(
              shop: shop,
              onTap: () => _openShopSheet(context, ref, shop, currentUid),
            );
          },
          childCount: shops.isEmpty ? 0 : shops.length * 2 - 1,
        ),
      ),
    );
  }

  Widget _buildAnnoncesSliver({
    required BuildContext context,
    required WidgetRef ref,
    required List<Map<String, dynamic>> annonces,
    required List<Map<String, dynamic>> allAnnonces,
    required String? currentUid,
  }) {
    if (annonces.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: _EmptyAnnoncesState(
          message: 'Aucune annonce active pour le moment',
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, index) {
            if (index.isOdd) return const SizedBox(height: 16);
            final annonce = annonces[index ~/ 2];
            final shop = _shopBundleFromAnnonce(
              annonce: annonce,
              annonces: allAnnonces,
            );
            return BusinessCardWidget(
              sellerName: _shopName(annonce),
              sellerAvatarUrl: _sellerAvatarUrl(annonce),
              title: _businessTitle(annonce),
              location: _locationLabel(annonce),
              priceLabel: _priceLabel(annonce),
              categoryLabel: _categoryLabel(annonce),
              transactionLabel: _transactionLabel(annonce),
              mediaUrl: (annonce['thumbnailUrl'] ?? '').toString(),
              fallbackLogoUrl: _fallbackBusinessLogo(annonce),
              isVideo: _hasVideo(annonce),
              isBoosted: _isBoostActive(annonce),
              isOwner: currentUid == (annonce['auteurId'] ?? '').toString(),
              onTap: () => _openAnnonceSheet(context, ref, annonce, currentUid),
              onPrimaryAction: _primaryContactPhone(annonce).isEmpty
                  ? () => _openAnnonceSheet(context, ref, annonce, currentUid)
                  : () => launchWhatsApp(
                        phone: _primaryContactPhone(annonce),
                        message: _whatsAppMessage(annonce),
                      ),
              onShopTap: () => _openShopSheet(context, ref, shop, currentUid),
              onManage: () => _showAnnonceOwnerActions(context, ref, annonce),
              primaryActionLabel: _primaryActionLabel(annonce),
            );
          },
          childCount: annonces.isEmpty ? 0 : annonces.length * 2 - 1,
        ),
      ),
    );
  }

  void _openAnnonceSheet(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> annonce,
    String? currentUid,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _AnnonceDetailsContent(
            annonce: annonce,
            isOwner: currentUid == (annonce['auteurId'] ?? '').toString(),
            onManage: () {
              Navigator.pop(context);
              _showAnnonceOwnerActions(context, ref, annonce);
            },
          ),
        ),
      ),
    );
  }

  void _openShopSheet(
    BuildContext context,
    WidgetRef ref,
    _ShopBundle shop,
    String? currentUid,
  ) {
    final cover = shop.products.first;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.9,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppTheme.surfaceVariant,
                      backgroundImage: _sellerAvatarUrl(cover).trim().isEmpty
                          ? null
                          : CachedNetworkImageProvider(
                              optimizeCloudinaryUrl(
                                _sellerAvatarUrl(cover),
                                width: 120,
                              ),
                            ),
                      child: _sellerAvatarUrl(cover).trim().isEmpty
                          ? Text(
                              _shopName(cover).substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shop.shopName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _locationLabel(cover),
                            style: const TextStyle(color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      _ShopMetric(
                        value: '${shop.products.length}',
                        label: 'offres',
                      ),
                      const SizedBox(width: 18),
                      _ShopMetric(
                        value: '${shop.products.where(_isBoostActive).length}',
                        label: 'premium',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Vitrine',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView.separated(
                    itemCount: shop.products.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (_, index) {
                      final annonce = shop.products[index];
                      return BusinessCardWidget(
                        sellerName: _shopName(annonce),
                        sellerAvatarUrl: _sellerAvatarUrl(annonce),
                        title: _businessTitle(annonce),
                        location: _locationLabel(annonce),
                        priceLabel: _priceLabel(annonce),
                        categoryLabel: _categoryLabel(annonce),
                        transactionLabel: _transactionLabel(annonce),
                        mediaUrl: (annonce['thumbnailUrl'] ?? '').toString(),
                        fallbackLogoUrl: _fallbackBusinessLogo(annonce),
                        isVideo: _hasVideo(annonce),
                        isBoosted: _isBoostActive(annonce),
                        isOwner: currentUid ==
                            (annonce['auteurId'] ?? '').toString(),
                        onTap: () => _openAnnonceSheet(
                            context, ref, annonce, currentUid),
                        onPrimaryAction: _primaryContactPhone(annonce).isEmpty
                            ? () => _openAnnonceSheet(
                                  context,
                                  ref,
                                  annonce,
                                  currentUid,
                                )
                            : () => launchWhatsApp(
                                  phone: _primaryContactPhone(annonce),
                                  message: _whatsAppMessage(annonce),
                                ),
                        onShopTap: null,
                        onManage: () =>
                            _showAnnonceOwnerActions(context, ref, annonce),
                        primaryActionLabel: _primaryActionLabel(annonce),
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

  Future<void> _showAnnonceOwnerActions(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> annonce,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: Colors.white),
              title: const Text('Modifier l’annonce'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppTheme.error),
              title: const Text('Supprimer le contenu'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted || action == null) return;
    if (action == 'edit') {
      await _showEditAnnonceDialog(context, ref, annonce);
      return;
    }

    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppTheme.surface,
            title: const Text('Supprimer cette publication ?'),
            content: const Text(
              'Cette action supprimera l’annonce et son contenu publié.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Supprimer'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    try {
      final videoId = (annonce['videoId'] ?? annonce['id'] ?? '').toString();
      if (videoId.isNotEmpty) {
        await ref.read(uploadRepositoryProvider).deleteVideo(videoId);
      } else {
        await ref.read(annoncesRepositoryProvider).deleteAnnonce(
              (annonce['id'] ?? '').toString(),
            );
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Publication supprimée')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Suppression impossible: $error'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  Future<void> _showEditAnnonceDialog(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> annonce,
  ) async {
    final titleCtrl = TextEditingController(
      text: (annonce['titre'] ?? '').toString(),
    );
    final descriptionCtrl = TextEditingController(
      text: (annonce['description'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: (annonce['prix'] ?? 0).toString(),
    );
    final cityCtrl = TextEditingController(
      text: (annonce['ville'] ?? '').toString(),
    );
    final districtCtrl = TextEditingController(
      text: (annonce['quartier'] ?? '').toString(),
    );
    final whatsappCtrl = TextEditingController(
      text: (annonce['whatsapp'] ?? '').toString(),
    );
    String category = (annonce['categorie'] ?? 'autre').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Modifier l’annonce'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Titre'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Prix'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: const [
                  DropdownMenuItem(
                      value: 'vehicules', child: Text('Véhicules')),
                  DropdownMenuItem(
                      value: 'immobilier', child: Text('Immobilier')),
                  DropdownMenuItem(value: 'services', child: Text('Services')),
                  DropdownMenuItem(
                    value: 'electromenager',
                    child: Text('Maison'),
                  ),
                  DropdownMenuItem(value: 'autre', child: Text('Autre')),
                ],
                onChanged: (value) => category = value ?? category,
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
                controller: whatsappCtrl,
                decoration: const InputDecoration(labelText: 'WhatsApp'),
              ),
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
    );

    if (confirmed != true) return;

    try {
      final videoId = (annonce['videoId'] ?? annonce['id'] ?? '').toString();
      await ref.read(uploadRepositoryProvider).updateVideo(
            videoId: videoId,
            description: descriptionCtrl.text,
            category: category,
            isProductVideo: true,
            whatsappPhone: whatsappCtrl.text,
            whatsappMessage:
                'Bonjour, je viens de voir votre annonce sur BVibe.',
            ctaLabel: 'Acheter sur WhatsApp',
            announcementTitle: titleCtrl.text,
            announcementPrice: int.tryParse(priceCtrl.text.trim()) ?? 0,
            announcementCity: cityCtrl.text,
            announcementDistrict: districtCtrl.text,
            sellerWhatsapp: whatsappCtrl.text,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Annonce mise à jour')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Modification impossible: $error'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }
}

class _AnnoncesHero extends StatelessWidget {
  final int boostedCount;
  final int totalCount;

  const _AnnoncesHero({
    required this.boostedCount,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: AppTheme.surface,
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Trouver une annonce près de soi',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Produits, services, logements et boutiques locales regroupés au même endroit.',
            style: TextStyle(
              color: Colors.white70,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _HeroMetric(
                value: '$boostedCount',
                label: 'premium',
              ),
              const SizedBox(width: 12),
              _HeroMetric(
                value: '$totalCount',
                label: 'annonces',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String value;
  final String label;

  const _HeroMetric({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(color: Colors.white60),
          ),
        ],
      ),
    );
  }
}

class _ShopMetric extends StatelessWidget {
  final String value;
  final String label;

  const _ShopMetric({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white60),
        ),
      ],
    );
  }
}

class _AnnonceDetailsContent extends StatelessWidget {
  final Map<String, dynamic> annonce;
  final bool isOwner;
  final VoidCallback? onManage;

  const _AnnonceDetailsContent({
    required this.annonce,
    required this.isOwner,
    this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final title = _businessTitle(annonce);
    final description = (annonce['description'] ?? '').toString();
    final phone = _primaryContactPhone(annonce);
    final mapsQuery = _mapsQuery(annonce);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: _AnnonceMediaViewer(annonce: annonce),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _DetailChip(label: _categoryLabel(annonce)),
            if (_transactionLabel(annonce) != null)
              _DetailChip(
                label: _transactionLabel(annonce)!,
                color: AppTheme.secondary,
              ),
            if (_isBoostActive(annonce))
              const _DetailChip(
                label: 'Premium',
                color: AppTheme.gold,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          _priceLabel(annonce),
          style: const TextStyle(
            color: AppTheme.primary,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.surfaceVariant,
              backgroundImage: _sellerAvatarUrl(annonce).trim().isEmpty
                  ? null
                  : CachedNetworkImageProvider(
                      optimizeCloudinaryUrl(
                        _sellerAvatarUrl(annonce),
                        width: 96,
                      ),
                    ),
              child: _sellerAvatarUrl(annonce).trim().isEmpty
                  ? Text(
                      _shopName(annonce).substring(0, 1).toUpperCase(),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _shopName(annonce),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: Colors.white54,
              size: 18,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _locationLabel(annonce),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
        if (isOwner) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onManage,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Modifier ou supprimer'),
          ),
        ],
        if (description.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            description,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            _ActionIconButton(
              icon: Icons.chat_bubble_outline,
              onTap: phone.trim().isEmpty
                  ? null
                  : () => launchWhatsApp(
                        phone: phone,
                        message: _whatsAppMessage(annonce),
                      ),
            ),
            const SizedBox(width: 10),
            _ActionIconButton(
              icon: Icons.location_on_outlined,
              onTap: mapsQuery.isEmpty
                  ? null
                  : () => launchMapsSearch(query: mapsQuery),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnnonceMediaViewer extends StatefulWidget {
  final Map<String, dynamic> annonce;

  const _AnnonceMediaViewer({required this.annonce});

  @override
  State<_AnnonceMediaViewer> createState() => _AnnonceMediaViewerState();
}

class _AnnonceMediaViewerState extends State<_AnnonceMediaViewer> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _initVideoIfNeeded();
  }

  Future<void> _initVideoIfNeeded() async {
    final videoUrl = (widget.annonce['videoUrl'] ?? '').toString().trim();
    if (videoUrl.isEmpty) return;

    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() => _controller = controller);
    } catch (_) {
      // Keep the thumbnail fallback when video playback cannot initialize.
    }
  }

  Future<void> _onTapVideo() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      await c.play();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = optimizeCloudinaryUrl(
      (widget.annonce['thumbnailUrl'] ?? '').toString().trim(),
      width: 900,
    );
    final controller = _controller;

    if (controller != null && controller.value.isInitialized) {
      return GestureDetector(
        onTap: _onTapVideo,
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
      );
    }

    if (thumbnailUrl.isNotEmpty) {
      return AspectRatio(
        aspectRatio: 16 / 10,
        child: CachedNetworkImage(
          imageUrl: thumbnailUrl,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) =>
              _EmptyMediaState(isVideo: _hasVideo(widget.annonce)),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 16 / 10,
      child: _EmptyMediaState(isVideo: _hasVideo(widget.annonce)),
    );
  }
}

class _EmptyMediaState extends StatelessWidget {
  final bool isVideo;

  const _EmptyMediaState({required this.isVideo});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white10,
      alignment: Alignment.center,
      child: Icon(
        isVideo ? Icons.play_circle_outline : Icons.image_outlined,
        color: Colors.white38,
        size: 46,
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final String label;
  final Color color;

  const _DetailChip({
    required this.label,
    this.color = AppTheme.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _ActionIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _ActionIconButton({
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Icon(
          icon,
          color: onTap == null ? Colors.white24 : Colors.white,
        ),
      ),
    );
  }
}

class _EmptyAnnoncesState extends StatelessWidget {
  final String message;

  const _EmptyAnnoncesState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: const TextStyle(color: Colors.white54),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  final _ShopBundle shop;
  final VoidCallback onTap;

  const _ShopCard({
    required this.shop,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cover = shop.products.first;
    final coverUrl = optimizeCloudinaryUrl(
      (cover['thumbnailUrl'] ?? '').toString(),
      width: 420,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: Colors.white.withValues(alpha: 0.04),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 104,
                  height: 92,
                  child: coverUrl.isEmpty
                      ? _EmptyMediaState(isVideo: _hasVideo(cover))
                      : CachedNetworkImage(
                          imageUrl: coverUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => _EmptyMediaState(
                            isVideo: _hasVideo(cover),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _locationLabel(cover),
                      style: const TextStyle(color: Colors.white60),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${shop.products.length} offre(s) en boutique',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: shop.products.take(3).map((product) {
                        return _DetailChip(
                          label: _businessTitle(product),
                          color: _isBoostActive(product)
                              ? AppTheme.gold
                              : AppTheme.secondary,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterOption {
  final String key;
  final String label;
  final IconData? icon;

  const _FilterOption({
    required this.key,
    required this.label,
    this.icon,
  });
}

class _ShopBundle {
  final String shopId;
  final String shopName;
  final String city;
  final String district;
  final List<Map<String, dynamic>> products;

  const _ShopBundle({
    required this.shopId,
    required this.shopName,
    required this.city,
    required this.district,
    required this.products,
  });
}

int _compareAnnonces(Map<String, dynamic> a, Map<String, dynamic> b) {
  final boostCompare = (_isBoostActive(b) ? 1 : 0).compareTo(
    _isBoostActive(a) ? 1 : 0,
  );
  if (boostCompare != 0) return boostCompare;

  final scoreCompare = _adScore(b).compareTo(_adScore(a));
  if (scoreCompare != 0) return scoreCompare;

  final aDate =
      _asDateTime(a['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
  final bDate =
      _asDateTime(b['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
  return bDate.compareTo(aDate);
}

double _adScore(Map<String, dynamic> annonce) {
  final createdAt = _asDateTime(annonce['createdAt']) ??
      DateTime.fromMillisecondsSinceEpoch(0);
  final ageInHours = DateTime.now().difference(createdAt).inHours;
  final isBoosted = _isBoostActive(annonce);
  final hasPhone = _primaryContactPhone(annonce).isNotEmpty;
  final hasMedia = ((annonce['thumbnailUrl'] ?? '').toString().isNotEmpty ||
      (annonce['videoUrl'] ?? '').toString().isNotEmpty);

  return const BvibeIntelligenceScoring().adRelevanceScore(
        AdScoringSignals(
          distanceKm: _asNum(annonce['distanceKm']).toDouble(),
          clicks:
              _asNum(annonce['clicksCount'] ?? annonce['viewsCount']).round(),
          contacts:
              _asNum(annonce['contactsCount']).round() + (hasPhone ? 1 : 0),
          saves: _asNum(annonce['savesCount']).round(),
          clickThroughRate: _asNum(annonce['clickThroughRate'])
              .toDouble()
              .clamp(0, 1)
              .toDouble(),
          categoryAffinity: isBoosted ? 1 : 0.35,
          languageAffinity:
              ((annonce['langue'] ?? annonce['languageCode'] ?? '')
                      .toString()
                      .trim()
                      .isEmpty)
                  ? 0
                  : 0.25,
          ageInHours: ageInHours < 0 ? 0 : ageInHours,
        ),
      ) +
      (hasMedia ? 12 : 0);
}

List<Map<String, dynamic>> _filterAnnonces(
  List<Map<String, dynamic>> annonces,
  String selectedFilter,
) {
  if (selectedFilter == 'tout' || selectedFilter == 'shops') {
    return annonces;
  }

  if (selectedFilter == 'boosted') {
    return annonces.where(_isBoostActive).toList();
  }

  return annonces.where((annonce) {
    return _normalizeCategory((annonce['categorie'] ?? '').toString()) ==
        selectedFilter;
  }).toList();
}

List<_ShopBundle> _groupShops(List<Map<String, dynamic>> annonces) {
  final grouped = <String, List<Map<String, dynamic>>>{};

  for (final annonce in annonces) {
    final shopId = (annonce['auteurId'] ?? annonce['id'] ?? '').toString();
    grouped.putIfAbsent(shopId, () => []).add(annonce);
  }

  return grouped.entries.map((entry) {
    final products = [...entry.value]..sort(_compareAnnonces);
    final cover = products.first;
    return _ShopBundle(
      shopId: entry.key,
      shopName: _shopName(cover),
      city: (cover['ville'] ?? '').toString(),
      district: (cover['quartier'] ?? '').toString(),
      products: products,
    );
  }).toList()
    ..sort((a, b) {
      final boostedCompare = b.products.where(_isBoostActive).length.compareTo(
            a.products.where(_isBoostActive).length,
          );
      if (boostedCompare != 0) return boostedCompare;
      return a.shopName.compareTo(b.shopName);
    });
}

_ShopBundle _shopBundleFromAnnonce({
  required Map<String, dynamic> annonce,
  required List<Map<String, dynamic>> annonces,
}) {
  final targetShopId = (annonce['auteurId'] ?? annonce['id'] ?? '').toString();
  final products = annonces.where((item) {
    return (item['auteurId'] ?? item['id'] ?? '').toString() == targetShopId;
  }).toList()
    ..sort(_compareAnnonces);

  return _ShopBundle(
    shopId: targetShopId,
    shopName: _shopName(annonce),
    city: (annonce['ville'] ?? '').toString(),
    district: (annonce['quartier'] ?? '').toString(),
    products: products.isEmpty ? [annonce] : products,
  );
}

String _sectionTitle(String selectedFilter) {
  switch (selectedFilter) {
    case 'boosted':
      return 'Annonces premium';
    case 'shops':
      return 'Boutiques locales';
    default:
      return 'Toutes les offres';
  }
}

String _businessTitle(Map<String, dynamic> annonce) {
  final title = (annonce['titre'] ?? '').toString().trim();
  if (title.isNotEmpty) return title;
  return 'Offre locale';
}

String _shopName(Map<String, dynamic> annonce) {
  final sellerName = (annonce['sellerName'] ?? '').toString().trim();
  if (sellerName.isNotEmpty) {
    return sellerName;
  }

  final username = (annonce['auteurUsername'] ?? '').toString().trim();
  if (username.isNotEmpty) {
    return '@$username';
  }
  return 'Boutique locale';
}

String _sellerAvatarUrl(Map<String, dynamic> annonce) {
  return (annonce['auteurAvatarUrl'] ?? annonce['avatarUrl'] ?? '').toString();
}

String _fallbackBusinessLogo(Map<String, dynamic> annonce) {
  if (_normalizeCategory((annonce['categorie'] ?? '').toString()) ==
      'services') {
    return _sellerAvatarUrl(annonce);
  }
  return '';
}

String _categoryLabel(Map<String, dynamic> annonce) {
  final normalized =
      _normalizeCategory((annonce['categorie'] ?? '').toString());
  switch (normalized) {
    case 'vehicules':
      return 'Véhicules';
    case 'immobilier':
      return 'Immobilier';
    case 'services':
      return 'Services';
    case 'electromenager':
      return 'Maison';
    default:
      return 'Autre';
  }
}

String? _transactionLabel(Map<String, dynamic> annonce) {
  if (_normalizeCategory((annonce['categorie'] ?? '').toString()) !=
      'immobilier') {
    return null;
  }

  final source = _normalizeSearchText([
    (annonce['titre'] ?? '').toString(),
    (annonce['description'] ?? '').toString(),
  ].join(' '));

  if (source.contains('loyer') ||
      source.contains('location') ||
      source.contains('a louer') ||
      source.contains('a-louer')) {
    return 'Loyer';
  }

  return 'Vente';
}

String _locationLabel(Map<String, dynamic> annonce) {
  final city = (annonce['ville'] ?? '').toString().trim();
  final district = (annonce['quartier'] ?? '').toString().trim();
  if (city.isEmpty && district.isEmpty) {
    return 'Localisation non renseignee';
  }
  if (city.isEmpty) {
    return district;
  }
  if (district.isEmpty) {
    return city;
  }
  return '$city - $district';
}

String _priceLabel(Map<String, dynamic> annonce) {
  final amount = _asNum(annonce['prix']);
  final formatter = NumberFormat.decimalPattern('fr_FR');
  return '${formatter.format(amount)} FCFA';
}

String _primaryContactPhone(Map<String, dynamic> annonce) {
  return (annonce['whatsapp'] ?? '').toString().trim();
}

String _primaryActionLabel(Map<String, dynamic> annonce) {
  return _primaryContactPhone(annonce).isEmpty
      ? 'Voir le detail'
      : 'Contacter sur WhatsApp';
}

String _whatsAppMessage(Map<String, dynamic> annonce) {
  return 'Bonjour, je viens de voir votre annonce sur BVibe: ${_businessTitle(annonce)}. Est-ce toujours disponible ?';
}

String _mapsQuery(Map<String, dynamic> annonce) {
  final title = _businessTitle(annonce);
  final city = (annonce['ville'] ?? '').toString().trim();
  final district = (annonce['quartier'] ?? '').toString().trim();

  return [title, district, city].where((part) => part.isNotEmpty).join(', ');
}

bool _isBoostActive(Map<String, dynamic> annonce) {
  if (annonce['isBoosted'] != true) return false;
  final expiry = _asDateTime(annonce['boostExpiryDate']);
  if (expiry == null) return true;
  return expiry.isAfter(DateTime.now());
}

bool _hasVideo(Map<String, dynamic> annonce) {
  return (annonce['videoUrl'] ?? '').toString().trim().isNotEmpty;
}

DateTime? _asDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value == null) return null;

  final dynamic milliseconds = value.millisecondsSinceEpoch;
  if (milliseconds is int) {
    return DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }

  return null;
}

num _asNum(dynamic value) {
  if (value is num) return value;
  return num.tryParse((value ?? '0').toString()) ?? 0;
}

String _normalizeSearchText(String input) {
  return input
      .toLowerCase()
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('ä', 'a')
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('ë', 'e')
      .replaceAll('î', 'i')
      .replaceAll('ï', 'i')
      .replaceAll('ô', 'o')
      .replaceAll('ö', 'o')
      .replaceAll('ù', 'u')
      .replaceAll('û', 'u')
      .replaceAll('ü', 'u');
}

String _normalizeCategory(String input) {
  return input
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('à', 'a')
      .replaceAll('ù', 'u')
      .replaceAll('ô', 'o')
      .replaceAll('ï', 'i')
      .replaceAll('î', 'i');
}
