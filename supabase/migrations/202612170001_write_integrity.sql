-- NOT VALID preserves legacy rows while enforcing checks on inserts and edits.
-- Older spots can retain unknown options on edit, but cannot add new ones.
create function public.check_spot_options() returns trigger
language plpgsql set search_path = '' as $$
declare
  allowed text[] := array['peaceful','good_for_studying','affordable','outdoor','quiet'];
begin
  if tg_op = 'UPDATE' then
    allowed := allowed || old.tags;
  end if;
  if coalesce(array_ndims(new.tags), 1) <> 1
    or not (new.tags <@ allowed)
    or cardinality(new.tags) <> (select count(distinct tag) from unnest(new.tags) tag)
  then raise check_violation using message = 'Invalid spot tags'; end if;
  if new.budget_label not in ('free','under_100_egp','100_300_egp','300_plus_egp')
    and (tg_op = 'INSERT' or new.budget_label is distinct from old.budget_label)
  then raise check_violation using message = 'Invalid spot budget'; end if;
  return new;
end $$;

create trigger validate_spot_options before insert or update on public.spots
  for each row execute function public.check_spot_options();

alter table public.spots
  add constraint spot_caption check (caption ~ '[^[:space:]]' and length(caption) <= 280) not valid,
  add constraint spot_place check (place_name ~ '[^[:space:]]') not valid,
  add constraint spot_pair check ((latitude is null) = (longitude is null)) not valid,
  add constraint spot_photo check (photo_reference ~
    ('^https://[a-zA-Z0-9.-]+/storage/v1/object/public/spot-images/' ||
     author_id::text || '/[A-Za-z0-9_-]+[.](jpg|jpeg|webp|png)$')) not valid;

alter table public.comments
  add constraint comment_content check (text ~ '[^[:space:]]') not valid;
alter table public.profiles
  add constraint avatar_owner check (avatar_url ~
    ('^https://[a-zA-Z0-9.-]+/storage/v1/object/public/avatars/' ||
     id::text || '/[A-Za-z0-9_-]+[.](jpg|jpeg|webp|png)$')) not valid;

-- Public downloads use the public URL. Storage update/remove also need
-- SELECT on the object metadata, restricted to the caller's own folder.
create policy "Owners see their image metadata" on storage.objects
  for select to authenticated using (
    bucket_id in ('spot-images','avatars')
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
