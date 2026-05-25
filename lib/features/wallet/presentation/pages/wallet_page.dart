import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/wallet_repository.dart';
import '../widgets/withdrawal_sheet.dart';

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(walletStreamProvider);
    final txAsync = ref.watch(transactionsProvider);
    final referralsAsync = ref.watch(referralsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gains')),
      body: walletAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
        error: (e, _) => Center(child: Text('$e')),
        data: (wallet) {
          final coins = wallet['coins'] as int;
          final total = wallet['totalEarnings'] as int;
          final fcfa = (coins * AppConstants.coinsToFCFA).toInt();
          final referralPoints = wallet['pointsParrainage'] as int? ?? 0;
          final referralCode = (wallet['referralCode'] ?? '').toString();
          final referralBaseUrl =
              kIsWeb ? Uri.base.origin : 'https://beninvibe-52020.web.app';
          final referralLink = '$referralBaseUrl/#/register?ref=$referralCode';
          final remainingPoints =
              (AppConstants.referralConversionThreshold - referralPoints)
                  .clamp(0, AppConstants.referralConversionThreshold);
          final canWithdraw = coins >= AppConstants.referralConversionThreshold;
          final canConvertReferral =
              referralPoints >= AppConstants.referralConversionThreshold;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _BalancePanel(
                    coins: coins,
                    fcfa: fcfa,
                    total: total,
                    canWithdraw: canWithdraw,
                    onWithdraw: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => WithdrawalSheet(availableCoins: coins),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.payments_outlined,
                          label: 'Disponible',
                          value: '$fcfa FCFA',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MetricTile(
                          icon: Icons.trending_up,
                          label: 'Total gagne',
                          value: '$total coins',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: _ReferralPanel(
                    points: referralPoints,
                    remainingPoints: remainingPoints,
                    referralLink: referralLink,
                    canConvert: canConvertReferral,
                    onCopy: () async {
                      await Clipboard.setData(
                        ClipboardData(text: referralLink),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Lien copie')),
                      );
                    },
                    onShare: () => Share.share(
                      'Rejoins BVibe pour decouvrir des contenus locaux et apprendre nos langues. $referralLink',
                    ),
                    onConvert: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => _ReferralCashoutSheet(
                        availablePoints: referralPoints,
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: _SourcesPanel(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Row(
                    children: const [
                      Text(
                        'Activite',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Spacer(),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: referralsAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (items) => items.isEmpty
                        ? const SizedBox.shrink()
                        : _ReferralHistory(items: items),
                  ),
                ),
              ),
              txAsync.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                ),
                error: (e, _) => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('$e',
                        style: const TextStyle(color: AppTheme.error)),
                  ),
                ),
                data: (txs) {
                  if (txs.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                          child: Text(
                            'Aucune operation pour le moment',
                            style: TextStyle(color: Colors.white38),
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: txs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) => _TransactionTile(
                        data: txs[index],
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

class _BalancePanel extends StatelessWidget {
  final int coins;
  final int fcfa;
  final int total;
  final bool canWithdraw;
  final VoidCallback onWithdraw;

  const _BalancePanel({
    required this.coins,
    required this.fcfa,
    required this.total,
    required this.canWithdraw,
    required this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.account_balance_wallet_outlined,
                  color: AppTheme.primary),
              SizedBox(width: 8),
              Text(
                'Portefeuille',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '$coins coins',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Valeur estimee: $fcfa FCFA',
            style: const TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 6),
          Text(
            'Gains cumules: $total coins',
            style: const TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: canWithdraw ? onWithdraw : null,
              icon: const Icon(Icons.call_made),
              label: Text(
                canWithdraw
                    ? 'Demander un retrait'
                    : 'Minimum ${AppConstants.referralConversionThreshold} coins',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white60, size: 20),
          const SizedBox(height: 10),
          Text(label,
              style: const TextStyle(color: Colors.white38, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferralPanel extends StatelessWidget {
  final int points;
  final int remainingPoints;
  final String referralLink;
  final bool canConvert;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onConvert;

  const _ReferralPanel({
    required this.points,
    required this.remainingPoints,
    required this.referralLink,
    required this.canConvert,
    required this.onCopy,
    required this.onShare,
    required this.onConvert,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (points / AppConstants.referralConversionThreshold)
        .clamp(0, 1)
        .toDouble();

    return _Panel(
      title: 'Parrainage',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '$points pts',
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                remainingPoints == 0 ? 'Pret' : '-$remainingPoints pts',
                style: const TextStyle(color: Colors.white54),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white10,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              referralLink,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copier'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onShare,
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Partager'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: canConvert ? onConvert : null,
              child: const Text('Convertir les points'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourcesPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const sources = [
      ('Cadeau recu', '+50 coins'),
      ('Partage valide', '+10 coins'),
      ('Parrainage valide', '+100 points'),
      ('Bonus admin', 'Selon campagne'),
    ];

    return _Panel(
      title: 'Sources de revenus',
      child: Column(
        children: [
          for (final source in sources)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      source.$1,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  Text(
                    source.$2,
                    style: const TextStyle(
                      color: AppTheme.secondary,
                      fontWeight: FontWeight.w800,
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

class _ReferralHistory extends StatelessWidget {
  final List<Map<String, dynamic>> items;

  const _ReferralHistory({required this.items});

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Parrainages recents',
      child: Column(
        children: [
          for (final item in items.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.group_outlined, color: Colors.white54),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ((item['filleulUsername'] ?? '') as String)
                              .trim()
                              .isNotEmpty
                          ? item['filleulUsername']
                          : item['filleulId'] ?? '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  Text(
                    '+${item['pointsCredites'] ?? 0} pts',
                    style: const TextStyle(
                      color: AppTheme.secondary,
                      fontWeight: FontWeight.w800,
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

class _TransactionTile extends StatelessWidget {
  final Map<String, dynamic> data;

  const _TransactionTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final type = (data['type'] ?? '').toString();
    var label = 'Operation';
    var amountLabel = '${data['coins'] ?? 0} coins';
    var icon = Icons.receipt_long_outlined;
    var amountColor = AppTheme.error;

    if (type == 'gift_received') {
      label = 'Cadeau recu de @${data['counterpartyUsername'] ?? 'fan'}';
      final coins = (data['coins'] as int? ?? 0);
      amountLabel = '${coins > 0 ? '+' : ''}$coins coins';
      amountColor = coins > 0 ? AppTheme.secondary : AppTheme.error;
      icon = Icons.card_giftcard_outlined;
    } else if (type == 'gift_sent') {
      label = 'Cadeau envoye a @${data['counterpartyUsername'] ?? 'createur'}';
      final coins = (data['coins'] as int? ?? 0);
      amountLabel = '${coins > 0 ? '+' : ''}$coins coins';
      amountColor = coins > 0 ? AppTheme.secondary : AppTheme.error;
      icon = Icons.card_giftcard_outlined;
    } else if (type == 'withdrawal') {
      label = 'Retrait ${data['operator']} - ${data['status']}';
      icon = Icons.account_balance_wallet_outlined;
    } else if (type == 'referral_cashout') {
      label = 'Conversion parrainage ${data['operator']} - ${data['status']}';
      icon = Icons.swap_horiz;
    } else if (type == 'share_bonus') {
      label = 'Bonus de partage';
      amountColor = AppTheme.secondary;
      icon = Icons.share_outlined;
    } else if (type == 'referral_reward') {
      label = 'Bonus parrainage @${data['counterpartyUsername'] ?? 'filleul'}';
      final points = (data['points'] as int? ?? 0);
      amountLabel = '+$points pts';
      amountColor = AppTheme.secondary;
      icon = Icons.group_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white70, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            amountLabel,
            style: TextStyle(
              color: amountColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String title;
  final Widget child;

  const _Panel({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ReferralCashoutSheet extends ConsumerStatefulWidget {
  final int availablePoints;

  const _ReferralCashoutSheet({required this.availablePoints});

  @override
  ConsumerState<_ReferralCashoutSheet> createState() =>
      _ReferralCashoutSheetState();
}

class _ReferralCashoutSheetState extends ConsumerState<_ReferralCashoutSheet> {
  final _numberCtrl = TextEditingController();
  String _operator = 'MTN';
  int _points = AppConstants.referralConversionThreshold;
  bool _loading = false;

  @override
  void dispose() {
    _numberCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fcfa = (_points * AppConstants.referralPointsToFCFA).toInt();
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Conversion parrainage',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          Text('Points: $_points = $fcfa FCFA'),
          Slider(
            value: _points.toDouble(),
            min: AppConstants.referralConversionThreshold.toDouble(),
            max: widget.availablePoints.toDouble(),
            divisions: ((widget.availablePoints -
                        AppConstants.referralConversionThreshold) /
                    100)
                .floor()
                .clamp(1, 1000),
            onChanged: (value) => setState(() => _points = value.toInt()),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _operator,
            items: const [
              DropdownMenuItem(value: 'MTN', child: Text('MTN')),
              DropdownMenuItem(value: 'Moov', child: Text('Moov')),
            ],
            onChanged: (value) => setState(() => _operator = value ?? 'MTN'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _numberCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Numero Mobile Money'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loading
                ? null
                : () async {
                    setState(() => _loading = true);
                    try {
                      await ref
                          .read(walletRepositoryProvider)
                          .requestReferralCashout(
                            points: _points,
                            mobileMoneyNumber: _numberCtrl.text.trim(),
                            operator: _operator,
                          );
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    } finally {
                      if (mounted) setState(() => _loading = false);
                    }
                  },
            child: Text(_loading ? 'Envoi...' : 'Confirmer'),
          ),
        ],
      ),
    );
  }
}
