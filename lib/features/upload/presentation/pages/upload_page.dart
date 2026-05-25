import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/upload_repository.dart';
import '../utils/video_preview_controller.dart';

class UploadPage extends ConsumerStatefulWidget {
  const UploadPage({super.key});

  @override
  ConsumerState<UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends ConsumerState<UploadPage> {
  XFile? _videoFile;
  VideoPlayerController? _previewController;
  bool _previewLoading = false;
  final _descCtrl = TextEditingController();
  final _whatsAppCtrl = TextEditingController();
  final _ctaCtrl = TextEditingController(text: 'Contacter sur WhatsApp');
  final _messageCtrl = TextEditingController(
    text: 'Bonjour, je viens de voir votre produit sur BVibe.',
  );
  final _announcementTitleCtrl = TextEditingController();
  final _announcementPriceCtrl = TextEditingController();
  final _announcementCityCtrl = TextEditingController();
  final _announcementDistrictCtrl = TextEditingController();
  final _languageExpressionCtrl = TextEditingController();
  String _category = 'Humour';
  String _languageCode = '';
  bool _isProductVideo = false;
  bool _isAnnouncement = false;
  bool _uploading = false;
  double _progress = 0;
  String? _error;

  final List<String> _categories = [
    'Humour',
    'Danse',
    'Musique',
    'Lifestyle',
    'Sport',
    'Cuisine',
    'Autre',
  ];
  final List<String> _announcementCategories = [
    'vehicules',
    'immobilier',
    'services',
    'electromenager',
    'autre',
  ];

  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final picked = await picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 60),
    );
    if (picked == null) return;

    final sizeInMB = await picked.length() / (1024 * 1024);
    if (sizeInMB > 20) {
      setState(() => _error = 'Video trop lourde (20 MB max)');
      return;
    }

    await _setVideoPreview(picked);
  }

  Future<void> _recordVideo() async {
    final picker = ImagePicker();
    final picked = await picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(seconds: 60),
    );
    if (picked == null) return;

    await _setVideoPreview(picked);
  }

  Future<void> _setVideoPreview(XFile picked) async {
    final previousController = _previewController;
    setState(() {
      _videoFile = picked;
      _previewController = null;
      _previewLoading = true;
      _error = null;
    });
    await previousController?.dispose();

    try {
      final controller = await createVideoPreviewController(picked);
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _previewController = controller;
        _previewLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _previewLoading = false;
        _error = 'Aperçu vidéo impossible : $error';
      });
    }
  }

  Future<void> _upload() async {
    if (_videoFile == null) return;
    if (_descCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Ajoute une description');
      return;
    }
    if (_isProductVideo && _whatsAppCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Ajoute un numero WhatsApp');
      return;
    }
    if (_isAnnouncement &&
        (_announcementTitleCtrl.text.trim().isEmpty ||
            _announcementPriceCtrl.text.trim().isEmpty ||
            _announcementCityCtrl.text.trim().isEmpty ||
            _announcementDistrictCtrl.text.trim().isEmpty)) {
      setState(() => _error = 'Complete les informations de l\'annonce');
      return;
    }

    setState(() {
      _uploading = true;
      _progress = 0;
      _error = null;
    });

    try {
      final repo = ref.read(uploadRepositoryProvider);
      final urls = await repo.uploadVideoToCloudinary(
        _videoFile!,
        onProgress: (p) => setState(() => _progress = p),
      );
      await repo.saveVideo(
        videoUrl: urls['videoUrl']!,
        thumbnailUrl: urls['thumbnailUrl']!,
        description: _descCtrl.text.trim(),
        category: _category,
        cloudinaryPublicId: urls['cloudinaryPublicId'] ?? '',
        cloudinaryResourceType: urls['cloudinaryResourceType'] ?? 'video',
        whatsappPhone: _isProductVideo ? _whatsAppCtrl.text.trim() : '',
        whatsappMessage: _isProductVideo ? _messageCtrl.text.trim() : '',
        ctaLabel: _isProductVideo ? _ctaCtrl.text.trim() : '',
        isAnnouncement: _isAnnouncement,
        announcementTitle: _announcementTitleCtrl.text.trim(),
        announcementPrice:
            int.tryParse(_announcementPriceCtrl.text.trim()) ?? 0,
        announcementCity: _announcementCityCtrl.text.trim(),
        announcementDistrict: _announcementDistrictCtrl.text.trim(),
        sellerWhatsapp: _whatsAppCtrl.text.trim(),
        languageCode: _languageCode,
        languageExpression: _languageExpressionCtrl.text.trim(),
        publishNow: true,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video publiee'),
            backgroundColor: AppTheme.secondary,
          ),
        );
        context.go('/feed');
      }
    } catch (e) {
      setState(() => _error = 'Erreur upload : $e');
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  Future<void> _saveDraft() async {
    if (_videoFile == null) return;
    if (_isProductVideo && _whatsAppCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Ajoute un numero WhatsApp');
      return;
    }

    setState(() {
      _uploading = true;
      _progress = 0;
      _error = null;
    });

    try {
      final repo = ref.read(uploadRepositoryProvider);
      final urls = await repo.uploadVideoToCloudinary(
        _videoFile!,
        onProgress: (p) => setState(() => _progress = p),
      );
      await repo.saveVideo(
        videoUrl: urls['videoUrl']!,
        thumbnailUrl: urls['thumbnailUrl']!,
        description: _descCtrl.text.trim(),
        category: _category,
        cloudinaryPublicId: urls['cloudinaryPublicId'] ?? '',
        cloudinaryResourceType: urls['cloudinaryResourceType'] ?? 'video',
        whatsappPhone: _isProductVideo ? _whatsAppCtrl.text.trim() : '',
        whatsappMessage: _isProductVideo ? _messageCtrl.text.trim() : '',
        ctaLabel: _isProductVideo ? _ctaCtrl.text.trim() : '',
        isAnnouncement: _isAnnouncement,
        announcementTitle: _announcementTitleCtrl.text.trim(),
        announcementPrice:
            int.tryParse(_announcementPriceCtrl.text.trim()) ?? 0,
        announcementCity: _announcementCityCtrl.text.trim(),
        announcementDistrict: _announcementDistrictCtrl.text.trim(),
        sellerWhatsapp: _whatsAppCtrl.text.trim(),
        languageCode: _languageCode,
        languageExpression: _languageExpressionCtrl.text.trim(),
        publishNow: false,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Brouillon enregistre'),
            backgroundColor: AppTheme.secondary,
          ),
        );
        context.go('/profile/${FirebaseAuth.instance.currentUser?.uid}');
      }
    } catch (e) {
      setState(() => _error = 'Erreur brouillon : $e');
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  @override
  void dispose() {
    _previewController?.dispose();
    _descCtrl.dispose();
    _whatsAppCtrl.dispose();
    _ctaCtrl.dispose();
    _messageCtrl.dispose();
    _announcementTitleCtrl.dispose();
    _announcementPriceCtrl.dispose();
    _announcementCityCtrl.dispose();
    _announcementDistrictCtrl.dispose();
    _languageExpressionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouvelle vidéo'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/feed'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: _uploading ? null : _pickVideo,
              child: Container(
                height: 280,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color:
                        _videoFile != null ? AppTheme.primary : Colors.white12,
                    width: 2,
                  ),
                ),
                child: _previewLoading
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: AppTheme.primary),
                          SizedBox(height: 12),
                          Text(
                            'Préparation de l’aperçu...',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      )
                    : _previewController != null &&
                            _previewController!.value.isInitialized
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: AspectRatio(
                              aspectRatio:
                                  _previewController!.value.aspectRatio,
                              child: VideoPlayer(_previewController!),
                            ),
                          )
                        : _videoFile != null
                            ? const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.movie_creation_outlined,
                                    color: AppTheme.primary,
                                    size: 44,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'Vidéo sélectionnée',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'L’aperçu se charge avant publication',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: AppTheme.primary
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: const Icon(
                                      Icons.video_library_outlined,
                                      color: AppTheme.primary,
                                      size: 32,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Choisir une vidéo',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '60 secondes - 20 MB max',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.4),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
              ),
            ),
            if (_videoFile != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.primary),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _previewController != null &&
                                _previewController!.value.isInitialized
                            ? 'Vidéo sélectionnée et prête à être lue'
                            : 'Vidéo sélectionnée, aperçu en préparation',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_previewController != null &&
                _previewController!.value.isInitialized) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Aperçu disponible',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final controller = _previewController;
                        if (controller == null) return;
                        if (controller.value.isPlaying) {
                          controller.pause();
                        } else {
                          controller.play();
                        }
                        setState(() {});
                      },
                      icon: Icon(
                        _previewController!.value.isPlaying
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _recordVideo,
                    icon: const Icon(
                      Icons.videocam_outlined,
                      color: AppTheme.primary,
                    ),
                    label: const Text(
                      'Camera',
                      style: TextStyle(color: Colors.white),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickVideo,
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      color: AppTheme.primary,
                    ),
                    label: const Text(
                      'Galerie',
                      style: TextStyle(color: Colors.white),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              maxLength: 150,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Description courte',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: AppTheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppTheme.primary,
                    width: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Catégorie',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  (_isAnnouncement ? _announcementCategories : _categories)
                      .map((cat) {
                final selected = _category == cat;
                return GestureDetector(
                  onTap: () => setState(() => _category = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.primary : AppTheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppTheme.primary : Colors.white12,
                      ),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        color: selected ? Colors.white : Colors.white60,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            SwitchListTile(
              value: _isAnnouncement,
              onChanged: _uploading
                  ? null
                  : (value) => setState(() {
                        _isAnnouncement = value;
                        _category = value ? 'autre' : 'Humour';
                      }),
              activeThumbColor: AppTheme.primary,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Publier comme annonce',
                style: TextStyle(color: Colors.white),
              ),
              dense: true,
            ),
            if (_isAnnouncement) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _announcementTitleCtrl,
                style: const TextStyle(color: Colors.white),
                decoration:
                    const InputDecoration(labelText: 'Titre de l\'annonce'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _announcementPriceCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Prix en FCFA'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _announcementCityCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Ville'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _announcementDistrictCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Quartier'),
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              value: _isProductVideo,
              onChanged: _uploading
                  ? null
                  : (value) => setState(() => _isProductVideo = value),
              activeThumbColor: AppTheme.primary,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Bouton WhatsApp',
                style: TextStyle(color: Colors.white),
              ),
              dense: true,
            ),
            if (_isProductVideo) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _whatsAppCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: '+22961000000',
                  hintStyle: const TextStyle(color: Colors.white38),
                  labelText: 'Numéro WhatsApp',
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctaCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Contacter sur WhatsApp',
                  hintStyle: const TextStyle(color: Colors.white38),
                  labelText: 'Texte du bouton',
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _messageCtrl,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Message automatique WhatsApp',
                  hintStyle: const TextStyle(color: Colors.white38),
                  labelText: 'Message pré-rempli',
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Langue locale',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final code in [
                  '',
                  'fon',
                  'nago',
                  'mina',
                  'sahoue',
                  'bariba',
                  'dendi',
                  'adja',
                ])
                  ChoiceChip(
                    label: Text(code.isEmpty ? 'Aucune' : code.toUpperCase()),
                    selected: _languageCode == code,
                    selectedColor: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    labelStyle: TextStyle(
                      color:
                          _languageCode == code ? Colors.white : Colors.white70,
                    ),
                    onSelected: (_) => setState(() => _languageCode = code),
                  ),
              ],
            ),
            if (_languageCode.isNotEmpty) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _languageExpressionCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Expression a afficher',
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.error),
                ),
              ),
            if (_error != null) const SizedBox(height: 12),
            if (_uploading) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Publication en cours...',
                    style: TextStyle(color: Colors.white70),
                  ),
                  Text(
                    '${(_progress * 100).toInt()}%',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress,
                  backgroundColor: AppTheme.surface,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.primary,
                  ),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        (_uploading || _videoFile == null) ? null : _saveDraft,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Enregistrer en brouillon',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed:
                        (_uploading || _videoFile == null) ? null : _upload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      disabledBackgroundColor: Colors.white12,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _uploading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Publier la video',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
