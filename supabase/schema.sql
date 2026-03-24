-- ============================================================
-- Social App - Supabase Schema  (수정판 v2)
-- SQL Editor 에 전체 붙여넣고 Run 하세요
-- ============================================================

-- ============================================================
-- 1. 用户资料表
-- ============================================================
create table if not exists profiles (
  id          uuid references auth.users on delete cascade primary key,
  username    text unique not null,
  full_name   text,
  avatar_url  text,
  bio         text,
  created_at  timestamptz default now()
);

-- 新用户注册时自动创建 profile
create or replace function handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, username, full_name, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1)),
    new.raw_user_meta_data->>'full_name',
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- ============================================================
-- 2. 帖子表
-- ============================================================
create table if not exists posts (
  id             uuid default gen_random_uuid() primary key,
  user_id        uuid references public.profiles(id) on delete cascade not null,
  content        text not null,
  image_url      text,
  likes_count    int default 0,
  comments_count int default 0,
  created_at     timestamptz default now(),
  updated_at     timestamptz default now()
);

-- ============================================================
-- 3. 评论/回复表（支持嵌套，parent_id = null 为顶层评论）
-- ============================================================
create table if not exists comments (
  id         uuid default gen_random_uuid() primary key,
  post_id    uuid references public.posts(id)    on delete cascade not null,
  user_id    uuid references public.profiles(id) on delete cascade not null,
  parent_id  uuid references public.comments(id) on delete cascade,
  content    text not null,
  created_at timestamptz default now()
);

-- ============================================================
-- 4. 点赞表
-- ============================================================
create table if not exists likes (
  id         uuid default gen_random_uuid() primary key,
  user_id    uuid references public.profiles(id) on delete cascade not null,
  post_id    uuid references public.posts(id)    on delete cascade not null,
  created_at timestamptz default now(),
  unique(user_id, post_id)
);

-- 点赞/取消时同步 posts.likes_count
create or replace function update_likes_count()
returns trigger language plpgsql security definer as $$
begin
  if tg_op = 'INSERT' then
    update public.posts set likes_count = likes_count + 1 where id = new.post_id;
  elsif tg_op = 'DELETE' then
    update public.posts set likes_count = greatest(likes_count - 1, 0) where id = old.post_id;
  end if;
  return null;
end;
$$;

drop trigger if exists on_like_change on likes;
create trigger on_like_change
  after insert or delete on likes
  for each row execute function update_likes_count();

-- 评论时同步 posts.comments_count
create or replace function update_comments_count()
returns trigger language plpgsql security definer as $$
begin
  if tg_op = 'INSERT' then
    update public.posts set comments_count = comments_count + 1 where id = new.post_id;
  elsif tg_op = 'DELETE' then
    update public.posts set comments_count = greatest(comments_count - 1, 0) where id = old.post_id;
  end if;
  return null;
end;
$$;

drop trigger if exists on_comment_change on comments;
create trigger on_comment_change
  after insert or delete on comments
  for each row execute function update_comments_count();

-- ============================================================
-- 5. IM 聊天室 & 消息
-- ============================================================
create table if not exists chat_rooms (
  id         uuid default gen_random_uuid() primary key,
  is_group   boolean default false,
  name       text,
  avatar_url text,
  created_by uuid references public.profiles(id),
  created_at timestamptz default now()
);

create table if not exists room_members (
  room_id   uuid references public.chat_rooms(id) on delete cascade,
  user_id   uuid references public.profiles(id)   on delete cascade,
  joined_at timestamptz default now(),
  primary key (room_id, user_id)
);

create table if not exists messages (
  id         uuid default gen_random_uuid() primary key,
  room_id    uuid references public.chat_rooms(id) on delete cascade not null,
  sender_id  uuid references public.profiles(id)   on delete cascade not null,
  content    text,
  image_url  text,
  is_read    boolean default false,
  created_at timestamptz default now()
);

-- ============================================================
-- 6. 通知表
-- ============================================================
create table if not exists notifications (
  id         uuid default gen_random_uuid() primary key,
  user_id    uuid references public.profiles(id) on delete cascade not null,
  actor_id   uuid references public.profiles(id) on delete cascade,
  type       text not null,
  post_id    uuid references public.posts(id)    on delete cascade,
  message_id uuid references public.messages(id) on delete cascade,
  is_read    boolean default false,
  created_at timestamptz default now()
);

-- ============================================================
-- 7. Row Level Security
-- ============================================================
alter table public.profiles      enable row level security;
alter table public.posts         enable row level security;
alter table public.comments      enable row level security;
alter table public.likes         enable row level security;
alter table public.chat_rooms    enable row level security;
alter table public.room_members  enable row level security;
alter table public.messages      enable row level security;
alter table public.notifications enable row level security;

-- profiles
drop policy if exists "profiles_select" on public.profiles;
create policy "profiles_select" on public.profiles
  for select using (true);

