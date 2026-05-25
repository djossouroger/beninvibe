import 'dart:async';
import 'dart:html' as html;

import 'package:flutter/foundation.dart';

final ValueNotifier<bool> webMediaUserGestureUnlocked =
    ValueNotifier<bool>(false);

bool _installed = false;
StreamSubscription<html.Event>? _mouseSub;
StreamSubscription<html.Event>? _touchSub;
StreamSubscription<html.KeyboardEvent>? _keySub;

Future<void> ensureWebUserGestureCapture() async {
  if (_installed) return;
  _installed = true;

  void unlock() {
    if (webMediaUserGestureUnlocked.value) return;
    webMediaUserGestureUnlocked.value = true;
    unawaited(_mouseSub?.cancel());
    unawaited(_touchSub?.cancel());
    unawaited(_keySub?.cancel());
    _mouseSub = null;
    _touchSub = null;
    _keySub = null;
  }

  _mouseSub = html.document.onMouseDown.listen((_) => unlock());
  _touchSub = html.document.onTouchStart.listen((_) => unlock());
  _keySub = html.window.onKeyDown.listen((_) => unlock());
}

