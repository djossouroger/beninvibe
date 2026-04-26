import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

bool requireSignedIn(
  BuildContext context, {
  String message = 'Connecte-toi pour continuer.',
}) {
  if (FirebaseAuth.instance.currentUser != null) {
    return true;
  }

  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: AppTheme.error,
    ),
  );
  context.go('/login');
  return false;
}
