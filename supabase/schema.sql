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
--   * Row level security: a student can read and write only their own rows.
--   * Schools are the BEC examination centres (the centres table below);
--     subjects are the BGCSE subjects. Both are read-only to the app.
--   * Nobody can list the players table. Boards are read through the
--     leaderboard() function, which returns names, schools, regions and
--     scores only (no ids), capped at 200 rows.
--   * Known limit: scores and XP are reported by the app, so a modified app
--     could submit inflated numbers. The CHECK constraints below cap them;
--     server-side scoring is a later step.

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

drop policy if exists "players: delete own" on public.players;
create policy "players: delete own" on public.players
  for delete to authenticated
  using (id = (select auth.uid()));

drop policy if exists "daily: read own" on public.daily_scores;
create policy "daily: read own" on public.daily_scores
  for select to authenticated
  using (player_id = (select auth.uid()));

-- One score per player per day (the primary key), only for today (with a
-- day either side for time zones), and never edited afterwards: there is no
-- update or delete policy. Deleting the player removes their scores.
drop policy if exists "daily: submit own for today" on public.daily_scores;
create policy "daily: submit own for today" on public.daily_scores
  for insert to authenticated
  with check (
    player_id = (select auth.uid())
    and day between current_date - 1 and current_date + 1
  );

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

-- BGCSE subjects, in display order. Question content is linked to these ids
-- as it is written.
create table if not exists public.subjects (
  id text primary key check (id ~ '^[a-z_]+$'),
  name text not null unique,
  sort_order integer not null
);

alter table public.subjects enable row level security;
drop policy if exists "subjects: anyone can read" on public.subjects;
create policy "subjects: anyone can read" on public.subjects
  for select to anon, authenticated
  using (true);

insert into public.subjects (id, name, sort_order) values
  ('mathematics', 'Mathematics', 1),
  ('english', 'English', 2),
  ('setswana', 'Setswana', 3),
  ('science_single', 'Science Single Award', 4),
  ('science_double', 'Science Double Award', 5),
  ('chemistry', 'Chemistry', 6),
  ('physics', 'Physics', 7),
  ('biology', 'Biology', 8),
  ('human_social_biology', 'Human & Social Biology', 9),
  ('history', 'History', 10),
  ('geography', 'Geography', 11),
  ('social_studies', 'Social Studies', 12),
  ('hospitality_tourism', 'Hospitality & Tourism Studies', 13),
  ('animal_production', 'Animal Production', 14),
  ('field_crop_production', 'Field Crop Production', 15),
  ('horticulture', 'Horticulture', 16),
  ('development_studies', 'Development Studies', 17),
  ('literature_english', 'Literature in English', 18),
  ('religious_education', 'Religious Education', 19),
  ('design_technology', 'Design & Technology', 20),
  ('computer_studies', 'Computer Studies', 21),
  ('commerce', 'Commerce', 22),
  ('agriculture', 'Agriculture', 23),
  ('food_nutrition', 'Food & Nutrition', 24),
  ('fashion_fabric', 'Fashion & Fabric', 25),
  ('home_management', 'Home Management', 26),
  ('accounting', 'Accounting', 27),
  ('business_studies', 'Business Studies', 28),
  ('physical_education', 'Physical Education', 29),
  ('music', 'Music', 30)
on conflict (id) do update set
  name = excluded.name,
  sort_order = excluded.sort_order;

-- Players registered at a BEC centre carry its code, so school boards match
-- on the code rather than on spelling.
alter table public.players
  add column if not exists centre_code text references public.centres (code);
create index if not exists players_centre_code_idx
  on public.players (centre_code);

-- ----------------------------------------------------------- leaderboard

-- Ranked board for the signed-in player.
--   p_scope:  'school' | 'region' | 'nation'
--   p_period: 'today' (Daily Challenge score on p_day) | 'allTime' (XP)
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
  pool as (
    select
      p.id,
      p.name,
      p.school,
      p.region,
      case when p_period = 'today' then coalesce(d.score, 0) else p.xp end
        as score
    from public.players p
    cross join me
    left join public.daily_scores d
      on p_period = 'today' and d.player_id = p.id and d.day = p_day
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
