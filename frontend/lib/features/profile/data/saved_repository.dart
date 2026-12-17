import '../../../core/api_client.dart';
import 'saved_event_model.dart';

class SavedRepository {
  Future<List<SavedEventModel>> getSaved() async {
    final response = await dio.get('/profile/me/saved');
    return (response.data as List<dynamic>)
        .map((e) => SavedEventModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(String eventId) async {
    await dio.put('/profile/me/saved/$eventId');
  }

  Future<void> unsave(String eventId) async {
    await dio.delete('/profile/me/saved/$eventId');
  }
}