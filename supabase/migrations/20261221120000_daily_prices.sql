-- Calls the daily-prices function once a day, to save asking prices for the
-- cards in people's collections. Deploy that function first. For another
-- Supabase project, change the address at the end.

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- A random password shared by the schedule and the function. It is made here
-- and stays in the database's vault.
do $$
begin
  if not exists (
    select 1 from vault.secrets where name = 'daily_prices_password'
  ) then
    perform vault.create_secret(
      replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
      'daily_prices_password'
    );
  end if;
end;
$$;

create or replace function public.is_job_password(attempt text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from vault.decrypted_secrets
    where name = 'daily_prices_password' and decrypted_secret = attempt
  );
$$;

-- Cards in any collection with no price saved today (UTC). In random order, so
-- that if there are ever too many for one day, each still gets its turn.
create or replace function public.cards_to_price(max_cards integer)
returns table (
  id uuid,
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
  select c.id, c.player, c.year, c.number, c.variant, s.name
  from public.cards c
  join public.card_sets s on s.id = c.set_id
  where exists (
    select 1 from public.collection_items i where i.card_id = c.id
  )
  and not exists (
    select 1 from public.asking_prices p
    where p.card_id = c.id and p.date = (now() at time zone 'utc')::date
  )
  order by random()
  limit max_cards;
$$;

-- Only Edge Functions may call these.
revoke execute on function public.is_job_password(text)
  from public, anon, authenticated;
revoke execute on function public.cards_to_price(integer)
  from public, anon, authenticated;
grant execute on function public.is_job_password(text) to service_role;
grant execute on function public.cards_to_price(integer) to service_role;

-- 10:17 UTC: early morning in the US. Reusing the name replaces the schedule.
select cron.schedule(
  'daily-prices',
  '17 10 * * *',
  $$
  select net.http_post(
    url := 'https://pjfhlewmqoceozzqnobl.supabase.co/functions/v1/daily-prices',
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
