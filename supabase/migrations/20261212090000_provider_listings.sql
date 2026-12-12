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
