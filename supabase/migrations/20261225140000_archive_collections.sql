-- OLT.46: the digitised paper collections as something to look at in the office, not only to review.
-- A sheet's collection is the folder it was scanned into (import_scans.py keeps it as extracted.scan = "collection/scan id");
-- sheets from before that (the node's reader, 0054) fall under 'Older sheets'. Staff only: the lines carry people.
create function sheet_collection(extracted jsonb) returns text language sql immutable as $$
  select coalesce(nullif(split_part(coalesce(extracted ->> 'scan', ''), '/', 1), ''), 'Older sheets')
$$;

-- One row per collection: how many sheets, how many checked, how many loan lines, and the years they cover.
create view archive_collections with (security_invoker = true) as
select c.collection, c.sheets, c.reviewed, coalesce(l.lines, 0) as lines, l.first_on, l.last_on
from (select sheet_collection(extracted) as collection, count(*) as sheets, count(*) filter (where status = 'reviewed') as reviewed
      from archive_sheets where status <> 'rejected' group by 1) c
left join (select sheet_collection(s.extracted) as collection, count(*) as lines, min(l.out_on) as first_on, max(l.out_on) as last_on
           from archive_loans l join archive_sheets s on s.id = l.sheet_id group by 1) l using (collection);

-- The reviewed lines of the collections: what was lent, when, for which course, to whom (the office searches these).
create view archive_lines with (security_invoker = true) as
select l.id, l.sheet_id, sheet_collection(s.extracted) as collection, l.item_id, l.item_text, l.qty, l.out_on, l.back_on,
       l.course, l.person_id
from archive_loans l join archive_sheets s on s.id = l.sheet_id
where s.status = 'reviewed';

revoke all on archive_collections, archive_lines from anon;
revoke all on function sheet_collection(jsonb) from public, anon;
grant execute on function sheet_collection(jsonb) to authenticated, service_role;
