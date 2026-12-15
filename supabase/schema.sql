-- Mind Arena database schema.
--
-- How to apply: Supabase dashboard > SQL Editor > New query, paste this whole
-- file and press Run. It is safe to run again after changes; it never drops
-- tables or deletes data.
--
-- Security model
--   * Students sign in anonymously (Authentication > Sign In / Providers >
--     "Allow anonymous sign-ins" must be ON). Each device gets its own
--     auth user; that user's id is the player id.
--   * Row level security: a student can read only their own rows, and can
--     write only their public profile (nickname, school, region, level,
--     subjects). XP, Daily Challenge scores and weekly points are written
--     by the server in submit_activity(), never directly by the app.
--   * A student's server history is never deleted by the app, so resetting
--     progress on the phone can't be used to replay a Daily Challenge.
--   * Schools are the BEC examination centres (the centres table below);
--     subjects are the BGCSE and BSSE subjects, topics their syllabus
--     topics, and questions the practice questions. All four are read-only
--     to the app.
--   * After this file, run supabase/topics.sql to load the topics, then
--     supabase/questions.sql to load the questions, then
--     supabase/competitive.sql (question lifecycle, ratings), then
--     supabase/ranked.sql (ranked matches), then
--     supabase/mastery.sql for the evidence and mastery engine.
--   * Questions have a lifecycle (competitive.sql). The app can read only
--     practice and retired questions; ranked questions are sealed.
--   * Nobody can list the players table. Boards are read through the
--     leaderboard() function, which returns names, schools, regions and
--     scores only (no ids), capped at 200 rows.
--   * Known limit: game scores are still measured on the phone. The server
--     rejects impossible scores and durations and caps XP and points per
--     day, but cannot prove a score. Quizzes and duels become fully
--     server-checked when questions move to the database.

-- ---------------------------------------------------------------- tables

