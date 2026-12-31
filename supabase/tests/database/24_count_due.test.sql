begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000d4', 'due-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Due staff', 'staff', 'due-staff@example.com', true, '00000000-0000-0000-0000-0000000000d4');
insert into people (name, kind, email) values ('Due borrower', 'student', 'due-borrower@example.com');
insert into places (name, kind, tier, code, count_every, counted_at) values
  ('Due late', 'storage', 'fast', 'DUE1', 30, now() - interval '40 days'),
  ('Due today', 'storage', 'fast', 'DUE2', 30, now() - interval '30 days'),
  ('Due later', 'storage', 'fast', 'DUE3', 30, now()),
  ('Due empty', 'storage', 'fast', 'DUE4', 30, now() - interval '40 days'),
  ('Due never', 'storage', 'fast', 'DUE5', 30, null),
  ('Due no plan', 'storage', 'fast', 'DUE6', null, null);
insert into places (name, kind, code) values ('Due room', 'room', 'DUER');
insert into items (name, kind) values ('Due cable', 'consumable'), ('Due camera', 'portable');
insert into assets (item_id, tag)
  select id, t from items, (values ('DUE-A'), ('DUE-B'), ('DUE-C')) v(t) where name = 'Due camera';
insert into activities (title, layer, kind, starts_at, ends_at)
  values ('Due kit', 'booking', 'equipment', now() - interval '3 days', now() - interval '2 days');
insert into movements (kind, item_id, qty, to_place)
  select 'receive', i.id, 5, p.id from items i, places p
  where i.name = 'Due cable' and p.code in ('DUE1', 'DUE2', 'DUE3', 'DUER');
insert into movements (kind, item_id, qty, to_place, asset_id)
  select 'receive', a.item_id, 1, p.id, a.id from assets a, places p where a.tag in ('DUE-A', 'DUE-B') and p.code = 'DUE2';
insert into movements (kind, item_id, qty, from_place, person_id, activity_id, asset_id)
  select 'issue', a.item_id, 1, p.id, pe.id, k.id, a.id from assets a, places p, people pe, activities k
  where a.tag = 'DUE-B' and p.code = 'DUE2' and pe.email = 'due-borrower@example.com' and k.title = 'Due kit';
update places set structural = true where code = 'DUER';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d4","role":"authenticated"}', true);

select is((select array_agg(code order by code) from places_due where code like 'DUE%'), array['DUE1', 'DUE2', 'DUE5'],
          'due: late, today and never counted; not later, not empty, not without a plan');
select is((select days_late from places_due where code = 'DUE1'), 10, 'ten days late');
select is((select days_late from places_due where code = 'DUE2'), 0, 'due today');
select is((select due_on from places_due where code = 'DUE5'), null, 'a place never counted has no date');

-- a structural place takes no stock
select throws_like($$ insert into movements (kind, item_id, qty, to_place)
    select 'receive', i.id, 1, p.id from items i, places p where i.name = 'Due cable' and p.code = 'DUER' $$,
  '%takes no stock%', 'nothing is added to a structural place');
select lives_ok($$ insert into movements (kind, item_id, qty, from_place, to_place)
    select 'move', i.id, 1, a.id, b.id from items i, places a, places b
    where i.name = 'Due cable' and a.code = 'DUER' and b.code = 'DUE1' $$, 'what is there can be moved out');
select lives_ok($$ insert into movements (kind, item_id, qty, to_place)
    select 'adjust', i.id, -1, p.id from items i, places p where i.name = 'Due cable' and p.code = 'DUER' $$,
  'or corrected downwards');
select throws_like($$ insert into movements (kind, item_id, qty, to_place)
    select 'adjust', i.id, 1, p.id from items i, places p where i.name = 'Due cable' and p.code = 'DUER' $$,
  '%takes no stock%', 'but not upwards');

-- DUE-A is recorded on DUE2, DUE-B is with a person, DUE-C was never recorded anywhere; all are seen on DUE1
create temp table kept as
  select count_place((select id from places where code = 'DUE1'), '{}',
                     (select array_agg(id) from assets where tag like 'DUE-%')) as r;
select is((select jsonb_array_length(r -> 'unexpected') from kept), 3, 'without p_move they are only reported');
select is((select jsonb_array_length(r -> 'moved') from kept), 0, 'and nothing is moved');

create temp table result as
  select count_place((select id from places where code = 'DUE1'),
                     jsonb_build_object((select id::text from items where name = 'Due cable'), 6),
                     (select array_agg(id) from assets where tag like 'DUE-%'), true) as r;
select is((select jsonb_array_length(r -> 'moved') from result), 2, 'two units are moved here');
select is((select r -> 'unexpected' from result), (select jsonb_build_array(id) from assets where tag = 'DUE-C'),
          'one recorded nowhere stays unexpected');
select is((select count(*)::int from asset_place ap join places p on p.id = ap.place_id where p.code = 'DUE1'), 2,
          'both are recorded here');
select is((select m.kind from movements m join assets a on a.id = m.asset_id where a.tag = 'DUE-A'
           order by m.id desc limit 1), 'move', 'from a shelf it is a move');
select is((select m.kind || ' ' || k.title from movements m join assets a on a.id = m.asset_id
           join activities k on k.id = m.activity_id where a.tag = 'DUE-B' order by m.id desc limit 1),
          'return Due kit', 'from a person it is a return on that booking');
select is((select qty from stock s join items i on i.id = s.item_id join places p on p.id = s.place_id
           where i.name = 'Due cable' and p.code = 'DUE1'), 6::numeric, 'the untagged count is not disturbed');
select is((select count(*)::int from places_due where code = 'DUE1'), 0, 'a counted place is no longer due');

-- restore.py writes with the service key
reset role;
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
select lives_ok($$ insert into movements (kind, item_id, qty, to_place)
    select 'receive', i.id, 1, p.id from items i, places p where i.name = 'Due cable' and p.code = 'DUER' $$,
  'a restore can replay old movements');

set local role anon;
select ok(not has_table_privilege('anon', 'places_due', 'select'), 'the public cannot read the list');
select throws_ok($$ select count_place(1, '{}', '{}', true) $$, '42501', null, 'nor count');
reset role;

select * from finish();
rollback;
