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

class ProfileModel {
  final String userId;
  final String fullName;
  final String? faculty;
  final int? yearOfStudy;
  final String? bio;
  final String? role;
  final String? avatarUrl;
  final int postCount;
  final int followersCount;
  final int followingCount;
  final List<PostModel> posts;

  ProfileModel({
    required this.userId,
    required this.fullName,
    this.faculty,
    this.yearOfStudy,
    this.bio,
    this.role,
    this.avatarUrl,
    required this.postCount,
    required this.followersCount,
    required this.followingCount,
    required this.posts,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      userId: json['userId'] as String,
      fullName: json['fullName'] as String,
      faculty: json['faculty'] as String?,
      yearOfStudy: json['yearOfStudy'] as int?,
      bio: json['bio'] as String?,
      role: json['role'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      postCount: (json['postCount'] as int?) ?? 0,
      followersCount: (json['followersCount'] as int?) ?? 0,
      followingCount: (json['followingCount'] as int?) ?? 0,
      posts: ((json['posts'] as List<dynamic>?) ?? [])
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}