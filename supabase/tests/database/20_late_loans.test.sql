begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000d1', 'late-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Late staff', 'staff', 'late-staff@example.com', true, '00000000-0000-0000-0000-0000000000d1');
insert into people (name, kind, email) values ('Late borrower', 'student', 'late-borrower@example.com'),
                                              ('Good borrower', 'student', 'good-borrower@example.com');
insert into places (name, kind, tier, code) values ('Late shelf', 'storage', 'fast', 'LATE1');
insert into items (name, kind) values ('Late tripod', 'portable');
insert into activities (title, layer, kind, starts_at, ends_at, status) values
  ('Late kit', 'booking', 'equipment', now() - interval '5 days', now() - interval '3 days', 'approved'),
  ('Fresh kit', 'booking', 'equipment', now() - interval '2 hours', now() + interval '2 days', 'approved');
insert into movements (item_id, qty, to_place, kind)
  select i.id, 10, p.id, 'receive' from items i, places p where i.name = 'Late tripod' and p.code = 'LATE1';
insert into movements (item_id, qty, from_place, person_id, activity_id, kind)
  select i.id, v.qty, p.id, pe.id, a.id, 'issue'
  from (values ('Late kit', 'late-borrower@example.com', 3), ('Late kit', 'good-borrower@example.com', 2),
               ('Fresh kit', 'good-borrower@example.com', 1)) v(title, email, qty)
  join activities a on a.title = v.title join people pe on pe.email = v.email, items i, places p
  where i.name = 'Late tripod' and p.code = 'LATE1';
insert into movements (item_id, qty, to_place, person_id, activity_id, kind)
  select i.id, 2, p.id, pe.id, a.id, 'return' from items i, places p, people pe, activities a
  where i.name = 'Late tripod' and p.code = 'LATE1' and pe.email = 'good-borrower@example.com' and a.title = 'Late kit';
insert into movements (item_id, qty, to_place, person_id, activity_id, kind)
  select i.id, 1, p.id, pe.id, a.id, 'return' from items i, places p, people pe, activities a
  where i.name = 'Late tripod' and p.code = 'LATE1' and pe.email = 'late-borrower@example.com' and a.title = 'Late kit';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);

select is((select count(*)::int from late_loans l join activities a on a.id = l.activity_id where a.title in ('Late kit', 'Fresh kit')),
          1, 'one person is late');
select is((select pe.name || ': ' || l.title || ', ' || l.n_out from late_loans l join people pe on pe.id = l.person_id
           where l.title = 'Late kit'), 'Late borrower: Late kit, 2', 'with what is still out');
select is((select due from late_loans where title = 'Late kit'), (select ends_at from activities where title = 'Late kit'),
          'due when the booking ended');
select is_empty($$ select 1 from late_loans l join people pe on pe.id = l.person_id where pe.email = 'good-borrower@example.com' $$,
                'who brought everything back, or still has time, is not late');

reset role;
select ok(not has_table_privilege('anon', 'late_loans', 'select'), 'the public cannot read it');
set local role anon;
select throws_ok($$ select 1 from late_loans $$, '42501', null, 'really not');
reset role;

select * from finish();
rollback;
