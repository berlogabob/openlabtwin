begin;
create extension if not exists pgtap with schema extensions;
select plan(5);
insert into people (name, kind, email) values ('Due walker', 'student', 'due-walker@example.com'), ('On time', 'student', 'on-time@example.com');
insert into places (name, kind, tier, code) values ('Walk shelf', 'storage', 'fast', 'WALK1');
insert into items (name, kind) values ('Walk tripod', 'portable');
insert into movements (item_id, qty, to_place, kind) select i.id, 20, p.id, 'receive' from items i, places p where i.name = 'Walk tripod' and p.code = 'WALK1';
insert into movements (item_id, qty, from_place, person_id, kind, at, due_on)
  select i.id, v.qty, p.id, pe.id, 'issue', now() - v.ago::interval, current_date + v.due
  from (values ('Due walker', 3, '9 days', -4), ('Due walker', 2, '8 days', -3), ('Due walker', 1, '7 days', 5), ('Due walker', 1, '6 days', null),
               ('On time', 1, '9 days', -4)) v(who, qty, ago, due)
  join people pe on pe.name = v.who, items i, places p where i.name = 'Walk tripod' and p.code = 'WALK1';
insert into movements (item_id, qty, to_place, person_id, kind)
  select i.id, v.qty, p.id, pe.id, 'return' from (values ('Due walker', 4), ('On time', 1)) v(who, qty)
  join people pe on pe.name = v.who, items i, places p where i.name = 'Walk tripod' and p.code = 'WALK1';
select is((select array_agg(n_out) from late_loans l join people p on p.id = l.person_id where p.name = 'Due walker'), array[1]::numeric[],
          'four of five late ones are back: one is late');
select is((select title from late_loans l join people p on p.id = l.person_id where p.name = 'Due walker'), 'Walk tripod', 'named by the item');
select is_empty($$ select 1 from late_loans l join people p on p.id = l.person_id where p.name = 'On time' $$, 'brought back is not late');
select throws_like($$ insert into movements (item_id, qty, to_place, kind, due_on) select i.id, 1, p.id, 'receive', current_date from items i, places p
                      where i.name = 'Walk tripod' and p.code = 'WALK1' $$, '%movements_due_on_issue%', 'only a hand-out has a return date');
select ok(not has_table_privilege('anon', 'late_loans', 'select'), 'the public still cannot read it');
select * from finish();
rollback;
