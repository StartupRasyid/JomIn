import 'package:image_picker/image_picker.dart';

enum PickedMediaType { image, video }

class PickedMediaResult {
  final XFile file;
  final PickedMediaType type;

  const PickedMediaResult({
    required this.file,
    required this.type,
  });
}

class MediaPickerService {
  final ImagePicker _picker = ImagePicker();

  static const Set<String> _videoExtensions = {
    'mp4',
    'mov',
    'avi',
    'mkv',
    'webm',
    'm4v',
    '3gp',
  };

  PickedMediaType _resolveMediaType(XFile file) {
    final mime = file.mimeType?.toLowerCase();
    if (mime != null) {
      if (mime.startsWith('video/')) return PickedMediaType.video;
      if (mime.startsWith('image/')) return PickedMediaType.image;
    }

    final dotIndex = file.name.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < file.name.length - 1) {
      final ext = file.name.substring(dotIndex + 1).toLowerCase();
      if (_videoExtensions.contains(ext)) return PickedMediaType.video;
    }

    return PickedMediaType.image;
  }

  /// Opens the gallery to pick multiple images and/or videos at the same time.
  Future<List<PickedMediaResult>> pickMultipleMediaFromGallery({
    int? limit,
  }) async {
    final List<XFile> files = await _picker.pickMultipleMedia(
      imageQuality: 85,
      maxWidth: 1920,
      limit: limit,
    );

    return files
        .map((file) => PickedMediaResult(
              file: file,
              type: _resolveMediaType(file),
            ))
        .toList();
  }
    /// Opens the gallery to pick a single image (used when replacing a poster).
  Future<PickedMediaResult?> pickImageFromGallery() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (file == null) return null;
    return PickedMediaResult(file: file, type: PickedMediaType.image);
  }

  /// Opens the gallery to pick a single video (useful for browsers where
  /// mixed-media dialogs default to image filters).
  Future<PickedMediaResult?> pickVideoFromGallery() async {
    final XFile? file = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 60),
    );
    if (file == null) return null;
    return PickedMediaResult(file: file, type: PickedMediaType.video);
  }
}