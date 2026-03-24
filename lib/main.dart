import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'router.dart';

// ⚠️ 替换为你的 Supabase 项目信息
const supabaseUrl = 'https://jcrxjkshiglafwovmmdd.supabase.co';
const supabaseAnonKey = 'sb_publishable_k0wz52q1fq2wqeuTp41Glw_PO-_bu58';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 中文相对时间
  timeago.setLocaleMessages('zh', timeago.ZhCnMessages());

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    realtimeClientOptions: const RealtimeClientOptions(
      eventsPerSecond: 10,
    ),
  );

  runApp(const ProviderScope(child: SocialApp()));
}

/// 全局 Supabase client 快捷访问
final supabase = Supabase.instance.client;

class SocialApp extends ConsumerWidget {
  const SocialApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: '社交广场',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
