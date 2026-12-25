-- Places down to cells (roadmap OLT.30, decision 0063). A place gets a type, so the office and the twin can tell a
-- rack from a shelf from a cell; a structural place (zone, room, cabinet) organises the tree; `sort` orders places
-- inside their parent. Nothing is enforced on movements yet: existing stock sits on rooms from the first import.
alter table places
  add column type text check (type in ('zone', 'room', 'cabinet', 'door', 'rack', 'shelf', 'cell', 'box')),
  add column structural boolean not null default false,
  add column sort int;
update places set type = 'room', structural = true where kind = 'room';

-- Every place with the places above it, itself included (depth 0). The depth limit stops a parent loop.
create view place_ancestors with (security_invoker = true) as
with recursive up as (
  select id as place_id, id as ancestor_id, 0 as depth from places
  union all
  select up.place_id, p.parent_id, up.depth + 1
  from up join places p on p.id = up.ancestor_id
  where p.parent_id is not null and up.depth < 20
)
select place_id, ancestor_id, depth from up;
revoke all on place_ancestors from anon;

-- What a place holds with everything inside it: a rack shows what its shelves and cells hold.
create view stock_under with (security_invoker = true) as
select a.ancestor_id as place_id, s.item_id, sum(s.qty) as qty
from stock s join place_ancestors a on a.place_id = s.place_id
group by a.ancestor_id, s.item_id
having sum(s.qty) <> 0;
revoke all on stock_under from anon;

-- Cells of a shelf or cabinet as places: letter = column from the left, number = row from the top, A1 top-left
-- (the same rule as the video wall). The code is the parent's code and the cell: ARM1-L-S2-A2. It is the QR label
-- and the node name in the twin. Cells that exist are left alone; returns how many were added.
create function add_cells(p_parent text, p_cols int, p_rows int) returns int
language plpgsql security invoker set search_path = public as $$
declare
  v places;
  n int := 0;
  made int;
begin
  select * into v from places where code = p_parent;
  if not found then raise exception 'No place has the code %.', p_parent; end if;
  if p_cols not between 1 and 26 or p_rows not between 1 and 30 then
    raise exception 'A place takes 1 to 26 columns and 1 to 30 rows of cells.'; end if;
  for r in 1..p_rows loop
    for c in 1..p_cols loop
      insert into places (name, kind, tier, parent_id, code, type, sort)
      values (v.name || ', cell ' || chr(64 + c) || r, 'storage', coalesce(v.tier, 'fast'), v.id,
              p_parent || '-' || chr(64 + c) || r, 'cell', (r - 1) * p_cols + c)
      on conflict (code) do nothing;
      get diagnostics made = row_count;
      n := n + made;
    end loop;
  end loop;
  return n;
end $$;
revoke all on function add_cells(text, int, int) from public, anon;
grant execute on function add_cells(text, int, int) to authenticated;
