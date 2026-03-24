import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../providers/comments_provider.dart';
import '../models/comment.dart';
import '../../feed/providers/feed_provider.dart';
import '../../feed/models/post.dart';
import '../../../widgets/video_player_widget.dart';
import '../../../main.dart';

// 单篇帖子 provider
final singlePostProvider = FutureProvider.family<Post?, String>((ref, postId) async {
  final data = await supabase
      .from('posts')
      .select('*, profiles:user_id (id, username, avatar_url)')
      .eq('id', postId)
      .maybeSingle();
  if (data == null) return null;
  return Post.fromJson(data as Map<String, dynamic>);
});

class PostDetailPage extends ConsumerStatefulWidget {
  final String postId;
  const PostDetailPage({super.key, required this.postId});

  @override
  ConsumerState<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends ConsumerState<PostDetailPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _replyToId;
  String? _replyToUsername;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _setReply(String commentId, String username) {
    setState(() { _replyToId = commentId; _replyToUsername = username; });
    _focusNode.requestFocus();
  }

  void _clearReply() =>
      setState(() { _replyToId = null; _replyToUsername = null; });

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    await ref.read(commentActionsProvider.notifier).addComment(
          postId: widget.postId,
          content: text,
          parentId: _replyToId,
        );
    _clearReply();
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(singlePostProvider(widget.postId));
    final commentsAsync = ref.watch(commentsProvider(widget.postId));

    return Scaffold(
      appBar: AppBar(title: const Text('帖子详情')),
      body: Column(
        children: [
          // ── 滚动主体：帖子 + 评论 ──────────────────────
          Expanded(
            child: postAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('加载失败: $e')),
              data: (post) {
                if (post == null) {
                  return const Center(child: Text('帖子不存在'));
                }
                return CustomScrollView(
                  slivers: [
                    // ── 帖子主体 ──────────────────────────
                    SliverToBoxAdapter(
                      child: _PostBody(
                        post: post,
                        onLike: () => ref
                            .read(postActionsProvider.notifier)
                            .toggleLike(post.id),
                      ),
                    ),

                    // ── 评论标题 ──────────────────────────
                    SliverToBoxAdapter(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        decoration: BoxDecoration(
                          border: Border(
                              top: BorderSide(
                                  color: Theme.of(context).dividerColor)),
                        ),
                        child: commentsAsync.when(
                          loading: () => const SizedBox(),
                          error: (_, __) => const SizedBox(),
                          data: (c) => Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              '全部评论 (${c.length})',
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ── 评论列表 ──────────────────────────
                    commentsAsync.when(
                      loading: () => const SliverToBoxAdapter(
                          child: Center(child: CircularProgressIndicator())),
                      error: (e, _) => SliverToBoxAdapter(
                          child: Center(child: Text('评论加载失败: $e'))),
                      data: (comments) {
                        final topLevel =
                            comments.where((c) => c.parentId == null).toList();
                        final repliesMap = <String, List<Comment>>{};
                        for (final c in comments.where((c) => c.parentId != null)) {
                          repliesMap.putIfAbsent(c.parentId!, () => []).add(c);
                        }
                        if (topLevel.isEmpty) {
                          return const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                  child: Text('还没有评论，来说第一句话吧',
                                      style: TextStyle(color: Colors.grey))),
                            ),
                          );
                        }
                        return SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (ctx, i) => _CommentTile(
                              comment: topLevel[i],
                              replies: repliesMap[topLevel[i].id] ?? [],
                              onReply: _setReply,
                            ),
                            childCount: topLevel.length,
                          ),
                        );
                      },
                    ),

                    // 底部留白
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                );
              },
            ),
          ),

          // ── 回复提示条 ───────────────────────────────
          if (_replyToUsername != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Row(children: [
                const Icon(Icons.reply, size: 16),
                const SizedBox(width: 6),
                Expanded(
                    child: Text('回复 @$_replyToUsername',
                        style: const TextStyle(fontSize: 13))),
                GestureDetector(
                    onTap: _clearReply,
                    child: const Icon(Icons.close, size: 16)),
              ]),
            ),

          // ── 输入框 ────────────────────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(
                12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: _replyToUsername != null
                        ? '回复 @$_replyToUsername...'
                        : '写评论...',
                    border: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                onPressed: _submit,
                icon: const Icon(Icons.send),
                color: Theme.of(context).colorScheme.primary,
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ─── 帖子主体区域 ──────────────────────────────────────────────────────────────
class _PostBody extends StatelessWidget {
  final Post post;
  final VoidCallback onLike;
  const _PostBody({required this.post, required this.onLike});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final media = post.allMedia;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 用户信息
          Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: scheme.primaryContainer,
              backgroundImage: post.profile?.avatarUrl != null
                  ? CachedNetworkImageProvider(post.profile!.avatarUrl!)
                  : null,
              child: post.profile?.avatarUrl == null
                  ? Text(
                      (post.profile?.username ?? '?')
                          .substring(0, 1)
                          .toUpperCase(),
                      style: TextStyle(
                          fontSize: 16, color: scheme.onPrimaryContainer),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(post.profile?.username ?? '未知用户',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
              Text(timeago.format(post.createdAt, locale: 'zh'),
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 14),

          // 正文
          if (post.content.isNotEmpty)
            Text(post.content,
                style: const TextStyle(fontSize: 16, height: 1.6)),

          // 多媒体
          if (media.isNotEmpty) ...[
            const SizedBox(height: 12),
            _FullMediaView(media: media),
          ],
          const SizedBox(height: 14),

          // 点赞 / 评论数
          Row(children: [
            _StatBtn(
              icon: Icons.favorite_border,
              activeIcon: Icons.favorite,
              count: post.likesCount,
              active: post.isLiked,
              activeColor: Colors.red,
              onTap: onLike,
            ),
            const SizedBox(width: 20),
            _StatBtn(
              icon: Icons.chat_bubble_outline,
              count: post.commentsCount,
              onTap: () {},
            ),
          ]),
        ],
      ),
    );
  }
}

