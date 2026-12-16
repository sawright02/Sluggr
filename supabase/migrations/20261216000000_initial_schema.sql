-- Grade keys: 'raw', or grader and score such as 'psa-10' or 'bgs-9.5'.
-- Keep in step with lib/models/grade.dart.
create domain public.grade_key as text
  check (
    value ~ '^(raw|(psa|bgs|sgc|cgc)-(10|[1-9](\.5)?))$'
    and value <> 'psa-9.5'
  );

-- Catalog ---------------------------------------------------------------

create table public.sports (
  id uuid primary key default gen_random_uuid(),
  name text not null unique
);

create table public.card_sets (
  id uuid primary key default gen_random_uuid(),
  sport_id uuid not null references public.sports (id),
  name text not null,
  unique (sport_id, name)
);

create table public.cards (
  id uuid primary key default gen_random_uuid(),
  set_id uuid not null references public.card_sets (id),
  player text not null,
  year integer not null,
  number text not null,
  variant text, -- null for the base card
  unique nulls not distinct (set_id, year, number, player, variant)
);

create table public.price_points (
  id uuid primary key default gen_random_uuid(),
  card_id uuid not null references public.cards (id),
  source text not null,
  grade public.grade_key not null,
  price_cents integer not null check (price_cents >= 0), -- US cents
  date date not null
);

create index on public.price_points (card_id, grade, date desc);

-- User data -------------------------------------------------------------

create table public.collections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null
);

create index on public.collections (user_id);

create table public.collection_items (
  id uuid primary key default gen_random_uuid(),
  collection_id uuid not null
    references public.collections (id) on delete cascade,
  card_id uuid not null references public.cards (id),
  grade public.grade_key not null,
  quantity integer not null default 1 check (quantity > 0),
  unique (collection_id, card_id, grade)
);

create index on public.collection_items (card_id);

-- Access ----------------------------------------------------------------
-- Signed-in users read the catalog and manage their own collections. Only
-- the service role (edge functions) writes the catalog and prices.

alter table public.sports enable row level security;
alter table public.card_sets enable row level security;
alter table public.cards enable row level security;
alter table public.price_points enable row level security;
alter table public.collections enable row level security;
alter table public.collection_items enable row level security;

grant select on public.sports, public.card_sets, public.cards,
  public.price_points to authenticated;
grant select, insert, update, delete on public.collections,
  public.collection_items to authenticated;
grant all on public.sports, public.card_sets, public.cards,
  public.price_points, public.collections, public.collection_items
  to service_role;

create policy "Signed-in users read sports" on public.sports
  for select to authenticated using (true);
create policy "Signed-in users read card sets" on public.card_sets
  for select to authenticated using (true);
create policy "Signed-in users read cards" on public.cards
  for select to authenticated using (true);
create policy "Signed-in users read price points" on public.price_points
  for select to authenticated using (true);

create policy "Users manage their own collections" on public.collections
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "Users manage items in their own collections"
  on public.collection_items
  for all to authenticated
  using (
    exists (
      select 1 from public.collections c
      where c.id = collection_id and c.user_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.collections c
      where c.id = collection_id and c.user_id = (select auth.uid())
    )
  );

-- Seed ------------------------------------------------------------------

insert into public.sports (name) values ('Baseball');
