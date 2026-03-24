import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../main.dart';
import '../providers/chat_provider.dart';
import '../../auth/providers/auth_provider.dart';

class ChatListPage extends ConsumerWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomsAsync = ref.watch(chatRoomsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('消息'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_outlined),
            tooltip: '添加好友',
            onPressed: () => _showAddFriend(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code),
            tooltip: '我的二维码',
            onPressed: () => _showMyQrCode(context, ref),
          ),
        ],
      ),
      body: roomsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (rooms) => rooms.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.chat_bubble_outline,
                        size: 64, color: Colors.grey),
                    const SizedBox(height: 12),
                    const Text('还没有聊天',
                        style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _showAddFriend(context, ref),
                      icon: const Icon(Icons.person_add),
                      label: const Text('添加好友开始聊天'),
                    ),
                  ],
                ),
              )
            : ListView.separated(
                itemCount: rooms.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 72),
                itemBuilder: (context, index) {
                  final room = rooms[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(
                        room.isGroup ? Icons.group : Icons.person,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      room.name ?? (room.isGroup ? '群聊' : '私聊'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: room.lastMessage != null
                        ? Text(room.lastMessage!,
                            maxLines: 1, overflow: TextOverflow.ellipsis)
                        : const Text('暂无消息',
                            style: TextStyle(color: Colors.grey)),
                    trailing: room.lastMessageAt != null
                        ? Text(
                            timeago.format(room.lastMessageAt!, locale: 'zh'),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          )
                        : null,
                    onTap: () => context.go('/chat/${room.id}'),
                  );
                },
              ),
      ),
    );
  }

  void _showMyQrCode(BuildContext context, WidgetRef ref) {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final uid = user.id;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('我的社交 ID',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('让对方扫码或复制 ID 来添加你',
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 20),
              _FakeQrCode(data: uid),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.badge_outlined,
                        size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        uid,
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 11),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: uid));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('✓ ID 已复制，发给好友让他添加你')),
                        );
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Row(
                          children: [
                            Icon(Icons.copy, size: 16, color: Colors.grey),
                            SizedBox(width: 4),
                            Text('复制',
                                style: TextStyle(
                                    fontSize: 13, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddFriend(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) => _AddFriendSheet(
        onStartChat: (roomId) {
          Navigator.of(sheetCtx).pop();
          if (context.mounted) context.go('/chat/$roomId');
        },
      ),
    );
  }
}

// ─── 添加好友 Sheet ───────────────────────────────────────────────────────────
class _AddFriendSheet extends ConsumerStatefulWidget {
  final void Function(String roomId) onStartChat;
  const _AddFriendSheet({required this.onStartChat});

  @override
  ConsumerState<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<_AddFriendSheet> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  bool _byId = false; // false=用户名模糊搜, true=ID精确搜

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _searching = true;
      _results = [];
    });
    try {
      List<Map<String, dynamic>> rows;
      if (_byId) {
        final r = await supabase
            .from('profiles')
            .select('id, username, avatar_url, bio')
            .eq('id', q)
            .maybeSingle();
        rows = r != null ? [r as Map<String, dynamic>] : [];
      } else {
        final r = await supabase
            .from('profiles')
            .select('id, username, avatar_url, bio')
            .ilike('username', '%$q%')
            .limit(10);
        rows = (r as List).cast<Map<String, dynamic>>();
      }
      setState(() => _results = rows);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('搜索失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _startChat(String userId) async {
    try {
      final roomId = await ref
          .read(chatActionsProvider.notifier)
          .createPrivateRoom(userId);
      widget.onStartChat(roomId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('创建会话失败: $e'), backgroundColor: Colors.red),
        );
      }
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
          // 标题栏
          Row(
            children: [
              const Text('添加好友',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close)),
            ],
          ),
          const SizedBox(height: 10),

          // 搜索方式切换
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                  value: false,
                  icon: Icon(Icons.person_search, size: 16),
                  label: Text('用户名搜索')),
              ButtonSegment(
                  value: true,
                  icon: Icon(Icons.fingerprint, size: 16),
                  label: Text('ID 精确搜索')),
            ],
            selected: {_byId},
            onSelectionChanged: (s) {
              setState(() {
                _byId = s.first;
                _results = [];
                _ctrl.clear();
              });
            },
          ),
          const SizedBox(height: 12),

          // 搜索输入框
          TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: _byId
                  ? '粘贴对方的用户 ID（UUID）'
                  : '输入用户名，支持模糊匹配',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              suffixIcon: _searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : (_ctrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () =>
                              setState(() => _ctrl.clear()),
                        )
                      : null),
            ),
            onSubmitted: (_) => _search(),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),

          FilledButton.icon(
            onPressed: _search,
            icon: const Icon(Icons.search),
            label: const Text('搜索'),
          ),

          // 搜索结果
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (_, i) {
                  final u = _results[i];
                  final username = u['username'] as String;
                  final bio = u['bio'] as String?;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child: Text(
                        username.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer),
                      ),
                    ),
                    title: Text(username,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      bio?.isNotEmpty == true ? bio! : '暂无简介',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: FilledButton(
                      onPressed: () => _startChat(u['id'] as String),
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4)),
                      child: const Text('发消息'),
                    ),
                  );
                },
              ),
            ),
          ] else if (!_searching && _ctrl.text.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Center(
                child: Text('未找到用户',
                    style: TextStyle(color: Colors.grey))),
          ],

          const SizedBox(height: 4),
          // 提示文字
          Center(
            child: Text(
              '没有账号？请先让好友注册，或请他们分享自己的 ID',
              style: TextStyle(fontSize: 11, color: Colors.grey[400]),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 伪二维码组件（像素格子风格）────────────────────────────────────────────
class _FakeQrCode extends StatelessWidget {
  final String data;
  const _FakeQrCode({required this.data});

  @override
  Widget build(BuildContext context) {
    const int n = 15; // 格子数
    final seed = data.codeUnits.fold(0, (a, b) => a * 31 + b);
    final cells = List.generate(n * n, (i) {
      final row = i ~/ n;
      final col = i % n;
      // 三个定位块（左上、右上、左下）
      if (_inCornerBlock(row, col, n)) return true;
      // 伪随机填充
      return ((seed ^ (i * 2654435761)) & 1) == 0;
    });

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: SizedBox(
        width: 180,
        height: 180,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: n,
            mainAxisSpacing: 1.5,
            crossAxisSpacing: 1.5,
          ),
          itemCount: n * n,
          itemBuilder: (_, i) => Container(
            decoration: BoxDecoration(
              color: cells[i] ? const Color(0xFF1A1A2E) : Colors.white,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ),
    );
  }

  bool _inCornerBlock(int r, int c, int n) {
    // 左上 7×7
    if (r < 7 && c < 7) return true;
    // 右上 7×7
    if (r < 7 && c >= n - 7) return true;
    // 左下 7×7
    if (r >= n - 7 && c < 7) return true;
    return false;
  }
}
