import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api_client.dart';
import 'profile_model.dart';

class ProfileRepository {
  Future<ProfileModel> getMyProfile() async {
    final response = await dio.get('/profile/me');
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> getUserProfile(String userId) async {
    final response = await dio.get('/profile/$userId');
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> updateMyProfile({
    String? fullName,
    String? faculty,
    int? yearOfStudy,
    bool clearYearOfStudy = false,
    String? bio,
  }) async {
    final data = <String, dynamic>{};
    if (fullName != null) data['fullName'] = fullName;
    if (faculty != null) data['faculty'] = faculty;
    if (clearYearOfStudy) {
      data['yearOfStudy'] = null;
    } else if (yearOfStudy != null) {
      data['yearOfStudy'] = yearOfStudy;
    }
    if (bio != null) data['bio'] = bio;

    final response = await dio.patch('/profile/me', data: data);
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> uploadAvatar(XFile file) async {
    final bytes = await file.readAsBytes();
    final name = file.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: file.name,
        contentType: DioMediaType.parse(mime),
      ),
    });

    final response = await dio.post('/profile/me/avatar', data: form);
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> uploadBanner(XFile file) async {
    final bytes = await file.readAsBytes();
    final name = file.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: file.name,
        contentType: DioMediaType.parse(mime),
      ),
    });

    final response = await dio.post('/profile/me/banner', data: form);
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> removeBanner() async {
    final response = await dio.delete('/profile/me/banner');
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }
}