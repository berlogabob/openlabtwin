-- OLT.31: a count is one database step, and the database says who did it.
-- Before, the office wrote a count in up to four requests (adjust rows, found units, missing units, the date):
-- a lost connection in the middle left half a count. It also sent by_staff itself.

-- The staff member on a movement is the signed-in one. Imports (service_role, no user) keep what they send.
create function movement_by_staff() returns trigger
language plpgsql set search_path = public as $$
begin
  if auth.uid() is not null then
    new.by_staff := (select id from people where auth_user_id = auth.uid());
  end if;
  return new;
end $$;
create trigger by_staff before insert on movements for each row execute function movement_by_staff();

-- How often a place is counted, in days; null = no plan. The next count is counted_at + count_every.
alter table places add column count_every int check (count_every > 0);

-- Count one place. p_counts: untagged quantity per item id, {"12": 3}. p_seen: ids of the tagged units seen.
-- Untagged differences become 'adjust' rows. A tagged unit recorded here and seen is found: its seen_at is set and
-- it keeps its condition (a missing one is ok again). One recorded here and not seen becomes missing.
-- A unit seen but recorded elsewhere is unexpected: it is reported, not moved (the office's "Found here" moves it first).
create function count_place(p_place bigint, p_counts jsonb default '{}', p_seen bigint[] default '{}') returns jsonb
language plpgsql volatile set search_path = public as $$
declare
  v_now timestamptz := now();
  v_every int;
  v_here bigint[];
  v_found bigint[];
  v_missing bigint[];
  v_unexpected bigint[];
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

  update assets set seen_at = v_now, condition = case condition when 'missing' then 'ok' else condition end
    where id = any (v_found);
  update assets set condition = 'missing' where id = any (v_missing) and condition <> 'missing';
  update places set counted_at = v_now where id = p_place;

  return jsonb_build_object('counted_at', v_now, 'adjusted', v_adjusted, 'found', to_jsonb(v_found),
                            'missing', to_jsonb(v_missing), 'unexpected', to_jsonb(v_unexpected),
                            'next_count', (v_now + make_interval(days => v_every))::date);
end $$;
revoke all on function count_place(bigint, jsonb, bigint[]) from public, anon;
grant execute on function count_place(bigint, jsonb, bigint[]) to authenticated;
