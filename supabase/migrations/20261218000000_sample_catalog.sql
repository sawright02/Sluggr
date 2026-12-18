-- Sample cards, so collections work before the real catalog arrives. Ids
-- match lib/data/sample_cards.dart. Remove once a real catalog is loaded.

insert into public.card_sets (id, sport_id, name)
select v.id, s.id, v.name
from public.sports s
cross join (values
  ('5e700000-0000-4000-8000-000000000001'::uuid, 'Topps'),
  ('5e700000-0000-4000-8000-000000000002'::uuid, 'Topps Update'),
  ('5e700000-0000-4000-8000-000000000003'::uuid, 'Upper Deck'),
  ('5e700000-0000-4000-8000-000000000004'::uuid, 'SP')
) as v (id, name)
where s.name = 'Baseball';

insert into public.cards (id, set_id, player, year, number, variant) values
  ('ca4d0000-0000-4000-8000-000000000001',
   '5e700000-0000-4000-8000-000000000002', 'Mike Trout', 2011, 'US175', null),
  ('ca4d0000-0000-4000-8000-000000000002',
   '5e700000-0000-4000-8000-000000000002', 'Mike Trout', 2011, 'US175', 'Gold'),
  ('ca4d0000-0000-4000-8000-000000000003',
   '5e700000-0000-4000-8000-000000000002', 'Ronald Acuña Jr.', 2018, 'US250',
   null),
  ('ca4d0000-0000-4000-8000-000000000004',
   '5e700000-0000-4000-8000-000000000003', 'Ken Griffey Jr.', 1989, '1', null),
  ('ca4d0000-0000-4000-8000-000000000005',
   '5e700000-0000-4000-8000-000000000004', 'Derek Jeter', 1993, '279', null),
  ('ca4d0000-0000-4000-8000-000000000006',
   '5e700000-0000-4000-8000-000000000001', 'Mickey Mantle', 1952, '311', null);