create table if not exists public.players (
  id uuid primary key default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 40),
  school text not null check (char_length(btrim(school)) between 1 and 80),
  region text not null check (char_length(btrim(region)) between 1 and 60),
  nation text not null check (char_length(btrim(nation)) between 1 and 60),
  xp integer not null default 0 check (xp between 0 and 10000000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.daily_scores (
  player_id uuid not null default auth.uid()
    references public.players (id) on delete cascade,
  day date not null,
  score integer not null check (score between 0 and 10000),
  created_at timestamptz not null default now(),
  primary key (player_id, day)
);

create index if not exists daily_scores_day_score_idx
  on public.daily_scores (day, score desc);
create index if not exists players_nation_region_school_idx
  on public.players (lower(nation), lower(region), lower(school));

-- Keep updated_at current.
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists players_touch_updated_at on public.players;
create trigger players_touch_updated_at
  before update on public.players
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------- row security

alter table public.players enable row level security;
alter table public.daily_scores enable row level security;

drop policy if exists "players: read own" on public.players;
create policy "players: read own" on public.players
  for select to authenticated
  using (id = (select auth.uid()));

drop policy if exists "players: create own" on public.players;
create policy "players: create own" on public.players
  for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists "players: update own" on public.players;
create policy "players: update own" on public.players
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- No delete policy: the app cannot delete a player (see header).
drop policy if exists "players: delete own" on public.players;

drop policy if exists "daily: read own" on public.daily_scores;
create policy "daily: read own" on public.daily_scores
  for select to authenticated
  using (player_id = (select auth.uid()));

-- Daily Challenge scores are written only by submit_activity() below.
drop policy if exists "daily: submit own for today" on public.daily_scores;

-- ------------------------------------------------------ reference data

-- BGCSE examination centres (BEC). Everyone may read them; only the
-- dashboard / service role can change them. The app bundles the same list
-- (lib/data/bec_centres.dart) so registration works offline.
create table if not exists public.centres (
  code text primary key check (code ~ '^BW[0-9]{3}$'),
  name text not null,
  town text not null,
  region text not null,
  type text not null check (type in ('Government', 'Private'))
);

alter table public.centres enable row level security;
drop policy if exists "centres: anyone can read" on public.centres;
create policy "centres: anyone can read" on public.centres
  for select to anon, authenticated
  using (true);

insert into public.centres (code, name, town, region, type) values
  ('BW800', 'Moeng College', 'Moeng', 'Central', 'Government'),
  ('BW801', 'Swaneng Hill School', 'Serowe', 'Central', 'Government'),
  ('BW802', 'Gaborone Secondary School', 'Gaborone', 'South East', 'Government'),
  ('BW803', 'St Joseph''s College', 'Gaborone', 'South East', 'Government'),
  ('BW804', 'Moeding College', 'Otse', 'South East', 'Government'),
  ('BW805', 'Mater Spei College', 'Francistown', 'North East', 'Government'),
  ('BW806', 'Shashe River School', 'Shashe', 'Central', 'Government'),
  ('BW807', 'Molefi Senior Secondary School', 'Mochudi', 'Kgatleng', 'Government'),
  ('BW810', 'Kgari Sechele Senior Secondary School', 'Molepolole', 'Kweneng', 'Government'),
  ('BW811', 'Lobatse Secondary School', 'Lobatse', 'South East', 'Government'),
  ('BW812', 'Tutume Mcconnell Community College', 'Tutume', 'Central', 'Government'),
  ('BW813', 'Madiba Senior Secondary School', 'Mahalapye', 'Central', 'Government'),
  ('BW814', 'Maun Senior Secondary School', 'Maun', 'North West', 'Government'),
  ('BW815', 'Selibe Phikwe Senior Secondary School', 'Selibe Phikwe', 'Central', 'Government'),
  ('BW816', 'Lotsane Senior Secondary School', 'Palapye', 'Central', 'Government'),
  ('BW817', 'Ledumang Senior Secondary School', 'Gaborone', 'South East', 'Government'),
  ('BW818', 'Francistown Senior Secondary School', 'Francistown', 'North East', 'Government'),
  ('BW819', 'Kagiso Senior Secondary School', 'Ramotswa', 'South East', 'Government'),
  ('BW820', 'Letlhakane Senior Secondary School', 'Letlhakane', 'Central', 'Government'),
  ('BW821', 'Moshupa Secondary School', 'Moshupa', 'Southern', 'Government'),
  ('BW822', 'Naledi Senior Secondary School', 'Gaborone', 'South East', 'Government'),
  ('BW823', 'Matsha Community College', 'Kang', 'Kgalagadi', 'Government'),
  ('BW824', 'Matshekge Hill Senior Secondary School', 'Bobonong', 'Central', 'Government'),
  ('BW825', 'Shoshong Senior Secondary School', 'Shoshong', 'Central', 'Government'),
  ('BW826', 'Masunga Senior Secondary School', 'Masunga', 'North East', 'Government'),
  ('BW827', 'Ghanzi Senior Secondary School', 'Ghanzi', 'Ghanzi', 'Government'),
  ('BW836', 'Gabane Private Secondary School', 'Gabane', 'South East', 'Private'),
  ('BW860', 'Gaborone Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW862', 'Tsholofelo Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW863', 'Palapye Private Centre', 'Palapye', 'Central', 'Private'),
  ('BW864', 'Serowe Private Centre', 'Serowe', 'Central', 'Private'),
  ('BW865', 'Selebi Private Centre', 'Selibe Phikwe', 'Central', 'Private'),
  ('BW866', 'Tlokweng Private Centre', 'Tlokweng', 'South East', 'Private'),
  ('BW868', 'Lekhubu Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW874', 'Orapa Adult Education Centre', 'Orapa', 'Central', 'Private'),
  ('BW875', 'Boteti Unified Secondary School', 'Letlhakane', 'Central', 'Government'),
  ('BW876', 'Phaphamang Secondary School', 'Lobatse', 'South East', 'Private'),
  ('BW877', 'Kanye Private School', 'Kanye', 'Southern', 'Private'),
  ('BW881', 'Mpepu Private Secondary School', 'Molepolole', 'Kweneng', 'Private'),
  ('BW882', 'Francistown Private School', 'Francistown', 'North East', 'Private'),
  ('BW883', 'Lesedi Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW884', 'Premier Unified Secondary School', 'Maun', 'North West', 'Private'),
  ('BW885', 'Distance Education College', 'Selibe Phikwe', 'Central', 'Private'),
  ('BW887', 'Young Women''s Christian Association', 'Gaborone', 'South East', 'Private'),
  ('BW889', 'Mahalapye Private Centre', 'Mahalapye', 'Central', 'Private'),
  ('BW892', 'Naledi Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW895', 'Woodhall Private Centre', 'Lobatse', 'South East', 'Private'),
  ('BW896', 'K R D A Private Centre', 'Molepolole', 'Kweneng', 'Private'),
  ('BW897', 'Capital Continuation Classes', 'Gaborone', 'South East', 'Private'),
  ('BW898', 'Babusi Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW900', 'Kasane Private Centre', 'Kasane', 'North West', 'Private'),
  ('BW903', 'Bosele Secondary School', 'Gaborone', 'South East', 'Government'),
  ('BW906', 'Ghanzi Brigade Development Trust', 'Ghanzi', 'Ghanzi', 'Private'),
  ('BW908', 'Kagisano Private Secondary School', 'Maun', 'North West', 'Private'),
  ('BW909', 'Terrence Private Secondary School', 'Gaborone', 'South East', 'Private'),
  ('BW910', 'Mahalapye Unified Secondary School', 'Mahalapye', 'Central', 'Government'),
  ('BW913', 'Bocodol Kang', 'Kang', 'Kgalagadi', 'Private'),
  ('BW914', 'Forest Hill English Medium Unified', 'Kanye', 'Southern', 'Private'),
  ('BW915', 'Maun Private Center', 'Maun', 'North West', 'Private'),
  ('BW916', 'Bocodol Letlhakane', 'Letlhakane', 'Central', 'Private'),
  ('BW917', 'Bocodol Francistown', 'Francistown', 'North East', 'Private'),
  ('BW918', 'Gaborone International School and College', 'Gaborone', 'South East', 'Private'),
  ('BW919', 'Tabitha Private Secondary School', 'Francistown', 'North East', 'Private'),
  ('BW920', 'Kanye Brigade Development Trust', 'Kanye', 'Southern', 'Private'),
  ('BW921', 'Mega-Size Private Secondary School', 'Gaborone', 'South East', 'Private'),
  ('BW922', 'Green Meadows Secondary School', 'Serowe', 'Central', 'Private'),
  ('BW925', 'St Bernadette''s Secondary School', 'Gaborone', 'South East', 'Private'),
  ('BW926', 'Royal Secondary School', 'Palapye', 'Central', 'Private'),
  ('BW927', 'Gaborone West Private Centre', 'Gaborone', 'South East', 'Private'),
  ('BW933', 'Gantsi BOU', 'Ghanzi', 'Ghanzi', 'Private'),
  ('BW934', 'Tsabong BOU', 'Tsabong', 'Kgalagadi', 'Private'),
  ('BW935', 'Mahalapye East Private Centre', 'Mahalapye', 'Central', 'Private'),
  ('BW936', 'Bobonong Private Centre', 'Bobonong', 'Central', 'Private'),
  ('BW937', 'Serorome Private Centre', 'Palapye', 'Central', 'Private'),
  ('BW950', 'Good Hope Senior Secondary School', 'Goodhope', 'Southern', 'Government'),
  ('BW951', 'Mogoditshane Senior Secondary School', 'Mogoditshane', 'Kweneng', 'Government'),
  ('BW953', 'Nata Senior Secondary School', 'Nata', 'Central', 'Government'),
  ('BW954', 'Shakawe Senior Secondary School', 'Shakawe', 'North West', 'Government'),
  ('BW955', 'Tsabong Unified Secondary', 'Tsabong', 'Kgalagadi', 'Government'),
  ('BW956', 'Mahupu Unified Senior School', 'Letlhakeng', 'Kweneng', 'Government')
on conflict (code) do update set
  name = excluded.name,
  town = excluded.town,
  region = excluded.region,
  type = excluded.type;

-- Subjects examined by the BEC, in display order. The BEC is running the
-- BGCSE and the new BSSE side by side, so each subject has its curriculum
-- and syllabus code ("Accounting" exists in both). Ids are stored in player
-- profiles and never change; topics link to subjects by code.
create table if not exists public.subjects (
  id text primary key check (id ~ '^[a-z_]+$'),
  name text not null,
  sort_order integer not null
);

alter table public.subjects drop constraint if exists subjects_name_key;
alter table public.subjects
  add column if not exists code text check (code ~ '^[0-9]{4}$');
alter table public.subjects
  add column if not exists curriculum text check (curriculum in ('bgcse', 'bsse'));
create unique index if not exists subjects_code_key on public.subjects (code);
create unique index if not exists subjects_name_curriculum_key
  on public.subjects (name, curriculum);

alter table public.subjects enable row level security;
drop policy if exists "subjects: anyone can read" on public.subjects;
create policy "subjects: anyone can read" on public.subjects
  for select to anon, authenticated
  using (true);

insert into public.subjects (id, name, code, curriculum, sort_order) values
  ('mathematics', 'Mathematics', '0563', 'bgcse', 1),
  ('english', 'English Language', '0561', 'bgcse', 2),
  ('setswana', 'Setswana', '0562', 'bgcse', 3),
  ('science_single', 'Science Single Award', '0568', 'bgcse', 4),
  ('science_double', 'Science Double Award', '0569', 'bgcse', 5),
  ('chemistry', 'Chemistry', '0570', 'bgcse', 6),
  ('physics', 'Physics', '0571', 'bgcse', 7),
  ('biology', 'Biology', '0572', 'bgcse', 8),
  ('human_social_biology', 'Human & Social Biology', '0573', 'bgcse', 9),
  ('history', 'History', '0583', 'bgcse', 10),
  ('geography', 'Geography', '0584', 'bgcse', 11),
  ('social_studies', 'Social Studies', '0585', 'bgcse', 12),
  ('development_studies', 'Development Studies', '0586', 'bgcse', 13),
  ('literature_english', 'Literature in English', '0587', 'bgcse', 14),
  ('religious_education', 'Religious Education', '0588', 'bgcse', 15),
  ('design_technology', 'Design & Technology', '0595', 'bgcse', 16),
  ('computer_studies', 'Computer Studies', '0597', 'bgcse', 17),
  ('commerce', 'Commerce', '0598', 'bgcse', 18),
  ('agriculture', 'Agriculture', '0599', 'bgcse', 19),
  ('food_nutrition', 'Food & Nutrition', '0611', 'bgcse', 20),
  ('fashion_fabric', 'Fashion & Fabrics', '0612', 'bgcse', 21),
  ('home_management', 'Home Management', '0613', 'bgcse', 22),
  ('accounting', 'Accounting', '0614', 'bgcse', 23),
  ('business_studies', 'Business Studies', '0615', 'bgcse', 24),
  ('physical_education', 'Physical Education', '0616', 'bgcse', 25),
  ('music', 'Music', '0617', 'bgcse', 26),
  ('english_bsse', 'English Language', '1234', 'bsse', 27),
  ('hospitality_tourism', 'Hospitality & Tourism Studies', '1254', 'bsse', 28),
  ('animal_production', 'Animal Production', '1255', 'bsse', 29),
  ('field_crop_production', 'Field Crop Production', '1256', 'bsse', 30),
  ('horticulture', 'Horticulture', '1257', 'bsse', 31),
  ('food_studies', 'Food Studies', '1262', 'bsse', 32),
  ('textiles_clothing_design', 'Textiles and Clothing Design', '1263', 'bsse', 33),
  ('innovative_design_aesthetics', 'Innovative Design Aesthetics', '1264', 'bsse', 34),
  ('entrepreneurship', 'Entrepreneurship', '1441', 'bsse', 35),
  ('accounting_bsse', 'Accounting', '1442', 'bsse', 36),
  ('economics', 'Economics', '1443', 'bsse', 37),
  ('agricultural_science', 'Agricultural Science', '1517', 'bsse', 38)
on conflict (id) do update set
  name = excluded.name,
  code = excluded.code,
  curriculum = excluded.curriculum,
  sort_order = excluded.sort_order;

-- Syllabus topics: a tree of modules (depth 1), topics (2) and sub-topics
-- (3) per subject code. The rows are in supabase/topics.sql, generated from
-- supabase/seed/topics.csv by tool/gen_topics.py; run that file after this
-- one. choose = n means students study only n of a node's children (History
-- "choose either"); strand groups English topics by skill.
create table if not exists public.topics (
  id text primary key,
  subject_code text not null references public.subjects (code),
  parent_id text references public.topics (id),
  depth smallint not null check (depth between 1 and 3),
  number text,
  name text not null check (char_length(name) between 1 and 200),
  choose smallint check (choose >= 1),
  strand text
    check (strand in ('listening', 'speaking', 'reading', 'writing', 'language')),
  sort_order integer not null
);
create index if not exists topics_subject_idx
  on public.topics (subject_code, sort_order);

