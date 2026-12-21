-- A photo of each card from one of its eBay listings. Only the link is kept;
-- Edge Functions set it, and replace it once the listing is gone.
alter table public.cards add column image_url text;

-- As in the daily_prices migration, but also returns cards with no photo yet,
-- after those in collections.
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
  select d.id, d.player, d.year, d.number, d.variant, d.set_name
  from (
    select c.id, c.player, c.year, c.number, c.variant, s.name as set_name,
      c.image_url is null as no_photo,
      exists (
        select 1 from public.collection_items i where i.card_id = c.id
      ) and not exists (
        select 1 from public.asking_prices p
        where p.card_id = c.id and p.date = (now() at time zone 'utc')::date
      ) as no_price
    from public.cards c
    join public.card_sets s on s.id = c.set_id
  ) d
  where d.no_price or d.no_photo
  order by d.no_price desc, random()
  limit max_cards;
$$;
