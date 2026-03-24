# Social App — Flutter + Supabase

多端多人社交媒体应用，含 IM 即时通讯，支持 iOS / Android / Web / Desktop。

## 功能清单

| 模块 | 功能 |
|------|------|
| 认证 | 邮箱注册/登录，自动创建用户资料 |
| 广场 | 发帖（支持图片）、时间线、下拉刷新 |
| 互动 | 点赞（防重复）、评论、嵌套回复 |
| IM   | 私聊/群聊房间、实时消息推送、已读状态 |
| 个人 | 资料查看/编辑、我的帖子 |
| 安全 | RLS 行级权限、Storage 策略 |

## 快速开始

### 1. 配置 Supabase

1. 前往 [https://supabase.com](https://supabase.com) 创建项目
2. 在 **SQL Editor** 中执行 `supabase/schema.sql` 全部内容
3. 在 **Storage** 中确认 `avatars` 和 `posts` 两个 bucket 已创建

### 2. 配置 Flutter 项目

编辑 `lib/main.dart`，替换以下两个常量：

```dart
const supabaseUrl = 'YOUR_SUPABASE_URL';       // 项目设置 → API → URL
const supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY'; // 项目设置 → API → anon key
```

### 3. 安装依赖 & 生成代码

```bash
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

### 4. 运行

```bash
# iOS
flutter run -d ios

# Android
flutter run -d android

# Web
flutter run -d chrome

# macOS
flutter run -d macos
```

## 项目结构

```
lib/
├── main.dart                    # 入口 & Supabase 初始化
├── router.dart                  # go_router 路由配置
├── core/
│   ├── constants.dart           # 全局常量
│   ├── exceptions.dart          # 异常类型
│   └── extensions.dart          # BuildContext 扩展
├── widgets/
│   ├── scaffold_with_nav.dart   # 底部导航 Shell
│   ├── avatar_widget.dart       # 通用头像组件
│   ├── loading_button.dart      # 带加载态按钮
│   └── empty_state.dart         # 空状态占位
└── features/
    ├── auth/                    # 认证模块
    │   ├── models/
    │   ├── providers/auth_provider.dart
    │   └── presentation/auth_page.dart
    ├── feed/                    # 帖子广场
    │   ├── models/post.dart
    │   ├── providers/feed_provider.dart
    │   └── presentation/feed_page.dart
    ├── post/                    # 帖子详情 & 评论
    │   ├── models/comment.dart
    │   ├── providers/comments_provider.dart
    │   └── presentation/post_detail_page.dart
    ├── chat/                    # IM 聊天
    │   ├── models/
    │   │   ├── message.dart
    │   │   └── chat_room.dart
    │   ├── providers/chat_provider.dart
    │   └── presentation/
    │       ├── chat_list_page.dart
    │       └── chat_room_page.dart
    └── profile/                 # 用户资料
        ├── models/profile.dart
        ├── providers/profile_provider.dart
        └── presentation/profile_page.dart

supabase/
└── schema.sql                   # 完整数据库 Schema（含 RLS、触发器、RPC）
```

## 数据库表关系

```
auth.users
    └── profiles (1:1)
            ├── posts (1:N)
            │       └── comments (1:N, 支持自引用嵌套回复)
            │       └── likes (M:N)
            ├── room_members (M:N) ── chat_rooms
            └── messages (1:N) ── chat_rooms
```

## 实时功能说明

Supabase Realtime 通过 WebSocket 推送以下表的变更：

- `messages` — 聊天消息实时到达
- `comments` — 评论/回复实时更新
- `posts` — 帖子点赞数实时同步
- `notifications` — 通知实时推送

## 扩展建议

- **推送通知**：集成 FCM + Supabase Edge Function 发送推送
- **语音/视频**：接入 LiveKit 或 Agora
- **图片压缩**：使用 `flutter_image_compress` 上传前压缩
- **搜索**：利用 Supabase `pg_trgm` 扩展实现全文检索
- **关注系统**：新增 `follows` 表，Feed 改为关注人时间线

## 依赖版本

| 包 | 版本 |
|----|------|
| supabase_flutter | ^2.5.0 |
| flutter_riverpod | ^2.5.1 |
| go_router | ^13.2.0 |
| cached_network_image | ^3.3.1 |
| image_picker | ^1.1.1 |
| timeago | ^3.6.1 |
