import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../main.dart';
import '../models/comment.dart';

// 实时评论流
final commentsProvider =
    StreamProvider.family<List<Comment>, String>((ref, postId) {
  return supabase
      .from('comments')
      .stream(primaryKey: ['id'])
      .eq('post_id', postId)
      .order('created_at', ascending: true)
      .asyncMap((rows) async {
        // 拉取用户信息
        if (rows.isEmpty) return [];
        final userIds = rows.map((r) => r['user_id'] as String).toSet().toList();
        final profiles = await supabase
            .from('profiles')
            .select('id, username, avatar_url')
            .inFilter('id', userIds);
        final profileMap = {
          for (final p in profiles as List) p['id'] as String: p
        };
        return rows.map((r) {
          return Comment.fromJson({
            ...r,
            'profiles': profileMap[r['user_id']],
          });
        }).toList();
      });
});

class CommentActionsNotifier extends StateNotifier<AsyncValue<void>> {
  CommentActionsNotifier() : super(const AsyncData(null));

  Future<void> addComment({
    required String postId,
    required String content,
    String? parentId,
  }) async {
    state = const AsyncLoading();
    final userId = supabase.auth.currentUser!.id;
    state = await AsyncValue.guard(
      () => supabase.from('comments').insert({
        'post_id': postId,
        'user_id': userId,
        'content': content,
        if (parentId != null) 'parent_id': parentId,
      }),
    );
  }

  Future<void> deleteComment(String commentId) async {
    await supabase.from('comments').delete().eq('id', commentId);
  }
}

final commentActionsProvider =
    StateNotifierProvider<CommentActionsNotifier, AsyncValue<void>>(
  (ref) => CommentActionsNotifier(),
);
