begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'hist-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Hist staff', 'staff', 'hist-staff@example.com', true, '00000000-0000-0000-0000-0000000000f1');
insert into people (name, kind, email) values ('Hist borrower', 'student', 'hist-borrower@example.com');
insert into places (name, kind, tier, code) values ('Hist shelf', 'storage', 'fast', 'HIST1');
insert into items (name, kind) values ('Hist tripod', 'portable');
insert into assets (item_id, tag) select id, 'HIST-1' from items where name = 'Hist tripod';
insert into movements (item_id, qty, to_place, kind, asset_id)
  select i.id, 1, p.id, 'receive', a.id from items i join assets a on a.item_id = i.id, places p where i.name = 'Hist tripod' and p.code = 'HIST1';
insert into movements (item_id, qty, to_place, kind)
  select i.id, 10, p.id, 'receive' from items i, places p where i.name = 'Hist tripod' and p.code = 'HIST1';
-- three out on the 1st, two more on the 3rd; three back on the 5th
insert into movements (item_id, qty, from_place, person_id, kind, at, course)
  select i.id, v.qty, p.id, pe.id, 'issue', v.at::timestamptz, v.course
  from (values (3, '2026-11-01 10:00+00', 'Course A'), (2, '2026-11-03 10:00+00', null)) v(qty, at, course), items i, places p, people pe
  where i.name = 'Hist tripod' and p.code = 'HIST1' and pe.name = 'Hist borrower';
insert into movements (item_id, qty, to_place, person_id, kind, at)
  select i.id, 3, p.id, pe.id, 'return', '2026-11-05 10:00+00' from items i, places p, people pe
  where i.name = 'Hist tripod' and p.code = 'HIST1' and pe.name = 'Hist borrower';
-- the tagged one out twice, back once
insert into movements (item_id, asset_id, qty, from_place, person_id, kind, at)
  select i.id, a.id, 1, p.id, pe.id, 'issue', '2026-11-02 10:00+00' from items i join assets a on a.item_id = i.id, places p, people pe
  where a.tag = 'HIST-1' and p.code = 'HIST1' and pe.name = 'Hist borrower';
insert into movements (item_id, asset_id, qty, to_place, person_id, kind, at)
  select i.id, a.id, 1, p.id, pe.id, 'return', '2026-11-04 10:00+00' from items i join assets a on a.item_id = i.id, places p, people pe
  where a.tag = 'HIST-1' and p.code = 'HIST1' and pe.name = 'Hist borrower';
insert into movements (item_id, asset_id, qty, from_place, person_id, kind, at)
  select i.id, a.id, 1, p.id, pe.id, 'issue', '2026-11-06 10:00+00' from items i join assets a on a.item_id = i.id, places p, people pe
  where a.tag = 'HIST-1' and p.code = 'HIST1' and pe.name = 'Hist borrower';
insert into archive_sheets (sha256, file_name, status) values ('hist-1', 'h1.jpg', 'reviewed'), ('hist-2', 'h2.jpg', 'extracted');
insert into archive_loans (sheet_id, item_id, item_text, qty, out_on, back_on)
  select s.id, i.id, 'tripe', 1, '2019-03-01', '2019-03-08' from archive_sheets s, items i where s.sha256 in ('hist-1', 'hist-2') and i.name = 'Hist tripod';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
select is((select array_agg(back_on order by out_on) from loan_history h join items i on i.id = h.item_id
           where i.name = 'Hist tripod' and source = 'live' and asset_id is null), array['2026-11-05', null]::date[], 'first out is first back, the rest is still out');
select is((select array_agg(back_on order by out_on) from loan_history h join assets a on a.id = h.asset_id where a.tag = 'HIST-1'),
          array['2026-11-04', null]::date[], 'a tagged unit by its own returns');
select is((select course from loan_history where course = 'Course A'), 'Course A', 'with the course');
select is((select count(*)::int from loan_history h join places p on p.id = h.place_id where p.code = 'HIST1'), 4, 'by the place it left');
select is((select count(*)::int from loan_history where item_text = 'tripe'), 1, 'paper loans, only from checked sheets');
select is((select back_on from loan_history where item_text = 'tripe'), '2019-03-08'::date, 'with their dates');
select is((select loans || ' loans, ' || units || ' units, ' || last_on from loan_counts c join items i on i.id = c.item_id where i.name = 'Hist tripod'),
          '5 loans, 8 units, 2026-11-06', 'as counts');
reset role;
select ok(not has_table_privilege('anon', 'loan_counts', 'select'), 'nor the counts');
select ok(not has_table_privilege('anon', 'loan_history', 'select'), 'the public cannot read it');
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000ff","role":"authenticated"}', true);
select is_empty($$ select 1 from loan_history $$, 'nor a signed-in stranger');
reset role;
select * from finish();
rollback;
