-- What a card typically sold for lately, one row per grade per day. Worked out
-- from The Card API's sales by the sold-prices function, which is the only
-- thing that writes them. The sales themselves are never kept. Deploy that
-- function first. For another Supabase project, change the address at the end.
create table public.sold_prices (
  card_id uuid not null references public.cards (id) on delete cascade,
  grade public.grade_key not null,
  date date not null, -- UTC, the day it was worked out
  price_cents integer not null check (price_cents >= 0), -- median, US cents
  sales integer not null check (sales > 0), -- how many it is based on
  since date not null, -- the oldest of those sales
  primary key (card_id, grade, date)
);

alter table public.sold_prices enable row level security;
grant select on public.sold_prices to anon, authenticated;
grant all on public.sold_prices to service_role;

create policy "Anyone reads sold prices" on public.sold_prices
  for select to anon, authenticated using (true);

-- Cards at the grades people own, with no sold price saved today (UTC). In
-- random order, so that if there are ever too many for one day, each still
-- gets its turn.
create or replace function public.cards_to_price_sold(max_cards integer)
returns table (
  id uuid,
  grade text,
  player text,
  year integer,
  number text,
  variant text,
  set_name text
)
language sql
volatile
security invoker
set search_path = ''
as $$
  select c.id, o.grade::text, c.player, c.year, c.number, c.variant, s.name
  from (
    select distinct i.card_id, i.grade from public.collection_items i
  ) o
  join public.cards c on c.id = o.card_id
  join public.card_sets s on s.id = c.set_id
  where not exists (
    select 1 from public.sold_prices p
    where p.card_id = o.card_id and p.grade = o.grade
      and p.date = (now() at time zone 'utc')::date
  )
  order by random()
  limit max_cards;
$$;

-- Only Edge Functions may call this.
revoke execute on function public.cards_to_price_sold(integer)
  from public, anon, authenticated;
grant execute on function public.cards_to_price_sold(integer) to service_role;

-- 10:37 UTC, after daily-prices. Uses the same password. Reusing the name
-- replaces the schedule.
select cron.schedule(
  'sold-prices',
  '37 10 * * *',
  $$
  select net.http_post(
    url := 'https://pjfhlewmqoceozzqnobl.supabase.co/functions/v1/sold-prices',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-job-password', (
        select decrypted_secret from vault.decrypted_secrets
        where name = 'daily_prices_password'
      )
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 150000
  );
  $$
);
