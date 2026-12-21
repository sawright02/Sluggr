-- What a card typically lists for on eBay, one row per grade per day it was
-- looked up. Asking prices, not sales: those belong in price_points. Only the
-- ebay-listings function writes them.
create table public.asking_prices (
  card_id uuid not null references public.cards (id) on delete cascade,
  grade public.grade_key not null,
  date date not null, -- UTC
  price_cents integer not null check (price_cents >= 0), -- median, US cents
  listings integer not null check (listings > 0), -- how many it is based on
  primary key (card_id, grade, date)
);

alter table public.asking_prices enable row level security;
grant select on public.asking_prices to anon, authenticated;
grant all on public.asking_prices to service_role;

create policy "Anyone reads asking prices" on public.asking_prices
  for select to anon, authenticated using (true);
