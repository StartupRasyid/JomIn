import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../../../services/events_api_service.dart';
import '../../data/media_picker_service.dart';

class PickMediaScreen extends StatefulWidget {
  const PickMediaScreen({super.key});

  @override
  State<PickMediaScreen> createState() => _PickMediaScreenState();
}

class _PickMediaScreenState extends State<PickMediaScreen> {
  final MediaPickerService _mediaService = MediaPickerService();
  final EventsApiService _eventsApi = EventsApiService();

  PickedMediaResult? _selectedMedia;
  bool _isPicking = false;
  bool _isUploading = false;

  Future<void> _handlePick(PickedMediaType type) async {
    if (_isPicking || _isUploading) return;
    setState(() => _isPicking = true);

    try {
      final result = type == PickedMediaType.image
          ? await _mediaService.pickImageFromGallery()
          : await _mediaService.pickVideoFromGallery();

      if (!mounted) return;
      if (result != null) {
        setState(() => _selectedMedia = result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open gallery: $e')),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _clearSelection() {
    if (_isUploading) return;
    setState(() => _selectedMedia = null);
  }

  Future<void> _handleUploadAndContinue() async {
    if (_selectedMedia == null || _isUploading) return;
    setState(() => _isUploading = true);

    try {
      // Step 1 (SS-83): Upload selected file to Supabase via NestJS
      final uploadResult = await _eventsApi.uploadMedia(_selectedMedia!.file);

      final String mediaUrl = uploadResult['mediaUrl'];
      final String mediaType = uploadResult['mediaType'];

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Uploaded ($mediaType)! Ready for Event Details.'),
        ),
      );

      // TODO (SS-84): Navigate to EventDetailsScreen passing mediaUrl & mediaType
      debugPrint('Uploaded mediaUrl: $mediaUrl | mediaType: $mediaType');
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data?['message'] ?? e.message ?? 'Upload error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $msg')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Create Event Post',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select an event poster or promo video from your gallery.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 20),

          // Preview Area
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _selectedMedia == null
                  ? _buildEmptyPlaceholder(colorScheme)
                  : _buildMediaPreview(_selectedMedia!, colorScheme),
            ),
          ),
          const SizedBox(height: 20),

          // Gallery Picker Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_isPicking || _isUploading)
                      ? null
                      : () => _handlePick(PickedMediaType.image),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Pick Poster'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_isPicking || _isUploading)
                      ? null
                      : () => _handlePick(PickedMediaType.video),
                  icon: const Icon(Icons.videocam_outlined),
                  label: const Text('Pick Video'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Upload & Next Step Button (hands off mediaUrl to SS-84 Event Form)
          FilledButton.icon(
            onPressed: (_selectedMedia == null || _isUploading)
                ? null
                : _handleUploadAndContinue,
            icon: _isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward),
            label: Text(
              _isUploading ? 'Uploading Media...' : 'Continue to Event Details',
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPlaceholder(ColorScheme colorScheme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 56,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'No media selected yet',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            'Supports JPG, PNG posters or MP4 videos',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPreview(
      PickedMediaResult media, ColorScheme colorScheme) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (media.type == PickedMediaType.image)
          kIsWeb
              ? Image.network(media.file.path, fit: BoxFit.contain)
              : Image.file(File(media.file.path), fit: BoxFit.contain)
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.video_file_outlined,
                    size: 64,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    media.file.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Video ready for upload',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filledTonal(
            onPressed: _clearSelection,
            icon: const Icon(Icons.close),
            tooltip: 'Remove selected media',
          ),
        ),
      ],
    );
  }
}