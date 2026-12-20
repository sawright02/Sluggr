-- The catalog grows from eBay searches (see supabase/functions/card-search).

-- Each query searched, and the cards it found, best first, so searching it
-- again soon doesn't call eBay. Only the card-search function reads or
-- writes it.
create table public.catalog_searches (
  query text primary key, -- lowercase, without accents or punctuation
  card_ids uuid[] not null,
  searched_at timestamptz not null default now()
);

alter table public.catalog_searches enable row level security;
grant all on public.catalog_searches to service_role;

-- Anyone may read the catalog, so card pages work before signing in.
-- Searching, which calls eBay, still needs an account.
grant select on public.sports, public.card_sets, public.cards to anon;

create policy "Anyone reads sports" on public.sports
  for select to anon using (true);
create policy "Anyone reads card sets" on public.card_sets
  for select to anon using (true);
create policy "Anyone reads cards" on public.cards
  for select to anon using (true);