// ─── 详情页全尺寸媒体 ─────────────────────────────────────────────────────────
class _FullMediaView extends StatelessWidget {
  final List<PostMedia> media;
  const _FullMediaView({required this.media});

  @override
  Widget build(BuildContext context) {
    if (media.length == 1) {
      return _buildTile(media.first, tall: true);
    }
    final cols = media.length <= 4 ? 2 : 3;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: media.length,
      itemBuilder: (_, i) => _buildTile(media[i]),
    );
  }

  Widget _buildTile(PostMedia m, {bool tall = false}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: m.type == MediaType.video
          ? VideoPlayerWidget(url: m.url)
          : AspectRatio(
              aspectRatio: tall ? 4 / 3 : 1,
              child: CachedNetworkImage(
                imageUrl: m.url,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  color: Colors.grey[200],
                  child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
                errorWidget: (_, url, err) {
                  debugPrint('Image error: $url — $err');
                  return Container(
                    color: Colors.grey[100],
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.broken_image,
                              color: Colors.grey, size: 32),
                          const SizedBox(height: 4),
                          Text(
                            '图片加载失败',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[500]),
                          ),
                        ]),
                  );
                },
              ),
            ),
    );
  }
}

class _StatBtn extends StatelessWidget {
  final IconData icon;
  final IconData? activeIcon;
  final int count;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _StatBtn({
    required this.icon,
    this.activeIcon,
    required this.count,
    this.active = false,
    this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active
        ? (activeColor ?? Theme.of(context).colorScheme.primary)
        : Colors.grey[600]!;
    return GestureDetector(
      onTap: onTap,
      child: Row(children: [
        Icon(active ? (activeIcon ?? icon) : icon, size: 20, color: color),
        const SizedBox(width: 4),
        Text('$count', style: TextStyle(fontSize: 14, color: color)),
      ]),
    );
  }
}

// ─── 评论行 ───────────────────────────────────────────────────────────────────
class _CommentTile extends StatelessWidget {
  final Comment comment;
  final List<Comment> replies;
  final void Function(String, String) onReply;
  const _CommentTile(
      {required this.comment,
      required this.replies,
      required this.onReply});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CommentRow(
          comment: comment,
          onReply: () => onReply(
              comment.id, comment.username ?? comment.userId),
        ),
        if (replies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 50),
            child: Column(
              children: replies
                  .map((r) => _CommentRow(
                        comment: r,
                        isReply: true,
                        onReply: () => onReply(
                            comment.id, r.username ?? r.userId),
                      ))
                  .toList(),
            ),
          ),
        const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}

class _CommentRow extends StatelessWidget {
  final Comment comment;
  final bool isReply;
  final VoidCallback onReply;
  const _CommentRow(
      {required this.comment, this.isReply = false, required this.onReply});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, isReply ? 6 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: isReply ? 14 : 18,
            backgroundColor: scheme.primaryContainer,
            backgroundImage: comment.avatarUrl != null
                ? CachedNetworkImageProvider(comment.avatarUrl!)
                : null,
            child: comment.avatarUrl == null
                ? Text(
                    (comment.username ?? '?').substring(0, 1).toUpperCase(),
                    style: TextStyle(
                        fontSize: isReply ? 10 : 13,
                        color: scheme.onPrimaryContainer),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(
                    comment.username ?? comment.userId.substring(0, 8),
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: isReply ? 12 : 13),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeago.format(comment.createdAt, locale: 'zh'),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(comment.content,
                    style: TextStyle(
                        fontSize: isReply ? 13 : 14, height: 1.4)),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onReply,
                  child: Text('回复',
                      style: TextStyle(
                          fontSize: 12,
                          color: scheme.primary,
                          fontWeight: FontWeight.w500)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
