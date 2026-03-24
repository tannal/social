class PostProfile {
  final String id;
  final String username;
  final String? avatarUrl;

  PostProfile({required this.id, required this.username, this.avatarUrl});

  factory PostProfile.fromJson(Map<String, dynamic> json) => PostProfile(
        id: json['id'] as String,
        username: json['username'] as String,
        avatarUrl: json['avatar_url'] as String?,
      );
}

enum MediaType { image, video }

class PostMedia {
  final String url;
  final MediaType type;
  PostMedia({required this.url, required this.type});
}

class Post {
  final String id;
  final String userId;
  final String content;
  final String? imageUrl;       // 旧字段，保持兼容
  final List<PostMedia> media;  // 新多媒体列表
  final int likesCount;
  final int commentsCount;
  final DateTime createdAt;
  final PostProfile? profile;
  final bool isLiked;

  Post({
    required this.id,
    required this.userId,
    required this.content,
    this.imageUrl,
    this.media = const [],
    required this.likesCount,
    required this.commentsCount,
    required this.createdAt,
    this.profile,
    this.isLiked = false,
  });

  /// 合并旧 image_url 和新 media_urls 为统一列表
  List<PostMedia> get allMedia {
    if (media.isNotEmpty) return media;
    if (imageUrl != null) {
      return [PostMedia(url: imageUrl!, type: MediaType.image)];
    }
    return [];
  }

  factory Post.fromJson(Map<String, dynamic> json) {
    // 解析新 media_urls / media_types
    final urls = (json['media_urls'] as List?)?.cast<String>() ?? [];
    final types = (json['media_types'] as List?)?.cast<String>() ?? [];
    final mediaList = List.generate(urls.length, (i) {
      final t = i < types.length ? types[i] : 'image';
      return PostMedia(
        url: urls[i],
        type: t == 'video' ? MediaType.video : MediaType.image,
      );
    });

    return Post(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      content: json['content'] as String,
      imageUrl: json['image_url'] as String?,
      media: mediaList,
      likesCount: json['likes_count'] as int? ?? 0,
      commentsCount: json['comments_count'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      profile: json['profiles'] != null
          ? PostProfile.fromJson(json['profiles'] as Map<String, dynamic>)
          : null,
    );
  }
}
