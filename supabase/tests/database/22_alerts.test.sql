begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'alert-staff@example.com');
insert into people (name, kind, email, is_staff, auth_user_id)
  values ('Alert staff', 'staff', 'alert-staff@example.com', true, '00000000-0000-0000-0000-0000000000e1');
delete from tv_slides;
delete from activities;
delete from ideas;
insert into tv_status (id, built_at) values (1, now()) on conflict (id) do update set built_at = now(), error = null, error_at = null;
insert into wall_status (id, seen_at, screens, slides, disk_free_mb)
  values (1, now(), '{"a1": {"on": true, "temp": 50}, "b3": {"on": true, "temp": 51}}', '{"1": "ready"}', 90000)
  on conflict (id) do update set seen_at = now(), screens = excluded.screens, slides = excluded.slides, disk_free_mb = 90000, error = null;
update job_status set ok_at = now(), error = null, error_at = null;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
select is_empty($$ select key from alerts where area in ('node', 'tv', 'wall') $$, 'nothing wrong, nothing said');
reset role;

update wall_status set screens = '{"a1": {"on": true, "temp": 84}, "b3": {"on": false}, "c1": {"on": false}}', slides = '{"1": "failed: x"}';
update job_status set ok_at = now() - interval '2 days' where job = 'backup';
update job_status set error = 'refused', error_at = now() - interval '1 hour' where job = 'scrape';
insert into tv_slides (kind, media_name, active) values ('media', 'gone-alert.mp4', true);
insert into activities (title, layer, kind, starts_at, ends_at, status) values
  ('Secret title', 'booking', 'equipment', now() + interval '1 day', now() + interval '2 days', 'requested'),
  ('Old one', 'booking', 'equipment', now() - interval '9 days', now() - interval '8 days', 'requested');
set local role authenticated;
select is((select level || ': ' || n || ', ' || detail from alerts where key = 'wall:screens'), 'warning: 2, B3, C1', 'screens that are off, by code');
select is((select detail from alerts where key = 'wall:hot'), 'A1 84 °C', 'a hot screen');
select is((select n from alerts where key = 'wall:files'), 1, 'an entry that cannot play');
select is((select title from alerts where key = 'job:backup:late'), 'Nightly backup did not run', 'a late backup');
select is((select title || ': ' || detail from alerts where key = 'job:scrape:failed'), 'Timetable update failed: refused', 'a refused scrape');
select is((select n from alerts where key = 'tv:files'), 1, 'a TV page without its file');
select is((select n from alerts where key = 'requests:waiting'), 1, 'one request waits; one whose day has passed does not count');
select is_empty($$ select 1 from alerts where concat(title, detail) like '%Secret%' $$, 'no titles of bookings');
select is((select count(*) from alerts), (select count(distinct key) from alerts), 'one row per key');
select is_empty($$ select 1 from alerts where level not in ('urgent', 'warning', 'info') or area not in ('node', 'tv', 'wall', 'storage', 'requests')
                   or n is null or title is null $$, 'levels and areas as promised to the readers');
reset role;

update tv_status set built_at = now() - interval '2 hours';
update wall_status set seen_at = now() - interval '2 hours';
set local role authenticated;
select is((select level from alerts where key = 'node:silent'), 'urgent', 'the lab computer is silent');
select is_empty($$ select 1 from alerts where key = 'job:backup:late' $$, 'then its late jobs are not repeated');
select is((select array_agg(key) from alerts where area = 'wall'), array['wall:silent'], 'a silent wall says only that');
select throws_ok($$ update job_status set error = null $$, '42501', null, 'staff cannot change a job report');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000ff","role":"authenticated"}', true);
select is_empty($$ select 1 from alerts where area <> 'x' $$, 'a signed-in stranger sees nothing');
reset role;
select ok(not has_table_privilege('anon', 'alerts', 'select') and not has_table_privilege('anon', 'job_status', 'select'), 'nor does the public');
select * from finish();
rollback;
