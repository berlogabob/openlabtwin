-- OLT.30, OLT.31: the places due for a count, a count that brings in the units recorded elsewhere, and no stock
-- on a structural place.

-- Places to count: those with stock whose next count (counted_at + count_every days) is today or earlier, and those
-- with a count plan never counted (no due_on, no days_late). A structural place takes no count.
create view places_due with (security_invoker = true) as
select p.id as place_id, p.code, p.name, d.due_on, current_date - d.due_on as days_late
from places p,
     lateral (select (p.counted_at + make_interval(days => p.count_every))::date as due_on) d
where not p.structural
  and p.count_every is not null
  and (p.counted_at is null
       or (d.due_on <= current_date and exists (select 1 from stock s where s.place_id = p.id and s.qty <> 0)));
revoke all on places_due from anon;

-- As in 20261225120000_count_place.sql, plus p_move: a unit seen here but recorded elsewhere is moved here in the
-- same step ('move', or 'return' when a person holds it, closing that booking's loan) and answered under `moved`.
-- One recorded nowhere stays unexpected. The old three-argument calls still work.
drop function count_place(bigint, jsonb, bigint[]);
create function count_place(p_place bigint, p_counts jsonb default '{}', p_seen bigint[] default '{}',
                            p_move boolean default false) returns jsonb
language plpgsql volatile set search_path = public as $$
declare
  v_now timestamptz := now();
  v_every int;
  v_here bigint[];
  v_found bigint[];
  v_missing bigint[];
  v_unexpected bigint[];
  v_moved bigint[] := '{}';
  v_adjusted int;
begin
  if not is_staff() then
    raise exception 'Only staff can count a place.' using errcode = '42501';
  end if;
  select count_every into v_every from places where id = p_place for update;
  if not found then
    raise exception 'No such place.';
  end if;
  if exists (select 1 from jsonb_each_text(p_counts) c where c.value !~ '^\d+(\.\d+)?$') then
    raise exception 'A count is a number, 0 or more.';
  end if;

  select coalesce(array_agg(asset_id), '{}') into v_here from asset_place where place_id = p_place;
  select coalesce(array_agg(x), '{}') into v_found from unnest(v_here) x where x = any (p_seen);
  select coalesce(array_agg(x), '{}') into v_missing from unnest(v_here) x where x <> all (p_seen);
  select coalesce(array_agg(distinct x), '{}') into v_unexpected from unnest(p_seen) x where x <> all (v_here);

  -- the adjust rows come before any move: the untagged numbers are judged against what was recorded here
  with expected as (
    select c.key::bigint as item_id, c.value::numeric as counted,
           coalesce((select s.qty from stock s where s.item_id = c.key::bigint and s.place_id = p_place), 0)
           - (select count(*) from assets a where a.id = any (v_here) and a.item_id = c.key::bigint) as untagged
    from jsonb_each_text(p_counts) c
  ), written as (
    insert into movements (kind, item_id, qty, to_place, note)
    select 'adjust', item_id, counted - untagged, p_place, 'stocktake' from expected where counted <> untagged
    returning 1
  )
  select count(*) into v_adjusted from written;

  if p_move then
    with written as (
      insert into movements (kind, item_id, qty, from_place, to_place, person_id, activity_id, asset_id, note)
      select case when w.person_id is null then 'move' else 'return' end, a.item_id, 1, w.place_id, p_place, w.person_id,
             case when w.person_id is not null then
               (select m.activity_id from movements m where m.asset_id = a.id and m.kind = 'issue'
                order by m.at desc, m.id desc limit 1) end,
             a.id, 'stocktake'
      from asset_place w join assets a on a.id = w.asset_id
      where w.asset_id = any (v_unexpected) and (w.place_id is not null or w.person_id is not null)
      returning asset_id
    )
    select coalesce(array_agg(asset_id), '{}') into v_moved from written;
    select coalesce(array_agg(x), '{}') into v_unexpected from unnest(v_unexpected) x where x <> all (v_moved);
  end if;

  update assets set seen_at = v_now, condition = case condition when 'missing' then 'ok' else condition end
    where id = any (v_found || v_moved);
  update assets set condition = 'missing' where id = any (v_missing) and condition <> 'missing';
  update places set counted_at = v_now where id = p_place;

  return jsonb_build_object('counted_at', v_now, 'adjusted', v_adjusted, 'found', to_jsonb(v_found),
                            'missing', to_jsonb(v_missing), 'moved', to_jsonb(v_moved),
                            'unexpected', to_jsonb(v_unexpected),
                            'next_count', (v_now + make_interval(days => v_every))::date);
end $$;
revoke all on function count_place(bigint, jsonb, bigint[], boolean) from public, anon;
grant execute on function count_place(bigint, jsonb, bigint[], boolean) to authenticated;

-- A structural place only organises the tree. No new movement puts stock into it; what is there already stays and can
-- be moved, issued, used or corrected downwards. The service key is let through: restore.py replays old movements.
create function movement_not_structural() returns trigger
language plpgsql set search_path = public as $$
declare
  v_name text;
begin
  if new.to_place is null or (new.kind = 'adjust' and new.qty < 0) or auth.role() = 'service_role' then
    return new;
  end if;
  select name into v_name from places where id = new.to_place and structural;
  if found then
    raise exception '% only organises other places and takes no stock: choose a shelf, box or cell.', v_name;
  end if;
  return new;
end $$;
create trigger not_structural before insert on movements for each row execute function movement_not_structural();
