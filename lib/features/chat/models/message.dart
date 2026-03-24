class Message {
  final String id;
  final String roomId;
  final String senderId;
  final String? content;
  final String? imageUrl;
  final bool isRead;
  final DateTime createdAt;
  final String? senderUsername;
  final String? senderAvatarUrl;

  Message({
    required this.id,
    required this.roomId,
    required this.senderId,
    this.content,
    this.imageUrl,
    required this.isRead,
    required this.createdAt,
    this.senderUsername,
    this.senderAvatarUrl,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    return Message(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String?,
      imageUrl: json['image_url'] as String?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      senderUsername: profile?['username'] as String?,
      senderAvatarUrl: profile?['avatar_url'] as String?,
    );
  }
}
