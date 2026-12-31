-- OLT.47: every loan of an item or from a place, from the paper archive and from today's movements, in one shape.
-- Staff only: the lines carry people. A live loan is an issue; it is back when the returns of the same item (or unit),
-- person and booking add up to it, first out first back.
create view loan_history with (security_invoker = true) as
with moves as (
  select m.*, sum(qty) over (partition by kind, item_id, asset_id, person_id, activity_id order by at, id) as running
  from movements m where kind in ('issue', 'return')
)
select 'live' as source, i.id, i.item_id, i.asset_id, i.person_id, i.from_place as place_id, i.qty, i.course, null::text as item_text,
       (i.at at time zone 'Europe/Lisbon')::date as out_on,
       (select (min(r.at) at time zone 'Europe/Lisbon')::date from moves r
        where r.kind = 'return' and r.item_id = i.item_id and r.asset_id is not distinct from i.asset_id
          and r.person_id = i.person_id and r.activity_id is not distinct from i.activity_id and r.running >= i.running) as back_on
from moves i where i.kind = 'issue'
union all
select 'archive', id, item_id, null, person_id, null, qty, course, item_text, out_on, back_on from archive_lines;
revoke all on loan_history from anon;

-- The same as counts per item, without people: what the twin shows (scripts/twin.py).
create view loan_counts with (security_invoker = true) as
select item_id, count(*)::int as loans, sum(qty) as units, max(out_on) as last_on from loan_history where item_id is not null group by item_id;
revoke all on loan_counts from anon;
