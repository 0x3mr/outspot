-- Nullable for earlier clients. Only the author can submit a request key.
-- Server-generated ids, ownership policies and update grants stay unchanged.
alter table public.spots
  add column request_key text check (length(request_key) between 1 and 80),
  add unique (author_id, request_key);
alter table public.comments
  add column request_key text check (length(request_key) between 1 and 80),
  add unique (author_id, request_key);
grant insert (request_key) on public.spots, public.comments to authenticated;
