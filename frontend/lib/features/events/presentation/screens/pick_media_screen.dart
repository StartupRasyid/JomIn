import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../data/media_picker_service.dart';
import 'package:frontend/core/errors/app_error_handler.dart';
import 'package:frontend/core/errors/error_report_dialog.dart';

class PickMediaScreen extends StatefulWidget {
  const PickMediaScreen({super.key});

  @override
  State<PickMediaScreen> createState() => _PickMediaScreenState();
}

class _PickMediaScreenState extends State<PickMediaScreen> {
  final MediaPickerService _mediaService = MediaPickerService();
  final List<PickedMediaResult> _selectedMediaList = [];
  bool _isPicking = false;

  Future<void> _handlePickMultipleMedia() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);

    try {
      final results = await _mediaService.pickMultipleMediaFromGallery();
      if (!mounted) return;
      if (results.isNotEmpty) {
        setState(() => _selectedMediaList.addAll(results));
      }
    } catch (e) {
      if (!mounted) return;
      AppErrorHandler.showSnackBar(
        context,
        e,
        onReport: (err) => showErrorReportDialog(
          context,
          appError: err,
          screenName: 'PickMediaScreen',
        ),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _handlePickVideo() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);

    try {
      final result = await _mediaService.pickVideoFromGallery();
      if (!mounted) return;
      if (result != null) {
        setState(() => _selectedMediaList.add(result));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick video: $e')),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _removeItemAt(int index) {
    setState(() => _selectedMediaList.removeAt(index));
  }

  void _clearAll() {
    setState(() => _selectedMediaList.clear());
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final imageCount = _selectedMediaList
        .where((m) => m.type == PickedMediaType.image)
        .length;
    final videoCount = _selectedMediaList
        .where((m) => m.type == PickedMediaType.video)
        .length;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Create Event Post',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedMediaList.isEmpty
                          ? 'Select multiple posters and promo videos from your gallery.'
                          : '${_selectedMediaList.length} selected ($imageCount photos, $videoCount videos)',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              if (_selectedMediaList.isNotEmpty)
                TextButton.icon(
                  onPressed: _clearAll,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Clear all'),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Preview Grid / Empty Area
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: _selectedMediaList.isEmpty
                  ? _buildEmptyPlaceholder(colorScheme)
                  : _buildMediaGrid(colorScheme),
            ),
          ),
          const SizedBox(height: 16),

          // Gallery Picker Buttons
          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: _isPicking ? null : _handlePickMultipleMedia,
                  icon: const Icon(Icons.perm_media_outlined),
                  label: Text(
                    _selectedMediaList.isEmpty
                        ? 'Pick Photos & Videos'
                        : 'Add More Media',
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isPicking ? null : _handlePickVideo,
                  icon: const Icon(Icons.videocam_outlined),
                  label: const Text('Add Video'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Next Step Button (hands off list to EventInfoFormScreen)
          FilledButton.icon(
            onPressed: _selectedMediaList.isEmpty
                ? null
                : () {
                    context.push(
                      '/editor-canvas',
                      extra: List<PickedMediaResult>.from(_selectedMediaList),
                    );
                  },
            icon: const Icon(Icons.arrow_forward),
            label: Text(
              _selectedMediaList.isEmpty
                  ? 'Continue to Editor'
                  : 'Edit Poster (${_selectedMediaList.length} Item${_selectedMediaList.length == 1 ? '' : 's'})',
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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.collections_outlined,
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
              'Pick multiple JPG/PNG posters and MP4 videos together',
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaGrid(ColorScheme colorScheme) {
    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: _selectedMediaList.length,
      itemBuilder: (context, index) {
        final media = _selectedMediaList[index];
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (media.type == PickedMediaType.image)
                kIsWeb
                    ? Image.network(media.file.path, fit: BoxFit.cover)
                    : Image.file(File(media.file.path), fit: BoxFit.cover)
              else
                Container(
                  color: colorScheme.surfaceContainerHigh,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_rounded,
                        size: 40,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        media.file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

              // Cover / Order Badge
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    index == 0 ? 'Cover' : '#${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              // Type Badge
              Positioned(
                bottom: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        media.type == PickedMediaType.video
                            ? Icons.videocam
                            : Icons.image,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        media.type == PickedMediaType.video ? 'Video' : 'Photo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Remove Single Item Button
              Positioned(
                top: 4,
                right: 4,
                child: IconButton.filledTonal(
                  onPressed: () => _removeItemAt(index),
                  icon: const Icon(Icons.close, size: 16),
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: 'Remove item',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}