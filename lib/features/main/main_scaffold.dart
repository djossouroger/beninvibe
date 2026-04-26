import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_gate.dart';

class MainScaffold extends ConsumerWidget {
  final Widget child;
  const MainScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final user = ref.watch(currentUserProvider);
    final isAdminRoute = location.startsWith('/admin');

    int currentIndex = 0;
    if (location == '/feed') currentIndex = 0;
    if (location == '/upload') currentIndex = 1;
    if (location.startsWith('/dico')) currentIndex = 2;
    if (location.startsWith('/wallet')) currentIndex = 3;
    if (location.startsWith('/profile')) currentIndex = 4;
    if (location.startsWith('/annonces')) currentIndex = 5;
    if (location.startsWith('/admin')) currentIndex = 6;

    return Scaffold(
      body: child,
      bottomNavigationBar: isAdminRoute
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Color(0xFF0A0A0A),
                border: Border(top: BorderSide(color: Colors.white10)),
              ),
              child: SafeArea(
                child: SizedBox(
                  height: 60,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _NavItem(icon: Icons.home_rounded, label: 'Accueil',
                          selected: currentIndex == 0,
                          onTap: () => context.go('/feed')),
                      _NavItem(
                          icon: Icons.mic_none_rounded,
                          label: 'Locales',
                          selected: currentIndex == 2,
                          onTap: () => context.go('/dico')),
                      _UploadButton(
                        onTap: () {
                          if (!requireSignedIn(
                            context,
                            message: 'Connecte-toi pour publier une video.',
                          )) {
                            return;
                          }
                          context.go('/upload');
                        },
                      ),
                      _NavItem(icon: Icons.account_balance_wallet_outlined,
                          label: 'Gains', selected: currentIndex == 3,
                          onTap: () {
                            if (!requireSignedIn(
                              context,
                              message: 'Connecte-toi pour voir tes gains.',
                            )) {
                              return;
                            }
                            context.go('/wallet');
                          }),
                      _NavItem(icon: Icons.person_outline, label: 'Profil',
                          selected: currentIndex == 4,
                          onTap: () {
                            if (user?.uid == null) {
                              requireSignedIn(
                                context,
                                message: 'Connecte-toi pour ouvrir ton profil.',
                              );
                              return;
                            }
                            context.go('/profile/${user!.uid}');
                          }),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon,
            color: selected ? AppTheme.primary : Colors.white38, size: 26),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                color: selected ? AppTheme.primary : Colors.white38,
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.normal)),
      ]),
    );
  }
}

class _UploadButton extends StatelessWidget {
  final VoidCallback onTap;
  const _UploadButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 36,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.primary, Color(0xFFFF3300)],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.4), blurRadius: 12)
          ],
        ),
        child: const Icon(Icons.add, color: Colors.white, size: 24),
      ),
    );
  }
}
