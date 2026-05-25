import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class BusinessCardWidget extends StatelessWidget {
  final String sellerName;
  final String sellerAvatarUrl;
  final String title;
  final String location;
  final String priceLabel;
  final String categoryLabel;
  final String? transactionLabel;
  final String mediaUrl;
  final String fallbackLogoUrl;
  final bool isVideo;
  final bool isBoosted;
  final bool isOwner;
  final VoidCallback onTap;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onShopTap;
  final VoidCallback? onManage;
  final String primaryActionLabel;

  const BusinessCardWidget({
    super.key,
    required this.sellerName,
    required this.sellerAvatarUrl,
    required this.title,
    required this.location,
    required this.priceLabel,
    required this.categoryLabel,
    required this.mediaUrl,
    required this.fallbackLogoUrl,
    required this.isVideo,
    required this.isBoosted,
    required this.isOwner,
    required this.onTap,
    required this.onPrimaryAction,
    required this.onShopTap,
    required this.primaryActionLabel,
    this.transactionLabel,
    this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final previewUrl = mediaUrl.trim().isNotEmpty ? mediaUrl : fallbackLogoUrl;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isBoosted
                  ? AppTheme.gold.withValues(alpha: 0.45)
                  : Colors.white10,
            ),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardMedia(imageUrl: previewUrl, isVideo: isVideo),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (isBoosted) const _PremiumBadge(),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          priceLabel,
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              color: Colors.white38,
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _InfoBadge(label: categoryLabel),
                            if (transactionLabel != null &&
                                transactionLabel!.trim().isNotEmpty)
                              _InfoBadge(
                                label: transactionLabel!,
                                color: AppTheme.secondary,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _SellerAvatar(
                    imageUrl: sellerAvatarUrl,
                    fallbackLabel: sellerName,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sellerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  _ActionIcon(
                    tooltip: primaryActionLabel,
                    icon: Icons.chat_bubble_outline,
                    onTap: onPrimaryAction,
                  ),
                  const SizedBox(width: 8),
                  _ActionIcon(
                    tooltip: 'Boutique',
                    icon: Icons.storefront_outlined,
                    onTap: onShopTap,
                  ),
                  if (isOwner && onManage != null) ...[
                    const SizedBox(width: 8),
                    _ActionIcon(
                      tooltip: 'Gerer',
                      icon: Icons.more_horiz,
                      onTap: onManage,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardMedia extends StatelessWidget {
  final String imageUrl;
  final bool isVideo;

  const _CardMedia({
    required this.imageUrl,
    required this.isVideo,
  });

  @override
  Widget build(BuildContext context) {
    final optimized = optimizeCloudinaryUrl(imageUrl, width: 420);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 112,
        height: 132,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (optimized.isNotEmpty)
              CachedNetworkImage(
                imageUrl: optimized,
                fit: BoxFit.cover,
                placeholder: (_, __) => const _MediaFallback(),
                errorWidget: (_, __, ___) => const _MediaFallback(),
              )
            else
              const _MediaFallback(),
            if (isVideo)
              const Align(
                alignment: Alignment.center,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.play_arrow,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SellerAvatar extends StatelessWidget {
  final String imageUrl;
  final String fallbackLabel;

  const _SellerAvatar({
    required this.imageUrl,
    required this.fallbackLabel,
  });

  @override
  Widget build(BuildContext context) {
    final initial = fallbackLabel.trim().isEmpty
        ? '?'
        : fallbackLabel.trim().substring(0, 1).toUpperCase();
    final optimized = optimizeCloudinaryUrl(imageUrl, width: 80);

    return CircleAvatar(
      radius: 15,
      backgroundColor: AppTheme.surfaceVariant,
      backgroundImage:
          optimized.isEmpty ? null : CachedNetworkImageProvider(optimized),
      child: optimized.isEmpty
          ? Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}

class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Annonce premium',
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: AppTheme.gold.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.gold.withValues(alpha: 0.36)),
        ),
        child: const Icon(
          Icons.workspace_premium_outlined,
          color: AppTheme.gold,
          size: 17,
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  const _ActionIcon({
    required this.tooltip,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white10),
          ),
          child: Icon(
            icon,
            color: onTap == null ? Colors.white24 : Colors.white,
            size: 19,
          ),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _InfoBadge({
    required this.label,
    this.color = AppTheme.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _MediaFallback extends StatelessWidget {
  const _MediaFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white.withValues(alpha: 0.06),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        color: Colors.white38,
        size: 32,
      ),
    );
  }
}

String optimizeCloudinaryUrl(String url, {required int width}) {
  final trimmed = url.trim();
  if (trimmed.isEmpty || !trimmed.contains('res.cloudinary.com/')) {
    return trimmed;
  }

  const marker = '/upload/';
  final markerIndex = trimmed.indexOf(marker);
  if (markerIndex == -1) {
    return trimmed;
  }

  final prefix = trimmed.substring(0, markerIndex + marker.length);
  final suffix = trimmed.substring(markerIndex + marker.length);
  if (suffix.startsWith('f_auto,')) {
    return trimmed;
  }

  return '${prefix}f_auto,q_auto,w_$width/$suffix';
}
