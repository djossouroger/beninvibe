import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';
import '../services/dico_audio.dart';
import '../../data/dico_repository.dart';

final dicoFilterProvider = StateProvider<String>((ref) => 'tout');

final dicoEntriesProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final language = ref.watch(dicoFilterProvider);
  return ref.read(dicoRepositoryProvider).entriesStream(language);
});

final dicoLanguageStatsProvider =
    StreamProvider<List<DicoLanguageStats>>((ref) {
  return ref.read(dicoRepositoryProvider).languageStatsStream();
});

class DicoPage extends ConsumerStatefulWidget {
  const DicoPage({super.key});

  @override
  ConsumerState<DicoPage> createState() => _DicoPageState();
}

class _DicoPageState extends ConsumerState<DicoPage> {
  final DicoAudioPlayer _audioPlayer = DicoAudioPlayer();
  StreamSubscription<void>? _playerCompleteSubscription;
  String? _playingId;

  @override
  void initState() {
    super.initState();
    _playerCompleteSubscription = _audioPlayer.onComplete.listen((_) {
      if (mounted) {
        setState(() => _playingId = null);
      }
    });
  }

  @override
  void dispose() {
    _playerCompleteSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _toggleAudio(Map<String, dynamic> entry) async {
    final audioUrl = (entry['audioUrl'] ?? '').toString().trim();
    if (audioUrl.isEmpty) return;

    final id = (entry['id'] ?? '').toString();
    if (_playingId == id) {
      await _audioPlayer.stop();
      if (mounted) {
        setState(() => _playingId = null);
      }
      return;
    }

    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(audioUrl);
      if (mounted) {
        setState(() => _playingId = id);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _playingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lecture audio impossible: $error')),
      );
    }
  }

