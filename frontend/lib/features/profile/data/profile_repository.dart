import '../../../core/api_client.dart';
import 'profile_model.dart';

class ProfileRepository {
  Future<ProfileModel> getMyProfile() async {
    final response = await dio.get('/profile/me');
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<ProfileModel> updateMyProfile({String? fullName, String? bio}) async {
    final data = <String, dynamic>{};
    if (fullName != null) data['fullName'] = fullName;
    if (bio != null) data['bio'] = bio;

    final response = await dio.patch('/profile/me', data: data);
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }
}