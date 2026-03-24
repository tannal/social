import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../main.dart';
import '../models/post.dart';

final feedPostsProvider = FutureProvider<List<Post>>((ref) async {
  final data = await supabase
      .from('posts')
      .select('*, profiles:user_id (id, username, avatar_url)')
      .order('created_at', ascending: false)
      .limit(50);
  return (data as List).map((e) => Post.fromJson(e)).toList();
});

class PostActionsNotifier extends StateNotifier<AsyncValue<void>> {
  PostActionsNotifier(this.ref) : super(const AsyncData(null));

  final Ref ref;

  /// 发帖（支持多媒体）
  Future<void> createPost({
    required String content,
    List<PostMedia> media = const [],
    // 兼容旧接口
    String? imageUrl,
  }) async {
    state = const AsyncLoading();
    final userId = supabase.auth.currentUser!.id;

    final urls = media.map((m) => m.url).toList();
    final types = media
        .map((m) => m.type == MediaType.video ? 'video' : 'image')
        .toList();

    state = await AsyncValue.guard(
      () => supabase.from('posts').insert({
        'user_id': userId,
        'content': content,
        if (imageUrl != null) 'image_url': imageUrl,
        if (urls.isNotEmpty) 'media_urls': urls,
        if (types.isNotEmpty) 'media_types': types,
      }),
    );
    ref.invalidate(feedPostsProvider);
  }

  Future<void> toggleLike(String postId) async {
    final userId = supabase.auth.currentUser!.id;
    final existing = await supabase
        .from('likes')
        .select()
        .eq('user_id', userId)
        .eq('post_id', postId)
        .maybeSingle();
    if (existing != null) {
      await supabase
          .from('likes')
          .delete()
          .eq('user_id', userId)
          .eq('post_id', postId);
    } else {
      await supabase
          .from('likes')
          .insert({'user_id': userId, 'post_id': postId});
    }
    ref.invalidate(feedPostsProvider);
  }

  /// 上传单个媒体文件，返回公开 URL 和类型
  Future<PostMedia?> uploadMedia(Uint8List bytes, String mimeType) async {
    final isVideo = mimeType.startsWith('video/');
    final ext = isVideo ? 'mp4' : 'jpg';
    final fileName =
        '${supabase.auth.currentUser!.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    // 1. 上传文件
    await supabase.storage.from('media').uploadBinary(
          fileName, // 这里用 fileName
          bytes,
          fileOptions: FileOptions(contentType: mimeType),
        );

    // 2. 获取公开 URL：直接传入 fileName
    // 不要传入 uploadBinary 返回的 path，因为那个 path 往往带有重复的路径信息
    final url = supabase.storage.from('media').getPublicUrl(fileName);

    return PostMedia(
      url: url,
      type: isVideo ? MediaType.video : MediaType.image,
    );
  }
}

final postActionsProvider =
    StateNotifierProvider<PostActionsNotifier, AsyncValue<void>>(
  (ref) => PostActionsNotifier(ref),
);

final myPostsProvider = FutureProvider<List<Post>>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return [];
  final data = await supabase
      .from('posts')
      .select('*, profiles:user_id (id, username, avatar_url)')
      .eq('user_id', userId)
      .order('created_at', ascending: false);
  return (data as List).map((e) => Post.fromJson(e)).toList();
});
