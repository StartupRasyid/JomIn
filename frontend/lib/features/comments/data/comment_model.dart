class CommentModel {
  final String id;
  final String content;
  final DateTime? createdAt;
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final bool isMine;

  CommentModel({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.userId,
    required this.fullName,
    required this.avatarUrl,
    required this.isMine,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: json['id'] as String,
      content: (json['content'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
      userId: json['userId'] as String,
      fullName: (json['fullName'] as String?) ?? 'Unknown',
      avatarUrl: json['avatarUrl'] as String?,
      isMine: (json['isMine'] as bool?) ?? false,
    );
  }
}

class CommentsPage {
  final int total;
  final List<CommentModel> comments;

  CommentsPage({required this.total, required this.comments});

  factory CommentsPage.fromJson(Map<String, dynamic> json) {
    return CommentsPage(
      total: (json['total'] as num?)?.toInt() ?? 0,
      comments: ((json['comments'] as List<dynamic>?) ?? const [])
          .map((e) => CommentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}