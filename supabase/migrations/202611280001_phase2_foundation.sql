-- Outspot Phase 2 foundation. Apply with `supabase db push` after linking a project.
-- The client uses only the publishable key; row-level security is the security boundary.

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null check (username ~ '^[A-Za-z0-9_]{3,20}$'),
  display_name text,
  avatar_url text,
  bio text check (bio is null or char_length(bio) <= 160),
  joined_at timestamptz not null default now()
);

create unique index profiles_username_lower_unique on public.profiles (lower(username));

create table public.spots (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles (id) on delete cascade,
  caption text not null check (char_length(caption) between 1 and 2000),
  created_at timestamptz not null default now(),
  place_name text,
  latitude double precision,
  longitude double precision,
  photo_reference text,
  tags text[] not null default '{}',
  budget_label text,
  constraint spots_coordinates_pair check (
    (latitude is null and longitude is null)
    or (latitude between -90 and 90 and longitude between -180 and 180)
  )
);

create table public.spot_likes (
  spot_id uuid not null references public.spots (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (spot_id, user_id)
);

create table public.saved_spots (
  spot_id uuid not null references public.spots (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (spot_id, user_id)
);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  spot_id uuid not null references public.spots (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  text text not null check (char_length(text) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index spots_newest_first on public.spots (created_at desc);
create index spots_author_newest_first on public.spots (author_id, created_at desc);
create index comments_spot_oldest_first on public.comments (spot_id, created_at);
create index saved_spots_user_newest_first on public.saved_spots (user_id, created_at desc);

-- Create the public profile from auth metadata in the same transaction as signup.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_username text := new.raw_user_meta_data ->> 'username';
  safe_username text;
begin
  if requested_username is null or requested_username !~ '^[A-Za-z0-9_]{3,20}$' then
    safe_username := 'user_' || left(replace(new.id::text, '-', ''), 8);
  else
    safe_username := requested_username;
  end if;

  insert into public.profiles (id, username, display_name)
  values (new.id, safe_username, nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.spots enable row level security;
alter table public.spot_likes enable row level security;
alter table public.saved_spots enable row level security;
alter table public.comments enable row level security;

create policy "Profiles are public" on public.profiles
  for select to anon, authenticated using (true);
create policy "Users update their own profile" on public.profiles
  for update to authenticated using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);
create policy "Users create their own profile when missing" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);

create policy "Spots are public" on public.spots
  for select to anon, authenticated using (true);
create policy "Users create their own spots" on public.spots
  for insert to authenticated with check ((select auth.uid()) = author_id);
create policy "Users edit their own spots" on public.spots
  for update to authenticated using ((select auth.uid()) = author_id)
  with check ((select auth.uid()) = author_id);
create policy "Users delete their own spots" on public.spots
  for delete to authenticated using ((select auth.uid()) = author_id);

create policy "Likes are public" on public.spot_likes
  for select to anon, authenticated using (true);
create policy "Users like as themselves" on public.spot_likes
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users remove their own likes" on public.spot_likes
  for delete to authenticated using ((select auth.uid()) = user_id);

create policy "Users see their own saved spots" on public.saved_spots
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Users save spots for themselves" on public.saved_spots
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users unsave their own spots" on public.saved_spots
  for delete to authenticated using ((select auth.uid()) = user_id);

create policy "Comments are public" on public.comments
  for select to anon, authenticated using (true);
create policy "Users add comments as themselves" on public.comments
  for insert to authenticated with check ((select auth.uid()) = author_id);
create policy "Users delete their own comments" on public.comments
  for delete to authenticated using ((select auth.uid()) = author_id);

-- Keep identity, ownership, and creation times server-controlled.
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant insert (id, username, display_name) on public.profiles to authenticated;
grant update (username, display_name, avatar_url, bio) on public.profiles to authenticated;
revoke all on public.spots from anon, authenticated;
grant select on public.spots to anon, authenticated;
grant insert (author_id, caption, place_name, latitude, longitude, photo_reference, tags, budget_label)
  on public.spots to authenticated;
grant update (caption, place_name, latitude, longitude, photo_reference, tags, budget_label)
  on public.spots to authenticated;
grant delete on public.spots to authenticated;
revoke all on public.spot_likes from anon, authenticated;
grant select on public.spot_likes to anon, authenticated;
grant insert (spot_id, user_id), delete on public.spot_likes to authenticated;
revoke all on public.saved_spots from anon, authenticated;
grant select on public.saved_spots to authenticated;
grant insert (spot_id, user_id), delete on public.saved_spots to authenticated;
revoke all on public.comments from anon, authenticated;
grant select on public.comments to anon, authenticated;
grant insert (spot_id, author_id, text), delete on public.comments to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('spot-images', 'spot-images', true, 10485760, array['image/jpeg', 'image/png', 'image/webp']),
  ('avatars', 'avatars', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "Users upload spot images to their own folder" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'spot-images' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
create policy "Users replace spot images in their own folder" on storage.objects
  for update to authenticated using (
    bucket_id = 'spot-images' and (storage.foldername(name))[1] = (select auth.uid()::text)
  ) with check (
    bucket_id = 'spot-images' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
create policy "Users delete spot images in their own folder" on storage.objects
  for delete to authenticated using (
    bucket_id = 'spot-images' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
create policy "Users upload their own avatar" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
create policy "Users replace their own avatar" on storage.objects
  for update to authenticated using (
    bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid()::text)
  ) with check (
    bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
create policy "Users delete their own avatar" on storage.objects
  for delete to authenticated using (
    bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
