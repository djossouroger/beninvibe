import 'package:flutter/foundation.dart';

final ValueNotifier<bool> webMediaUserGestureUnlocked = ValueNotifier<bool>(true);

Future<void> ensureWebUserGestureCapture() async {
  // Non-web platforms don't need a user-gesture unlock gate.
}

