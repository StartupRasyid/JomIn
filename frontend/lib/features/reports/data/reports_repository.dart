import '../../../core/api_client.dart';

class ReportsRepository {
  /// Reports a post to the admins. [reason] must be 3 to 500 characters.
  Future<void> reportEvent(String eventId, String reason) async {
    await dio.post('/reports', data: {'eventId': eventId, 'reason': reason});
  }
}