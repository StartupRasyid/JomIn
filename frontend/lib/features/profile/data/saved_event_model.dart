class SavedEventModel {
  final String eventId;
  final String title;
  final String mediaUrl;
  final String mediaType;
  final String? location;
  final DateTime? startTime;
  final String organizerName;
  final DateTime? savedAt;

  SavedEventModel({
    required this.eventId,
    required this.title,
    required this.mediaUrl,
    required this.mediaType,
    this.location,
    this.startTime,
    required this.organizerName,
    this.savedAt,
  });

  factory SavedEventModel.fromJson(Map<String, dynamic> json) {
    DateTime? date(dynamic v) => v is String ? DateTime.tryParse(v) : null;

    return SavedEventModel(
      eventId: json['eventId'] as String,
      title: json['title'] as String,
      mediaUrl: (json['mediaUrl'] as String?) ?? '',
      mediaType: (json['mediaType'] as String?) ?? 'image',
      location: json['location'] as String?,
      startTime: date(json['startTime']),
      organizerName: (json['organizerName'] as String?) ?? 'JomIn organizer',
      savedAt: date(json['savedAt']),
    );
  }
}