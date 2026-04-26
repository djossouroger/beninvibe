import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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
      appBar: AppBar(title: const Text('Mes gains')),
      body: walletAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
        error: (e, _) => Center(child: Text('$e')),
        data: (wallet) {
          final coins = wallet['coins'] as int;
          final total = wallet['totalEarnings'] as int;
          final fcfa = (coins * 0.5).toInt();
          final referralPoints = wallet['pointsParrainage'] as int? ?? 0;
          final referralCode = (wallet['referralCode'] ?? '').toString();
          final referralBaseUrl = kIsWeb
              ? Uri.base.origin
              : 'https://beninvibe-52020.web.app';
          final referralLink = '$referralBaseUrl/#/register?ref=$referralCode';
          final remainingPoints = (1000 - referralPoints).clamp(0, 1000);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primary, Color(0xFFFF3300)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withValues(alpha: 0.4),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Solde disponible',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$coins coins',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '≈ $fcfa FCFA',
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total gagne : $total coins',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: coins >= 1000
                            ? () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => WithdrawalSheet(
                                    availableCoins: coins,
                                  ),
                                )
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primary,
                          disabledBackgroundColor:
                              Colors.white.withValues(alpha: 0.3),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          minimumSize: const Size(double.infinity, 0),
                        ),
                        child: Text(
                          coins >= 1000
                              ? 'Retirer via Mobile Money'
                              : 'Minimum 1000 coins (500 FCFA)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Parrainage',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$referralPoints pts',
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        remainingPoints == 0
                            ? 'Seuil atteint pour la conversion'
                            : 'Encore $remainingPoints pts avant conversion',
                        style: const TextStyle(color: Colors.white54),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (referralPoints / 1000).clamp(0, 1).toDouble(),
                          minHeight: 10,
                          backgroundColor: Colors.white10,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Text(
                          referralLink,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: referralLink),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Lien copie !')),
                                );
                              },
                              child: const Text('Copier le lien'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Share.share(
                                'Rejoins-moi sur BVibe, l\'app video du 229 ! $referralLink',
                              ),
                              child: const Text('Partager WhatsApp'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: referralPoints >= 1000
                            ? () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => _ReferralCashoutSheet(
                                    availablePoints: referralPoints,
                                  ),
                                )
                            : null,
                        child: const Text('Convertir en cash'),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Historique des parrainages',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      referralsAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(color: AppTheme.primary),
                        ),
                        error: (e, _) => Text('$e'),
                        data: (items) {
                          if (items.isEmpty) {
                            return const Text(
                              'Aucun parrainage encore',
                              style: TextStyle(color: Colors.white38),
                            );
                          }
                          return Column(
                            children: items.map((item) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.group_outlined,
                                      color: Colors.white54,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Filleul: ${((item['filleulUsername'] ?? '') as String).trim().isNotEmpty ? item['filleulUsername'] : item['filleulId'] ?? ''}',
                                        style: const TextStyle(color: Colors.white70),
                                      ),
                                    ),
                                    Text(
                                      '+${item['pointsCredites'] ?? 0} pts',
                                      style: const TextStyle(
                                        color: AppTheme.secondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Comment gagner des coins ?',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...[
                        ['Cadeaux recus de tes fans', '+50 coins'],
                        ['Par partage', '+10 coins'],
                        ['Bonus admin', 'Variable'],
                      ].map(
                        (item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item[0],
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.secondary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item[1],
                                  style: const TextStyle(
                                    color: AppTheme.secondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Historique',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                txAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                  error: (e, _) => Text('$e'),
                  data: (txs) {
                    if (txs.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Aucune transaction',
                            style: TextStyle(color: Colors.white38),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: txs.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: Colors.white10),
                      itemBuilder: (_, i) {
                        final tx = txs[i];
                        final type = (tx['type'] ?? '').toString();
                        var label = type;
                        var amountLabel = '${tx['coins'] ?? 0} coins';
                        var amountColor = AppTheme.error;

                        if (type == 'gift_received') {
                          label =
                              'Cadeau recu de @${tx['counterpartyUsername'] ?? 'fan'}';
                          final coins = (tx['coins'] as int? ?? 0);
                          amountLabel = '${coins > 0 ? '+' : ''}$coins coins';
                          amountColor =
                              coins > 0 ? AppTheme.secondary : AppTheme.error;
                        } else if (type == 'gift_sent') {
                          label =
                              'Cadeau envoye a @${tx['counterpartyUsername'] ?? 'createur'}';
                          final coins = (tx['coins'] as int? ?? 0);
                          amountLabel = '${coins > 0 ? '+' : ''}$coins coins';
                          amountColor =
                              coins > 0 ? AppTheme.secondary : AppTheme.error;
                        } else if (type == 'withdrawal') {
                          label =
                              'Retrait ${tx['operator']} · ${tx['status']}';
                        } else if (type == 'referral_cashout') {
                          label =
                              'Conversion parrainage ${tx['operator']} · ${tx['status']}';
                        } else if (type == 'share_bonus') {
                          label = 'Bonus de partage';
                        }

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.white10,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  type == 'withdrawal'
                                      ? Icons.account_balance_wallet_outlined
                                      : Icons.redeem_outlined,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Text(
                                amountLabel,
                                style: TextStyle(
                                  color: amountColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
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
  int _points = 1000;
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final fcfa = (_points * 0.5).toInt();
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
            min: 1000,
            max: widget.availablePoints.toDouble(),
            divisions: ((widget.availablePoints - 1000) / 100).floor().clamp(1, 1000),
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
            decoration: const InputDecoration(labelText: 'Numero Mobile Money'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loading
                ? null
                : () async {
                    setState(() => _loading = true);
                    try {
                      await ref.read(walletRepositoryProvider).requestReferralCashout(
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