drop policy if exists "profiles_update" on public.profiles;
create policy "profiles_update" on public.profiles
  for update using (auth.uid() = id);

-- posts
drop policy if exists "posts_select" on public.posts;
create policy "posts_select" on public.posts
  for select using (true);

drop policy if exists "posts_insert" on public.posts;
create policy "posts_insert" on public.posts
  for insert with check (auth.uid() = user_id);

drop policy if exists "posts_update" on public.posts;
create policy "posts_update" on public.posts
  for update using (auth.uid() = user_id);

drop policy if exists "posts_delete" on public.posts;
create policy "posts_delete" on public.posts
  for delete using (auth.uid() = user_id);

-- comments
drop policy if exists "comments_select" on public.comments;
create policy "comments_select" on public.comments
  for select using (true);

drop policy if exists "comments_insert" on public.comments;
create policy "comments_insert" on public.comments
  for insert with check (auth.uid() = user_id);

drop policy if exists "comments_delete" on public.comments;
create policy "comments_delete" on public.comments
  for delete using (auth.uid() = user_id);

-- likes
drop policy if exists "likes_select" on public.likes;
create policy "likes_select" on public.likes
  for select using (true);

drop policy if exists "likes_insert" on public.likes;
create policy "likes_insert" on public.likes
  for insert with check (auth.uid() = user_id);

drop policy if exists "likes_delete" on public.likes;
create policy "likes_delete" on public.likes
  for delete using (auth.uid() = user_id);

-- chat_rooms: 房间成员才能看到房间
drop policy if exists "rooms_select" on public.chat_rooms;
create policy "rooms_select" on public.chat_rooms
  for select using (
    exists (
      select 1 from public.room_members rm
      where rm.room_id = id and rm.user_id = auth.uid()
    )
  );

drop policy if exists "rooms_insert" on public.chat_rooms;
create policy "rooms_insert" on public.chat_rooms
  for insert with check (auth.uid() = created_by);

-- room_members
drop policy if exists "members_select" on public.room_members;
create policy "members_select" on public.room_members
  for select using (
    exists (
      select 1 from public.room_members rm
      where rm.room_id = room_members.room_id and rm.user_id = auth.uid()
    )
  );

drop policy if exists "members_insert" on public.room_members;
create policy "members_insert" on public.room_members
  for insert with check (true);

-- messages: 只有房间成员可读写
drop policy if exists "messages_select" on public.messages;
create policy "messages_select" on public.messages
  for select using (
    exists (
      select 1 from public.room_members rm
      where rm.room_id = messages.room_id and rm.user_id = auth.uid()
    )
  );

drop policy if exists "messages_insert" on public.messages;
create policy "messages_insert" on public.messages
  for insert with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.room_members rm
      where rm.room_id = messages.room_id and rm.user_id = auth.uid()
    )
  );

drop policy if exists "messages_update" on public.messages;
create policy "messages_update" on public.messages
  for update using (
    exists (
      select 1 from public.room_members rm
      where rm.room_id = messages.room_id and rm.user_id = auth.uid()
    )
  );

-- notifications
drop policy if exists "notifications_all" on public.notifications;
create policy "notifications_all" on public.notifications
  for all using (auth.uid() = user_id);

-- ============================================================
-- 8. Realtime（先检查是否已存在再添加，避免重复执行报错）
-- ============================================================
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'comments'
  ) then
    alter publication supabase_realtime add table public.comments;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'posts'
  ) then
    alter publication supabase_realtime add table public.posts;
  end if;
end;
$$;

-- ============================================================
-- 9. 查找私聊房间 RPC
-- ============================================================
create or replace function find_private_room(user1 uuid, user2 uuid)
returns uuid language sql security definer as $$
  select cr.id
  from public.chat_rooms cr
  join public.room_members rm1 on rm1.room_id = cr.id and rm1.user_id = user1
  join public.room_members rm2 on rm2.room_id = cr.id and rm2.user_id = user2
  where cr.is_group = false
  limit 1;
$$;

-- ============================================================
-- 10. Storage Buckets
-- ============================================================
insert into storage.buckets (id, name, public)
  values ('avatars', 'avatars', true)
  on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
  values ('posts', 'posts', true)
  on conflict (id) do nothing;

-- 先删除旧策略再建，防止重复执行报错
drop policy if exists "avatars_public_read"  on storage.objects;
drop policy if exists "avatars_auth_upload"  on storage.objects;
drop policy if exists "posts_public_read"    on storage.objects;
drop policy if exists "posts_auth_upload"    on storage.objects;

create policy "avatars_public_read" on storage.objects
  for select using (bucket_id = 'avatars');

create policy "avatars_auth_upload" on storage.objects
  for insert with check (
    bucket_id = 'avatars'
    and auth.role() = 'authenticated'
  );

create policy "posts_public_read" on storage.objects
  for select using (bucket_id = 'posts');

create policy "posts_auth_upload" on storage.objects
  for insert with check (
    bucket_id = 'posts'
    and auth.role() = 'authenticated'
  );
