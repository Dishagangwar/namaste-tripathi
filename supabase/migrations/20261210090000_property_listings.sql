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

-- The app supplies the facts; the database decides everything else.
create or replace function public.prepare_listing()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;

  if (select count(*) from public.properties
        where owner_id = auth.uid()) >= 10 then
    raise exception 'You can have at most 10 listings'
      using errcode = 'check_violation';
  end if;

  new.name        := trim(new.name);
  new.location    := trim(new.location);
  new.description := trim(new.description);

  if length(new.name) not between 3 and 100
     or length(new.location) not between 3 and 200
     or length(new.description) > 2000 then
    raise exception 'Check the title, location and description'
      using errcode = 'check_violation';
  end if;

  if new.beds not between 0 and 20 or new.baths not between 0 and 20
     or new.area not between 1 and 1000000 then
    raise exception 'Check the rooms and area'
      using errcode = 'check_violation';
  end if;

  if (new.for_rent and new.monthly_rent <= 0)
     or (not new.for_rent and new.price <= 0) then
    raise exception 'A listing needs a price'
      using errcode = 'check_violation';
  end if;

  if cardinality(new.gallery) not between 1 and 6
     or exists (select 1 from unnest(new.gallery) as g
                  where g is null or g not like 'https://%') then
    raise exception 'A listing needs one to six photos'
      using errcode = 'check_violation';
  end if;

  new.id            := gen_random_uuid()::text;
  new.owner_id      := auth.uid();
  new.published     := true;
  new.created_at    := now();
  new.image         := new.gallery[1];
  new.configuration := '';
  new.price         := case when new.for_rent then 0 else new.price end;
  new.monthly_rent  := case when new.for_rent then new.monthly_rent else 0 end;
  new.tags          := array[
    case when new.for_rent then 'For Rent' else 'For Sale' end, 'New', 'All'];
  -- Newest first, ahead of anything curated.
  new.sort_order    := -(extract(epoch from now())::bigint / 60);
  return new;
end;
$$;

drop trigger if exists properties_prepare on public.properties;
create trigger properties_prepare
  before insert on public.properties
  for each row execute function public.prepare_listing();

-- ------------------------------------------------------------ owner contact

-- Kept apart from the catalogue, which anyone can read without signing in.
create table if not exists public.property_contacts (
  property_id text primary key
                references public.properties (id) on delete cascade,
  phone       text not null check (phone ~ '^\+?[0-9][0-9 -]{6,17}$')
);

alter table public.property_contacts enable row level security;
revoke all on public.property_contacts from anon;

drop policy if exists "signed-in users read contacts" on public.property_contacts;
create policy "signed-in users read contacts" on public.property_contacts
  for select to authenticated
  using (exists (select 1 from public.properties p
                   where p.id = property_id));

drop policy if exists "owner adds contact" on public.property_contacts;
create policy "owner adds contact" on public.property_contacts
  for insert to authenticated
  with check (exists (select 1 from public.properties p
                        where p.id = property_id
                          and p.owner_id = (select auth.uid())));

-- ------------------------------------------------------------------- photos

-- Public to view; each user writes only inside a folder named after them.
insert into storage.buckets
  (id, name, public, file_size_limit, allowed_mime_types)
values
  ('property-photos', 'property-photos', true, 5242880,
   array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "owner uploads photos" on storage.objects;
create policy "owner uploads photos" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'property-photos'
              and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "owner sees own photos" on storage.objects;
create policy "owner sees own photos" on storage.objects
  for select to authenticated
  using (bucket_id = 'property-photos'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "owner removes photos" on storage.objects;
create policy "owner removes photos" on storage.objects
  for delete to authenticated
  using (bucket_id = 'property-photos'
         and (storage.foldername(name))[1] = (select auth.uid())::text);
