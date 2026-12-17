-- Disposable database only. Exercise storage RLS without touching file bytes.
begin;
insert into auth.users (id, raw_user_meta_data) values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '{"username":"audit_a"}'),
 ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '{"username":"audit_b"}');
set local role authenticated;
set local request.jwt.claim.sub = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
do $$
declare
  s uuid;
  invalid text;
begin
  insert into public.spots(author_id,caption,latitude,longitude,tags,budget_label,photo_reference)
    values(auth.uid(),repeat('x',280),90,-180,'{quiet}','free',
    'https://example.supabase.co/storage/v1/object/public/spot-images/'||auth.uid()||'/1.jpg')
    returning id into s;
  for attempt in 1..2 loop
    insert into public.spots(author_id,caption,request_key) values(auth.uid(),'Retry','spot-draft')
      on conflict (author_id,request_key) do nothing;
    insert into public.comments(author_id,spot_id,text,request_key) values(auth.uid(),s,'Hello','comment-draft')
      on conflict (author_id,request_key) do nothing;
  end loop;
  if (select count(*) from public.spots where request_key='spot-draft') <> 1
    or (select count(*) from public.comments where request_key='comment-draft') <> 1
  then raise exception 'Unexpected retry count'; end if;
  foreach invalid in array array[
    'caption = ''''', 'caption = chr(9)', 'caption = repeat(''x'',281)',
    'latitude = null','longitude = null','latitude = 91','longitude = -181',
    'tags = ''{quiet,quiet}''','tags = ''{NULL}''','tags = ''{unknown}''',
    'budget_label = ''Free''',
    'photo_reference = ''https://example.supabase.co/storage/v1/object/public/spot-images/bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb/1.jpg'''
  ] loop
    begin
      execute format('update public.spots set %s where id=%L', invalid,s);
      raise exception 'Accepted %',invalid;
    exception when check_violation then null;
    end;
  end loop;
  foreach invalid in array array['', E' \n', repeat('x',2001)] loop
    begin
      insert into public.comments(author_id,spot_id,text) values(auth.uid(),s,invalid);
      raise exception 'Invalid comment accepted';
    exception when check_violation then null;
    end;
  end loop;
  insert into public.spot_likes(spot_id,user_id) values(s,auth.uid());
  begin
    insert into public.spot_likes(spot_id,user_id) values(s,auth.uid());
    raise exception 'Duplicate like accepted';
  exception when unique_violation then null;
  end;
end $$;

do $$
declare
  bucket text;
  a text := auth.uid()::text;
  b text := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
begin
  foreach bucket in array array['spot-images','avatars'] loop
    insert into storage.objects(bucket_id,name) values(bucket,a||'/1.jpg');
    perform set_config('request.jwt.claim.sub',b,true);
    begin
      insert into storage.objects(bucket_id,name) values(bucket,a||'/2.jpg');
      raise exception 'Foreign upload allowed';
    exception when insufficient_privilege then null;
    end;
    update storage.objects set name=b||'/1.jpg' where bucket_id=bucket and name=a||'/1.jpg';
    if found then raise exception 'Foreign replacement allowed'; end if;
    delete from storage.objects where bucket_id=bucket and name=a||'/1.jpg';
    if found then raise exception 'Foreign deletion allowed'; end if;
    perform set_config('request.jwt.claim.sub',a,true);
    update storage.objects set name=a||'/2.jpg' where bucket_id=bucket and name=a||'/1.jpg';
    if not found then raise exception 'Owner update failed'; end if;
    delete from storage.objects where bucket_id=bucket and name=a||'/2.jpg';
    if not found then raise exception 'Owner delete failed'; end if;
  end loop;
end $$;
rollback;
