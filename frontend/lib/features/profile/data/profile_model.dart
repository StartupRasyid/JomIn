class PostModel {
  final String eventId;
  final String title;
  final String mediaUrl;
  final String mediaType;

  PostModel({
    required this.eventId,
    required this.title,
    required this.mediaUrl,
    required this.mediaType,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      eventId: json['eventId'] as String,
      title: json['title'] as String,
      mediaUrl: (json['mediaUrl'] as String?) ?? '',
      mediaType: (json['mediaType'] as String?) ?? 'image',
    );
  }
}

class InterestModel {
  final String interestId;
  final String name;

  InterestModel({required this.interestId, required this.name});

  factory InterestModel.fromJson(Map<String, dynamic> json) {
    return InterestModel(
      interestId: json['interestId'] as String,
      name: json['name'] as String,
    );
  }
}

DateTime? _parseDate(dynamic value) =>
    value is String ? DateTime.tryParse(value) : null;

/// One row in "Recent activity": a like, a save or a comment.
class ActivityModel {
  final String type; // 'like' | 'save' | 'comment'
  final String eventId;
  final String eventTitle;
  final String? content;
  final DateTime? createdAt;

  ActivityModel({
    required this.type,
    required this.eventId,
    required this.eventTitle,
    this.content,
    this.createdAt,
  });

  factory ActivityModel.fromJson(Map<String, dynamic> json) {
    return ActivityModel(
      type: json['type'] as String,
      eventId: json['eventId'] as String,
      eventTitle: json['eventTitle'] as String,
      content: json['content'] as String?,
      createdAt: _parseDate(json['createdAt']),
    );
  }
}

class CommentModel {
  final String commentId;
  final String eventId;
  final String eventTitle;
  final String content;
  final DateTime? createdAt;

  CommentModel({
    required this.commentId,
    required this.eventId,
    required this.eventTitle,
    required this.content,
    this.createdAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      commentId: json['commentId'] as String,
      eventId: json['eventId'] as String,
      eventTitle: json['eventTitle'] as String,
      content: json['content'] as String,
      createdAt: _parseDate(json['createdAt']),
    );
  }
}

class ProfileModel {
  final String userId;
  final String fullName;
  final String? faculty;
  final int? yearOfStudy;
  final String? bio;
  final String? role;
  final String? avatarUrl;
  final String? bannerUrl;
  final int postCount;
  final int followersCount;
  final int followingCount;
  final int savedCount;
  final int likedCount;
  final int commentCount;
  final List<InterestModel> interests;
  final List<ActivityModel> recentActivity;
  final List<CommentModel> latestComments;
  final List<PostModel> posts;

  ProfileModel({
    required this.userId,
    required this.fullName,
    this.faculty,
    this.yearOfStudy,
    this.bio,
    this.role,
    this.avatarUrl,
    this.bannerUrl,
    required this.postCount,
    required this.followersCount,
    required this.followingCount,
    this.savedCount = 0,
    this.likedCount = 0,
    this.commentCount = 0,
    this.interests = const [],
    this.recentActivity = const [],
    this.latestComments = const [],
    required this.posts,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parse) =>
        ((json[key] as List<dynamic>?) ?? [])
            .map((e) => parse(e as Map<String, dynamic>))
            .toList();

    return ProfileModel(
      userId: json['userId'] as String,
      fullName: json['fullName'] as String,
      faculty: json['faculty'] as String?,
      yearOfStudy: json['yearOfStudy'] as int?,
      bio: json['bio'] as String?,
      role: json['role'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      bannerUrl: json['bannerUrl'] as String?,
      postCount: (json['postCount'] as int?) ?? 0,
      followersCount: (json['followersCount'] as int?) ?? 0,
      followingCount: (json['followingCount'] as int?) ?? 0,
      savedCount: (json['savedCount'] as int?) ?? 0,
      likedCount: (json['likedCount'] as int?) ?? 0,
      commentCount: (json['commentCount'] as int?) ?? 0,
      interests: list('interests', InterestModel.fromJson),
      recentActivity: list('recentActivity', ActivityModel.fromJson),
      latestComments: list('latestComments', CommentModel.fromJson),
      posts: list('posts', PostModel.fromJson),
    );
  }
}