import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../main.dart';
import '../models/message.dart';
import '../models/chat_room.dart';

final chatRoomsProvider = FutureProvider<List<ChatRoom>>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return [];

  final data = await supabase
      .from('chat_rooms')
      .select('''
        *,
        room_members!inner(user_id),
        messages(content, created_at, sender_id)
      ''')
      .eq('room_members.user_id', userId)
      .order('created_at', ascending: false);

  return (data as List).map((e) => ChatRoom.fromJson(e)).toList();
});

// 实时消息流
final roomMessagesProvider =
    StreamProvider.family<List<Message>, String>((ref, roomId) {
  return supabase
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('room_id', roomId)
      .order('created_at', ascending: true)
      .asyncMap((rows) async {
        if (rows.isEmpty) return [];
        final userIds =
            rows.map((r) => r['sender_id'] as String).toSet().toList();
        final profiles = await supabase
            .from('profiles')
            .select('id, username, avatar_url')
            .inFilter('id', userIds);
        final profileMap = {
          for (final p in profiles as List) p['id'] as String: p
        };
        return rows.map((r) {
          return Message.fromJson({
            ...r,
            'profiles': profileMap[r['sender_id']],
          });
        }).toList();
      });
});

// 未读消息数
final unreadCountProvider = FutureProvider<int>((ref) async {
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return 0;

  final data = await supabase
      .from('messages')
      .select('id')
      .eq('is_read', false)
      .neq('sender_id', userId);

  return (data as List).length;
});

class ChatActionsNotifier extends StateNotifier<AsyncValue<void>> {
  ChatActionsNotifier(this.ref) : super(const AsyncData(null));

  final Ref ref;

  Future<void> sendMessage({
    required String roomId,
    required String content,
    String? imageUrl,
  }) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase.from('messages').insert({
      'room_id': roomId,
      'sender_id': userId,
      'content': content,
      if (imageUrl != null) 'image_url': imageUrl,
    });
  }

  Future<String> createPrivateRoom(String otherUserId) async {
    // 直接调用 RPC，数据库内部处理所有逻辑
    final roomId = await supabase.rpc('start_private_chat', params: {
      'other_user_id': otherUserId,
    });

    ref.invalidate(chatRoomsProvider);
    return roomId as String;
  }

  Future<String> createGroupRoom(String name, List<String> memberIds) async {
    final myId = supabase.auth.currentUser!.id;

    final room = await supabase
        .from('chat_rooms')
        .insert({'is_group': true, 'name': name, 'created_by': myId})
        .select()
        .single();

    final roomId = room['id'] as String;
    final allMembers = [myId, ...memberIds].toSet().toList();
    await supabase.from('room_members').insert(
          allMembers.map((uid) => {'room_id': roomId, 'user_id': uid}).toList(),
        );

    ref.invalidate(chatRoomsProvider);
    return roomId;
  }

  Future<void> markAsRead(String roomId) async {
    final userId = supabase.auth.currentUser!.id;
    await supabase
        .from('messages')
        .update({'is_read': true})
        .eq('room_id', roomId)
        .neq('sender_id', userId)
        .eq('is_read', false);
  }
}

final chatActionsProvider =
    StateNotifierProvider<ChatActionsNotifier, AsyncValue<void>>(
  (ref) => ChatActionsNotifier(ref),
);
