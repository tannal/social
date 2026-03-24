import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'features/auth/presentation/auth_page.dart';
import 'features/feed/presentation/feed_page.dart';
import 'features/post/presentation/post_detail_page.dart';
import 'features/chat/presentation/chat_list_page.dart';
import 'features/chat/presentation/chat_room_page.dart';
import 'features/profile/presentation/profile_page.dart';
import 'features/auth/providers/auth_provider.dart';
import 'widgets/scaffold_with_nav.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = ValueNotifier<bool>(false);

  ref.listen(authStateProvider, (_, next) {
    authNotifier.value = next.valueOrNull?.session != null;
  });

  return GoRouter(
    initialLocation: '/feed',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final session = ref.read(authStateProvider).valueOrNull?.session;
      final isLoggedIn = session != null;
      final isAuthPage = state.matchedLocation.startsWith('/auth');
      if (!isLoggedIn && !isAuthPage) return '/auth';
      if (isLoggedIn && isAuthPage) return '/feed';
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (_, __) => const AuthPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => ScaffoldWithNav(child: child),
        routes: [
          GoRoute(
            path: '/feed',
            builder: (_, __) => const FeedPage(),
            routes: [
              GoRoute(
                path: 'post/:postId',
                builder: (_, state) =>
                    PostDetailPage(postId: state.pathParameters['postId']!),
              ),
            ],
          ),
          GoRoute(
            path: '/chat',
            builder: (_, __) => const ChatListPage(),
            routes: [
              GoRoute(
                path: ':roomId',
                builder: (_, state) =>
                    ChatRoomPage(roomId: state.pathParameters['roomId']!),
              ),
            ],
          ),
          GoRoute(
            path: '/profile/:userId',
            builder: (_, state) =>
                ProfilePage(userId: state.pathParameters['userId']!),
          ),
        ],
      ),
    ],
  );
});
