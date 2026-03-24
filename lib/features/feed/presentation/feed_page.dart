import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../providers/feed_provider.dart';
import '../models/post.dart';

class FeedPage extends ConsumerWidget {
  const FeedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(feedPostsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('社交广场'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(20))),
              builder: (_) => const _CreatePostSheet(),
            ),
          ),
        ],
      ),
      body: feedAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 8),
            Text('加载失败: $e'),
            TextButton(
                onPressed: () => ref.invalidate(feedPostsProvider),
                child: const Text('重试')),
          ]),
        ),
        data: (posts) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(feedPostsProvider),
          child: posts.isEmpty
              ? const Center(child: Text('还没有帖子，来发第一篇吧！'))
              : ListView.builder(
                  itemCount: posts.length,
                  itemBuilder: (context, i) => _PostCard(post: posts[i]),
                ),
        ),
      ),
    );
  }
}

// ─── 发帖 Sheet ───────────────────────────────────────────────────────────────
class _CreatePostSheet extends ConsumerStatefulWidget {
  const _CreatePostSheet();

  @override
  ConsumerState<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends ConsumerState<_CreatePostSheet> {
  final _textCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<_MediaItem> _mediaItems = [];
  bool _uploading = false;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final files = await _picker.pickMultiImage(imageQuality: 85);
    if (files.isEmpty) return;
    setState(() => _uploading = true);
    for (final f in files) {
      final bytes = await f.readAsBytes();
      setState(() => _mediaItems
          .add(_MediaItem(bytes: bytes, mimeType: 'image/jpeg', isVideo: false)));
    }
    setState(() => _uploading = false);
  }

  Future<void> _pickVideo() async {
    final f =
        await _picker.pickVideo(source: ImageSource.gallery);
    if (f == null) return;
    setState(() => _uploading = true);
    final bytes = await f.readAsBytes();
    setState(() {
      _mediaItems
          .add(_MediaItem(bytes: bytes, mimeType: 'video/mp4', isVideo: true));
      _uploading = false;
    });
  }

  Future<void> _submit() async {
    if (_textCtrl.text.trim().isEmpty && _mediaItems.isEmpty) return;
    setState(() => _uploading = true);

    try {
      // 上传所有媒体
      final notifier = ref.read(postActionsProvider.notifier);
      final uploaded = <PostMedia>[];
      for (final item in _mediaItems) {
        final m =
            await notifier.uploadMedia(item.bytes, item.mimeType);
        if (m != null) uploaded.add(m);
      }

      await notifier.createPost(
        content: _textCtrl.text.trim(),
        media: uploaded,
      );

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('发布失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 20, 16, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 标题
          Row(children: [
            const Text('发布新帖',
                style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 10),

          // 文字输入
          TextField(
            controller: _textCtrl,
            autofocus: true,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: '分享你的想法...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),

          // 媒体预览
          if (_mediaItems.isNotEmpty)
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _mediaItems.length,
                itemBuilder: (_, i) {
                  final item = _mediaItems[i];
                  return Stack(
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.grey[200],
                          image: item.isVideo
                              ? null
                              : DecorationImage(
                                  image: MemoryImage(item.bytes),
                                  fit: BoxFit.cover),
                        ),
                        child: item.isVideo
                            ? const Center(
                                child: Icon(Icons.videocam,
                                    size: 36, color: Colors.deepPurple))
                            : null,
                      ),
                      Positioned(
                        top: 2,
                        right: 10,
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _mediaItems.removeAt(i)),
                          child: Container(
                            decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle),
                            child: const Icon(Icons.close,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

          const SizedBox(height: 8),

          // 媒体按钮行
          Row(children: [
            _MediaBtn(
              icon: Icons.image_outlined,
              label: '图片',
              onTap: _picking ? null : _pickImage,
            ),
            const SizedBox(width: 8),
            _MediaBtn(
              icon: Icons.videocam_outlined,
              label: '视频',
              onTap: _picking ? null : _pickVideo,
            ),
            const Spacer(),
            Text('${_mediaItems.length}/9',
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ]),

          const SizedBox(height: 10),

          // 发布按钮
          FilledButton.icon(
            onPressed: _uploading ? null : _submit,
            icon: _uploading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send),
            label: Text(_uploading ? '上传中...' : '发布'),
          ),
        ],
      ),
    );
  }

  bool get _picking => _uploading;
}

class _MediaBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _MediaBtn(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
    );
  }
}

// ─── 帖子卡片 ──────────────────────────────────────────────────────────────
class _PostCard extends ConsumerWidget {
  final Post post;
  const _PostCard({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final media = post.allMedia;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/feed/post/${post.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 用户行
              Row(children: [
                GestureDetector(
                  onTap: () => context.go('/profile/${post.userId}'),
                  child: CircleAvatar(
                    radius: 20,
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
                                color: scheme.onPrimaryContainer),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(post.profile?.username ?? '未知用户',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      Text(
                          timeago.format(post.createdAt, locale: 'zh'),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 10),

              // 文字内容
              if (post.content.isNotEmpty)
                Text(post.content,
                    style:
                        const TextStyle(fontSize: 15, height: 1.5)),

              // 多媒体区域
              if (media.isNotEmpty) ...[
                const SizedBox(height: 10),
                _MediaGrid(media: media),
              ],

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 6),

              // 操作栏
              Row(children: [
                _ActionBtn(
                  icon: Icons.favorite_border,
                  activeIcon: Icons.favorite,
                  label: '${post.likesCount}',
                  active: post.isLiked,
                  activeColor: Colors.red,
                  onTap: () => ref
                      .read(postActionsProvider.notifier)
                      .toggleLike(post.id),
                ),
                const SizedBox(width: 8),
                _ActionBtn(
                  icon: Icons.chat_bubble_outline,
                  label: '${post.commentsCount}',
                  onTap: () => context.go('/feed/post/${post.id}'),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── 多媒体网格（最多9张，1/2/3列自适应）────────────────────────────────────
class _MediaGrid extends StatelessWidget {
  final List<PostMedia> media;
  const _MediaGrid({required this.media});

  @override
  Widget build(BuildContext context) {
    final count = media.length.clamp(1, 9);
    final cols = count == 1 ? 1 : (count <= 4 ? 2 : 3);
    final items = media.take(count).toList();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: count == 1 ? 16 / 9 : 1,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => _MediaTile(item: items[i]),
    );
  }
}

class _MediaTile extends StatelessWidget {
  final PostMedia item;
  const _MediaTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 图片（视频也展示封面缩略图）
          CachedNetworkImage(
            imageUrl: item.url,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(
              color: Colors.grey[200],
              child: const Center(
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            errorWidget: (_, __, ___) => Container(
              color: Colors.grey[200],
              child: const Icon(Icons.broken_image, color: Colors.grey),
            ),
          ),
          // 视频播放图标遮罩
          if (item.type == MediaType.video)
            Container(
              color: Colors.black38,
              child: const Center(
                child: Icon(Icons.play_circle_fill,
                    size: 48, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    this.activeIcon,
    required this.label,
    this.active = false,
    this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active
        ? (activeColor ?? Theme.of(context).colorScheme.primary)
        : Colors.grey[600]!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          Icon(active ? (activeIcon ?? icon) : icon, size: 18, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 13, color: color)),
        ]),
      ),
    );
  }
}

class _MediaItem {
  final Uint8List bytes;
  final String mimeType;
  final bool isVideo;
  _MediaItem(
      {required this.bytes, required this.mimeType, required this.isVideo});
}
