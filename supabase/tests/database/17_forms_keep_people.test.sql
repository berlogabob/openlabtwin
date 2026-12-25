begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into people (name, kind, email, student_number) values
  ('Rita Real', 'student', 'rita@example.com', 'S-100'),
  ('S-200', 'student', 's-200@example.com', 'S-200'),
  ('Nuno Nonumber', 'student', 'nuno@example.com', null),
  ('Sara Staff', 'staff', 'sara-staff@example.com', null);

-- the function is called on its own line (indented: not a test line), then the row is read
  select file_student('Someone Else', 'rita@example.com', 'S-999');
select is((select name from people where email = 'rita@example.com'), 'Rita Real', 'a form does not rename a person on file');
select is((select student_number from people where email = 'rita@example.com'), 'S-100', 'nor change their student number');
  select file_student('Duarte Dias', 's-200@example.com', 'S-200');
select is((select name from people where email = 's-200@example.com'), 'Duarte Dias', 'a placeholder name (the number) is filled in');
  select file_student('Another Name', 's-200@example.com', 'S-200');
select is((select name from people where email = 's-200@example.com'), 'Duarte Dias', 'and then stays');
  select file_student('Nuno Nonumber', 'nuno@example.com', 'S-300');
select is((select student_number from people where email = 'nuno@example.com'), 'S-300', 'a missing student number is filled in');
  select file_student('Not Sara', 'sara-staff@example.com', null);
select is((select name from people where email = 'sara-staff@example.com'), 'Sara Staff', 'staff are never renamed');

insert into ideas (person_id, body, status_token)
  select (select id from people where email = 'rita@example.com'), 'filler idea number ' || g, gen_random_uuid() from generate_series(1, 60) g;
select throws_like($$ insert into ideas (person_id, body, status_token)
                      values ((select id from people where email = 'rita@example.com'), 'one idea too many', gen_random_uuid()) $$,
                   '%full for today%', 'the 61st idea of a day is refused');

select * from finish();
rollback;
