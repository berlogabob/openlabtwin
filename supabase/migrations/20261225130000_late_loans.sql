-- OLT.32: who holds a kit past its return date. The office lists them (Storage > Tools > Late returns) and warns
-- staff on a new request from the same person. Staff only: the public form never refuses or shows it.
-- Late as in Needs attention: a day after the booking ended (a repeating one: a day after the session of its last issue).
create view late_loans with (security_invoker = true) as
select k.activity_id, k.person_id, a.title, k.n_out,
       case when a.rrule is null then a.ends_at else k.last_issue + (a.ends_at - a.starts_at) end as due
from (select activity_id, person_id, sum(case kind when 'issue' then qty else -qty end) as n_out,
             max(at) filter (where kind = 'issue') as last_issue
      from movements
      where activity_id is not null and person_id is not null and kind in ('issue', 'return')
      group by activity_id, person_id) k
join activities a on a.id = k.activity_id
where k.n_out > 0
  and case when a.rrule is null then a.ends_at else k.last_issue + (a.ends_at - a.starts_at) end < now() - interval '1 day';
revoke all on late_loans from anon;
