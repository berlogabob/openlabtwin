-- OLT.32: a loan made outside a booking can say when it should come back. late_loans lists it when that day has passed,
-- so it shows under Late returns, in the warning on that person's next request, and in Alerts.
alter table movements add column due_on date;
alter table movements add constraint movements_due_on_issue check (due_on is null or kind = 'issue');

create or replace view late_loans with (security_invoker = true) as
select k.activity_id, k.person_id, a.title, k.n_out,
       case when a.rrule is null then a.ends_at else k.last_issue + (a.ends_at - a.starts_at) end as due
from (select activity_id, person_id, sum(case kind when 'issue' then qty else -qty end) as n_out,
             max(at) filter (where kind = 'issue') as last_issue
      from movements
      where activity_id is not null and person_id is not null and kind in ('issue', 'return')
      group by activity_id, person_id) k
join activities a on a.id = k.activity_id
where k.n_out > 0
  and case when a.rrule is null then a.ends_at else k.last_issue + (a.ends_at - a.starts_at) end < now() - interval '1 day'
union all  -- outside a booking: first out is first back, so what is still out of a loan is what the returns did not reach
select null, o.person_id, i.name, least(o.qty, o.running - o.back), (o.due_on + time '18:00') at time zone 'Europe/Lisbon'
from (select m.*, sum(qty) over (partition by item_id, asset_id, person_id order by at, id) as running,
             coalesce((select sum(r.qty) from movements r where r.kind = 'return' and r.activity_id is null and r.item_id = m.item_id
                       and r.asset_id is not distinct from m.asset_id and r.person_id = m.person_id), 0) as back
      from movements m where kind = 'issue' and activity_id is null) o
join items i on i.id = o.item_id
where o.due_on < (now() at time zone 'Europe/Lisbon')::date and o.running > o.back;
