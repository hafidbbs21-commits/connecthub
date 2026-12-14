-- ConnectHub core schema + RLS. Run in Supabase SQL editor (or `supabase db push`).
create extension if not exists pg_trgm;

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  username text unique not null check (username ~ '^[a-z0-9_]{3,24}$'),
  full_name text not null check (char_length(full_name) between 2 and 80),
  bio text check (char_length(bio) <= 300), avatar_url text, cover_url text,
  role text not null default 'user' check (role in ('user','admin')),
  status text not null default 'active' check (status in ('active','suspended','banned')),
  last_seen timestamptz default now(), created_at timestamptz default now());
create index on profiles using gin (username gin_trgm_ops);
create index on profiles using gin (full_name gin_trgm_ops);

create table friendships (
  requester uuid references profiles on delete cascade, addressee uuid references profiles on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz default now(), primary key (requester, addressee), check (requester <> addressee));

create table groups (
  id uuid primary key default gen_random_uuid(), name text not null check (char_length(name) between 2 and 80),
  description text, cover_url text, privacy text not null default 'public' check (privacy in ('public','private')),
  created_by uuid not null references profiles, created_at timestamptz default now());
create table group_members (
  group_id uuid references groups on delete cascade, user_id uuid references profiles on delete cascade,
  role text not null default 'member' check (role in ('admin','moderator','member')),
  status text not null default 'pending' check (status in ('pending','invited','active')),
  primary key (group_id, user_id));

create table posts (
  id uuid primary key default gen_random_uuid(), author_id uuid not null references profiles on delete cascade,
  group_id uuid references groups on delete cascade, body text check (char_length(body) <= 5000),
  visibility text not null default 'public' check (visibility in ('public','friends')),
  shared_post_id uuid references posts on delete set null, created_at timestamptz default now());
create index on posts (created_at desc); create index on posts using gin (body gin_trgm_ops);
create table post_media (id uuid primary key default gen_random_uuid(), post_id uuid not null references posts on delete cascade, url text not null, caption text);
create table likes (post_id uuid references posts on delete cascade, user_id uuid references profiles on delete cascade, primary key (post_id, user_id));
create table comments (
  id uuid primary key default gen_random_uuid(), post_id uuid not null references posts on delete cascade,
  parent_id uuid references comments on delete cascade, author_id uuid not null references profiles on delete cascade,
  body text not null check (char_length(body) between 1 and 2000), created_at timestamptz default now());

create table conversations (id uuid primary key default gen_random_uuid(), created_at timestamptz default now());
create table conversation_members (conversation_id uuid references conversations on delete cascade, user_id uuid references profiles on delete cascade, last_read_at timestamptz default now(), primary key (conversation_id, user_id));
create table messages (
  id uuid primary key default gen_random_uuid(), conversation_id uuid not null references conversations on delete cascade,
  sender_id uuid not null references profiles, body text check (char_length(body) <= 4000), attachment_url text,
  created_at timestamptz default now());
create index on messages (conversation_id, created_at desc);

create table notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles on delete cascade,
  actor_id uuid references profiles on delete set null,
  type text not null check (type in ('friend_request','friend_accept','like','comment','group_invite','group_request','message','mention')),
  entity_id uuid, read boolean default false, created_at timestamptz default now());
create table reports (
  id uuid primary key default gen_random_uuid(), reporter_id uuid not null references profiles,
  post_id uuid references posts on delete cascade, reason text not null,
  status text not null default 'open' check (status in ('open','resolved')), created_at timestamptz default now());

-- Helpers (security definer avoids recursive RLS)
create function is_admin() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from profiles where id = auth.uid() and role = 'admin') $$;
create function is_friend(a uuid, b uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from friendships where status='accepted' and ((requester=a and addressee=b) or (requester=b and addressee=a))) $$;
create function is_group_member(g uuid, u uuid default auth.uid()) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from group_members where group_id=g and user_id=u and status='active') $$;
create function is_group_admin(g uuid, u uuid default auth.uid()) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from group_members where group_id=g and user_id=u and status='active' and role in ('admin','moderator')) $$;
create function in_conversation(c uuid) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from conversation_members where conversation_id=c and user_id=auth.uid()) $$;
create function can_see_post(p posts) returns boolean language sql stable security definer set search_path = public as
$$ select p.author_id = auth.uid() or is_admin()
   or case when p.group_id is not null
        then is_group_member(p.group_id) or exists (select 1 from groups g where g.id=p.group_id and g.privacy='public')
        else p.visibility='public' or is_friend(auth.uid(), p.author_id) end $$;

-- Auto-create profile on signup (username/full_name come from signUp metadata)
create function handle_new_user() returns trigger language plpgsql security definer set search_path = public as
$$ begin insert into profiles (id, username, full_name)
   values (new.id, lower(new.raw_user_meta_data->>'username'), new.raw_user_meta_data->>'full_name'); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