alter table public.topics enable row level security;
drop policy if exists "topics: anyone can read" on public.topics;
create policy "topics: anyone can read" on public.topics
  for select to anon, authenticated
  using (true);
revoke insert, update, delete on public.topics from anon, authenticated;

-- Practice questions. The app ships with a copy and downloads the rows
-- changed since its last sync, so a corrected question reaches students
-- without an app release. The rows are in supabase/questions.sql, generated
-- from the app's question bank (see tool/gen_questions.py); run that file
-- after this one. Retire a question with active = false rather than
-- deleting it, so phones that already have it learn that it is gone.
-- subject is the app's subject name (lib/core/models.dart, `Subject`);
-- topics are topic ids. Known limit: anyone can read the answers, as anyone
-- can in the app; server-marked quizzes would hide them.
create table if not exists public.questions (
  id text primary key check (id ~ '^[A-Za-z0-9_-]{1,40}$'),
  subject text not null check (subject in (
    'math', 'science', 'english', 'geography', 'history', 'scienceSingle',
    'chemistry', 'physics', 'biology', 'socialBiology', 'computerStudies',
    'commerce', 'accounting', 'businessStudies'
  )),
  topics text[] not null default '{}',
  prompt text not null check (char_length(btrim(prompt)) between 1 and 1000),
  options text[] not null check (cardinality(options) = 4),
  answer_index smallint not null check (answer_index between 0 and 3),
  explanation text not null
    check (char_length(btrim(explanation)) between 1 and 2000),
  tip text not null default '',
  difficulty text check (difficulty in ('easy', 'medium', 'hard')),
  active boolean not null default true,
  updated_at timestamptz not null default now()
);
create index if not exists questions_updated_at_idx
  on public.questions (updated_at, id);

