-- A public form never changes what is already on file about a person. Before, a second form sent with a known
-- email replaced that person's name and could replace their student number; names appear in idea matches and on
-- loans. Now a form only fills what is missing: a name that is still the placeholder (the student number standing
-- in, as Book me files it) and an empty student number. Staff correct a record in the office.
create or replace function file_student(p_name text, p_email text, p_number text) returns bigint
language sql volatile set search_path = public as $$
  insert into people (name, kind, email, student_number)
  values (trim(p_name), 'student', lower(trim(p_email)), nullif(trim(coalesce(p_number, '')), ''))
  on conflict (email) do update
    set name = case when people.kind = 'student' and people.name = people.student_number then excluded.name else people.name end,
        student_number = coalesce(people.student_number, excluded.student_number)
  returning id
$$;

-- Ideas had a limit per email only, and an email costs nothing. All ideas together: 60 a day.
create or replace function ideas_daily_cap() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from ideas where created_at > now() - interval '24 hours') >= 60 then
    raise exception 'The idea box is full for today. Please send yours tomorrow.';
  end if;
  return new;
end $$;
revoke all on function ideas_daily_cap() from public, anon, authenticated;
create trigger ideas_daily_cap before insert on ideas for each row execute function ideas_daily_cap();
