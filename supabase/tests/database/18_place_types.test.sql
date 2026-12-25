begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'cells-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Cells staff', 'staff', 'cells-staff@example.com', true, '00000000-0000-0000-0000-0000000000f1');
insert into places (name, kind, code) values ('Cell room', 'room', 'CR');
insert into places (name, kind, tier, code, parent_id, type)
  select 'Cell rack', 'storage', 'long', 'CR-R1', id, 'rack' from places where code = 'CR';
insert into items (name, kind) values ('Cell cable', 'consumable');

select col_is_null('places', 'type', 'a place may have no type yet');
select throws_ok($$ insert into places (name, kind, code, type) values ('Odd', 'room', 'ODD', 'drawer') $$, '23514', null,
                 'only the known types');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);

select is(add_cells('CR-R1', 3, 2), 6, 'three columns by two rows make six cells');
select is((select array_agg(code order by sort) from places where type = 'cell' and code like 'CR-R1-%'),
          array['CR-R1-A1', 'CR-R1-B1', 'CR-R1-C1', 'CR-R1-A2', 'CR-R1-B2', 'CR-R1-C2'],
          'letter = column, number = row, in reading order');
select is((select tier from places where code = 'CR-R1-B2'), 'long', 'a cell takes its parent''s tier');
select is((select name from places where code = 'CR-R1-B2'), 'Cell rack, cell B2', 'and a name of its own');
select is(add_cells('CR-R1', 3, 3), 3, 'asking again adds only the missing row');
select throws_like($$ select add_cells('NOPE', 1, 1) $$, '%No place has the code%', 'an unknown parent is refused');
select throws_like($$ select add_cells('CR-R1', 27, 1) $$, '%1 to 26 columns%', 'so is a grid that is too wide');

insert into movements (item_id, qty, to_place, kind)
  select i.id, 4, p.id, 'receive' from items i, places p where i.name = 'Cell cable' and p.code = 'CR-R1-B2';
select is((select qty from stock_under s join places p on p.id = s.place_id where p.code = 'CR-R1'), 4::numeric,
          'a rack shows what its cells hold');
select is((select qty from stock_under s join places p on p.id = s.place_id where p.code = 'CR'), 4::numeric,
          'and so does the room');

reset role;
set local role anon;
select throws_ok($$ select add_cells('CR-R1', 1, 1) $$, '42501', null, 'the public cannot add cells');
reset role;

select * from finish();
rollback;
