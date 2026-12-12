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

-- --------------------------------------------------------------- requests

-- As before, plus: a customer can only ask an online provider for a service
-- they list, at a time that has not passed, with at most five requests
-- waiting. The customer's name comes from their profile, not the request.
create or replace function public.guard_provider_job()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  listed numeric;
  who    text;
begin
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.customer_id = auth.uid() and new.provider_id <> auth.uid() then
      if new.scheduled_for < now() then
        raise exception 'Pick a time that has not passed'
          using errcode = 'check_violation';
      end if;
      if (select count(*) from public.provider_jobs
            where customer_id = auth.uid()
              and status = 'requested') >= 5 then
        raise exception 'You already have five requests waiting'
          using errcode = 'check_violation';
      end if;

      select s.price into listed from public.provider_services s
        where s.provider_id = new.provider_id
          and s.name = new.service and s.active
          and exists (select 1 from public.provider_businesses b
                        where b.user_id = s.provider_id and b.available)
        order by s.created_at limit 1;
      if not found then
        raise exception 'This provider does not offer that service'
          using errcode = 'check_violation';
      end if;
      new.amount := listed;
      new.completed_at := null;

      select full_name into who from public.profiles where id = auth.uid();
      new.customer_name := coalesce(
        nullif(trim(who), ''), nullif(trim(new.customer_name), ''), 'Customer');
    end if;
    return new;
  end if;

  -- Who the job is for, and between whom, never changes.
  if new.provider_id is distinct from old.provider_id
     or (new.customer_id is distinct from old.customer_id
         -- Account deletion clears the customer; allow only that.
         and new.customer_id is not null) then
    raise exception 'A job cannot be reassigned'
      using errcode = 'check_violation';
  end if;

  -- What a customer asked for, and its price, are fixed.
  if old.customer_id is not null
     and (new.amount is distinct from old.amount
          or new.service is distinct from old.service) then
    raise exception 'A customer request cannot be rewritten'
      using errcode = 'check_violation';
  end if;

  if new.status is distinct from old.status then
    if not (
      (old.status = 'requested' and new.status in ('accepted', 'declined'))
      or (old.status = 'accepted' and new.status = 'in_progress')
      or (old.status = 'in_progress' and new.status = 'completed')
    ) then
      raise exception 'A job cannot go from % to %', old.status, new.status
        using errcode = 'check_violation';
    end if;
    -- Earnings are counted from this, so the server stamps it.
    if new.status = 'completed' then
      new.completed_at := now();
    end if;
  elsif new.completed_at is distinct from old.completed_at then
    raise exception 'The completion time cannot be edited'
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

revoke execute on function public.guard_provider_job() from public, anon, authenticated;
