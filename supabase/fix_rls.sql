create or replace function public.start_private_chat(other_user_id uuid)
returns uuid language plpgsql security definer as $$
declare
    new_room_id uuid;
begin
    -- 1. 检查是否已经存在私聊房间 (防止重复)
    select room_id into new_room_id
    from public.room_members
    where user_id = auth.uid()
    and room_id in (
        select room_id from public.room_members where user_id = other_user_id
    )
    limit 1;

    if new_room_id is not null then
        return new_room_id;
    end if;

    -- 2. 创建新房间
    insert into public.chat_rooms (is_group, created_by)
    values (false, auth.uid())
    returning id into new_room_id;

    -- 3. 插入成员（因为是 security definer，这里不受 RLS 限制）
    insert into public.room_members (room_id, user_id)
    values 
        (new_room_id, auth.uid()),
        (new_room_id, other_user_id);

    return new_room_id;
end;
$$;