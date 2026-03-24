class ChatRoom {
  final String id;
  final bool isGroup;
  final String? name;
  final String? avatarUrl;
  final DateTime createdAt;
  final String? lastMessage;
  final DateTime? lastMessageAt;

  ChatRoom({
    required this.id,
    required this.isGroup,
    this.name,
    this.avatarUrl,
    required this.createdAt,
    this.lastMessage,
    this.lastMessageAt,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    final messages = json['messages'] as List?;
    final lastMsg = messages?.isNotEmpty == true ? messages!.last : null;
    return ChatRoom(
      id: json['id'] as String,
      isGroup: json['is_group'] as bool? ?? false,
      name: json['name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      lastMessage: lastMsg?['content'] as String?,
      lastMessageAt: lastMsg != null
          ? DateTime.parse(lastMsg['created_at'] as String)
          : null,
    );
  }
}