  Future<void> _openContributionSheet() async {
    if (!requireSignedIn(
      context,
      message: 'Connecte-toi pour ajouter une expression.',
    )) {
      return;
    }

    final motCtrl = TextEditingController();
    final traductionCtrl = TextEditingController();
    final recorder = DicoAudioRecorder();
    final previewPlayer = DicoAudioPlayer();

    String langue = 'fon';
    bool isRecording = false;
    bool isSubmitting = false;
    bool isPreviewPlaying = false;
    DicoAudioRecording? recording;
    Duration recordingDuration = Duration.zero;
    DateTime? recordingStartedAt;
    Timer? recordingTimer;
    StreamSubscription<void>? previewCompleteSubscription;
    var sheetOpen = true;

    Future<void> stopPreview(StateSetter setModalState) async {
      if (!isPreviewPlaying) return;
      await previewPlayer.stop();
      if (sheetOpen) {
        setModalState(() => isPreviewPlaying = false);
      }
    }

    void startRecordingTimer(StateSetter setModalState) {
      recordingTimer?.cancel();
      recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!sheetOpen || recordingStartedAt == null) return;
        setModalState(() {
          recordingDuration = DateTime.now().difference(recordingStartedAt!);
        });
      });
    }

    Future<void> startRecording(StateSetter setModalState) async {
      try {
        final hasPermission = await recorder.hasPermission();
        if (!hasPermission) {
          throw Exception('Permission micro refusée');
        }

        await _audioPlayer.stop();
        await stopPreview(setModalState);
        await recording?.dispose();

        final fileName =
            'dico_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
        await recorder.start(fileName: fileName);

        setModalState(() {
          isRecording = true;
          recording = null;
          recordingDuration = Duration.zero;
          recordingStartedAt = DateTime.now();
        });
        startRecordingTimer(setModalState);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enregistrement impossible: $error')),
        );
      }
    }

    Future<void> stopRecording(StateSetter setModalState) async {
      try {
        final result = await recorder.stop();
        recordingTimer?.cancel();
        final effectiveDuration = recordingStartedAt == null
            ? recordingDuration
            : DateTime.now().difference(recordingStartedAt!);
        if (result == null) {
          setModalState(() {
            isRecording = false;
            recordingStartedAt = null;
          });
          return;
        }

        setModalState(() {
          isRecording = false;
          recording = result;
          recordingStartedAt = null;
          recordingDuration = effectiveDuration.inSeconds <= 0
              ? const Duration(seconds: 1)
              : effectiveDuration;
        });
      } catch (error) {
        if (!mounted) return;
        setModalState(() {
          isRecording = false;
          recordingStartedAt = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Arrêt du vocal impossible: $error')),
        );
      }
    }

    Future<void> discardRecording(StateSetter setModalState) async {
      recordingTimer?.cancel();
      if (isRecording) {
        await recorder.cancel();
      }
      await stopPreview(setModalState);
      await recording?.dispose();
      setModalState(() {
        isRecording = false;
        recording = null;
        recordingDuration = Duration.zero;
        recordingStartedAt = null;
      });
    }

    Future<void> togglePreview(StateSetter setModalState) async {
      final source = recording?.source;
      if (source == null || source.isEmpty) return;

      try {
        if (isPreviewPlaying) {
          await stopPreview(setModalState);
          return;
        }

        await _audioPlayer.stop();
        await previewPlayer.stop();
        await previewPlayer.play(source);
        setModalState(() => isPreviewPlaying = true);
      } catch (error) {
        if (!mounted) return;
        setModalState(() => isPreviewPlaying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pré-écoute impossible: $error')),
        );
      }
    }

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.surface,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setModalState) {
            previewCompleteSubscription ??=
                previewPlayer.onComplete.listen((_) {
              if (!sheetOpen) return;
              setModalState(() => isPreviewPlaying = false);
            });

            final hasRecording = recording != null;

            Future<void> submitContribution() async {
              final mot = motCtrl.text.trim();
              final traduction = traductionCtrl.text.trim();

              if (mot.isEmpty || traduction.isEmpty) {
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  const SnackBar(
                    content: Text('Renseigne le mot et la traduction.'),
                  ),
                );
                return;
              }

              try {
                if (isRecording) {
                  await stopRecording(setModalState);
                }

                setModalState(() => isSubmitting = true);

                var audioUrl = '';
                final shouldUploadRecording = recording != null;
                if (shouldUploadRecording) {
                  final capturedRecording = recording!;
                  if (capturedRecording.bytes.isNotEmpty) {
                    audioUrl =
                        await ref.read(dicoRepositoryProvider).uploadAudioBytes(
                              bytes: capturedRecording.bytes,
                              fileName: capturedRecording.fileName,
                              mimeType: capturedRecording.mimeType,
                            );
                  }
                }

                await ref.read(dicoRepositoryProvider).submitEntry(
                      mot: mot,
                      traduction: traduction,
                      langue: langue,
                      audioUrl: audioUrl,
                      audioDurationMs: recordingDuration.inMilliseconds,
                      statut: 'en_attente',
                    );

                if (!sheetContext.mounted) return;
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Merci pour votre contribution. Votre expression sera verifiee avant publication.',
                    ),
                  ),
                );
              } catch (error) {
                if (!sheetContext.mounted) return;
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  SnackBar(content: Text('Envoi impossible: $error')),
                );
              } finally {
                if (sheetOpen) {
                  setModalState(() => isSubmitting = false);
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ajouter une expression',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Aidez quelqu\'un à comprendre une langue aujoud\'hui,.',
                      style: TextStyle(color: Colors.white70, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: motCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Mot'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: traductionCtrl,
                      textInputAction: TextInputAction.done,
                      decoration:
                          const InputDecoration(labelText: 'Traduction'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: langue,
                      decoration: const InputDecoration(labelText: 'Langue'),
                      items: const [
                        DropdownMenuItem(value: 'fon', child: Text('Fon')),
                        DropdownMenuItem(value: 'nago', child: Text('Nago')),
                        DropdownMenuItem(value: 'mina', child: Text('Mina')),
                        DropdownMenuItem(
                            value: 'sahoue', child: Text('Sahoue')),
                        DropdownMenuItem(
                            value: 'bariba', child: Text('Bariba')),
                        DropdownMenuItem(value: 'dendi', child: Text('Dendi')),
                        DropdownMenuItem(value: 'adja', child: Text('Adja')),
                      ],
                      onChanged: isSubmitting
                          ? null
                          : (value) =>
                              setModalState(() => langue = value ?? 'fon'),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color:
                              isRecording ? AppTheme.primary : Colors.white10,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isRecording
                                    ? Icons.mic
                                    : Icons.keyboard_voice_outlined,
                                color: isRecording
                                    ? AppTheme.primary
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isRecording
                                      ? 'Enregistrement en cours'
                                      : hasRecording
                                          ? 'Vocal pret a etre envoye'
                                          : 'Enregistre un vocal',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                _formatDuration(recordingDuration),
                                style: TextStyle(
                                  color: isRecording
                                      ? AppTheme.primary
                                      : Colors.white70,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            hasRecording
                                ? 'Le vocal aidera les utilisateurs a mieux prononcer cette expression.'
                                : 'Ajoute une prononciation claire pour faciliter l apprentissage.',
                            style: const TextStyle(
                              color: Colors.white70,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : isRecording
                                        ? () => stopRecording(setModalState)
                                        : () => startRecording(setModalState),
                                icon: Icon(
                                  isRecording
                                      ? Icons.stop_circle_outlined
                                      : Icons.mic,
                                ),
                                label: Text(
                                  isRecording ? 'Arrêter' : 'Demarrer',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: hasRecording &&
                                        !isSubmitting &&
                                        !isRecording
                                    ? () => togglePreview(setModalState)
                                    : null,
                                icon: Icon(
                                  isPreviewPlaying
                                      ? Icons.pause_circle_outline
                                      : Icons.play_circle_outline,
                                ),
                                label: Text(
                                  isPreviewPlaying ? 'Pré-écoute' : 'Ecouter',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: (hasRecording || isRecording) &&
                                        !isSubmitting
                                    ? () => discardRecording(setModalState)
                                    : null,
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Supprimer'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSubmitting ? null : submitContribution,
                        child: Text(isSubmitting ? 'Envoi...' : 'Envoyer'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    } finally {
      sheetOpen = false;
      recordingTimer?.cancel();
      previewCompleteSubscription?.cancel();
      await previewPlayer.stop();
      await previewPlayer.dispose();
      await recording?.dispose();
      if (isRecording) {
        await recorder.cancel();
      }
      await recorder.dispose();
      motCtrl.dispose();
      traductionCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedFilter = ref.watch(dicoFilterProvider);
    final dicoAsync = ref.watch(dicoEntriesProvider);
    final languageStatsAsync = ref.watch(dicoLanguageStatsProvider);
    const filters = [
      'tout',
      'fon',
      'nago',
      'mina',
      'sahoue',
      'bariba',
      'dendi',
      'adja',
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Mes langues locales')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choisissez une langue et ajoutez une expression locale.',
              style: TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final item = filters[index];
                  final selected = selectedFilter == item;
                  return ChoiceChip(
                    label: Text(item == 'tout' ? 'Tout' : item.toUpperCase()),
                    selected: selected,
                    selectedColor: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                    ),
                    onSelected: (_) =>
                        ref.read(dicoFilterProvider.notifier).state = item,
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            languageStatsAsync.when(
              loading: () => const SizedBox(
                height: 84,
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (_, __) => const SizedBox.shrink(),
              data: (stats) => _LanguageStatsStrip(
                stats: stats,
                selectedFilter: selectedFilter,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: dicoAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
                error: (error, _) => Center(child: Text('$error')),
                data: (entries) {
                  if (entries.isEmpty) {
                    return const Center(
                      child: Text(
                        'Aucune expression valide pour le moment',
                        style: TextStyle(color: Colors.white54),
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final entry = entries[index];
                      final id = (entry['id'] ?? '').toString();
                      final audioUrl =
                          (entry['audioUrl'] ?? '').toString().trim();
                      final hasAudio = audioUrl.isNotEmpty;

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (entry['mot'] ?? '').toString(),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    (entry['traduction'] ?? '').toString(),
                                    style:
                                        const TextStyle(color: Colors.white70),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary.withValues(
                                            alpha: 0.15,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          (entry['langue'] ?? '')
                                              .toString()
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            color: AppTheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.05),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          hasAudio
                                              ? 'Vocal dispo'
                                              : 'Sans vocal',
                                          style: TextStyle(
                                            color: hasAudio
                                                ? Colors.white
                                                : Colors.white54,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  hasAudio ? () => _toggleAudio(entry) : null,
                              icon: Icon(
                                hasAudio
                                    ? _playingId == id
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_fill
                                    : Icons.mic_off_outlined,
                                color: hasAudio
                                    ? AppTheme.primary
                                    : Colors.white24,
                                size: 32,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openContributionSheet,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter une expression'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageStatsStrip extends StatelessWidget {
  final List<DicoLanguageStats> stats;
  final String selectedFilter;

  const _LanguageStatsStrip({
    required this.stats,
    required this.selectedFilter,
  });

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return const SizedBox.shrink();
    }

    final visibleStats = selectedFilter == 'tout'
        ? stats.take(5).toList()
        : stats.where((item) => item.code == selectedFilter).take(1).toList();
    if (visibleStats.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: visibleStats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, index) {
          final item = visibleStats[index];
          return Container(
            width: 176,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.code.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Text(
                      item.score.toStringAsFixed(1),
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${item.translationsCount} traductions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.contributorsCount} contributeurs - ${item.audiosCount} vocaux',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String _formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}
