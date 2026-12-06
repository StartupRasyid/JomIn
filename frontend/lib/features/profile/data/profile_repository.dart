import '../../../core/api_client.dart';
import 'profile_model.dart';

class ProfileRepository {
  Future<ProfileModel> getMyProfile() async {
    final response = await dio.get('/profile/me');
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }
}