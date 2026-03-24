-- ============================================================
-- 多媒体支持：posts 表加 media 字段 + storage bucket
-- ============================================================

-- posts 表新增 media_urls（JSON 数组，存多张图片/视频 URL）
alter table public.posts
  add column if not exists media_urls  jsonb default '[]'::jsonb,
  add column if not exists media_types jsonb default '[]'::jsonb;
-- media_urls:  ["https://...jpg", "https://...mp4"]
-- media_types: ["image", "video"]

-- media storage bucket
insert into storage.buckets (id, name, public)
  values ('media', 'media', true)
  on conflict (id) do nothing;

drop policy if exists "media_public_read"  on storage.objects;
drop policy if exists "media_auth_upload"  on storage.objects;
drop policy if exists "media_auth_delete"  on storage.objects;

create policy "media_public_read" on storage.objects
  for select using (bucket_id = 'media');

create policy "media_auth_upload" on storage.objects
  for insert with check (
    bucket_id = 'media' and auth.role() = 'authenticated'
  );

create policy "media_auth_delete" on storage.objects
  for delete using (
    bucket_id = 'media' and auth.role() = 'authenticated'
  );