-- Enable RLS everywhere
alter table profiles enable row level security; alter table friendships enable row level security;
alter table groups enable row level security; alter table group_members enable row level security;
alter table posts enable row level security; alter table post_media enable row level security;
alter table likes enable row level security; alter table comments enable row level security;
alter table conversations enable row level security; alter table conversation_members enable row level security;
alter table messages enable row level security; alter table notifications enable row level security;
alter table reports enable row level security;

-- profiles: readable by signed-in users; users edit own row but cannot change role/status
create policy "profiles read" on profiles for select to authenticated using (status <> 'banned' or is_admin());
create policy "profiles update own" on profiles for update to authenticated using (id = auth.uid() or is_admin())
  with check (is_admin() or (id = auth.uid() and role = 'user' and status = 'active'));

create policy "friend read" on friendships for select to authenticated using (auth.uid() in (requester, addressee));
create policy "friend request" on friendships for insert to authenticated with check (requester = auth.uid() and status = 'pending');
create policy "friend accept" on friendships for update to authenticated using (addressee = auth.uid()) with check (status = 'accepted');
create policy "friend delete" on friendships for delete to authenticated using (auth.uid() in (requester, addressee));

create policy "groups read" on groups for select to authenticated using (privacy = 'public' or is_group_member(id) or is_admin());
create policy "groups create" on groups for insert to authenticated with check (created_by = auth.uid());
create policy "groups manage" on groups for update to authenticated using (is_group_admin(id)) with check (is_group_admin(id));
create policy "members read" on group_members for select to authenticated using (user_id = auth.uid() or is_group_member(group_id));
create policy "members join request" on group_members for insert to authenticated
  with check ((user_id = auth.uid() and role = 'member' and status = 'pending') or is_group_admin(group_id)
              or (user_id = auth.uid() and role = 'admin' and status = 'active' and exists (select 1 from groups g where g.id=group_id and g.created_by=auth.uid())));
create policy "members manage" on group_members for update to authenticated
  using (is_group_admin(group_id) or (user_id = auth.uid() and status = 'invited'))
  with check (is_group_admin(group_id) or (user_id = auth.uid() and status = 'active' and role = 'member'));
create policy "members leave or remove" on group_members for delete to authenticated using (user_id = auth.uid() or is_group_admin(group_id));

create policy "posts read" on posts for select to authenticated using (can_see_post(posts));
create policy "posts create" on posts for insert to authenticated
  with check (author_id = auth.uid() and (group_id is null or is_group_member(group_id)));
create policy "posts delete" on posts for delete to authenticated using (author_id = auth.uid() or is_admin() or (group_id is not null and is_group_admin(group_id)));
create policy "posts edit own" on posts for update to authenticated using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy "media read" on post_media for select to authenticated using (exists (select 1 from posts p where p.id = post_id and can_see_post(p)));
create policy "media add" on post_media for insert to authenticated with check (exists (select 1 from posts p where p.id = post_id and p.author_id = auth.uid()));
create policy "likes read" on likes for select to authenticated using (exists (select 1 from posts p where p.id = post_id and can_see_post(p)));
create policy "likes add" on likes for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from posts p where p.id = post_id and can_see_post(p)));
create policy "likes remove" on likes for delete to authenticated using (user_id = auth.uid());
create policy "comments read" on comments for select to authenticated using (exists (select 1 from posts p where p.id = post_id and can_see_post(p)));
create policy "comments add" on comments for insert to authenticated with check (author_id = auth.uid() and exists (select 1 from posts p where p.id = post_id and can_see_post(p)));
create policy "comments delete" on comments for delete to authenticated using (author_id = auth.uid() or is_admin());

create policy "conv read" on conversations for select to authenticated using (in_conversation(id));
create policy "conv members read" on conversation_members for select to authenticated using (in_conversation(conversation_id));
create policy "conv read-marker" on conversation_members for update to authenticated using (user_id = auth.uid());
create policy "msg read" on messages for select to authenticated using (in_conversation(conversation_id));
create policy "msg send" on messages for insert to authenticated with check (sender_id = auth.uid() and in_conversation(conversation_id));

create policy "notif read" on notifications for select to authenticated using (user_id = auth.uid());
create policy "notif mark read" on notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "report create" on reports for insert to authenticated with check (reporter_id = auth.uid());
create policy "report admin" on reports for select to authenticated using (is_admin());
create policy "report resolve" on reports for update to authenticated using (is_admin());

-- Realtime + storage
alter publication supabase_realtime add table posts, messages, notifications, conversation_members;
insert into storage.buckets (id, name, public) values ('media','media',true), ('chat-files','chat-files',false) on conflict do nothing;
create policy "media upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id in ('media','chat-files') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "chat files read" on storage.objects for select to authenticated using (bucket_id = 'chat-files');
