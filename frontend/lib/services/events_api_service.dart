import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class EventsApiService {
  // Automatically picks localhost for Chrome, or 10.0.2.2 for Android Emulator
  static String get _baseUrl => kIsWeb
      ? 'http://localhost:3000/api/v1'
      : 'http://10.0.2.2:3000/api/v1';

  // Your registered user ID from Swagger
  static const String tempUserId = '3028a171-4056-4797-b669-bd2de253882d';

  final Dio _dio = Dio(BaseOptions(baseUrl: _baseUrl));

  // Job 1: Send the image/video to Supabase
Future<Map<String, dynamic>> uploadMedia(XFile file) async {    final bytes = await file.readAsBytes();
    final isVideo = file.name.toLowerCase().endsWith('.mp4');

    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: file.name,
        contentType: DioMediaType(
          isVideo ? 'video' : 'image',
          isVideo ? 'mp4' : 'jpeg',
        ),
      ),
    });

    final response = await _dio.post('/events/upload', data: formData);
    return Map<String, dynamic>.from(response.data);
  }

  // Job 2: Save the event title & details to your PostgreSQL database
  Future<Map<String, dynamic>> createEvent({
    required String title,
    required String description,
    required String mediaUrl,
    required String mediaType,
    String? location,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    final response = await _dio.post(
      '/events',
      options: Options(headers: {'x-user-id': tempUserId}),
      data: {
        'title': title,
        'description': description,
        'mediaUrl': mediaUrl,
        'mediaType': mediaType,
        if (location != null) 'location': location,
        'startTime': startTime.toUtc().toIso8601String(),
        'endTime': endTime.toUtc().toIso8601String(),
      },
    );

    return Map<String, dynamic>.from(response.data);
  }
}