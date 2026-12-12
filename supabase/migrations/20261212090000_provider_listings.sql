-- Namaste Tripathi — real service providers for customers to find
--
-- Providers who set up a business profile and list their services in the app
-- now appear in the customer's Service Providers list, and customers can
-- send them a request. The provider sees it in their Jobs screen.

-- The seeded professionals are not real people. They are hidden rather than
-- deleted; `set published = true` brings them back.
alter table public.service_providers
  add column if not exists published boolean not null default true;
update public.service_providers set published = false;

drop policy if exists service_providers_read_all on public.service_providers;
create policy service_providers_read_all on public.service_providers
  for select to anon, authenticated using (published);

-- ------------------------------------------------------------------ listing

-- A business is listed once it is online and has a name. Its phone number is
-- not part of the profile, so nothing private is exposed here.
grant select on public.provider_businesses to anon;
grant select on public.provider_services   to anon;

drop policy if exists "anyone reads listed businesses" on public.provider_businesses;
create policy "anyone reads listed businesses" on public.provider_businesses
  for select to anon, authenticated
  using (available and length(trim(business_name)) > 0);

drop policy if exists "anyone reads listed services" on public.provider_services;
create policy "anyone reads listed services" on public.provider_services
  for select to anon, authenticated
  using (active and exists (
    select 1 from public.provider_businesses b
    where b.user_id = provider_id
      and b.available and length(trim(b.business_name)) > 0));
