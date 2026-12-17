#!/bin/bash
# Run from the repo root. Minimal Supabase interfaces for PostgreSQL RLS tests.
set -eu
unset PGHOSTADDR PGSERVICE

d=$(mktemp -d)
cleanup() {
  if [[ -f "$d/db/postmaster.pid" ]]; then
    pg_ctl -D "$d/db" stop || return
  fi
  rm -rf -- "$d"
}
trap cleanup EXIT
initdb -D "$d/db" --locale=C.UTF-8 -A trust >/dev/null
pg_ctl -D "$d/db" -o "-k $d -h ''" -l "$d/log" start
psql -Xq -h "$d" -d postgres -v ON_ERROR_STOP=1 <<'SQL'
create role anon;
create role authenticated;
create schema auth;
create schema storage;
create table auth.users(id uuid primary key, raw_user_meta_data jsonb);
create function auth.uid() returns uuid language sql stable as $$select current_setting('request.jwt.claim.sub',true)::uuid$$;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(bucket_id text,name text,primary key(bucket_id,name));
alter table storage.objects enable row level security;
grant usage on schema auth,storage to anon,authenticated;
grant select,insert,update,delete on storage.objects to anon,authenticated;
create function storage.foldername(text) returns text[] language sql immutable as $$select (string_to_array($1,'/'))[1:array_length(string_to_array($1,'/'),1)-1]$$;
SQL
for file in supabase/migrations/*.sql supabase/tests/*.sql; do
  echo "$file"
  psql -Xq -h "$d" -d postgres -v ON_ERROR_STOP=1 -f "$file"
done
