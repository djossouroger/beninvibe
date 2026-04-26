import 'package:audioplayers_web/audioplayers_web.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:record_web/record_web.dart';

bool _registered = false;

Future<void> ensureWebMediaPluginsRegistered() async {
  if (_registered) return;

  AudioplayersPlugin.registerWith(webPluginRegistrar);
  RecordPluginWeb.registerWith(webPluginRegistrar);
  webPluginRegistrar.registerMessageHandler();

  _registered = true;
}
