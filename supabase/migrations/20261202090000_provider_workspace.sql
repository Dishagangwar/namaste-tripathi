-- Namaste Tripathi — the service-provider workspace
--
-- Until now the provider side of the app (business profile, the services a
-- provider sells, and the jobs customers send them) lived only in memory and
-- was re-seeded on every launch. These tables give it a home.
--
-- Everything here is per-user: a provider sees and edits only their own rows.
-- A customer can also see the jobs they themselves raised.

-- Keeps `updated_at` honest without every writer having to remember it.
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------- business

create table if not exists public.provider_businesses (
  user_id       uuid primary key default auth.uid()
                  references auth.users (id) on delete cascade,
  business_name text not null default '',
  category      text not null default '',
  about         text not null default '',
  area          text not null default '',
  -- The online/offline switch on the dashboard.
  available     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

drop trigger if exists provider_businesses_touch on public.provider_businesses;
create trigger provider_businesses_touch
  before update on public.provider_businesses
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------- services

create table if not exists public.provider_services (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  name        text not null check (length(trim(name)) > 0),
  price       numeric(10, 2) not null default 0 check (price >= 0),
  minutes     integer not null default 60 check (minutes > 0),
  active      boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists provider_services_provider_id_idx
  on public.provider_services (provider_id);

drop trigger if exists provider_services_touch on public.provider_services;
create trigger provider_services_touch
  before update on public.provider_services
  for each row execute function public.touch_updated_at();

-- -------------------------------------------------------------------- jobs

-- `status` mirrors `JobStatus` in the app. Earnings are counted from
-- `completed_at`, so it is set exactly when a job is marked complete.
create table if not exists public.provider_jobs (
  id            uuid primary key default gen_random_uuid(),
  provider_id   uuid not null references auth.users (id) on delete cascade,
  -- The customer who raised the job. Null for jobs the provider logged by
  -- hand; `customer_name` is kept either way so history survives account
  -- deletion.
  customer_id   uuid references auth.users (id) on delete set null,
  customer_name text not null default '',
  service       text not null default '',
  scheduled_for timestamptz not null,
  address       text not null default '',
  amount        numeric(10, 2) not null default 0 check (amount >= 0),
  notes         text not null default '',
  status        text not null default 'requested'
                  check (status in ('requested', 'accepted', 'in_progress',
                                    'completed', 'declined')),
  completed_at  timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  check (completed_at is null or status = 'completed')
);

create index if not exists provider_jobs_provider_status_idx
  on public.provider_jobs (provider_id, status, scheduled_for);
create index if not exists provider_jobs_customer_id_idx
  on public.provider_jobs (customer_id);

drop trigger if exists provider_jobs_touch on public.provider_jobs;
create trigger provider_jobs_touch
  before update on public.provider_jobs
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------- RLS

alter table public.provider_businesses enable row level security;
alter table public.provider_services   enable row level security;
alter table public.provider_jobs       enable row level security;

-- Signed-in users only; anonymous visitors get nothing.
revoke all on public.provider_businesses from anon;
revoke all on public.provider_services   from anon;
revoke all on public.provider_jobs       from anon;

drop policy if exists "provider reads own business" on public.provider_businesses;
create policy "provider reads own business" on public.provider_businesses
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "provider creates own business" on public.provider_businesses;
create policy "provider creates own business" on public.provider_businesses
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists "provider edits own business" on public.provider_businesses;
create policy "provider edits own business" on public.provider_businesses
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "provider reads own services" on public.provider_services;
create policy "provider reads own services" on public.provider_services
  for select to authenticated using (provider_id = (select auth.uid()));

drop policy if exists "provider adds own services" on public.provider_services;
create policy "provider adds own services" on public.provider_services
  for insert to authenticated with check (provider_id = (select auth.uid()));

drop policy if exists "provider edits own services" on public.provider_services;
create policy "provider edits own services" on public.provider_services
  for update to authenticated
  using (provider_id = (select auth.uid()))
  with check (provider_id = (select auth.uid()));

drop policy if exists "provider removes own services" on public.provider_services;
create policy "provider removes own services" on public.provider_services
  for delete to authenticated using (provider_id = (select auth.uid()));

-- Both sides of a job can read it.
drop policy if exists "job parties read" on public.provider_jobs;
create policy "job parties read" on public.provider_jobs
  for select to authenticated
  using (provider_id = (select auth.uid())
         or customer_id = (select auth.uid()));

-- A customer raises a job for a provider; a provider may log one by hand.
-- Either way the new job starts as a request or, for the provider's own
-- entry, whatever status they choose.
drop policy if exists "customer raises job" on public.provider_jobs;
create policy "customer raises job" on public.provider_jobs
  for insert to authenticated
  with check (
    (customer_id = (select auth.uid()) and status = 'requested')
    or provider_id = (select auth.uid())
  );

-- Only the provider moves a job along.
drop policy if exists "provider updates job" on public.provider_jobs;
create policy "provider updates job" on public.provider_jobs
  for update to authenticated
  using (provider_id = (select auth.uid()))
  with check (provider_id = (select auth.uid()));
