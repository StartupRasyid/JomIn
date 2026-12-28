import '../../../core/api_client.dart';
import 'comment_model.dart';

class CommentsRepository {
  Future<CommentsPage> getComments(String eventId) async {
    final response = await dio.get('/events/$eventId/comments');
    return CommentsPage.fromJson(response.data as Map<String, dynamic>);
  }

  Future<CommentModel> addComment(String eventId, String content) async {
    final response = await dio.post(
      '/events/$eventId/comments',
      data: {'content': content},
    );
    return CommentModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> deleteComment(String eventId, String commentId) async {
    await dio.delete('/events/$eventId/comments/$commentId');
  }
}