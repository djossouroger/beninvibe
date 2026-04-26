import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';
import '../../../../core/utils/maps_launcher.dart';
import '../../../../core/utils/whatsapp_launcher.dart';
import '../../data/annonces_repository.dart';

final annoncesFilterProvider = StateProvider<String>((ref) => 'tout');

final annoncesStreamProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(annoncesRepositoryProvider).annoncesStream();
});

class AnnoncesPage extends ConsumerWidget {
  const AnnoncesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final annoncesAsync = ref.watch(annoncesStreamProvider);
    final selectedFilter = ref.watch(annoncesFilterProvider);
    const filters = [
      ('tout', 'Tout'),
      ('vehicules', 'Vehicules'),
      ('immobilier', 'Immobilier'),
      ('services', 'Services'),
      ('electromenager', 'Electromenager'),
      ('shops', 'Mes boutiques'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pres de toi'),
        actions: [
          TextButton.icon(
            onPressed: () {
              if (!requireSignedIn(
                context,
                message: 'Connecte-toi pour poster une annonce video.',
              )) {
                return;
              }
              context.go('/upload');
            },
            icon: const Icon(Icons.add, color: AppTheme.primary),
            label: const Text(
              'Poster',
              style: TextStyle(color: AppTheme.primary),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Videos, photos, boutiques et services autour de toi',
              style: TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final item = filters[index];
                  final selected = selectedFilter == item.$1;
                  return ChoiceChip(
                    label: Text(item.$2),
                    selected: selected,
                    selectedColor: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                    ),
                    onSelected: (_) =>
                        ref.read(annoncesFilterProvider.notifier).state = item.$1,
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: annoncesAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
                error: (error, _) => Center(child: Text('$error')),
                data: (annonces) {
                  final filtered = _filterAnnonces(annonces, selectedFilter);
                  if (selectedFilter == 'shops') {
                    final shops = _groupShops(annonces);
                    if (shops.isEmpty) {
                      return const _EmptyAnnoncesState(
                        message: 'Aucune boutique disponible pour le moment',
                      );
                    }

                    return ListView.separated(
                      itemCount: shops.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, index) {
                        final shop = shops[index];
                        return _ShopCard(
                          shop: shop,
                          onTap: () => _openShopSheet(context, shop),
                        );
                      },
                    );
                  }

                  if (filtered.isEmpty) {
                    return const _EmptyAnnoncesState(
                      message: 'Aucune annonce active pour le moment',
                    );
                  }

                  return ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final annonce = filtered[index];
                      final shop = _shopBundleFromAnnonce(
                        annonce: annonce,
                        annonces: annonces,
                      );
                      return _AnnonceCard(
                        annonce: annonce,
                        onTap: () => _openAnnonceSheet(context, annonce),
                        onOpenShop: () => _openShopSheet(context, shop),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAnnonceSheet(BuildContext context, Map<String, dynamic> annonce) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _AnnonceDetailsContent(annonce: annonce),
        ),
      ),
    );
  }

  void _openShopSheet(BuildContext context, _ShopBundle shop) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.88,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shop.shopName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${shop.city} · ${shop.district}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 6),
                Text(
                  '${shop.products.length} produit(s) disponible(s)',
                  style: const TextStyle(color: AppTheme.primary),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: shop.products.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final annonce = shop.products[index];
                      return _AnnonceCard(
                        annonce: annonce,
                        onTap: () => _openAnnonceSheet(context, annonce),
                        onOpenShop: () => _openShopSheet(context, shop),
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
}

class _AnnonceCard extends StatelessWidget {
  final Map<String, dynamic> annonce;
  final VoidCallback onTap;
  final VoidCallback onOpenShop;

  const _AnnonceCard({
    required this.annonce,
    required this.onTap,
    required this.onOpenShop,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _AnnonceMediaPreview(
                annonce: annonce,
                width: 92,
                height: 130,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (annonce['titre'] ?? '').toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${annonce['prix'] ?? 0} FCFA',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _locationLabel(annonce),
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _IconActionButton(
                        icon: Icons.location_on_outlined,
                        onTap: () => launchMapsSearch(query: _mapsQuery(annonce)),
                      ),
                      const SizedBox(width: 8),
                      _IconActionButton(
                        icon: Icons.chat_bubble_outline,
                        onTap: () => launchWhatsApp(
                          phone: (annonce['whatsapp'] ?? '').toString(),
                          message:
                              'Bonjour, j\'ai vu ton annonce sur BVibe : ${(annonce['titre'] ?? '').toString()}. Est-ce toujours disponible ?',
                        ),
                      ),
                      const SizedBox(width: 8),
                      _IconActionButton(
                        icon: Icons.storefront_outlined,
                        onTap: onOpenShop,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _categoryLabel(annonce),
                    style: const TextStyle(color: Colors.white54),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _shopName(annonce),
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _AnnonceMediaPreview(
                annonce: cover,
                width: 108,
                height: 140,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shop.shopName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _locationLabel(cover),
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${shop.products.length} produit(s) en boutique',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _IconActionButton(
                        icon: Icons.location_on_outlined,
                        onTap: () => launchMapsSearch(query: _mapsQuery(cover)),
                      ),
                      const SizedBox(width: 8),
                      _IconActionButton(
                        icon: Icons.storefront_outlined,
                        onTap: onTap,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: shop.products.take(3).map((product) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Text(
                          (product['titre'] ?? '').toString(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnnonceDetailsContent extends StatelessWidget {
  final Map<String, dynamic> annonce;

  const _AnnonceDetailsContent({required this.annonce});

  @override
  Widget build(BuildContext context) {
    final title = (annonce['titre'] ?? '').toString();
    final description = (annonce['description'] ?? '').toString();
    final phone = (annonce['whatsapp'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: _AnnonceMediaViewer(annonce: annonce),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          '${annonce['prix'] ?? 0} FCFA',
          style: const TextStyle(
            color: AppTheme.primary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _shopName(annonce),
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 8),
        Text(
          'Localisation en temps reel: ${_locationLabel(annonce)}',
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 14),
        _IconActionButton(
          icon: Icons.location_on_outlined,
          onTap: () => launchMapsSearch(query: _mapsQuery(annonce)),
        ),
        if (description.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            description,
            style: const TextStyle(color: Colors.white70, height: 1.45),
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: phone.trim().isEmpty
                ? null
                : () => launchWhatsApp(
                      phone: phone,
                      message:
                          'Bonjour, j\'ai vu ton annonce sur BVibe : $title. Est-ce toujours disponible ?',
                    ),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Acheter via WhatsApp'),
          ),
        ),
      ],
    );
  }
}

class _AnnonceMediaPreview extends StatelessWidget {
  final Map<String, dynamic> annonce;
  final double width;
  final double height;

  const _AnnonceMediaPreview({
    required this.annonce,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = (annonce['thumbnailUrl'] ?? '').toString();
    final hasVideo = (annonce['videoUrl'] ?? '').toString().trim().isNotEmpty;

    if (thumbnailUrl.isNotEmpty) {
      return Stack(
        children: [
          Image.network(
            thumbnailUrl,
            width: width,
            height: height,
            fit: BoxFit.cover,
          ),
          if (hasVideo)
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  Icons.play_arrow,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      width: width,
      height: height,
      color: Colors.white10,
      child: Icon(
        hasVideo ? Icons.play_circle_outline : Icons.image_outlined,
        color: Colors.white38,
        size: 30,
      ),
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

    final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
    await controller.initialize();
    await controller.setLooping(true);
    await controller.play();
    if (!mounted) {
      await controller.dispose();
      return;
    }

    setState(() => _controller = controller);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = (widget.annonce['thumbnailUrl'] ?? '').toString().trim();
    final controller = _controller;

    if (controller != null && controller.value.isInitialized) {
      return AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: VideoPlayer(controller),
      );
    }

    if (thumbnailUrl.isNotEmpty) {
      return AspectRatio(
        aspectRatio: 9 / 16,
        child: Image.network(
          thumbnailUrl,
          fit: BoxFit.cover,
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 9 / 16,
      child: Container(
        color: Colors.white10,
        alignment: Alignment.center,
        child: const Icon(
          Icons.perm_media_outlined,
          color: Colors.white38,
          size: 48,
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
      child: Text(
        message,
        style: const TextStyle(color: Colors.white54),
      ),
    );
  }
}

class _IconActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _IconActionButton({
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Ink(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        child: Icon(
          icon,
          color: onTap == null ? Colors.white24 : Colors.white,
          size: 20,
        ),
      ),
    );
  }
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

List<Map<String, dynamic>> _filterAnnonces(
  List<Map<String, dynamic>> annonces,
  String selectedFilter,
) {
  if (selectedFilter == 'tout') {
    return annonces;
  }

  if (selectedFilter == 'shops') {
    return annonces;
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
    final products = [...entry.value];
    products.sort((a, b) {
      final aTitle = (a['titre'] ?? '').toString();
      final bTitle = (b['titre'] ?? '').toString();
      return aTitle.compareTo(bTitle);
    });

    final cover = products.first;
    return _ShopBundle(
      shopId: entry.key,
      shopName: _shopName(cover),
      city: (cover['ville'] ?? '').toString(),
      district: (cover['quartier'] ?? '').toString(),
      products: products,
    );
  }).toList()
    ..sort((a, b) => a.shopName.compareTo(b.shopName));
}

_ShopBundle _shopBundleFromAnnonce({
  required Map<String, dynamic> annonce,
  required List<Map<String, dynamic>> annonces,
}) {
  final targetShopId = (annonce['auteurId'] ?? annonce['id'] ?? '').toString();
  final products = annonces.where((item) {
    return (item['auteurId'] ?? item['id'] ?? '').toString() == targetShopId;
  }).toList();

  return _ShopBundle(
    shopId: targetShopId,
    shopName: _shopName(annonce),
    city: (annonce['ville'] ?? '').toString(),
    district: (annonce['quartier'] ?? '').toString(),
    products: products.isEmpty ? [annonce] : products,
  );
}

String _shopName(Map<String, dynamic> annonce) {
  final username = (annonce['auteurUsername'] ?? '').toString().trim();
  if (username.isNotEmpty) {
    return 'Boutique de @$username';
  }
  return 'Boutique locale';
}

String _categoryLabel(Map<String, dynamic> annonce) {
  final normalized = _normalizeCategory((annonce['categorie'] ?? '').toString());
  switch (normalized) {
    case 'vehicules':
      return 'Vehicules';
    case 'immobilier':
      return 'Immobilier';
    case 'services':
      return 'Services';
    case 'electromenager':
      return 'Electromenager';
    default:
      return 'Boutique';
  }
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
  return '$city · $district';
}

String _mapsQuery(Map<String, dynamic> annonce) {
  final title = (annonce['titre'] ?? '').toString().trim();
  final city = (annonce['ville'] ?? '').toString().trim();
  final district = (annonce['quartier'] ?? '').toString().trim();

  return [title, district, city]
      .where((part) => part.isNotEmpty)
      .join(', ');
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
