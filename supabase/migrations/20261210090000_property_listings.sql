-- Namaste Tripathi — property listings posted by their owners
--
-- `properties` stays the one catalogue, so search and favourites work for
-- owner listings too. A row with an `owner_id` was posted from the app.
--
-- Owners can post and delete. There is no editing, so a listing taken down
-- from the dashboard (published = false) cannot be switched back on by them.

alter table public.properties
  add column if not exists owner_id uuid
    references auth.users (id) on delete cascade,
  add column if not exists published boolean not null default true,
  add column if not exists created_at timestamptz not null default now();

create index if not exists properties_owner_id_idx
  on public.properties (owner_id);

-- The seeded sample entries are not real properties. They are hidden rather
-- than deleted; `set published = true` brings them back.
update public.properties set published = false where owner_id is null;

drop policy if exists properties_read_all on public.properties;
create policy properties_read_all on public.properties
  for select to anon, authenticated
  using (published or owner_id = (select auth.uid()));

drop policy if exists properties_insert_own on public.properties;
create policy properties_insert_own on public.properties
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists properties_delete_own on public.properties;
create policy properties_delete_own on public.properties
  for delete to authenticated
  using (owner_id = (select auth.uid()));
