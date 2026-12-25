begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000c1', 'count-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Count staff', 'staff', 'count-staff@example.com', true, '00000000-0000-0000-0000-0000000000c1');
insert into people (name, kind, email, is_staff) values ('Other staff', 'staff', 'count-other@example.com', true);
insert into places (name, kind, tier, code, count_every) values ('Count shelf', 'storage', 'fast', 'CNT1', 30);
insert into places (name, kind, tier, code) values ('Count shelf two', 'storage', 'fast', 'CNT2');
insert into items (name, kind) values ('Count cable', 'consumable'), ('Count camera', 'portable');
insert into assets (item_id, tag, condition)
  select id, t, c from items, (values ('CNT-A', 'ok'), ('CNT-B', 'broken'), ('CNT-C', 'ok'), ('CNT-D', 'ok')) v(t, c)
  where name = 'Count camera';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);

insert into movements (kind, item_id, qty, to_place, by_staff)
  select 'receive', i.id, 10, p.id, (select id from people where name = 'Other staff')
  from items i, places p where i.name = 'Count cable' and p.code = 'CNT1';
select is((select pe.name from movements m join people pe on pe.id = m.by_staff
           join items i on i.id = m.item_id where i.name = 'Count cable'),
          'Count staff', 'the database sets who made a movement, whatever the office sends');

insert into movements (kind, item_id, qty, to_place, asset_id)
  select 'receive', a.item_id, 1, p.id, a.id from assets a, places p
  where a.tag in ('CNT-A', 'CNT-B', 'CNT-C') and p.code = 'CNT1';
insert into movements (kind, item_id, qty, to_place, asset_id)
  select 'receive', a.item_id, 1, p.id, a.id from assets a, places p where a.tag = 'CNT-D' and p.code = 'CNT2';

create temp table result as
  select count_place((select id from places where code = 'CNT1'),
                     jsonb_build_object((select id::text from items where name = 'Count cable'), 8,
                                        (select id::text from items where name = 'Count camera'), 0),
                     (select array_agg(id) from assets where tag in ('CNT-A', 'CNT-B', 'CNT-D'))) as r;

select is((select (r ->> 'adjusted')::int from result), 1, 'one item differed, the camera count of 0 untagged is right');
select is((select qty from stock s join items i on i.id = s.item_id join places p on p.id = s.place_id
           where i.name = 'Count cable' and p.code = 'CNT1'), 8::numeric, 'the stock is what was counted');
select is((select note from movements where kind = 'adjust' and qty = -2), 'stocktake', 'as an adjust row');
select is((select jsonb_array_length(r -> 'found') from result), 2, 'two tagged units found');
select is((select condition from assets where tag = 'CNT-B'), 'broken', 'a found unit keeps its condition');
select isnt((select seen_at from assets where tag = 'CNT-B'), null, 'and gets its seen date');
select is((select condition from assets where tag = 'CNT-C'), 'missing', 'a unit not seen is missing');
select is((select r -> 'unexpected' from result), (select jsonb_build_array(id) from assets where tag = 'CNT-D'),
          'a unit from another shelf is reported as unexpected');
select is((select p.code from asset_place ap join assets a on a.id = ap.asset_id join places p on p.id = ap.place_id
           where a.tag = 'CNT-D'), 'CNT2', 'and is not moved');
select is((select (r ->> 'next_count')::date from result), (now() + interval '30 days')::date, 'the next count is 30 days on');

  select count_place((select id from places where code = 'CNT1'), '{}', (select array_agg(id) from assets where tag = 'CNT-C'));
select is((select condition from assets where tag = 'CNT-C'), 'ok', 'a missing unit seen again is ok');
select throws_like($$ select count_place((select id from places where code = 'CNT1'), '{"1": -3}') $$, '%0 or more%',
                   'a negative count is refused');

reset role;
set local role anon;
select throws_ok($$ select count_place(1) $$, '42501', null, 'the public cannot count');
reset role;

select * from finish();
rollback;
