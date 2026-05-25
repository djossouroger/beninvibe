import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../upload/data/upload_repository.dart';

const _kAdminDatePattern = 'dd/MM/yyyy HH:mm';

class _AdminSectionConfig {
  final String key;
  final String label;
  final String title;
  final String subtitle;
  final IconData icon;

  const _AdminSectionConfig({
    required this.key,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

const _adminSections = [
  _AdminSectionConfig(
    key: 'videos',
    label: 'Vidéos',
    title: 'Pilotage des contenus',
    subtitle:
        'Rendre visible, masquer ou supprimer chaque vidéo depuis le tableau de bord.',
    icon: Icons.ondemand_video_outlined,
  ),
  _AdminSectionConfig(
    key: 'users',
    label: 'Utilisateurs',
    title: 'Gestion des comptes',
    subtitle:
        'Vérifier, bloquer ou promouvoir un compte sans passer par Firestore.',
    icon: Icons.people_outline,
  ),
  _AdminSectionConfig(
    key: 'ads',
    label: 'Annonces',
    title: 'Annonces et campagnes',
    subtitle:
        'Modérer les annonces publiées et gérer les campagnes internes depuis une seule interface.',
    icon: Icons.campaign_outlined,
  ),
  _AdminSectionConfig(
    key: 'dico',
    label: 'Expressions',
    title: 'Modération des expressions',
    subtitle:
        'Valider ou rejeter les expressions locales sans ouvrir Firestore.',
    icon: Icons.record_voice_over_outlined,
  ),
  _AdminSectionConfig(
    key: 'withdrawals',
    label: 'Retraits',
    title: 'Traitement des paiements',
    subtitle:
        'Valider ou rejeter les retraits et garder un historique clair des décisions.',
    icon: Icons.account_balance_wallet_outlined,
  ),
  _AdminSectionConfig(
    key: 'system',
    label: 'Système',
    title: 'Santé de la plateforme',
    subtitle:
        'Surveiller les indicateurs, les alertes et les priorites du moment.',
    icon: Icons.admin_panel_settings_outlined,
  ),
];

class AdminDashboardPage extends StatefulWidget {
  final String section;

  const AdminDashboardPage({
    super.key,
    required this.section,
  });

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  _AdminSectionConfig get _currentSection => _sectionFor(widget.section);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 1160;
            final isTablet = constraints.maxWidth >= 760;
            final minContentWidth = isDesktop ? 1240.0 : constraints.maxWidth;
            final panelHeight = isDesktop ? 760.0 : 680.0;

            final content = Padding(
              padding: EdgeInsets.all(isTablet ? 24 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AdminHero(
                    currentSection: _currentSection,
                    isDesktop: isDesktop,
                  ),
                  const SizedBox(height: 16),
                  if (!isDesktop) ...[
                    _AdminSectionTabs(currentKey: _currentSection.key),
                    const SizedBox(height: 16),
                  ],
                  const _AdminOverview(),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: panelHeight,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF121212),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 12,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(isTablet ? 20 : 14),
                        child: _AdminPanelHost(sectionKey: _currentSection.key),
                      ),
                    ),
                  ),
                ],
              ),
            );

            final verticalContent = SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(child: content),
              ),
            );

            if (!isDesktop) {
              return verticalContent;
            }

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: constraints.maxWidth < minContentWidth
                    ? minContentWidth
                    : constraints.maxWidth,
                child: Row(
                  children: [
                    _AdminSidebar(currentKey: _currentSection.key),
                    Expanded(child: verticalContent),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  final String currentKey;

  const _AdminSidebar({
    required this.currentKey,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: const BoxDecoration(
        color: Color(0xFF0C0C0C),
        border: Border(right: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(22),
              border:
                  Border.all(color: AppTheme.primary.withValues(alpha: 0.4)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admin BVibe',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Chaque menu ouvre un vrai espace de travail lié à Firestore, pour modérer sans retourner dans la base.',
                  style: TextStyle(color: Colors.white70, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          for (final section in _adminSections) ...[
            _AdminNavTile(
              config: section,
              selected: currentKey == section.key,
            ),
            const SizedBox(height: 10),
          ],
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.bolt_outlined, color: AppTheme.gold),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'L\'espace admin est maintenant pense comme une console de pilotage, pas comme une simple page vitrine.',
                    style: TextStyle(color: Colors.white70, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminNavTile extends StatelessWidget {
  final _AdminSectionConfig config;
  final bool selected;

  const _AdminNavTile({
    required this.config,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => context.go('/admin/${config.key}'),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.03),
          border: Border.all(
            color: selected ? AppTheme.primary : Colors.white10,
          ),
        ),
        child: Row(
          children: [
            Icon(
              config.icon,
              color: selected ? AppTheme.primary : Colors.white70,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                config.label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (selected)
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdminHero extends StatelessWidget {
  final _AdminSectionConfig currentSection;
  final bool isDesktop;

  const _AdminHero({
    required this.currentSection,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 24 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1A1A1A),
            Color(0xFF121212),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white10),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 18,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
              border:
                  Border.all(color: AppTheme.primary.withValues(alpha: 0.45)),
            ),
            child: Icon(
              currentSection.icon,
              color: AppTheme.primary,
              size: 30,
            ),
          ),
          SizedBox(
            width: isDesktop ? 520 : double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  currentSection.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isDesktop ? 30 : 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  currentSection.subtitle,
                  style: const TextStyle(color: Colors.white70, height: 1.45),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined, color: AppTheme.gold),
                SizedBox(width: 10),
                Text(
                  'Actions temps reel',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminSectionTabs extends StatelessWidget {
  final String currentKey;

  const _AdminSectionTabs({
    required this.currentKey,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final section in _adminSections) ...[
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ChoiceChip(
                avatar: Icon(
                  section.icon,
                  color:
                      currentKey == section.key ? Colors.white : Colors.white60,
                  size: 18,
                ),
                label: Text(section.label),
                selected: currentKey == section.key,
                selectedColor: AppTheme.primary,
                backgroundColor: const Color(0xFF161616),
                labelStyle: TextStyle(
                  color:
                      currentKey == section.key ? Colors.white : Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide(
                  color: currentKey == section.key
                      ? AppTheme.primary
                      : Colors.white10,
                ),
                onSelected: (_) => context.go('/admin/${section.key}'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminOverview extends StatelessWidget {
  const _AdminOverview();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const cards = [
          _VideosOverviewCard(),
          _UsersOverviewCard(),
          _ListingsOverviewCard(),
          _WithdrawalsOverviewCard(),
        ];
        final useScrollableStrip = constraints.maxWidth < 1120;

        if (useScrollableStrip) {
          final cardWidth =
              constraints.maxWidth < 760 ? constraints.maxWidth - 12 : 360.0;

          return SizedBox(
            height: 170,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return SizedBox(
                  width: cardWidth,
                  child: cards[index],
                );
              },
            ),
          );
        }

        final cardWidth = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}

class _VideosOverviewCard extends StatelessWidget {
  const _VideosOverviewCard();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.videosCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _OverviewCard.error(
            title: 'Vidéos',
            subtitle: _readableError(snapshot.error),
          );
        }

        final docs = snapshot.data?.docs ?? const [];
        final hiddenCount = docs
            .where((doc) => _boolValue(doc.data()['isActive']) == false)
            .length;
        final productCount = docs
            .where((doc) => _boolValue(doc.data()['isProductVideo']))
            .length;

        return _OverviewCard(
          title: 'Vidéos',
          value: '${docs.length}',
          accent: AppTheme.primary,
          details: [
            '$hiddenCount masquées',
            '$productCount orientées vente',
          ],
        );
      },
    );
  }
}

class _UsersOverviewCard extends StatelessWidget {
  const _UsersOverviewCard();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _OverviewCard.error(
            title: 'Utilisateurs',
            subtitle: _readableError(snapshot.error),
          );
        }

        final docs = snapshot.data?.docs ?? const [];
        final blockedCount =
            docs.where((doc) => _boolValue(doc.data()['isBlocked'])).length;
        final verifiedCount =
            docs.where((doc) => _boolValue(doc.data()['isVerified'])).length;

        return _OverviewCard(
          title: 'Utilisateurs',
          value: '${docs.length}',
          accent: AppTheme.gold,
          details: [
            '$verifiedCount vérifiés',
            '$blockedCount bloqués',
          ],
        );
      },
    );
  }
}

class _ListingsOverviewCard extends StatelessWidget {
  const _ListingsOverviewCard();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.annoncesCollection)
          .snapshots(),
      builder: (context, listingsSnapshot) {
        if (listingsSnapshot.hasError) {
          return _OverviewCard.error(
            title: 'Annonces',
            subtitle: _readableError(listingsSnapshot.error),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection(AppConstants.adsCollection)
              .snapshots(),
          builder: (context, adsSnapshot) {
            if (adsSnapshot.hasError) {
              return _OverviewCard.error(
                title: 'Annonces',
                subtitle: _readableError(adsSnapshot.error),
              );
            }

            final listings = listingsSnapshot.data?.docs ?? const [];
            final ads = adsSnapshot.data?.docs ?? const [];
            final activeListings = listings
                .where((doc) => (doc.data()['statut'] ?? 'active') == 'active')
                .length;
            final activeAds =
                ads.where((doc) => _boolValue(doc.data()['isActive'])).length;

            return _OverviewCard(
              title: 'Annonces',
              value: '${listings.length + ads.length}',
              accent: const Color(0xFF4CC9F0),
              details: [
                '$activeListings publications actives',
                '$activeAds campagnes actives',
              ],
            );
          },
        );
      },
    );
  }
}

class _WithdrawalsOverviewCard extends StatelessWidget {
  const _WithdrawalsOverviewCard();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.transactionsCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _OverviewCard.error(
            title: 'Retraits',
            subtitle: _readableError(snapshot.error),
          );
        }

        final docs = snapshot.data?.docs
                .where((doc) =>
                    _isCashoutType((doc.data()['type'] ?? '').toString()))
                .toList() ??
            const [];
        final pendingDocs = docs
            .where((doc) => (doc.data()['status'] ?? 'pending') == 'pending')
            .toList();
        final pendingAmount = pendingDocs.fold<int>(
          0,
          (sum, doc) => sum + _intValue(doc.data()['fcfa']),
        );

        return _OverviewCard(
          title: 'Retraits',
          value: '${docs.length}',
          accent: AppTheme.error,
          details: [
            '${pendingDocs.length} en attente',
            '$pendingAmount FCFA à traiter',
          ],
        );
      },
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final String title;
  final String value;
  final Color accent;
  final List<String> details;
  final bool isError;

  const _OverviewCard({
    required this.title,
    required this.value,
    required this.accent,
    required this.details,
  }) : isError = false;

  _OverviewCard.error({
    required String title,
    required String subtitle,
  })  : title = title,
        value = 'Erreur',
        accent = AppTheme.error,
        details = [subtitle],
        isError = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF151515),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color:
              isError ? AppTheme.error.withValues(alpha: 0.45) : Colors.white10,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          for (final detail in details)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                detail,
                style: const TextStyle(color: Colors.white70, height: 1.35),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminPanelHost extends StatelessWidget {
  final String sectionKey;

  const _AdminPanelHost({
    required this.sectionKey,
  });

  @override
  Widget build(BuildContext context) {
    switch (sectionKey) {
      case 'users':
        return const _UsersPanel();
      case 'ads':
        return const _AdsPanel();
      case 'dico':
        return const _DicoModerationPanel();
      case 'withdrawals':
        return const _WithdrawalsPanel();
      case 'system':
        return const _SystemPanel();
      case 'videos':
      default:
        return const _VideosPanel();
    }
  }
}

class _VideosPanel extends StatefulWidget {
  const _VideosPanel();

  @override
  State<_VideosPanel> createState() => _VideosPanelState();
}

class _VideosPanelState extends State<_VideosPanel> {
  final _searchCtrl = TextEditingController();
  final UploadRepository _uploadRepository = UploadRepository();
  String _statusFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.videosCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les vidéos',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = [...snapshot.data!.docs]..sort((a, b) =>
            _compareByDateDesc(a.data()['createdAt'], b.data()['createdAt']));

        final filteredDocs = docs.where((doc) {
          final data = doc.data();
          final query = _searchCtrl.text.trim().toLowerCase();
          final matchesQuery = query.isEmpty ||
              (data['username'] ?? '')
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
              (data['description'] ?? '')
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
              (data['category'] ?? '').toString().toLowerCase().contains(query);
          final isActive = _boolValue(data['isActive']);
          final matchesFilter = switch (_statusFilter) {
            'visible' => isActive,
            'hidden' => !isActive,
            'market' => _boolValue(data['isProductVideo']) ||
                _boolValue(data['isAnnouncement']),
            _ => true,
          };
          return matchesQuery && matchesFilter;
        }).toList();

        final visibleCount =
            docs.where((doc) => _boolValue(doc.data()['isActive'])).length;
        final marketCount = docs
            .where((doc) =>
                _boolValue(doc.data()['isProductVideo']) ||
                _boolValue(doc.data()['isAnnouncement']))
            .length;

        return _PanelShell(
          title: 'Modération vidéos',
          subtitle:
              'Recherche rapide, filtres et actions directes sur chaque publication.',
          child: Column(
            children: [
              _FilterBar(
                controller: _searchCtrl,
                hintText: 'Rechercher par createur, description ou categorie',
                filters: [
                  _FilterOption(
                    key: 'all',
                    label: 'Toutes (${docs.length})',
                    selected: _statusFilter == 'all',
                    onTap: () => setState(() => _statusFilter = 'all'),
                  ),
                  _FilterOption(
                    key: 'visible',
                    label: 'Visibles ($visibleCount)',
                    selected: _statusFilter == 'visible',
                    onTap: () => setState(() => _statusFilter = 'visible'),
                  ),
                  _FilterOption(
                    key: 'hidden',
                    label: 'Masquées (${docs.length - visibleCount})',
                    selected: _statusFilter == 'hidden',
                    onTap: () => setState(() => _statusFilter = 'hidden'),
                  ),
                  _FilterOption(
                    key: 'market',
                    label: 'Vente / annonces ($marketCount)',
                    selected: _statusFilter == 'market',
                    onTap: () => setState(() => _statusFilter = 'market'),
                  ),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _MiniStatsStrip(
                items: [
                  ('Total', '${docs.length}'),
                  ('Visibles', '$visibleCount'),
                  ('Masquées', '${docs.length - visibleCount}'),
                  ('Commerce', '$marketCount'),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: filteredDocs.isEmpty
                    ? const _PanelEmptyState(
                        title: 'Aucune vidéo correspondante',
                        subtitle:
                            'Essayez un autre filtre ou une autre recherche.',
                      )
                    : ListView.separated(
                        itemCount: filteredDocs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final doc = filteredDocs[index];
                          final data = doc.data();
                          final isActive = _boolValue(data['isActive']);
                          final isMonetized =
                              _boolValue(data['isMonetizationEligible']);
                          final isCommerce =
                              _boolValue(data['isProductVideo']) ||
                                  _boolValue(data['isAnnouncement']);

                          return _SectionCard(
                            header: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusBadge(
                                  label: isActive ? 'Visible' : 'Masquée',
                                  color: isActive
                                      ? AppTheme.primary
                                      : AppTheme.gold,
                                ),
                                if (isCommerce)
                                  const _StatusBadge(
                                    label: 'Commerce',
                                    color: Color(0xFF4CC9F0),
                                  ),
                                _StatusBadge(
                                  label: isMonetized
                                      ? 'Monétisable'
                                      : 'Monétisation coupée',
                                  color: isMonetized
                                      ? const Color(0xFF4ADE80)
                                      : AppTheme.error,
                                ),
                                _StatusBadge(
                                  label: _formatDate(data['createdAt']),
                                  color: Colors.white38,
                                ),
                              ],
                            ),
                            title:
                                '@${(data['username'] ?? 'utilisateur').toString()}',
                            body: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (data['description'] ?? '')
                                          .toString()
                                          .trim()
                                          .isEmpty
                                      ? 'Aucune description'
                                      : (data['description'] ?? '').toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    _InfoPill(
                                      label:
                                          'Catégorie: ${(data['category'] ?? 'Autre').toString()}',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['viewsCount'])} vues',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['likesCount'])} likes',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['commentsCount'])} commentaires',
                                    ),
                                    if ((data['whatsappPhone'] ?? '')
                                        .toString()
                                        .trim()
                                        .isNotEmpty)
                                      _InfoPill(
                                        label:
                                            'WhatsApp ${data['whatsappPhone']}',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            actions: [
                              OutlinedButton.icon(
                                onPressed: () => _runAdminAction(
                                  context,
                                  action: () => doc.reference.update({
                                    'isActive': !isActive,
                                  }),
                                  successMessage: isActive
                                      ? 'Vidéo masquée'
                                      : 'Video republiquee',
                                ),
                                icon: Icon(
                                  isActive
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                label: Text(isActive ? 'Masquer' : 'Publier'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _runAdminAction(
                                  context,
                                  action: () => doc.reference.update({
                                    'isMonetizationEligible': !isMonetized,
                                  }),
                                  successMessage: isMonetized
                                      ? 'Monétisation retirée'
                                      : 'Monétisation réactivée',
                                ),
                                icon: const Icon(Icons.payments_outlined),
                                label: Text(
                                  isMonetized
                                      ? 'Couper gains'
                                      : 'Activer gains',
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final confirmed = await _confirmAdminAction(
                                    context,
                                    title: 'Supprimer cette vidéo ?',
                                    message:
                                        'La suppression retire aussi les likes, vues, commentaires et l\'annonce liee si elle existe.',
                                    confirmLabel: 'Supprimer',
                                  );
                                  if (!confirmed) return;
                                  await _runAdminAction(
                                    context,
                                    action: () => _uploadRepository
                                        .deleteVideoAsAdmin(doc.id),
                                    successMessage: 'Vidéo supprimée',
                                  );
                                },
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Supprimer'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.error,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _UsersPanel extends StatefulWidget {
  const _UsersPanel();

  @override
  State<_UsersPanel> createState() => _UsersPanelState();
}

class _UsersPanelState extends State<_UsersPanel> {
  final _searchCtrl = TextEditingController();
  String _filter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les utilisateurs',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = [...snapshot.data!.docs]..sort((a, b) =>
            _compareByDateDesc(a.data()['createdAt'], b.data()['createdAt']));

        final filteredDocs = docs.where((doc) {
          final data = doc.data();
          final query = _searchCtrl.text.trim().toLowerCase();
          final haystack = [
            data['username'],
            data['email'],
            data['phone'],
            data['uid'],
          ].join(' ').toLowerCase();
          final matchesQuery = query.isEmpty || haystack.contains(query);
          final isBlocked = _boolValue(data['isBlocked']);
          final isVerified = _boolValue(data['isVerified']);
          final isAdmin = _boolValue(data['isAdmin']);
          final matchesFilter = switch (_filter) {
            'blocked' => isBlocked,
            'unverified' => !isVerified,
            'admins' => isAdmin,
            _ => true,
          };
          return matchesQuery && matchesFilter;
        }).toList();

        final blockedCount =
            docs.where((doc) => _boolValue(doc.data()['isBlocked'])).length;
        final unverifiedCount =
            docs.where((doc) => !_boolValue(doc.data()['isVerified'])).length;
        final adminCount =
            docs.where((doc) => _boolValue(doc.data()['isAdmin'])).length;

        return _PanelShell(
          title: 'Gestion des comptes',
          subtitle:
              'Tous les statuts importants sont visibles et modifiables ici.',
          child: Column(
            children: [
              _FilterBar(
                controller: _searchCtrl,
                hintText: 'Rechercher par pseudo, email, telephone ou UID',
                filters: [
                  _FilterOption(
                    key: 'all',
                    label: 'Tous (${docs.length})',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  _FilterOption(
                    key: 'blocked',
                    label: 'Bloques ($blockedCount)',
                    selected: _filter == 'blocked',
                    onTap: () => setState(() => _filter = 'blocked'),
                  ),
                  _FilterOption(
                    key: 'unverified',
                    label: 'A verifier ($unverifiedCount)',
                    selected: _filter == 'unverified',
                    onTap: () => setState(() => _filter = 'unverified'),
                  ),
                  _FilterOption(
                    key: 'admins',
                    label: 'Admins ($adminCount)',
                    selected: _filter == 'admins',
                    onTap: () => setState(() => _filter = 'admins'),
                  ),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _MiniStatsStrip(
                items: [
                  ('Total', '${docs.length}'),
                  ('A verifier', '$unverifiedCount'),
                  ('Bloques', '$blockedCount'),
                  ('Admins', '$adminCount'),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: filteredDocs.isEmpty
                    ? const _PanelEmptyState(
                        title: 'Aucun utilisateur trouve',
                        subtitle:
                            'Les filtres actuels ne renvoient aucun compte.',
                      )
                    : ListView.separated(
                        itemCount: filteredDocs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final doc = filteredDocs[index];
                          final data = doc.data();
                          final isBlocked = _boolValue(data['isBlocked']);
                          final isVerified = _boolValue(data['isVerified']);
                          final isAdmin = _boolValue(data['isAdmin']);

                          return _SectionCard(
                            header: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusBadge(
                                  label: isAdmin ? 'Admin' : 'Utilisateur',
                                  color:
                                      isAdmin ? AppTheme.gold : Colors.white38,
                                ),
                                _StatusBadge(
                                  label: isVerified ? 'Verifie' : 'Non verifie',
                                  color: isVerified
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF4CC9F0),
                                ),
                                _StatusBadge(
                                  label: isBlocked ? 'Bloque' : 'Actif',
                                  color: isBlocked
                                      ? AppTheme.error
                                      : AppTheme.primary,
                                ),
                                _StatusBadge(
                                  label: _formatDate(data['createdAt']),
                                  color: Colors.white38,
                                ),
                              ],
                            ),
                            title:
                                '@${(data['username'] ?? 'utilisateur').toString()}',
                            body: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (data['email'] ?? '')
                                          .toString()
                                          .trim()
                                          .isEmpty
                                      ? 'Aucune adresse email'
                                      : (data['email'] ?? '').toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Telephone: ${(data['phone'] ?? 'non renseigne').toString()}',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['videosCount'])} vidéos',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['followersCount'])} followers',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['followingCount'])} abonnements',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['coins'])} coins',
                                    ),
                                    _InfoPill(
                                      label:
                                          '${_intValue(data['pointsParrainage'])} points parrainage',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            actions: [
                              OutlinedButton.icon(
                                onPressed: () => _runAdminAction(
                                  context,
                                  action: () => doc.reference.update({
                                    'isVerified': !isVerified,
                                  }),
                                  successMessage: isVerified
                                      ? 'Badge verifie retire'
                                      : 'Compte verifie',
                                ),
                                icon: const Icon(Icons.verified_user_outlined),
                                label: Text(
                                    isVerified ? 'Retirer badge' : 'Verifier'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _runAdminAction(
                                  context,
                                  action: () => doc.reference.update({
                                    'isBlocked': !isBlocked,
                                  }),
                                  successMessage: isBlocked
                                      ? 'Compte debloque'
                                      : 'Compte bloque',
                                ),
                                icon: Icon(
                                  isBlocked
                                      ? Icons.lock_open_outlined
                                      : Icons.lock_outline,
                                ),
                                label:
                                    Text(isBlocked ? 'Debloquer' : 'Bloquer'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _runAdminAction(
                                  context,
                                  action: () => doc.reference.update({
                                    'isAdmin': !isAdmin,
                                  }),
                                  successMessage: isAdmin
                                      ? 'Droits admin retires'
                                      : 'Compte promu admin',
                                ),
                                icon: const Icon(
                                    Icons.admin_panel_settings_outlined),
                                label: Text(
                                    isAdmin ? 'Retirer admin' : 'Rendre admin'),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdsPanel extends StatefulWidget {
  const _AdsPanel();

  @override
  State<_AdsPanel> createState() => _AdsPanelState();
}

class _AdsPanelState extends State<_AdsPanel> {
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _messageCtrl = TextEditingController(
    text: 'Bonjour, je viens de voir votre annonce sur BVibe.',
  );
  final _ctaCtrl = TextEditingController(text: 'Contacter sur WhatsApp');
  final _priorityCtrl = TextEditingController(text: '1');
  final _listingSearchCtrl = TextEditingController();
  final _adSearchCtrl = TextEditingController();

  String _mode = 'listings';
  String _editingAdId = '';
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _imageCtrl.dispose();
    _phoneCtrl.dispose();
    _messageCtrl.dispose();
    _ctaCtrl.dispose();
    _priorityCtrl.dispose();
    _listingSearchCtrl.dispose();
    _adSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAd() async {
    if (_titleCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().isEmpty) {
      _showAdminSnackBar(
        context,
        message: 'Le titre et le numero WhatsApp sont obligatoires.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    final isEditing = _editingAdId.isNotEmpty;
    final payload = {
      'title': _titleCtrl.text.trim(),
      'description': _descriptionCtrl.text.trim(),
      'imageUrl': _imageCtrl.text.trim(),
      'whatsappPhone': _phoneCtrl.text.trim(),
      'whatsappMessage': _messageCtrl.text.trim(),
      'ctaLabel': _ctaCtrl.text.trim().isEmpty
          ? 'Contacter sur WhatsApp'
          : _ctaCtrl.text.trim(),
      'priority': int.tryParse(_priorityCtrl.text.trim()) ?? 1,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (!isEditing) {
        await FirebaseFirestore.instance
            .collection(AppConstants.adsCollection)
            .add({
          ...payload,
          'isActive': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseFirestore.instance
            .collection(AppConstants.adsCollection)
            .doc(_editingAdId)
            .update(payload);
      }

      if (!mounted) return;
      _resetAdForm();
      _showAdminSnackBar(
        context,
        message: isEditing ? 'Campagne mise à jour' : 'Campagne enregistrée',
      );
    } catch (error) {
      if (!mounted) return;
      _showAdminSnackBar(
        context,
        message: _readableError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _startEditingAd(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    setState(() {
      _editingAdId = doc.id;
      _titleCtrl.text = (data['title'] ?? '').toString();
      _descriptionCtrl.text = (data['description'] ?? '').toString();
      _imageCtrl.text = (data['imageUrl'] ?? '').toString();
      _phoneCtrl.text = (data['whatsappPhone'] ?? '').toString();
      _messageCtrl.text = (data['whatsappMessage'] ??
              'Bonjour, je viens de voir votre annonce sur BVibe.')
          .toString();
      _ctaCtrl.text = (data['ctaLabel'] ?? 'Contacter sur WhatsApp').toString();
      _priorityCtrl.text = '${_intValue(data['priority'], fallback: 1)}';
      _mode = 'campaigns';
    });
  }

  void _resetAdForm() {
    setState(() {
      _editingAdId = '';
      _titleCtrl.clear();
      _descriptionCtrl.clear();
      _imageCtrl.clear();
      _phoneCtrl.clear();
      _messageCtrl.text = 'Bonjour, je viens de voir votre annonce sur BVibe.';
      _ctaCtrl.text = 'Contacter sur WhatsApp';
      _priorityCtrl.text = '1';
    });
  }

  Future<void> _setListingStatus(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String status,
  ) async {
    final data = doc.data() ?? {};
    final videoId = (data['videoId'] ?? '').toString();
    final batch = FirebaseFirestore.instance.batch();
    batch.update(doc.reference, {
      'statut': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (videoId.isNotEmpty) {
      batch.set(
        FirebaseFirestore.instance
            .collection(AppConstants.videosCollection)
            .doc(videoId),
        {
          'isActive': status == 'active',
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> _setListingBoost(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required bool boost,
  }) async {
    final data = doc.data() ?? {};
    final videoId = (data['videoId'] ?? '').toString();
    final now = DateTime.now();
    final expiry = Timestamp.fromDate(now.add(const Duration(days: 30)));
    final batch = FirebaseFirestore.instance.batch();
    batch.update(doc.reference, {
      'isBoosted': boost,
      'boostedAt': boost ? FieldValue.serverTimestamp() : null,
      'boostExpiryDate': boost ? expiry : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (videoId.isNotEmpty) {
      batch.set(
        FirebaseFirestore.instance
            .collection(AppConstants.videosCollection)
            .doc(videoId),
        {
          'isBoosted': boost,
          'boostExpiryDate': boost ? expiry : null,
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> _deleteListing(
      DocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data() ?? {};
    final videoId = (data['videoId'] ?? '').toString();
    await doc.reference.delete();
    if (videoId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection(AppConstants.videosCollection)
          .doc(videoId)
          .set({
        'isActive': false,
      }, SetOptions(merge: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PanelShell(
      title: 'Annonces et campagnes',
      subtitle:
          'Vous pilotez ici les annonces des utilisateurs et les campagnes internes.',
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Annonces utilisateurs'),
                  selected: _mode == 'listings',
                  selectedColor: AppTheme.primary,
                  backgroundColor: const Color(0xFF171717),
                  labelStyle: TextStyle(
                    color: _mode == 'listings' ? Colors.white : Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color:
                        _mode == 'listings' ? AppTheme.primary : Colors.white10,
                  ),
                  onSelected: (_) => setState(() => _mode = 'listings'),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: Text(_editingAdId.isEmpty
                      ? 'Campagnes sponsorisees'
                      : 'Edition campagne'),
                  selected: _mode == 'campaigns',
                  selectedColor: AppTheme.primary,
                  backgroundColor: const Color(0xFF171717),
                  labelStyle: TextStyle(
                    color: _mode == 'campaigns' ? Colors.white : Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color: _mode == 'campaigns'
                        ? AppTheme.primary
                        : Colors.white10,
                  ),
                  onSelected: (_) => setState(() => _mode = 'campaigns'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _mode == 'listings'
                ? _buildListingsView(context)
                : _buildCampaignsView(context),
          ),
        ],
      ),
    );
  }

  Widget _buildListingsView(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.annoncesCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les annonces',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = [...snapshot.data!.docs]..sort((a, b) =>
            _compareByDateDesc(a.data()['createdAt'], b.data()['createdAt']));
        final filtered = docs.where((doc) {
          final data = doc.data();
          final query = _listingSearchCtrl.text.trim().toLowerCase();
          if (query.isEmpty) return true;
          final haystack = [
            data['titre'],
            data['ville'],
            data['quartier'],
            data['auteurUsername'],
            data['whatsapp'],
          ].join(' ').toLowerCase();
          return haystack.contains(query);
        }).toList();
        final activeCount = docs
            .where((doc) => (doc.data()['statut'] ?? 'active') == 'active')
            .length;
        final boostedCount = docs.where((doc) {
          final data = doc.data();
          if (data['isBoosted'] != true) return false;
          final expiry = _dateValue(data['boostExpiryDate']);
          return expiry == null || expiry.isAfter(DateTime.now());
        }).length;

        return Column(
          children: [
            _FilterBar(
              controller: _listingSearchCtrl,
              hintText:
                  'Rechercher par titre, ville, quartier, auteur ou WhatsApp',
              filters: [
                _FilterOption(
                  key: 'active',
                  label: 'Actives ($activeCount)',
                  selected: false,
                  onTap: () => setState(() {
                    _listingSearchCtrl.clear();
                  }),
                ),
              ],
              onChanged: (_) => setState(() {}),
              compact: true,
            ),
            const SizedBox(height: 14),
            _MiniStatsStrip(
              items: [
                ('Total', '${docs.length}'),
                ('Actives', '$activeCount'),
                ('Boostees', '$boostedCount'),
                ('Masquées', '${docs.length - activeCount}'),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: filtered.isEmpty
                  ? const _PanelEmptyState(
                      title: 'Aucune annonce utilisateur',
                      subtitle: 'Aucune annonce ne correspond à la recherche.',
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final doc = filtered[index];
                        final data = doc.data();
                        final isActive =
                            (data['statut'] ?? 'active') == 'active';
                        final isBoosted = data['isBoosted'] == true &&
                            ((_dateValue(data['boostExpiryDate']) == null) ||
                                _dateValue(data['boostExpiryDate'])!
                                    .isAfter(DateTime.now()));

                        return _SectionCard(
                          header: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _StatusBadge(
                                label: isActive ? 'Active' : 'Masquée',
                                color:
                                    isActive ? AppTheme.primary : AppTheme.gold,
                              ),
                              if (isBoosted)
                                const _StatusBadge(
                                  label: 'Boostee',
                                  color: AppTheme.gold,
                                ),
                              _StatusBadge(
                                label: _formatDate(data['createdAt']),
                                color: Colors.white38,
                              ),
                            ],
                          ),
                          title: (data['titre'] ?? 'Annonce sans titre')
                              .toString(),
                          body: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_intValue(data['prix'])} FCFA',
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  _InfoPill(
                                    label:
                                        'Auteur: ${(data['auteurUsername'] ?? '').toString()}',
                                  ),
                                  _InfoPill(
                                    label:
                                        '${(data['ville'] ?? '').toString()} / ${(data['quartier'] ?? '').toString()}',
                                  ),
                                  _InfoPill(
                                    label:
                                        'WhatsApp ${(data['whatsapp'] ?? '').toString()}',
                                  ),
                                  _InfoPill(
                                    label:
                                        'Catégorie ${(data['categorie'] ?? '').toString()}',
                                  ),
                                ],
                              ),
                            ],
                          ),
                          actions: [
                            OutlinedButton.icon(
                              onPressed: () => _runAdminAction(
                                context,
                                action: () => _setListingStatus(
                                  doc,
                                  isActive ? 'masquee' : 'active',
                                ),
                                successMessage: isActive
                                    ? 'Annonce masquee'
                                    : 'Annonce réactivée',
                              ),
                              icon: Icon(
                                isActive
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              label: Text(isActive ? 'Masquer' : 'Reactiver'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _runAdminAction(
                                context,
                                action: () => _setListingBoost(
                                  doc,
                                  boost: !isBoosted,
                                ),
                                successMessage: isBoosted
                                    ? 'Boost retire'
                                    : 'Annonce boostee (30 jours)',
                              ),
                              icon: Icon(
                                isBoosted
                                    ? Icons.rocket_launch
                                    : Icons.rocket_launch_outlined,
                              ),
                              label:
                                  Text(isBoosted ? 'Retirer boost' : 'Booster'),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final confirmed = await _confirmAdminAction(
                                  context,
                                  title: 'Supprimer cette annonce ?',
                                  message:
                                      'L\'annonce sera retirée de la liste publique et la vidéo associée sera désactivée.',
                                  confirmLabel: 'Supprimer',
                                );
                                if (!confirmed) return;
                                await _runAdminAction(
                                  context,
                                  action: () => _deleteListing(doc),
                                  successMessage: 'Annonce supprimée',
                                );
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Supprimer'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.error,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCampaignsView(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.adsCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les campagnes',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = [...snapshot.data!.docs]..sort((a, b) {
            final priorityCompare = _intValue(b.data()['priority'])
                .compareTo(_intValue(a.data()['priority']));
            if (priorityCompare != 0) return priorityCompare;
            return _compareByDateDesc(
                a.data()['createdAt'], b.data()['createdAt']);
          });
        final filtered = docs.where((doc) {
          final data = doc.data();
          final query = _adSearchCtrl.text.trim().toLowerCase();
          if (query.isEmpty) return true;
          final haystack = [
            data['title'],
            data['description'],
            data['whatsappPhone'],
          ].join(' ').toLowerCase();
          return haystack.contains(query);
        }).toList();
        final activeCount =
            docs.where((doc) => _boolValue(doc.data()['isActive'])).length;

        return SingleChildScrollView(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF181818),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _editingAdId.isEmpty
                                    ? 'Nouvelle campagne'
                                    : 'Edition campagne',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Creer ou modifier une campagne sans repasser par la base.',
                                style: TextStyle(color: Colors.white54),
                              ),
                            ],
                          ),
                        ),
                        if (_editingAdId.isNotEmpty)
                          TextButton(
                            onPressed: _resetAdForm,
                            child: const Text('Annuler edition'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _FormFieldBox(
                          width: 260,
                          child: TextField(
                            controller: _titleCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Titre'),
                          ),
                        ),
                        _FormFieldBox(
                          width: 260,
                          child: TextField(
                            controller: _phoneCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Numéro WhatsApp',
                            ),
                          ),
                        ),
                        _FormFieldBox(
                          width: 120,
                          child: TextField(
                            controller: _priorityCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Priorite'),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descriptionCtrl,
                      minLines: 2,
                      maxLines: 3,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _imageCtrl,
                      decoration: const InputDecoration(labelText: 'Image URL'),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _FormFieldBox(
                          width: 250,
                          child: TextField(
                            controller: _ctaCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Texte du bouton',
                            ),
                          ),
                        ),
                        _FormFieldBox(
                          width: 420,
                          child: TextField(
                            controller: _messageCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Message WhatsApp',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _saveAd,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _saving
                              ? 'Enregistrement...'
                              : _editingAdId.isEmpty
                                  ? 'Creer campagne'
                                  : 'Mettre a jour',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _FilterBar(
                controller: _adSearchCtrl,
                hintText: 'Rechercher une campagne',
                filters: [
                  _FilterOption(
                    key: 'ads',
                    label: 'Total (${docs.length})',
                    selected: false,
                    onTap: () => setState(() {
                      _adSearchCtrl.clear();
                    }),
                  ),
                  _FilterOption(
                    key: 'activeAds',
                    label: 'Actives ($activeCount)',
                    selected: false,
                    onTap: () {},
                  ),
                ],
                onChanged: (_) => setState(() {}),
                compact: true,
              ),
              const SizedBox(height: 14),
              _MiniStatsStrip(
                items: [
                  ('Total', '${docs.length}'),
                  ('Actives', '$activeCount'),
                  ('Inactives', '${docs.length - activeCount}'),
                ],
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                const SizedBox(
                  height: 220,
                  child: _PanelEmptyState(
                    title: 'Aucune campagne',
                    subtitle: 'Commencez par creer une campagne interne.',
                  ),
                )
              else
                ListView.separated(
                  itemCount: filtered.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = filtered[index];
                    final data = doc.data();
                    final isActive = _boolValue(data['isActive']);

                    return _SectionCard(
                      header: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _StatusBadge(
                            label: isActive ? 'Active' : 'Inactive',
                            color: isActive ? AppTheme.primary : AppTheme.gold,
                          ),
                          _StatusBadge(
                            label:
                                'Priorite ${_intValue(data['priority'], fallback: 1)}',
                            color: const Color(0xFF4CC9F0),
                          ),
                        ],
                      ),
                      title: (data['title'] ?? 'Campagne').toString(),
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (data['description'] ?? '')
                                    .toString()
                                    .trim()
                                    .isEmpty
                                ? 'Aucune description'
                                : (data['description'] ?? '').toString(),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _InfoPill(
                                label:
                                    'WhatsApp ${(data['whatsappPhone'] ?? '').toString()}',
                              ),
                              _InfoPill(
                                label:
                                    (data['ctaLabel'] ?? '').toString().isEmpty
                                        ? 'CTA non renseigne'
                                        : (data['ctaLabel'] ?? '').toString(),
                              ),
                              if ((data['imageUrl'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                const _InfoPill(label: 'Image fournie'),
                            ],
                          ),
                        ],
                      ),
                      actions: [
                        OutlinedButton.icon(
                          onPressed: () => _startEditingAd(doc),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Editer'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _runAdminAction(
                            context,
                            action: () => doc.reference.update({
                              'isActive': !isActive,
                              'updatedAt': FieldValue.serverTimestamp(),
                            }),
                            successMessage: isActive
                                ? 'Campagne désactivée'
                                : 'Campagne réactivée',
                          ),
                          icon: Icon(
                            isActive
                                ? Icons.pause_circle_outline
                                : Icons.play_circle_outline,
                          ),
                          label: Text(isActive ? 'Desactiver' : 'Activer'),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final confirmed = await _confirmAdminAction(
                              context,
                              title: 'Supprimer cette campagne ?',
                              message:
                                  'Cette campagne disparaitra immediatement des contenus sponsorises.',
                              confirmLabel: 'Supprimer',
                            );
                            if (!confirmed) return;
                            await _runAdminAction(
                              context,
                              action: () => doc.reference.delete(),
                              successMessage: 'Campagne supprimée',
                            );
                          },
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Supprimer'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.error,
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _WithdrawalsPanel extends StatefulWidget {
  const _WithdrawalsPanel();

  @override
  State<_WithdrawalsPanel> createState() => _WithdrawalsPanelState();
}

class _WithdrawalsPanelState extends State<_WithdrawalsPanel> {
  final _searchCtrl = TextEditingController();
  String _filter = 'pending';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateStatus(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String status,
  ) async {
    await doc.reference.update({
      'status': status,
      'processedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.transactionsCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les retraits',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = snapshot.data!.docs
            .where(
                (doc) => _isCashoutType((doc.data()['type'] ?? '').toString()))
            .toList()
          ..sort((a, b) =>
              _compareByDateDesc(a.data()['createdAt'], b.data()['createdAt']));

        final filtered = docs.where((doc) {
          final data = doc.data();
          final status = (data['status'] ?? 'pending').toString();
          final query = _searchCtrl.text.trim().toLowerCase();
          final haystack = [
            data['uid'],
            data['mobileMoneyNumber'],
            data['operator'],
            data['counterpartyUsername'],
          ].join(' ').toLowerCase();
          final matchesQuery = query.isEmpty || haystack.contains(query);
          final matchesFilter = _filter == 'all' || status == _filter;
          return matchesQuery && matchesFilter;
        }).toList();

        final pendingDocs = docs
            .where((doc) => (doc.data()['status'] ?? 'pending') == 'pending')
            .toList();
        final completedCount = docs
            .where((doc) => (doc.data()['status'] ?? '') == 'completed')
            .length;
        final rejectedCount = docs
            .where((doc) => (doc.data()['status'] ?? '') == 'rejected')
            .length;
        final pendingAmount = pendingDocs.fold<int>(
          0,
          (sum, doc) => sum + _intValue(doc.data()['fcfa']),
        );

        return _PanelShell(
          title: 'Retraits et paiements',
          subtitle:
              'Les retraits sont filtrés localement pour éviter les blocages d\'index Firestore.',
          child: Column(
            children: [
              _FilterBar(
                controller: _searchCtrl,
                hintText: 'Rechercher par UID, numero ou operateur',
                filters: [
                  _FilterOption(
                    key: 'pending',
                    label: 'En attente (${pendingDocs.length})',
                    selected: _filter == 'pending',
                    onTap: () => setState(() => _filter = 'pending'),
                  ),
                  _FilterOption(
                    key: 'completed',
                    label: 'Validés ($completedCount)',
                    selected: _filter == 'completed',
                    onTap: () => setState(() => _filter = 'completed'),
                  ),
                  _FilterOption(
                    key: 'rejected',
                    label: 'Rejetés ($rejectedCount)',
                    selected: _filter == 'rejected',
                    onTap: () => setState(() => _filter = 'rejected'),
                  ),
                  _FilterOption(
                    key: 'all',
                    label: 'Tous (${docs.length})',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _MiniStatsStrip(
                items: [
                  ('Demandes', '${docs.length}'),
                  ('En attente', '${pendingDocs.length}'),
                  ('A payer', '$pendingAmount FCFA'),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: filtered.isEmpty
                    ? const _PanelEmptyState(
                        title: 'Aucune demande de retrait',
                        subtitle:
                            'Le filtre selectionne ne contient aucun element.',
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final doc = filtered[index];
                          final data = doc.data();
                          final status =
                              (data['status'] ?? 'pending').toString();
                          final isPending = status == 'pending';
                          final isCompleted = status == 'completed';

                          return _SectionCard(
                            header: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusBadge(
                                  label: _cashoutLabel(
                                    (data['type'] ?? 'withdrawal').toString(),
                                  ),
                                  color: const Color(0xFF4CC9F0),
                                ),
                                _StatusBadge(
                                  label: _withdrawalStatusLabel(status),
                                  color: _withdrawalStatusColor(status),
                                ),
                                _StatusBadge(
                                  label: _formatDate(data['createdAt']),
                                  color: Colors.white38,
                                ),
                              ],
                            ),
                            title: '${_intValue(data['fcfa'])} FCFA',
                            body: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'UID ${(data['uid'] ?? '').toString()}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${(data['operator'] ?? '').toString()} | ${(data['mobileMoneyNumber'] ?? '').toString()}',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    if (_intValue(data['coins']) != 0)
                                      _InfoPill(
                                        label:
                                            '${_intValue(data['coins']).abs()} coins',
                                      ),
                                    if (_intValue(data['points']) != 0)
                                      _InfoPill(
                                        label:
                                            '${_intValue(data['points']).abs()} points',
                                      ),
                                    _InfoPill(
                                      label:
                                          'Statut ${_withdrawalStatusLabel(status)}',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            actions: [
                              if (!isCompleted)
                                OutlinedButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () =>
                                        _updateStatus(doc, 'completed'),
                                    successMessage: 'Retrait valide',
                                  ),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Valider'),
                                ),
                              if (status != 'rejected')
                                OutlinedButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () =>
                                        _updateStatus(doc, 'rejected'),
                                    successMessage: 'Retrait rejete',
                                  ),
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: const Text('Rejeter'),
                                ),
                              if (!isPending)
                                TextButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () => _updateStatus(doc, 'pending'),
                                    successMessage: 'Retrait remis en attente',
                                  ),
                                  icon: const Icon(Icons.refresh_outlined),
                                  label: const Text('Remettre en attente'),
                                ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DicoModerationPanel extends StatefulWidget {
  const _DicoModerationPanel();

  @override
  State<_DicoModerationPanel> createState() => _DicoModerationPanelState();
}

class _DicoModerationPanelState extends State<_DicoModerationPanel> {
  final _searchCtrl = TextEditingController();
  String _filter = 'en_attente';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateStatus(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String status,
  ) async {
    await doc.reference.update({
      'statut': status,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.dicoVibeCollection)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger les expressions',
            error: snapshot.error,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        final docs = [...snapshot.data!.docs]..sort(
            (a, b) => _compareByDateDesc(
              a.data()['createdAt'],
              b.data()['createdAt'],
            ),
          );

        final pendingCount = docs
            .where(
                (doc) => (doc.data()['statut'] ?? 'en_attente') == 'en_attente')
            .length;
        final approvedCount = docs
            .where((doc) => (doc.data()['statut'] ?? '') == 'valide')
            .length;
        final rejectedCount = docs
            .where((doc) => (doc.data()['statut'] ?? '') == 'rejete')
            .length;

        final filtered = docs.where((doc) {
          final data = doc.data();
          final status = (data['statut'] ?? 'en_attente').toString();
          final query = _searchCtrl.text.trim().toLowerCase();
          final haystack = [
            data['mot'],
            data['traduction'],
            data['langue'],
            data['auteurId'],
          ].join(' ').toLowerCase();
          final matchesQuery = query.isEmpty || haystack.contains(query);
          final matchesFilter = _filter == 'all' || status == _filter;
          return matchesQuery && matchesFilter;
        }).toList();

        return _PanelShell(
          title: 'Expressions locales',
          subtitle:
              'Validation en temps reel des soumissions utilisateurs (approve/reject).',
          child: Column(
            children: [
              _FilterBar(
                controller: _searchCtrl,
                hintText: 'Rechercher par mot, traduction, langue ou auteur',
                filters: [
                  _FilterOption(
                    key: 'en_attente',
                    label: 'En attente ($pendingCount)',
                    selected: _filter == 'en_attente',
                    onTap: () => setState(() => _filter = 'en_attente'),
                  ),
                  _FilterOption(
                    key: 'valide',
                    label: 'Validées ($approvedCount)',
                    selected: _filter == 'valide',
                    onTap: () => setState(() => _filter = 'valide'),
                  ),
                  _FilterOption(
                    key: 'rejete',
                    label: 'Rejetées ($rejectedCount)',
                    selected: _filter == 'rejete',
                    onTap: () => setState(() => _filter = 'rejete'),
                  ),
                  _FilterOption(
                    key: 'all',
                    label: 'Toutes (${docs.length})',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _MiniStatsStrip(
                items: [
                  ('Total', '${docs.length}'),
                  ('En attente', '$pendingCount'),
                  ('Validées', '$approvedCount'),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: filtered.isEmpty
                    ? const _PanelEmptyState(
                        title: 'Aucune expression à modérer',
                        subtitle:
                            'Le filtre selectionne ne contient aucun element.',
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final doc = filtered[index];
                          final data = doc.data();
                          final status =
                              (data['statut'] ?? 'en_attente').toString();
                          final hasAudio = (data['audioUrl'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty;
                          final isPending = status == 'en_attente';

                          return _SectionCard(
                            header: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusBadge(
                                  label: _dicoStatusLabel(status),
                                  color: _dicoStatusColor(status),
                                ),
                                _StatusBadge(
                                  label: _formatDate(data['createdAt']),
                                  color: Colors.white38,
                                ),
                                _StatusBadge(
                                  label: hasAudio ? 'Avec vocal' : 'Sans vocal',
                                  color: hasAudio
                                      ? const Color(0xFF4CC9F0)
                                      : Colors.white38,
                                ),
                              ],
                            ),
                            title: (data['mot'] ?? '').toString(),
                            body: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (data['traduction'] ?? '').toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    _InfoPill(
                                      label:
                                          'Langue ${(data['langue'] ?? '').toString().toUpperCase()}',
                                    ),
                                    _InfoPill(
                                      label:
                                          'Auteur ${(data['auteurId'] ?? '').toString()}',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            actions: [
                              if (status != 'valide')
                                OutlinedButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () => _updateStatus(doc, 'valide'),
                                    successMessage: 'Expression validee',
                                  ),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Valider'),
                                ),
                              if (status != 'rejete')
                                OutlinedButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () => _updateStatus(doc, 'rejete'),
                                    successMessage: 'Expression rejetee',
                                  ),
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: const Text('Rejeter'),
                                ),
                              if (!isPending)
                                TextButton.icon(
                                  onPressed: () => _runAdminAction(
                                    context,
                                    action: () =>
                                        _updateStatus(doc, 'en_attente'),
                                    successMessage:
                                        'Expression remise en attente',
                                  ),
                                  icon: const Icon(Icons.refresh_outlined),
                                  label: const Text('Remettre en attente'),
                                ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SystemPanel extends StatelessWidget {
  const _SystemPanel();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .snapshots(),
      builder: (context, usersSnapshot) {
        if (usersSnapshot.hasError) {
          return _PanelErrorState(
            title: 'Impossible de charger le système',
            error: usersSnapshot.error,
          );
        }
        if (!usersSnapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection(AppConstants.videosCollection)
              .snapshots(),
          builder: (context, videosSnapshot) {
            if (videosSnapshot.hasError) {
              return _PanelErrorState(
                title: 'Impossible de charger le système',
                error: videosSnapshot.error,
              );
            }
            if (!videosSnapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              );
            }

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection(AppConstants.transactionsCollection)
                  .snapshots(),
              builder: (context, transactionsSnapshot) {
                if (transactionsSnapshot.hasError) {
                  return _PanelErrorState(
                    title: 'Impossible de charger le système',
                    error: transactionsSnapshot.error,
                  );
                }
                if (!transactionsSnapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  );
                }

                final users = usersSnapshot.data!.docs;
                final videos = videosSnapshot.data!.docs;
                final transactions = transactionsSnapshot.data!.docs;

                final blockedUsers = users
                    .where((doc) => _boolValue(doc.data()['isBlocked']))
                    .length;
                final adminUsers = users
                    .where((doc) => _boolValue(doc.data()['isAdmin']))
                    .length;
                final activeVideos = videos
                    .where((doc) => _boolValue(doc.data()['isActive']))
                    .length;
                final hiddenVideos = videos.length - activeVideos;
                final totalViews = videos.fold<int>(
                  0,
                  (sum, doc) => sum + _intValue(doc.data()['viewsCount']),
                );
                final totalLikes = videos.fold<int>(
                  0,
                  (sum, doc) => sum + _intValue(doc.data()['likesCount']),
                );
                final pendingTransactions = transactions
                    .where((doc) =>
                        _isCashoutType((doc.data()['type'] ?? '').toString()) &&
                        (doc.data()['status'] ?? 'pending') == 'pending')
                    .toList();
                final pendingAmount = pendingTransactions.fold<int>(
                  0,
                  (sum, doc) => sum + _intValue(doc.data()['fcfa']),
                );

                return _PanelShell(
                  title: 'Vision système',
                  subtitle:
                      'Vue synthetique de la plateforme pour agir rapidement sur les priorites.',
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MiniStatsStrip(
                          items: [
                            ('Admins', '$adminUsers'),
                            ('Utilisateurs bloqués', '$blockedUsers'),
                            ('Vidéos cachées', '$hiddenVideos'),
                            (
                              'Retraits urgents',
                              '${pendingTransactions.length}'
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth >= 900;
                            final cardWidth = isWide
                                ? (constraints.maxWidth - 12) / 2
                                : constraints.maxWidth;

                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: cardWidth,
                                  child: const _SystemInfoCard(
                                    title: 'Santé modération',
                                    lines: [
                                      'L\'admin peut maintenant modérer vidéos, comptes, annonces et retraits sans ouvrir Firestore.',
                                      'Les listes sont filtrées côté interface pour éviter les blocages de requêtes indexées.',
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SystemInfoCard(
                                    title: 'Trafic plateforme',
                                    lines: [
                                      '$totalViews vues cumulees',
                                      '$totalLikes likes cumules',
                                      '$activeVideos vidéos visibles actuellement',
                                      '$hiddenVideos vidéos masquées',
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SystemInfoCard(
                                    title: 'Paiements',
                                    lines: [
                                      '${pendingTransactions.length} retraits ou cashouts en attente',
                                      '$pendingAmount FCFA restent a valider',
                                      'Le statut peut etre remis en attente depuis le dashboard si besoin.',
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SystemInfoCard(
                                    title: 'Priorités conseillées',
                                    lines: [
                                      if (pendingTransactions.isNotEmpty)
                                        'Traiter les retraits en attente pour éviter une dette opérationnelle.'
                                      else
                                        'Aucun retrait urgent en attente actuellement.',
                                      if (blockedUsers > 0)
                                        '$blockedUsers comptes sont bloqués et peuvent mériter une revue.'
                                      else
                                        'Aucun compte bloque en ce moment.',
                                      if (hiddenVideos > 0)
                                        '$hiddenVideos vidéos sont masquées et restent accessibles au suivi admin.',
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _SystemInfoCard extends StatelessWidget {
  final String title;
  final List<String> lines;

  const _SystemInfoCard({
    required this.title,
    required this.lines,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF181818),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.circle,
                      size: 6,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      line,
                      style:
                          const TextStyle(color: Colors.white70, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PanelShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _PanelShell({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white54, height: 1.45),
        ),
        const SizedBox(height: 18),
        Expanded(child: child),
      ],
    );
  }
}

class _PanelErrorState extends StatelessWidget {
  final String title;
  final Object? error;

  const _PanelErrorState({
    required this.title,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1313),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.error.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppTheme.error, size: 34),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _readableError(error),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;

  const _PanelEmptyState({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inbox_outlined,
            color: Colors.white38,
            size: 34,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget header;
  final String title;
  final Widget body;
  final List<Widget> actions;

  const _SectionCard({
    required this.header,
    required this.title,
    required this.body,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF181818),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          body,
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: actions,
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final List<_FilterOption> filters;
  final ValueChanged<String> onChanged;
  final bool compact;

  const _FilterBar({
    required this.controller,
    required this.hintText,
    required this.filters,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.04),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: Colors.white10),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: Colors.white10),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: AppTheme.primary),
            ),
          ),
        ),
        if (!compact || filters.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filters
                .map(
                  (filter) => ChoiceChip(
                    label: Text(filter.label),
                    selected: filter.selected,
                    selectedColor: AppTheme.primary,
                    backgroundColor: const Color(0xFF171717),
                    side: BorderSide(
                      color:
                          filter.selected ? AppTheme.primary : Colors.white10,
                    ),
                    labelStyle: TextStyle(
                      color: filter.selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => filter.onTap(),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}

class _FilterOption {
  final String key;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterOption({
    required this.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
}

class _MiniStatsStrip extends StatelessWidget {
  final List<(String, String)> items;

  const _MiniStatsStrip({
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in items) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.$1, style: const TextStyle(color: Colors.white54)),
                  const SizedBox(height: 4),
                  Text(
                    item.$2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color == Colors.white38 ? Colors.white70 : color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final String label;

  const _InfoPill({
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white70),
      ),
    );
  }
}

class _FormFieldBox extends StatelessWidget {
  final double width;
  final Widget child;

  const _FormFieldBox({
    required this.width,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: child,
    );
  }
}

_AdminSectionConfig _sectionFor(String key) {
  return _adminSections.firstWhere(
    (section) => section.key == key,
    orElse: () => _adminSections.first,
  );
}

int _compareByDateDesc(dynamic left, dynamic right) {
  final leftDate = _dateValue(left);
  final rightDate = _dateValue(right);
  if (leftDate == null && rightDate == null) return 0;
  if (leftDate == null) return 1;
  if (rightDate == null) return -1;
  return rightDate.compareTo(leftDate);
}

DateTime? _dateValue(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

int _intValue(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

bool _boolValue(dynamic value) {
  if (value is bool) return value;
  return '$value'.toLowerCase() == 'true';
}

String _formatDate(dynamic value) {
  final date = _dateValue(value);
  if (date == null) return 'Date inconnue';
  return DateFormat(_kAdminDatePattern).format(date.toLocal());
}

bool _isCashoutType(String type) {
  return type == 'withdrawal' || type == 'referral_cashout';
}

String _cashoutLabel(String type) {
  if (type == 'referral_cashout') return 'Cashout parrainage';
  return 'Retrait';
}

String _withdrawalStatusLabel(String status) {
  switch (status) {
    case 'completed':
      return 'Valide';
    case 'rejected':
      return 'Rejeté';
    case 'pending':
    default:
      return 'En attente';
  }
}

Color _withdrawalStatusColor(String status) {
  switch (status) {
    case 'completed':
      return const Color(0xFF4ADE80);
    case 'rejected':
      return AppTheme.error;
    case 'pending':
    default:
      return AppTheme.gold;
  }
}

String _dicoStatusLabel(String status) {
  switch (status) {
    case 'valide':
      return 'Validée';
    case 'rejete':
      return 'Rejetée';
    case 'en_attente':
    default:
      return 'En attente';
  }
}

Color _dicoStatusColor(String status) {
  switch (status) {
    case 'valide':
      return const Color(0xFF4ADE80);
    case 'rejete':
      return AppTheme.error;
    case 'en_attente':
    default:
      return AppTheme.gold;
  }
}

String _readableError(Object? error) {
  final text = (error ?? 'Erreur inconnue').toString();
  if (text.contains('failed-precondition')) {
    return 'Firestore demande probablement un index manquant. Le dashboard affiche maintenant les erreurs au lieu de rester vide.';
  }
  if (text.length <= 180) return text;
  return '${text.substring(0, 180)}...';
}

void _showAdminSnackBar(
  BuildContext context, {
  required String message,
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor:
          isError ? const Color(0xFF7F1D1D) : const Color(0xFF1F2937),
    ),
  );
}

Future<void> _runAdminAction(
  BuildContext context, {
  required Future<void> Function() action,
  required String successMessage,
}) async {
  try {
    await action();
    if (!context.mounted) return;
    _showAdminSnackBar(context, message: successMessage);
  } catch (error) {
    if (!context.mounted) return;
    _showAdminSnackBar(
      context,
      message: _readableError(error),
      isError: true,
    );
  }
}

Future<bool> _confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: const Color(0xFF191919),
        title: Text(title),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white70, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );

  return result ?? false;
}
