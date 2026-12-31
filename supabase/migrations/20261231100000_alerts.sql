-- OLT.44: what is wrong now, in one place. The office and the phone app read the view `alerts`; it is computed when read,
-- so it also speaks up when the lab computer is dead. No names, emails or booking titles in it: a notification shows on
-- a lock screen.

-- The jobs of the lab computer (scripts/job.py): one row per job, rewritten on each run. A job that stops reporting is late.
create table job_status (
  job        text primary key,
  ok_at      timestamptz,             -- the last run that worked
  error      text,                    -- why the last run failed; null after a good one
  error_at   timestamptz,             -- when it began to fail
  late_after interval not null        -- a job this long without a good run is late
);
alter table job_status enable row level security;
create policy staff_read on job_status for select to authenticated using (is_staff());
revoke all on job_status from anon;
revoke insert, update, delete, truncate on job_status from authenticated;
insert into job_status (job, ok_at, late_after) values   -- counted from today, so a job that never reports is noticed too
  ('publish', now(), '3 hours'), ('scrape', now(), '1 day'), ('backup', now(), '30 hours');

create view alerts with (security_invoker = true) as
with tv as (
  select t.*, coalesce(greatest(built_at, error_at) < now() - interval '30 minutes', true) as silent from tv_status t
), wall as (
  select w.*, coalesce(seen_at < now() - interval '10 minutes', true) as silent from wall_status w
), screens as (
  select upper(s.key) as code, coalesce((s.value ->> 'on')::boolean, false) as is_on, (s.value ->> 'temp')::numeric as temp
  from wall, jsonb_each(wall.screens) s where not wall.silent
), jobs as (
  select j.*, case job when 'publish' then 'Schedule publishing' when 'scrape' then 'Timetable update'
                       when 'backup' then 'Nightly backup' when 'offsite' then 'Backup copy on the Mac' else job end as label
  from job_status j
)
select 'node:silent' as key, 'node' as area, 'urgent' as level, 'The lab computer does not answer' as title,
       'TV, publishing and backups have stopped' as detail, greatest(built_at, error_at) as since, 1 as n
from tv where silent
union all
select 'job:' || job || ':failed', 'node', 'warning', label || ' failed', left(error, 200), error_at, 1
from jobs where error is not null
union all  -- the copy is made by the Mac, so it can be late by itself; the other jobs stop with the lab computer
select 'job:' || job || ':late', 'node', 'warning', label || ' did not run', null, ok_at, 1
from jobs where error is null and coalesce(ok_at < now() - late_after, true)
  and (job = 'offsite' or not exists (select 1 from tv where silent))
union all
select 'tv:error', 'tv', 'warning', 'The TV list could not be built', left(error, 200), built_at, 1  -- error_at moves with every failed run; the last good build does not
from tv where error is not null and not silent
union all
select 'tv:files', 'tv', 'warning', 'TV pages without their file', null, null, count(*)::int
from tv_slides s
where s.active and s.kind = 'media' and not exists (select 1 from tv_media m where m.name = s.media_name)
having count(*) > 0
union all
select 'wall:silent', 'wall', 'warning', 'The video wall does not answer', null, seen_at, 1
from wall where silent
union all
select 'wall:error', 'wall', 'warning', 'The video wall reports a fault', left(error, 200), null, 1  -- its error_at moves too, so no start is known
from wall where error is not null and not silent
union all
select 'wall:screens', 'wall', case when bool_and(not is_on) then 'urgent' else 'warning' end,
       case when bool_and(not is_on) then 'All wall screens are off' else 'Wall screens are off' end,
       string_agg(code, ', ' order by code) filter (where not is_on), null, (count(*) filter (where not is_on))::int
from screens having count(*) filter (where not is_on) > 0
union all
select 'wall:hot', 'wall', 'urgent', 'Wall screens are too hot', string_agg(code || ' ' || temp || ' °C', ', ' order by code), null, count(*)::int
from screens where is_on and temp >= 80 having count(*) > 0
union all
select 'wall:files', 'wall', 'warning', 'Wall entries that cannot play', null, null, count(*)::int
from wall, jsonb_each_text(wall.slides) s where not wall.silent and s.value like 'failed%' having count(*) > 0
union all
select 'wall:disk', 'wall', 'warning', 'The wall computer is almost full', disk_free_mb / 1024 || ' GB free', null, 1
from wall where not silent and disk_free_mb < 5120
union all
select 'loans:late', 'storage', 'warning', 'Loans are late', null, min(due), count(*)::int
from late_loans having count(*) > 0
union all
select 'stock:negative', 'storage', 'warning', 'Stock below zero', null, null, count(*)::int
from storage_issues where code = 'negative_stock' having count(*) > 0
union all
select 'requests:waiting', 'requests', 'info', 'Requests wait for an answer', null, min(created_at), count(*)::int
from activities where status = 'requested' and (ends_at > now() or rrule is not null) having count(*) > 0
union all
select 'ideas:new', 'requests', 'info', 'New ideas to read', null, min(created_at), count(*)::int
from ideas where status = 'new' having count(*) > 0;
revoke all on alerts from anon;
