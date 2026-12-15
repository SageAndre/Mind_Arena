-- Simulated students, for trying the boards while the app is in development.
-- NOT part of the database setup: never run this once real students use it.
--
-- Adds 240 made-up students (24 at one school) with the last 14 days of
-- Daily Challenges and practice, scored by the rules in submit_activity().
-- Run it again on another day to fill in the days since; nothing is
-- duplicated. Ranked play is not simulated: no ratings, runs or ladders.
--
-- They have no email or password, so nobody can sign in as them. To remove
-- them and everything they did:
--   delete from auth.users where raw_app_meta_data ->> 'simulated' = 'true';

begin;

-- A repeatable "random" number from 0 to 1 for a key.
create function pg_temp.r(k text) returns double precision
language sql immutable as $$
  select ('x' || substr(md5(k), 1, 8))::bit(32)::bigint / 4294967296.0;
$$;

create temp table sim on commit drop as
with
  -- Every school but BW812, which gets a full class.
  others as (
    select code, row_number() over (order by code) - 1 as i,
           count(*) over () as n
    from public.centres
    where type = 'Government' and code <> 'BW812'
  ),
  names as (
    select array[
      'Kago', 'Lesedi', 'Thato', 'Amantle', 'Tumelo', 'Boitumelo', 'Mpho',
      'Onalenna', 'Kabo', 'Naledi', 'Tshepo', 'Goitseone', 'Katlego',
      'Refilwe', 'Tebogo', 'Lorato', 'Kgosi', 'Masego', 'Oratile', 'Dineo',
      'Phenyo', 'Gorata', 'Karabo', 'Sethunya', 'Pako', 'Neelo', 'Atang',
      'Bonolo', 'Larona', 'Wame', 'Tefo', 'Keitumetse', 'Olebogeng',
      'Resego', 'Tiro', 'Gaone', 'Maatla', 'Pelonomi', 'Abel', 'Laone'
    ] as f
  )
select
  md5('mind-arena-sim-' || g)::uuid as id,
  f[1 + floor(pg_temp.r('f' || g) * cardinality(f))::int] || ' '
    || substr('BDGKLMNOPRST', 1 + floor(pg_temp.r('s' || g) * 12)::int, 1)
    || '.' as name,
  coalesce(o.code, 'BW812') as code,
  case when pg_temp.r('l' || g) < 0.65 then 'form4' else 'form5' end as level,
  -- How good they are, and how often they play.
  0.25 + 0.7 * pg_temp.r('skill' || g) as skill,
  0.35 + 0.6 * pg_temp.r('habit' || g) as habit
from generate_series(1, 240) g
cross join names
left join others o on g > 24 and o.i = (g - 25) % o.n;

insert into auth.users (
  instance_id, id, aud, role, is_anonymous, raw_app_meta_data,
  raw_user_meta_data, created_at, updated_at, confirmation_token,
  recovery_token, email_change, email_change_token_new
)
select '00000000-0000-0000-0000-000000000000', id, 'authenticated',
       'authenticated', true, '{"simulated": true}', '{}',
       now() - interval '14 days', now(), '', '', '', ''
from sim
on conflict (id) do nothing;

insert into public.players (
  id, name, school, region, nation, centre_code, study_level, subjects,
  created_at
)
select s.id, s.name, c.name, c.region, 'Botswana', s.code, s.level,
       array['mathematics', 'english', 'setswana', 'science_double'],
       now() - interval '14 days'
from sim s join public.centres c on c.code = s.code
on conflict (id) do nothing;

-- One row per activity: the Daily Challenge, up to two subject quizzes and
-- a game of Speed Maths on each day they play.
with days as (
  select public.bw_date(now()) - n as day from generate_series(0, 13) n
),
plays as (
  select s.*, d.day, a.act, s.id || '|' || d.day || '|' || a.act as k
  from sim s cross join days d
  cross join (values ('daily'), ('learn_math'), ('learn_science'),
                     ('speed_math')) a (act)
),
scored as (
  select *,
    case act
      when 'daily' then
        greatest(150, round(2500 * skill + 700 * pg_temp.r('v' || k) - 350))
      when 'speed_math' then round(2200 * skill * (0.6 + 0.4 * pg_temp.r('v' || k)))
      else 100 * least(5, round(5 * skill + 2 * pg_temp.r('v' || k) - 1))
    end::int as score,
    -- Some time after 06:00 that day, but never later than now.
    least(
      now(),
      (day + time '06:00') at time zone 'Africa/Gaborone'
        + interval '15 hours' * pg_temp.r('t' || k)
    ) as played
  from plays
  where pg_temp.r('p' || k) < habit * case act when 'daily' then 1 else 0.5 end
)
insert into public.activity_results (
  id, player_id, kind, activity_id, score, duration_ms, played_at, played_on,
  week_start, accepted, xp_awarded, points_awarded
)
select md5(k)::uuid, id, case act when 'daily' then 'daily' else 'practice' end,
       act, greatest(score, 0),
       case act when 'daily' then 240000 else 60000 end
         + floor(60000 * pg_temp.r('d' || k))::int,
       played, day, public.points_week_start(day), true,
       greatest(score, 0) / case act when 'daily' then 3 else 10 end,
       greatest(score, 0) / case act when 'daily' then 10 else 50 end
from scored
on conflict do nothing;

insert into public.daily_scores (player_id, day, score)
select a.player_id, a.played_on, a.score
from public.activity_results a join sim s on s.id = a.player_id
where a.kind = 'daily' and a.accepted
on conflict do nothing;

-- XP is the sum of what was awarded, as it is for real students.
update public.players p set xp = t.xp
from (
  select a.player_id, sum(a.xp_awarded)::int as xp
  from public.activity_results a join sim s on s.id = a.player_id
  group by 1
) t
where p.id = t.player_id and p.xp <> t.xp;

commit;
