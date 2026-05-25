import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/auth_provider.dart';
import '../../../../core/providers/playback_settings_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../features/auth/data/auth_repository.dart';
import '../../../profile/data/profile_repository.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _editingBusy = false;

  Future<void> _editProfile(Map<String, dynamic> userDoc) async {
    final usernameCtrl = TextEditingController(
      text: (userDoc['username'] ?? '').toString(),
    );
    final bioCtrl =
        TextEditingController(text: (userDoc['bio'] ?? '').toString());
    final phoneCtrl = TextEditingController(
      text: (userDoc['phone'] ?? '').toString(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Modifier le profil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Pseudo'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Telephone'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Bio'),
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

    setState(() => _editingBusy = true);
    try {
      await ref.read(profileRepositoryProvider).updateProfile(
            username: usernameCtrl.text,
            bio: bioCtrl.text,
            phone: phoneCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil modifie avec succes'),
          backgroundColor: AppTheme.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Modification impossible : $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _editingBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userDoc = ref.watch(currentUserDocProvider).valueOrNull?.data() ?? {};
    final currentUid = ref.watch(currentUserProvider)?.uid;
    final playback = ref.watch(playbackSettingsProvider);
    final email =
        (userDoc['email'] ?? FirebaseAuth.instance.currentUser?.email ?? '')
            .toString();
    final username = (userDoc['username'] ?? '').toString().trim();
    final phone = (userDoc['phone'] ?? '').toString().trim();
    final bio = (userDoc['bio'] ?? '').toString().trim();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
              return;
            }
            if (currentUid != null && currentUid.isNotEmpty) {
              context.go('/profile/$currentUid');
              return;
            }
            context.go('/feed');
          },
        ),
        title: const Text('Parametres'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionCard(
            title: 'Compte',
            children: [
              _InfoRow(
                  label: 'Pseudo',
                  value: username.isEmpty ? 'Non renseigne' : '@$username'),
              _InfoRow(
                  label: 'Email',
                  value: email.isEmpty ? 'Non renseigne' : email),
              _InfoRow(
                  label: 'Telephone',
                  value: phone.isEmpty ? 'Non renseigne' : phone),
              _InfoRow(label: 'Bio', value: bio.isEmpty ? 'Aucune bio' : bio),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _editingBusy ? null : () => _editProfile(userDoc),
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: const Text('Modifier mon profil'),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Lecture et données',
            children: [
              SwitchListTile.adaptive(
                value: playback.isEcoDataEnabled,
                contentPadding: EdgeInsets.zero,
                activeColor: AppTheme.primary,
                title: const Text('Mode économie de données'),
                subtitle: const Text(
                  'Utilise une qualité plus légère quand c\'est possible.',
                  style: TextStyle(color: Colors.white60),
                ),
                onChanged: (value) => ref
                    .read(playbackSettingsProvider.notifier)
                    .setEcoDataEnabled(value),
              ),
              const SizedBox(height: 8),
              const Text(
                'Qualité vidéo par défaut',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: VideoQualityPreference.values.map((quality) {
                  final selected = playback.defaultQuality == quality;
                  final label = switch (quality) {
                    VideoQualityPreference.dataSaver => 'Economique',
                    VideoQualityPreference.normal => 'Normale',
                    VideoQualityPreference.high => 'Haute',
                  };
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    selectedColor: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                    ),
                    onSelected: (_) => ref
                        .read(playbackSettingsProvider.notifier)
                        .setDefaultQuality(quality),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SwitchListTile.adaptive(
                value: playback.allowDownloads,
                contentPadding: EdgeInsets.zero,
                activeColor: AppTheme.primary,
                title: const Text('Autoriser les telechargements'),
                subtitle: const Text(
                  'Active les contenus telechargeables quand la fonctionnalite est disponible.',
                  style: TextStyle(color: Colors.white60),
                ),
                onChanged: (value) => ref
                    .read(playbackSettingsProvider.notifier)
                    .setAllowDownloads(value),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Aide et politique',
            children: [
              _ActionTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Politique de confidentialite',
                onTap: () => _openLegalSheet(
                  context,
                  title: 'Politique de confidentialite',
                  body: _privacyText,
                ),
              ),
              _ActionTile(
                icon: Icons.description_outlined,
                title: 'Conditions d utilisation',
                onTap: () => _openLegalSheet(
                  context,
                  title: 'Conditions d utilisation',
                  body: _termsText,
                ),
              ),
              _ActionTile(
                icon: Icons.support_agent_outlined,
                title: 'Support',
                subtitle: AppConstants.supportEmail,
                onTap: () => _openLegalSheet(
                  context,
                  title: 'Support BVibe',
                  body: _supportText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Session',
            children: [
              const _InfoRow(label: 'Application', value: AppConstants.appName),
              const _InfoRow(label: 'Version', value: AppConstants.appVersion),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await ref.read(authRepositoryProvider).signOut();
                    if (!context.mounted) return;
                    context.go('/login');
                  },
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Déconnexion'),
                  style: ElevatedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openLegalSheet(
    BuildContext context, {
    required String title,
    required String body,
  }) {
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
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      body,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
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

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Colors.white),
      trailing: const Icon(Icons.chevron_right, color: Colors.white38),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(color: Colors.white60),
            ),
      onTap: onTap,
    );
  }
}

const String _privacyText =
    'BVibe collecte les informations necessaires au fonctionnement de votre compte, '
    'à la publication de vos contenus et à la sécurisation de la plateforme. '
    'Les données comme le pseudo, la photo de profil, les vidéos, les annonces et '
    'les interactions publiques peuvent etre visibles par les autres utilisateurs. '
    'Nous limitons l\'accès aux données sensibles et nous n\'utilisons vos informations '
    'que pour fournir, ameliorer et securiser le service. Vous pouvez demander la '
    'correction ou la suppression de vos informations de compte via le support.';

const String _termsText =
    'En utilisant BVibe, vous acceptez de publier uniquement des contenus dont vous '
    'disposez des droits et qui respectent la loi ainsi que les regles de la '
    'communaute. Les contenus frauduleux, violents, trompeurs, haineux ou portant '
    'atteinte à la vie privée peuvent être retirés. Chaque utilisateur reste '
    'responsable des informations qu\'il publie dans ses vidéos, annonces et messages '
    'de vente.';

const String _supportText =
    'Pour toute aide, correction de compte, signalement ou demande relative a vos '
    'données, contactez le support BVibe.\n\n'
    'Email: ${AppConstants.supportEmail}\n'
    'Delai cible de reponse: 24 a 72 heures ouvrables.\n\n'
    'Pensez a preciser votre pseudo, votre email de connexion et le probleme rencontre '
    'afin d accelerer le traitement.';
