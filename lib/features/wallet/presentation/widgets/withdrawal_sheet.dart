import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/wallet_repository.dart';

class WithdrawalSheet extends ConsumerStatefulWidget {
  final int availableCoins;
  const WithdrawalSheet({super.key, required this.availableCoins});

  @override
  ConsumerState<WithdrawalSheet> createState() => _WithdrawalSheetState();
}

class _WithdrawalSheetState extends ConsumerState<WithdrawalSheet> {
  final _numberCtrl = TextEditingController();
  String _operator = 'MTN';
  int _coinsToWithdraw = 1000;
  bool _loading = false;

  final List<String> _operators = ['MTN', 'Moov', 'Celtiis'];

  Future<void> _withdraw() async {
    if (_numberCtrl.text.trim().length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro invalide')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await ref.read(walletRepositoryProvider).requestWithdrawal(
            coins: _coinsToWithdraw,
            mobileMoneyNumber: _numberCtrl.text.trim(),
            operator: _operator,
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Demande envoyée ! Traitement sous 24h ✅'),
            backgroundColor: AppTheme.secondary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('$e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fcfa = (_coinsToWithdraw * 0.5).toInt();
    return Container(
      padding: EdgeInsets.fromLTRB(
          24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Retrait Mobile Money',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 18)),
          const SizedBox(height: 20),
          // Slider coins
          Text('Coins à retirer : $_coinsToWithdraw 🪙 = $fcfa FCFA',
              style:
                  const TextStyle(color: Colors.white70, fontSize: 13)),
          Slider(
            value: _coinsToWithdraw.toDouble(),
            min: 1000,
            max: widget.availableCoins.toDouble(),
            divisions: ((widget.availableCoins - 1000) / 100).floor(),
            activeColor: AppTheme.primary,
            inactiveColor: Colors.white12,
            onChanged: (v) =>
                setState(() => _coinsToWithdraw = v.toInt()),
          ),
          const SizedBox(height: 16),
          // Opérateur
          const Text('Opérateur',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: _operators.map((op) {
              final selected = _operator == op;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _operator = op),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.primary
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: selected
                              ? AppTheme.primary
                              : Colors.white12),
                    ),
                    child: Text(op,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: selected
                                ? Colors.white
                                : Colors.white60,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          // Numéro
          TextField(
            controller: _numberCtrl,
            keyboardType: TextInputType.phone,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: '+229 61 00 00 00',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: AppTheme.surface,
              prefixIcon:
                  const Icon(Icons.phone_outlined, color: Colors.white38),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _withdraw,
            child: _loading
                ? const SizedBox(
                    height: 20, width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text('Retirer $fcfa FCFA',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
