import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VideoQualityPreference {
  dataSaver,
  normal,
  high,
}

class PlaybackSettings {
  const PlaybackSettings({
    required this.isEcoDataEnabled,
    required this.defaultQuality,
    required this.allowDownloads,
  });

  final bool isEcoDataEnabled;
  final VideoQualityPreference defaultQuality;
  final bool allowDownloads;

  PlaybackSettings copyWith({
    bool? isEcoDataEnabled,
    VideoQualityPreference? defaultQuality,
    bool? allowDownloads,
  }) {
    return PlaybackSettings(
      isEcoDataEnabled: isEcoDataEnabled ?? this.isEcoDataEnabled,
      defaultQuality: defaultQuality ?? this.defaultQuality,
      allowDownloads: allowDownloads ?? this.allowDownloads,
    );
  }

  Map<String, dynamic> toMap() => {
        'isEcoDataEnabled': isEcoDataEnabled,
        'defaultQuality': defaultQuality.name,
        'allowDownloads': allowDownloads,
      };

  factory PlaybackSettings.fromMap(Map<String, dynamic> map) {
    final qualityName = (map['defaultQuality'] ?? 'normal').toString();

    return PlaybackSettings(
      isEcoDataEnabled: map['isEcoDataEnabled'] == true,
      defaultQuality: VideoQualityPreference.values.firstWhere(
        (item) => item.name == qualityName,
        orElse: () => VideoQualityPreference.normal,
      ),
      allowDownloads: map['allowDownloads'] == true,
    );
  }

  static const PlaybackSettings defaults = PlaybackSettings(
    isEcoDataEnabled: false,
    defaultQuality: VideoQualityPreference.normal,
    allowDownloads: false,
  );
}

class PlaybackSettingsNotifier extends StateNotifier<PlaybackSettings> {
  PlaybackSettingsNotifier() : super(PlaybackSettings.defaults) {
    _load();
  }

  static const String _storageKey = 'playback_settings_v1';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      state = PlaybackSettings.defaults;
      return;
    }

    state = PlaybackSettings.fromMap(
      json.decode(raw) as Map<String, dynamic>,
    );
  }

  Future<void> setEcoDataEnabled(bool value) async {
    state = state.copyWith(isEcoDataEnabled: value);
    await _persist();
  }

  Future<void> setDefaultQuality(VideoQualityPreference value) async {
    state = state.copyWith(defaultQuality: value);
    await _persist();
  }

  Future<void> setAllowDownloads(bool value) async {
    state = state.copyWith(allowDownloads: value);
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, json.encode(state.toMap()));
  }
}

final playbackSettingsProvider =
    StateNotifierProvider<PlaybackSettingsNotifier, PlaybackSettings>(
  (ref) => PlaybackSettingsNotifier(),
);
