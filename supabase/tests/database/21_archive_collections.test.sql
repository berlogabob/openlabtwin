begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'arch-staff@example.com'),
                                          ('00000000-0000-0000-0000-0000000000e2', 'arch-student@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Archive staff', 'staff', 'arch-staff@example.com', true, '00000000-0000-0000-0000-0000000000e1'),
         ('Archive student', 'student', 'arch-student@example.com', false, '00000000-0000-0000-0000-0000000000e2');
insert into archive_sheets (sha256, file_name, extracted, status) values
  ('t21-a', 'a.jpg', '{"scan": "T21 forms/20260101-100000-00aa"}', 'reviewed'),
  ('t21-b', 'b.jpg', '{"scan": "T21 forms/20260101-100001-00bb"}', 'extracted'),
  ('t21-c', 'c.jpg', '{"scan": "T21 forms/20260101-100002-00cc"}', 'rejected'),
  ('t21-d', 'd.jpg', '{"name": "no scan field"}', 'reviewed');
insert into archive_loans (sheet_id, item_text, qty, out_on, course)
  select s.id, v.item, v.qty, v.day::date, 'T21 course'
  from (values ('t21-a', 'T21 tripod', 2, '2019-03-01'), ('t21-a', 'T21 camera', 1, '2021-05-20'), ('t21-b', 'T21 unchecked', 1, '2022-01-01'),
               ('t21-d', 'T21 old line', 1, '2018-02-02')) v(sha, item, qty, day)
  join archive_sheets s on s.sha256 = v.sha;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);

select is((select sheets || ' sheets, ' || reviewed || ' checked' from archive_collections where collection = 'T21 forms'),
          '2 sheets, 1 checked', 'a collection counts its sheets without the rejected ones');
select is((select first_on || ' to ' || last_on from archive_collections where collection = 'T21 forms'),
          '2019-03-01 to 2022-01-01', 'with the years its lines cover');
select ok((select sheets >= 1 from archive_collections where collection = 'Older sheets'),
          'a sheet from before the collections falls under Older sheets');
select is((select count(*)::int from archive_lines where collection = 'T21 forms'), 2, 'only checked sheets give lines');
select is((select string_agg(item_text, ', ' order by out_on) from archive_lines where collection = 'T21 forms'),
          'T21 tripod, T21 camera', 'as they were written');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}', true);
select is_empty($$ select 1 from archive_lines where collection = 'T21 forms' $$, 'a student sees no lines');
select is_empty($$ select 1 from archive_collections where collection = 'T21 forms' $$, 'and no collection');

select * from finish();
rollback;
