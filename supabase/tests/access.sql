-- Run with psql -v ON_ERROR_STOP=1 as postgres on an isolated, migrated DB.
begin;
insert into auth.users (id, raw_user_meta_data) values
 ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '{"username":"audit_a"}'),
 ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '{"username":"audit_b"}');

-- A denied operation can raise a permissions error or affect zero rows.
create function pg_temp.denied(statement text) returns void language plpgsql as $$
declare affected bigint;
begin
  execute statement;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'Unexpected access: %', statement; end if;
exception when insufficient_privilege then null;
end $$;

set local role authenticated;
set local request.jwt.claim.sub = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
insert into public.spots(author_id,caption) values(auth.uid(),'Audit') returning id as spot \gset
insert into public.spot_likes(spot_id,user_id) values(:'spot',auth.uid());
insert into public.saved_spots(spot_id,user_id) values(:'spot',auth.uid());
insert into public.comments(spot_id,author_id,text) values(:'spot',auth.uid(),'Hello');
set local request.jwt.claim.sub = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
do $$
declare
  a uuid := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  s uuid := (select id from public.spots where author_id=a);
begin
  if s is null or not exists(select from public.profiles where id=a)
    or not exists(select from public.comments where spot_id=s)
    or not exists(select from public.spot_likes where spot_id=s)
    or exists(select from public.saved_spots where spot_id=s)
  then raise exception 'Incorrect visibility for B'; end if;
  perform pg_temp.denied(format('update public.profiles set bio=''changed'' where id=%L',a));
  perform pg_temp.denied(format('delete from public.profiles where id=%L',a));
  perform pg_temp.denied(format('update public.spots set caption=''changed'' where id=%L',s));
  perform pg_temp.denied(format('delete from public.spots where id=%L',s));
  perform pg_temp.denied(format('delete from public.comments where spot_id=%L',s));
  perform pg_temp.denied(format('delete from public.spot_likes where spot_id=%L',s));
  perform pg_temp.denied(format('delete from public.saved_spots where spot_id=%L',s));
  perform pg_temp.denied(format('insert into public.spots(author_id,caption) values(%L,''fake'')',a));
  perform pg_temp.denied(format('insert into public.comments(spot_id,author_id,text) values(%L,%L,''fake'')',s,a));
  insert into public.spots(author_id,caption) values(auth.uid(),'B') returning id into s;
  perform pg_temp.denied(format('insert into public.spot_likes(spot_id,user_id) values(%L,%L)',s,a));
  perform pg_temp.denied(format('insert into public.saved_spots(spot_id,user_id) values(%L,%L)',s,a));
end $$;
set local role anon;
select pg_temp.denied('select * from public.saved_spots');
select pg_temp.denied('delete from public.spots');
set local role authenticated;
set local request.jwt.claim.sub = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
do $$
declare s uuid := (select id from public.spots where author_id=auth.uid());
begin
  if not exists(select from public.saved_spots where spot_id=s) then raise exception 'Missing save'; end if;
  delete from public.spots where id=s;
  if not found then raise exception 'Owner delete failed'; end if;
  reset role;
  if exists(select from public.comments where spot_id=s)
    or exists(select from public.spot_likes where spot_id=s)
    or exists(select from public.saved_spots where spot_id=s)
  then raise exception 'Cascade failed'; end if;
end $$;
rollback;
