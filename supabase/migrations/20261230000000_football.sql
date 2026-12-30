-- The catalog's second sport. Run before deploying the card-search function
-- that saves football cards.
insert into public.sports (name) values ('Football')
on conflict (name) do nothing;