-- updated_at moves only when a question really changes, so re-running
-- questions.sql does not make every phone download everything again.
create or replace function public.questions_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (
    new.subject, new.topics, new.prompt, new.options, new.answer_index,
    new.explanation, new.tip, new.difficulty, new.active
  ) is not distinct from (
    old.subject, old.topics, old.prompt, old.options, old.answer_index,
    old.explanation, old.tip, old.difficulty, old.active
  ) then
    new.updated_at := old.updated_at;
  else
    new.updated_at := now();
  end if;
  return new;
end;
$$;
drop trigger if exists questions_touch on public.questions;
create trigger questions_touch
  before insert or update on public.questions
  for each row execute function public.questions_touch();

alter table public.questions enable row level security;
drop policy if exists "questions: anyone can read" on public.questions;
create policy "questions: anyone can read" on public.questions
  for select to anon, authenticated
  using (true);
revoke insert, update, delete on public.questions from anon, authenticated;

-- Players registered at a BEC centre carry its code, so school boards match
-- on the code rather than on spelling.
alter table public.players
  add column if not exists centre_code text references public.centres (code);
create index if not exists players_centre_code_idx
  on public.players (centre_code);

-- -------------------------------------------- profile: level, subjects

-- School is optional: independent learners have none (centre_code null too).
alter table public.players alter column school drop not null;
alter table public.players drop constraint if exists players_school_check;
alter table public.players drop constraint if exists players_school_length;
alter table public.players add constraint players_school_length
  check (school is null or char_length(btrim(school)) between 1 and 80);

