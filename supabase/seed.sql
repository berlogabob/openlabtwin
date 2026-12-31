-- Loaded after all migrations: include fields that data backfills would otherwise set.
insert into places (name, kind, tier, iade_name, public, code, type, structural) values
  ('Tech Lab', 'room', null, 'Lab. e Estudo de Jogos - Tech Lab (Oriente)', true, 'LAB', 'room', true),
  ('Room 15 (gabinete)', 'storage', 'fast', null, false, 'R15', null, false),
  ('-2 floor storage', 'storage', 'long', null, false, 'B2', null, false);
insert into organizations (name, kind) values ('TechLab', 'club'), ('RobotClub', 'club');
