-- Optional course for a hand-out (report filter); blank for walk-up loans.
alter table movements add column course text;
alter table movements add constraint movements_course_nonblank check (course is null or length(btrim(course)) > 0);