alter table public.players
  add column if not exists study_level text
    check (study_level in ('form4', 'form5', 'retake', 'other'));
alter table public.players
  add column if not exists subjects text[] not null default '{}'
    check (cardinality(subjects) <= 40);

-- The app may write only these columns. XP is server-only.
revoke insert, update, delete on public.players from anon, authenticated;
grant insert (id, name, school, region, nation, centre_code, study_level,
              subjects)
  on public.players to authenticated;
grant update (id, name, school, region, nation, centre_code, study_level,
              subjects)
  on public.players to authenticated;
revoke insert, update, delete on public.daily_scores from anon, authenticated;

-- ---------------------------------------------------- activity results

-- Botswana date of a moment, and the Friday that starts its points week.
create or replace function public.bw_date(ts timestamptz)
returns date
language sql
stable
set search_path = ''
as $$
  select (ts at time zone 'Africa/Gaborone')::date;
$$;

create or replace function public.points_week_start(d date)
returns date
language sql
immutable
set search_path = ''
as $$
  -- isodow: Monday 1 ... Friday 5 ... Sunday 7.
  select d - ((extract(isodow from d)::integer + 2) % 7);
$$;

-- Every finished activity the app reports, accepted or not (rejections are
-- kept so abuse can be spotted). Written only by submit_activity().
create table if not exists public.activity_results (
  id uuid primary key,  -- made on the phone, so retries are idempotent
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('daily', 'practice', 'note', 'duel')),
  activity_id text not null check (char_length(activity_id) <= 60),
  score integer not null,
  won boolean,
  duration_ms integer not null,
  played_at timestamptz not null,
  played_on date not null,
  week_start date not null,
  accepted boolean not null,
  reason text,
  xp_awarded integer not null default 0,
  points_awarded integer not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists activity_results_player_day_idx
  on public.activity_results (player_id, played_on, kind);
