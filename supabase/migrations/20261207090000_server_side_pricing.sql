-- Namaste Tripathi — the database decides prices and statuses
--
-- Until now a signed-in client could send any total or fare, mark its own
-- order delivered, and create a provider job in someone else's name. These
-- triggers and policy changes take those decisions away from the app.
--
-- The triggers act only on requests made as a signed-in user. The dashboard
-- and service-role jobs (auth.uid() is null) are left alone.

-- ------------------------------------------------------------------- orders

-- Rebuilds the bill from the menu. Only item ids and quantities are taken
-- from the client. The arithmetic mirrors CartState in the app: a ₹50
-- delivery fee, 9% tax rounded to the rupee, and the coupon rules.
create or replace function public.price_order()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  shop        public.restaurants%rowtype;
  item        public.menu_items%rowtype;
  coupon      public.coupons%rowtype;
  line        jsonb;
  qty         integer;
  new_lines   jsonb := '[]'::jsonb;
  sub         numeric := 0;
  fee         numeric := 50;
  off         numeric := 0;
begin
  if auth.uid() is null then
    return new;
  end if;

  select * into shop from public.restaurants where id = new.restaurant_id;
  if not found then
    raise exception 'Unknown restaurant' using errcode = 'check_violation';
  end if;

  if jsonb_typeof(new.lines) is distinct from 'array'
     or jsonb_array_length(new.lines) = 0 then
    raise exception 'An order needs at least one item'
      using errcode = 'check_violation';
  end if;

  for line in select * from jsonb_array_elements(new.lines) loop
    select * into item from public.menu_items
      where id = line ->> 'item_id' and restaurant_id = shop.id;
    if not found then
      raise exception 'Item % is not on this menu', line ->> 'item_id'
        using errcode = 'check_violation';
    end if;

    qty := (line ->> 'quantity')::integer;
    if qty is null or qty < 1 or qty > 50 then
      raise exception 'Quantity must be between 1 and 50'
        using errcode = 'check_violation';
    end if;

    sub := sub + item.price * qty;
    new_lines := new_lines || jsonb_build_object(
      'item_id', item.id, 'name', item.name,
      'quantity', qty, 'price', item.price);
  end loop;

  -- An unknown code earns nothing rather than failing the order.
  select * into coupon from public.coupons where code = new.coupon_code;
  if found and sub >= coupon.min_order then
    off := case when coupon.percent > 0
                then sub * coupon.percent / 100
                else coupon.flat end;
    if coupon.code = 'FREEDEL' then
      fee := 0;
    end if;
  else
    new.coupon_code := null;
  end if;

  new.user_id         := auth.uid();
  new.restaurant_name := shop.name;
  new.image           := shop.image;
  new.lines           := new_lines;
  new.subtotal        := sub;
  new.delivery_fee    := fee;
  new.taxes           := round(sub * 0.09);
  new.discount        := off;
  new.total           := greatest(sub + fee + round(sub * 0.09) - off, 0);
  new.status          := 'placed';
  new.created_at      := now();
  return new;
end;
$$;

drop trigger if exists orders_price on public.orders;
create trigger orders_price
  before insert on public.orders
  for each row execute function public.price_order();

-- A placed order is a record. Status changes come from the server side.
drop policy if exists orders_update_own on public.orders;

-- -------------------------------------------------------------------- rides

-- The fare comes from the rate table: ₹15 flag-down (RideOption.baseFare)
-- plus the per-km price. The distance is still the client's estimate, so it
-- is only bounds-checked until a routing service can supply it.
create or replace function public.price_ride()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  option public.ride_options%rowtype;
begin
  if auth.uid() is null then
    return new;
  end if;

  select * into option from public.ride_options where id = new.option_id;
  if not found then
    raise exception 'Unknown ride type' using errcode = 'check_violation';
  end if;

  if new.distance_km is null
     or new.distance_km <= 0 or new.distance_km > 100 then
    raise exception 'Distance must be between 0 and 100 km'
      using errcode = 'check_violation';
  end if;

  new.user_id    := auth.uid();
  new.ride_type  := option.title;
  new.eta        := option.eta;
  new.fare       := round(option.price_per_km * new.distance_km) + 15;
  new.status     := 'searching';
  new.created_at := now();
  return new;
end;
$$;

drop trigger if exists rides_price on public.rides;
create trigger rides_price
  before insert on public.rides
  for each row execute function public.price_ride();

drop policy if exists rides_update_own on public.rides;

-- ------------------------------------------------------------ provider jobs

-- A provider may log their own jobs, but not attach a customer account to
-- them. A customer may only raise a job in their own name, with someone else.
drop policy if exists "customer raises job" on public.provider_jobs;
create policy "customer raises job" on public.provider_jobs
  for insert to authenticated
  with check (
    (customer_id = (select auth.uid())
       and provider_id <> (select auth.uid())
       and status = 'requested')
    or (provider_id = (select auth.uid()) and customer_id is null)
  );

-- Security definer: a customer cannot read the provider's service list, but
-- the price of their request has to come from it.
create or replace function public.guard_provider_job()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  listed numeric;
begin
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.customer_id = auth.uid() and new.provider_id <> auth.uid() then
      select price into listed from public.provider_services
        where provider_id = new.provider_id
          and name = new.service and active
        order by created_at limit 1;
      if not found then
        raise exception 'This provider does not offer that service'
          using errcode = 'check_violation';
      end if;
      new.amount := listed;
      new.completed_at := null;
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

drop trigger if exists provider_jobs_guard on public.provider_jobs;
create trigger provider_jobs_guard
  before insert or update on public.provider_jobs
  for each row execute function public.guard_provider_job();

-- --------------------------------------------------------- function access

-- Trigger functions are never meant to be called over the API. This also
-- clears the advisor warning on the older sign-up function.
revoke execute on function public.guard_provider_job() from public, anon, authenticated;
revoke execute on function public.handle_new_user()    from public, anon, authenticated;