create index if not exists activity_results_week_idx
  on public.activity_results (week_start, player_id) where accepted;
create unique index if not exists activity_results_one_daily_idx
  on public.activity_results (player_id, played_on)
  where kind = 'daily' and accepted;
create unique index if not exists activity_results_one_note_idx
  on public.activity_results (player_id, activity_id)
  where kind = 'note' and accepted;

alter table public.activity_results enable row level security;
drop policy if exists "results: read own" on public.activity_results;
create policy "results: read own" on public.activity_results
  for select to authenticated
  using (player_id = (select auth.uid()));
revoke insert, update, delete on public.activity_results
  from anon, authenticated;

-- Checks a finished activity and awards XP and weekly points. The rules
-- mirror lib/core/scoring.dart; change both together.
--
--   XP:     Daily Challenge score/3 (once a day), practice score/10 (max
--           600 a day), study guide 25 (once per guide), duel 150 win /
--           50 loss (max 900 a day).
--   Points: Daily Challenge score/10, practice score/50 (max 150 a day).
--           Duels against simulated opponents earn no points.
--
-- Rejected: unknown activities, impossible scores or durations, results
-- from the future or more than 48 hours old, a second Daily Challenge on
-- the same day, a study guide already read.
create or replace function public.submit_activity(
  p_id uuid,
  p_kind text,
  p_activity_id text,
  p_score integer,
  p_duration_ms integer,
  p_played_at timestamptz,
  p_won boolean default null
)
returns table (
  accepted boolean,
  reason text,
  xp_awarded integer,
  points_awarded integer,
  total_xp integer
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_day date;
  v_week date;
  v_max integer;
  v_min_ms integer;
  v_reason text;
  v_ok boolean;
  v_xp integer := 0;
  v_points integer := 0;
  v_used integer;
  v_total integer;
  v_prev public.activity_results%rowtype;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if not exists (select 1 from public.players pl where pl.id = v_uid) then
    raise exception 'player profile missing' using errcode = 'P0002';
  end if;

  -- A retry of something already recorded returns the original outcome.
  select * into v_prev from public.activity_results ar where ar.id = p_id;
  if found then
    select pl.xp into v_total from public.players pl where pl.id = v_uid;
    if v_prev.player_id <> v_uid then
      return query select false, 'bad_id'::text, 0, 0, v_total;
    else
      return query select v_prev.accepted, coalesce(v_prev.reason, 'duplicate'),
        v_prev.xp_awarded, v_prev.points_awarded, v_total;
    end if;
    return;
  end if;

  select pl.xp into v_total from public.players pl where pl.id = v_uid;
  if p_kind is null or p_kind not in ('daily', 'practice', 'note', 'duel')
     or p_activity_id is null or p_played_at is null
     or p_score is null or p_duration_ms is null then
    return query select false, 'unknown_activity'::text, 0, 0, v_total;
    return;
  end if;

  v_day := public.bw_date(p_played_at);
  v_week := public.points_week_start(v_day);

  -- Highest possible score and shortest believable time per activity.
  if p_kind = 'daily' and p_activity_id = 'daily' then
    v_max := 10000; v_min_ms := 60000;
  elsif p_kind = 'practice' and p_activity_id = 'speed_math' then
    v_max := 6000; v_min_ms := 40000;
  elsif p_kind = 'practice' and p_activity_id = 'memory_grid' then
    v_max := 1500; v_min_ms := 15000;
  elsif p_kind = 'practice' and p_activity_id = 'stone_duel' then
    v_max := 1050; v_min_ms := 10000;
  elsif p_kind = 'practice' and p_activity_id in (
    'learn_math', 'learn_science', 'learn_english', 'learn_geography',
    'learn_history', 'learn_scienceSingle', 'learn_chemistry',
    'learn_physics', 'learn_biology', 'learn_socialBiology',
    'learn_computerStudies', 'learn_commerce', 'learn_accounting',
    'learn_businessStudies'
  ) then
    v_max := 500; v_min_ms := 8000;
  elsif p_kind = 'note' and p_activity_id like 'note:%' then
    v_max := 0; v_min_ms := 3000;
  elsif p_kind = 'duel' and p_activity_id = 'duel_simulated'
        and p_won is not null then
    v_max := 5000; v_min_ms := 20000;
  else
    v_reason := 'unknown_activity';
  end if;

  if v_reason is null and (p_score < 0 or p_score > v_max) then
    v_reason := 'impossible_score';
  elsif v_reason is null and p_duration_ms < v_min_ms then
    v_reason := 'too_fast';
  elsif v_reason is null and p_played_at > now() + interval '10 minutes' then
    v_reason := 'future';
  elsif v_reason is null and p_played_at < now() - interval '48 hours' then
    v_reason := 'too_old';
  end if;

  if v_reason is null then
    if p_kind = 'daily' then
      if exists (
        select 1 from public.activity_results ar
        where ar.player_id = v_uid and ar.kind = 'daily'
          and ar.played_on = v_day and ar.accepted
      ) then
        v_reason := 'already_played';
      else
        v_xp := p_score / 3;
        v_points := p_score / 10;
      end if;
    elsif p_kind = 'practice' then
      select coalesce(sum(ar.xp_awarded), 0) into v_used
      from public.activity_results ar
      where ar.player_id = v_uid and ar.kind = 'practice'
        and ar.played_on = v_day and ar.accepted;
      v_xp := least(p_score / 10, greatest(0, 600 - v_used));
      select coalesce(sum(ar.points_awarded), 0) into v_used
      from public.activity_results ar
      where ar.player_id = v_uid and ar.kind = 'practice'
        and ar.played_on = v_day and ar.accepted;
      v_points := least(p_score / 50, greatest(0, 150 - v_used));
      if v_xp < p_score / 10 or v_points < p_score / 50 then
        v_reason := 'daily_cap';
      end if;
    elsif p_kind = 'note' then
      if exists (
        select 1 from public.activity_results ar
        where ar.player_id = v_uid and ar.kind = 'note'
          and ar.activity_id = p_activity_id and ar.accepted
      ) then
        v_reason := 'already_read';
      else
        v_xp := 25;
      end if;
    elsif p_kind = 'duel' then
      select coalesce(sum(ar.xp_awarded), 0) into v_used
      from public.activity_results ar
      where ar.player_id = v_uid and ar.kind = 'duel'
        and ar.played_on = v_day and ar.accepted;
      v_xp := least(case when p_won then 150 else 50 end,
                    greatest(0, 900 - v_used));
      if v_xp < (case when p_won then 150 else 50 end) then
        v_reason := 'daily_cap';
      end if;
    end if;
  end if;

  -- 'daily_cap' still counts (with reduced rewards); everything else is
  -- recorded as rejected and earns nothing.
  v_ok := v_reason is null or v_reason = 'daily_cap';
  if not v_ok then
    v_xp := 0;
    v_points := 0;
  end if;

  begin
    insert into public.activity_results (
      id, player_id, kind, activity_id, score, won, duration_ms, played_at,
      played_on, week_start, accepted, reason, xp_awarded, points_awarded
    ) values (
      p_id, v_uid, left(p_kind, 20), left(p_activity_id, 60), p_score, p_won,
      p_duration_ms, p_played_at, v_day, v_week, v_ok, v_reason, v_xp,
      v_points
    );
  exception when unique_violation then
    -- Two Daily Challenges (or the same guide) submitted at the same time.
    select pl.xp into v_total from public.players pl where pl.id = v_uid;
    return query select false, 'already_played'::text, 0, 0, v_total;
    return;
  end;

  if v_ok and p_kind = 'daily' then
    insert into public.daily_scores (player_id, day, score)
    values (v_uid, v_day, p_score)
    on conflict do nothing;
  end if;

  update public.players pl set xp = pl.xp + v_xp
  where pl.id = v_uid
  returning pl.xp into v_total;

  return query select v_ok, v_reason, v_xp, v_points, v_total;
end;
$$;

revoke all on function public.submit_activity(
  uuid, text, text, integer, integer, timestamptz, boolean
) from public, anon;
grant execute on function public.submit_activity(
  uuid, text, text, integer, integer, timestamptz, boolean
) to authenticated;

-- ----------------------------------------------------------- leaderboard

-- Ranked board for the signed-in player.
--   p_scope:  'school' | 'region' | 'nation'
--   p_period: 'today'    Daily Challenge score on p_day
--             'week'     weekly points, current week (Friday to Thursday)
--             'lastWeek' weekly points, previous week
--             'allTime'  XP (kept for older app versions)
-- Returns the top p_limit players (max 200), plus the caller and the player
-- directly ahead of them when they are further down. Ties share a rank.
create or replace function public.leaderboard(
  p_scope text,
  p_period text,
  p_day date,
  p_limit integer default 100
)
returns table (
  name text,
  school text,
  region text,
  score integer,
  rank integer,
  board_size integer,
  is_me boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select p.nation, p.region, p.school, p.centre_code
    from public.players p
    where p.id = (select auth.uid())
  ),
  weekly as (
    select ar.player_id, sum(ar.points_awarded)::integer as points
    from public.activity_results ar
    where p_period in ('week', 'lastWeek')
      and ar.accepted
      and ar.week_start = public.points_week_start(public.bw_date(now()))
        - case when p_period = 'lastWeek' then 7 else 0 end
    group by ar.player_id
  ),
  pool as (
    select
      p.id,
      p.name,
      p.school,
      p.region,
      case p_period
        when 'today' then coalesce(d.score, 0)
        when 'allTime' then p.xp
        else coalesce(w.points, 0)
      end as score
    from public.players p
    cross join me
    left join public.daily_scores d
      on p_period = 'today' and d.player_id = p.id and d.day = p_day
    left join weekly w on w.player_id = p.id
    where lower(p.nation) = lower(me.nation)
      and (
        p_scope = 'nation'
        or (p_scope = 'region' and lower(p.region) = lower(me.region))
        or (
          p_scope = 'school'
          and case
            when me.centre_code is not null
              then p.centre_code = me.centre_code
            else lower(p.region) = lower(me.region)
              and lower(p.school) = lower(me.school)
          end
        )
      )
  ),
  ranked as (
    select
      pool.*,
      (rank() over (order by pool.score desc))::integer as rnk,
      (count(*) over ())::integer as total
    from pool
    where pool.score > 0
  ),
  mine as (
    select r.rnk from ranked r where r.id = (select auth.uid())
  )
  select r.name, r.school, r.region, r.score, r.rnk, r.total,
         r.id = (select auth.uid())
  from ranked r
  where r.rnk <= least(greatest(p_limit, 1), 200)
     or r.id = (select auth.uid())
     or r.rnk = (
       select max(r2.rnk) from ranked r2, mine where r2.rnk < mine.rnk
     )
  order by r.rnk, r.name;
$$;

revoke all on function public.leaderboard(text, text, date, integer)
  from public, anon;
grant execute on function public.leaderboard(text, text, date, integer)
  to authenticated;
