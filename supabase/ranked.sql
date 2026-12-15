-- Mind Arena: ranked play against recorded runs (docs/competitive-system.md,
-- "Ranked Arena", "Run chaining", "Match outcomes", "Ranked question
-- delivery"). Run after competitive.sql. Safe to re-run.
--
-- Flow: ranked_find_match reserves either an eligible recorded run (the
-- challenger then plays exactly its questions) or a new set from the
-- ranked pool (this player is the set's first player). Nothing is served
-- until ranked_next is called (Start); from then the server's deadline
-- runs. Questions come one at a time; each answer is locked once, marked
-- on the server and never reported back. When the run ends, a challenger's
-- match settles into both ratings, and every complete run becomes a
-- recorded run on its set for the next challenger (run chaining).
--
-- Blind format: nothing about the opponent, and no right or wrong, reaches
-- the phone before the run is over.

-- ------------------------------------------------------------- config

-- The values marked Proposed in the spec, in one place. Changing a value
-- here changes play from the next match on.
create table if not exists public.ranked_config (
  id boolean primary key default true check (id),
  reservation_seconds integer not null,  -- Proposed: 2 minutes to press Start
  set_max_matches integer not null,      -- initial proposal: 4
  set_life interval not null,            -- initial proposal: 7 days
  max_drift double precision not null,   -- Proposed: 150 rating points
  search_range double precision not null, -- Proposed: up to ±400
  rematch_window interval not null,      -- no farming: same opponent again
  grace_ms integer not null,             -- answers already in flight
  xp_finish integer not null,            -- XP for a finished run
  xp_per_correct integer not null
);
insert into public.ranked_config values
  (true, 120, 4, interval '7 days', 150, 400, interval '7 days', 3000, 50, 10)
on conflict (id) do nothing;
alter table public.ranked_config enable row level security;
revoke all on public.ranked_config from anon, authenticated;

-- Set blueprint per ladder. Proposed: 10 multiple-choice questions;
-- All-rounder 5 Maths + 5 Science; the match deadline is 20 s per question.
alter table public.ladders
  add column if not exists set_size integer
    check (set_size between 1 and 30),
  add column if not exists seconds_per_question integer
    check (seconds_per_question between 5 and 120),
  add column if not exists blueprint jsonb;
update public.ladders set
  set_size = 10,
  seconds_per_question = 20,
  blueprint = case kind
    when 'overall' then '{"math": 5, "science": 5}'::jsonb
    else jsonb_build_object(subject, 10) end
where set_size is null;

-- ------------------------------------------------------------- tables

create table if not exists public.ranked_sets (
  id uuid primary key default gen_random_uuid(),
  ladder_id text not null references public.ladders (id),
  blueprint jsonb not null,
  question_ids text[] not null
    check (cardinality(question_ids) between 1 and 30),
  -- The whole match's time allowance, fixed for the set.
  duration interval not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);

-- A recorded run: one player's performance on a set.
create table if not exists public.ranked_runs (
  id uuid primary key default gen_random_uuid(),
  ladder_id text not null references public.ladders (id),
  set_id uuid not null references public.ranked_sets (id),
  player_id uuid not null references public.players (id) on delete cascade,
  status text not null default 'reserved'
    check (status in ('reserved', 'playing', 'complete')),
  reserved_at timestamptz not null default now(),
  -- First question served (Start); the deadline runs from here.
  started_at timestamptz,
  deadline_at timestamptz,
  completed_at timestamptz,
  -- The player's rating state when the run was created. A challenger
  -- faces this, never the owner's newer rating.
  snapshot_rating double precision not null,
  snapshot_rd double precision not null,
  snapshot_volatility double precision not null,
  score integer not null default 0,
  answered integer not null default 0,
  xp_awarded integer not null default 0
);
create index if not exists ranked_runs_player_idx
  on public.ranked_runs (player_id, reserved_at desc);
create index if not exists ranked_runs_pool_idx
  on public.ranked_runs (ladder_id, completed_at)
  where status = 'complete';

-- One row per served question: the row is the exposure.
create table if not exists public.ranked_answers (
  run_id uuid not null references public.ranked_runs (id) on delete cascade,
  idx smallint not null,
  question_id text not null references public.questions (id),
  served_at timestamptz not null default now(),
  -- Set once: when answered, or when the deadline closed the run.
  resolved_at timestamptz,
  server_received_at timestamptz,
  client_answered_at timestamptz,
  answer smallint check (answer between 0 and 3),
  correct boolean,
  elapsed_ms integer,
  primary key (run_id, idx)
);
create index if not exists ranked_answers_question_idx
  on public.ranked_answers (question_id);

-- A challenger run against a recorded run. Both snapshots are copied from
-- the runs and never change.
create table if not exists public.ranked_matches (
  id uuid primary key default gen_random_uuid(),
  ladder_id text not null references public.ladders (id),
  set_id uuid not null references public.ranked_sets (id),
  recorded_run_id uuid not null unique
    references public.ranked_runs (id) on delete cascade,
  challenger_run_id uuid not null unique
    references public.ranked_runs (id) on delete cascade,
  recorded_player uuid not null,
  challenger_player uuid not null,
  recorded_rating double precision not null,
  recorded_rd double precision not null,
  recorded_volatility double precision not null,
  challenger_rating double precision not null,
  challenger_rd double precision not null,
  challenger_volatility double precision not null,
  created_at timestamptz not null default now(),
  -- From the recorded player's side: 1 win, 0.5 draw, 0 loss. Equal
  -- scores draw; time never decides.
  outcome numeric check (outcome in (0, 0.5, 1)),
  settled_at timestamptz,
  -- Per player id: {match, recalc, net, rating_after}.
  rating_result jsonb
);
create index if not exists ranked_matches_set_idx
  on public.ranked_matches (set_id);

alter table public.ranked_sets enable row level security;
alter table public.ranked_runs enable row level security;
alter table public.ranked_answers enable row level security;
alter table public.ranked_matches enable row level security;
revoke all on public.ranked_sets from anon, authenticated;
revoke all on public.ranked_runs from anon, authenticated;
revoke all on public.ranked_answers from anon, authenticated;
revoke all on public.ranked_matches from anon, authenticated;

-- An answer is accepted once; what was served never changes.
create or replace function public.ranked_answers_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.resolved_at is not null then
    raise exception 'ranked answers are immutable' using errcode = '42501';
  end if;
  if (new.run_id, new.idx, new.question_id, new.served_at)
    is distinct from (old.run_id, old.idx, old.question_id, old.served_at) then
    raise exception 'what was served cannot change' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger if exists ranked_answers_guard on public.ranked_answers;
create trigger ranked_answers_guard before update on public.ranked_answers
  for each row execute function public.ranked_answers_guard();

-- ------------------------------------------------------------ helpers

-- A player's current rating state on a ladder (RD grown to now), or the
-- initial state before their first match.
create or replace function public._ranked_snapshot(
  p_player uuid, p_ladder text,
  out rating double precision, out rd double precision,
  out volatility double precision
)
language sql stable set search_path = ''
as $$
  select coalesce(pr.rating, c.initial_rating),
    coalesce(case when pr.last_played_at is null then pr.rd
      else public.rating_inflate_rd(pr.rd, pr.volatility, pr.last_played_at,
        now(), pr.formula_version) end, c.initial_rd),
    coalesce(pr.volatility, c.initial_volatility)
  from public.rating_config c
  left join public.player_ratings pr
    on pr.player_id = p_player and pr.ladder_id = p_ladder
  where c.formula_version = public.rating_formula_version()
$$;

-- Whether a complete run can still be matched (as a recorded run).
create or replace function public._ranked_run_usable(p_run uuid)
returns boolean
language sql stable set search_path = ''
as $$
  select r.status = 'complete'
    and r.answered = cardinality(s.question_ids)  -- incomplete never enters
    and s.expires_at > now()
    and (select count(*) from public.ranked_matches m
      where m.set_id = s.id) < cfg.set_max_matches
    and not exists (select 1 from public.ranked_matches m
      where m.recorded_run_id = r.id)
    and abs((select x.rating from public._ranked_snapshot(r.player_id,
      r.ladder_id) x) - r.snapshot_rating) <= cfg.max_drift
  from public.ranked_runs r
  join public.ranked_sets s on s.id = r.set_id
  cross join public.ranked_config cfg
  where r.id = p_run
$$;

-- How a run looks to its own player. Results come per match: a run is
-- the challenger in at most one match and the recorded run in at most
-- one more (run chaining).
create or replace function public._ranked_result(p_run uuid)
returns jsonb
language sql stable set search_path = ''
as $$
  select jsonb_build_object(
    'run_id', r.id,
    'ladder_id', r.ladder_id,
    'started_at', coalesce(r.started_at, r.reserved_at),
    'status', case
      when r.status <> 'complete' then r.status
      when exists (select 1 from public.ranked_matches m
        where m.settled_at is not null
          and (m.challenger_run_id = r.id or m.recorded_run_id = r.id))
        then 'settled'
      when public._ranked_run_usable(r.id) then 'pending'
      else 'void' end,
    'score', r.score,
    'answered', r.answered,
    'total', cardinality(s.question_ids),
    'time_ms', (select sum(a.elapsed_ms) from public.ranked_answers a
      where a.run_id = r.id and a.answer is not null),
    'xp', r.xp_awarded,
    'results', coalesce((select jsonb_agg(jsonb_build_object(
        'role', case when m.challenger_run_id = r.id then 'challenger'
          else 'recorded' end,
        'opponent', jsonb_build_object('name', p.name, 'school', p.school,
          'region', p.region, 'score', o.score,
          'total', cardinality(s.question_ids)),
        'outcome', case (case when m.recorded_run_id = r.id then m.outcome
            else 1 - m.outcome end)
          when 1 then 'win' when 0.5 then 'draw' else 'loss' end,
        'rating', m.rating_result -> (r.player_id::text),
        'settled_at', m.settled_at) order by m.settled_at)
      from public.ranked_matches m
      join public.ranked_runs o on o.id = case
        when m.challenger_run_id = r.id then m.recorded_run_id
        else m.challenger_run_id end
      join public.players p on p.id = o.player_id
      where m.settled_at is not null
        and (m.challenger_run_id = r.id or m.recorded_run_id = r.id)),
      '[]'::jsonb)
  )
  from public.ranked_runs r
  join public.ranked_sets s on s.id = r.set_id
  where r.id = p_run
$$;

-- End a run: questions not answered by now count as incorrect. Awards
-- XP; a challenger's run settles its match into both ratings.
create or replace function public._ranked_complete(p_run uuid)
returns jsonb
language plpgsql set search_path = ''
as $$
declare
  r public.ranked_runs%rowtype;
  m public.ranked_matches%rowtype;
  rec public.ranked_runs%rowtype;
  cfg public.ranked_config%rowtype;
  v_total integer;
  v_outcome numeric;
begin
  select * into r from public.ranked_runs where id = p_run for update;
  if r.status = 'complete' then
    return public._ranked_result(p_run);
  end if;
  select * into cfg from public.ranked_config;
  select cardinality(s.question_ids) into v_total
  from public.ranked_sets s where s.id = r.set_id;

  update public.ranked_answers set resolved_at = now(), correct = false
  where run_id = p_run and resolved_at is null;
  update public.ranked_runs set status = 'complete', completed_at = now(),
    started_at = coalesce(started_at, now()),
    score = (select count(*) from public.ranked_answers a
      where a.run_id = p_run and a.correct),
    answered = (select count(*) from public.ranked_answers a
      where a.run_id = p_run and a.answer is not null)
  where id = p_run
  returning * into r;

  -- XP straight away, whatever the result (the first player too).
  update public.ranked_runs set xp_awarded = case
      when r.answered = v_total then cfg.xp_finish else 0 end
      + cfg.xp_per_correct * r.score
  where id = p_run
  returning * into r;
  update public.players set xp = xp + r.xp_awarded where id = r.player_id;

  select * into m from public.ranked_matches mm
  where mm.challenger_run_id = p_run for update;
  if found then
    select * into rec from public.ranked_runs where id = m.recorded_run_id;
    v_outcome := case when rec.score > r.score then 1
      when rec.score = r.score then 0.5 else 0 end;
    update public.ranked_matches set outcome = v_outcome, settled_at = now(),
      rating_result = public._rating_apply_match(m.ladder_id, m.id,
        m.recorded_player, rec.started_at, m.recorded_rating, m.recorded_rd,
        m.recorded_volatility,
        m.challenger_player, r.started_at, m.challenger_rating,
        m.challenger_rd, m.challenger_volatility,
        v_outcome)
    where id = m.id;
  end if;
  return public._ranked_result(p_run);
end;
$$;

-- Housekeeping on every call: runs past their deadline end; reservations
-- never started lapse and disappear (the run returns to the pool and the
-- player is not marked as having seen the set).
-- shortcut: runs on app calls only; move to pg_cron when it is enabled.
create or replace function public._ranked_housekeeping()
returns void
language plpgsql set search_path = ''
as $$
declare
  v_id uuid;
  v_set uuid;
begin
  for v_id in
    select r.id from public.ranked_runs r
    where r.status = 'playing'
      and r.deadline_at + make_interval(secs => (select c.grace_ms
        from public.ranked_config c) / 1000.0) < now()
    order by r.deadline_at
    limit 20
    for update skip locked
  loop
    perform public._ranked_complete(v_id);
  end loop;

  for v_id, v_set in
    select r.id, r.set_id from public.ranked_runs r
    where r.status = 'reserved'
      and r.reserved_at + make_interval(secs => (select c.reservation_seconds
        from public.ranked_config c)) < now()
    limit 20
    for update skip locked
  loop
    delete from public.ranked_matches where challenger_run_id = v_id;
    delete from public.ranked_runs where id = v_id;
    -- A set dealt for a reservation that never started was never seen.
    delete from public.ranked_sets s where s.id = v_set
      and not exists (select 1 from public.ranked_runs x
        where x.set_id = s.id);
  end loop;
end;
$$;

-- --------------------------------------------------- app functions

-- The student's ranked ladders and their rating on each.
create or replace function public.ranked_ladders()
returns jsonb
language sql stable security definer set search_path = ''
as $$
  with me as (
    select pl.study_level from public.players pl where pl.id = auth.uid()
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', l.id,
    'kind', l.kind,
    'subject', l.subject,
    'population', cp.name,
    'eligible', cp.study_level = (select study_level from me),
    'open', l.active and (select bool_and((
        select count(*) from public.questions q
        where q.lifecycle = 'ranked_active' and q.active
          and q.format = 'mcq' and q.subject = b.key
      ) >= b.value::integer)
      from jsonb_each_text(l.blueprint) b),
    'set_size', l.set_size,
    'seconds', l.set_size * l.seconds_per_question,
    'rating', pr.rating,
    'rd', snap.rd,
    'matches', coalesce(pr.matches, 0),
    'provisional', snap.rd >= c.provisional_rd
  ) order by l.kind, l.subject), '[]'::jsonb)
  from public.ladders l
  join public.competition_populations cp on cp.id = l.population_id
  join public.rating_config c
    on c.formula_version = public.rating_formula_version()
  left join public.player_ratings pr
    on pr.player_id = auth.uid() and pr.ladder_id = l.id
  cross join lateral public._ranked_snapshot(auth.uid(), l.id) snap
$$;

-- Find match. Reserves the closest-rated eligible recorded run, or deals
-- a new set from the ranked pool when there is none. Says nothing about
-- the opponent (blind format). Resumes a run already reserved or playing.
-- Returns {run_id, total, seconds} or {error}.
create or replace function public.ranked_find_match(p_ladder text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  l public.ladders%rowtype;
  cfg public.ranked_config%rowtype;
  v_level text;
  v_centre text;
  v_run uuid;
  v_set uuid;
  rec record;
  me record;
  v_ids text[] := '{}';
  v_part text[];
  b record;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  select pl.study_level, pl.centre_code into v_level, v_centre
  from public.players pl where pl.id = v_uid;
  if not found then
    raise exception 'player profile missing' using errcode = 'P0002';
  end if;
  select * into l from public.ladders where id = p_ladder;
  if not found or not l.active then
    return jsonb_build_object('error', 'closed');
  end if;
  if v_level is distinct from (select cp.study_level
    from public.competition_populations cp where cp.id = l.population_id) then
    return jsonb_build_object('error', 'not_eligible');
  end if;
  select * into cfg from public.ranked_config;

  perform public._ranked_housekeeping();

  -- One run at a time, on any ladder: resume it.
  select r.id into v_run from public.ranked_runs r
  where r.player_id = v_uid and r.status in ('reserved', 'playing')
  order by r.reserved_at desc limit 1;
  if found then
    return (select jsonb_build_object('run_id', r.id,
        'ladder_id', r.ladder_id, 'total', cardinality(s.question_ids),
        'seconds', extract(epoch from s.duration)::integer)
      from public.ranked_runs r join public.ranked_sets s on s.id = r.set_id
      where r.id = v_run);
  end if;

  select * into me from public._ranked_snapshot(v_uid, p_ladder);

  -- An eligible recorded run: usable, within range, a set this student
  -- has never seen, not an opponent met recently; another school first.
  select r.id, r.set_id, r.player_id, r.snapshot_rating, r.snapshot_rd,
    r.snapshot_volatility into rec
  from public.ranked_runs r
  join public.ranked_sets s on s.id = r.set_id
  join public.players owner on owner.id = r.player_id
  where r.ladder_id = p_ladder
    and r.status = 'complete'
    and r.player_id <> v_uid
    and abs(r.snapshot_rating - me.rating) <= cfg.search_range
    and public._ranked_run_usable(r.id)
    and not exists (select 1 from public.ranked_answers a
      join public.ranked_runs mine on mine.id = a.run_id
      where mine.player_id = v_uid and a.question_id = any (s.question_ids))
    and not exists (select 1 from public.ranked_matches pm
      where pm.ladder_id = p_ladder
        and pm.created_at > now() - cfg.rematch_window
        and ((pm.recorded_player = v_uid and pm.challenger_player = r.player_id)
          or (pm.challenger_player = v_uid
            and pm.recorded_player = r.player_id)))
  order by (owner.centre_code is not null
      and owner.centre_code = v_centre),
    abs(r.snapshot_rating - me.rating), r.completed_at
  limit 1
  for update of r skip locked;

  if found then
    insert into public.ranked_runs (ladder_id, set_id, player_id,
      snapshot_rating, snapshot_rd, snapshot_volatility)
    values (p_ladder, rec.set_id, v_uid, me.rating, me.rd, me.volatility)
    returning id into v_run;
    insert into public.ranked_matches (ladder_id, set_id, recorded_run_id,
      challenger_run_id, recorded_player, challenger_player,
      recorded_rating, recorded_rd, recorded_volatility,
      challenger_rating, challenger_rd, challenger_volatility)
    values (p_ladder, rec.set_id, rec.id, v_run, rec.player_id, v_uid,
      rec.snapshot_rating, rec.snapshot_rd, rec.snapshot_volatility,
      me.rating, me.rd, me.volatility);
    v_set := rec.set_id;
  else
    -- A new set by blueprint, from ranked-active questions only;
    -- questions this student was already served go last.
    for b in select key, value::integer n from jsonb_each_text(l.blueprint)
    loop
      select array_agg(x.id) into v_part from (
        select q.id from public.questions q
        where q.lifecycle = 'ranked_active' and q.active
          and q.format = 'mcq' and q.subject = b.key
        order by exists (select 1 from public.ranked_answers a
            join public.ranked_runs mine on mine.id = a.run_id
            where mine.player_id = v_uid and a.question_id = q.id),
          random()
        limit b.n) x;
      if coalesce(cardinality(v_part), 0) < b.n then
        return jsonb_build_object('error', 'pool_empty');
      end if;
      v_ids := v_ids || v_part;
    end loop;
    select array_agg(x order by random()) into v_ids from unnest(v_ids) x;

    insert into public.ranked_sets (ladder_id, blueprint, question_ids,
      duration, expires_at)
    values (p_ladder, l.blueprint, v_ids,
      make_interval(secs => cardinality(v_ids) * l.seconds_per_question),
      now() + cfg.set_life)
    returning id into v_set;
    insert into public.ranked_runs (ladder_id, set_id, player_id,
      snapshot_rating, snapshot_rd, snapshot_volatility)
    values (p_ladder, v_set, v_uid, me.rating, me.rd, me.volatility)
    returning id into v_run;
  end if;

  return (select jsonb_build_object('run_id', v_run, 'ladder_id', p_ladder,
      'total', cardinality(s.question_ids),
      'seconds', extract(epoch from s.duration)::integer)
    from public.ranked_sets s where s.id = v_set);
end;
$$;

-- Start or continue: serves the question now open (again, after a
-- reconnect) or the next one. The first call starts the match clock.
-- After the last answer, or past the deadline, the run ends and its
-- result comes back.
-- Returns {done: false, index, total, remaining_ms, question: {id,
-- subject, prompt, options}} or {done: true, result} or {error}.
create or replace function public.ranked_next(p_run uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  r public.ranked_runs%rowtype;
  s public.ranked_sets%rowtype;
  a public.ranked_answers%rowtype;
  q public.questions%rowtype;
begin
  perform public._ranked_housekeeping();
  select * into r from public.ranked_runs
  where id = p_run and player_id = auth.uid() for update;
  if not found then
    -- Never started within the reservation time: it lapsed.
    return jsonb_build_object('error', 'lapsed');
  end if;
  if r.status = 'complete' then
    return jsonb_build_object('done', true,
      'result', public._ranked_result(p_run));
  end if;
  select * into s from public.ranked_sets where id = r.set_id;
  if r.status = 'reserved' then
    update public.ranked_runs set status = 'playing', started_at = now(),
      deadline_at = now() + s.duration
    where id = p_run
    returning * into r;
  end if;
  if now() > r.deadline_at then
    return jsonb_build_object('done', true,
      'result', public._ranked_complete(p_run));
  end if;

  select * into a from public.ranked_answers
  where run_id = p_run order by idx desc limit 1;
  if not found or a.resolved_at is not null then
    if coalesce(a.idx + 1, 0) >= cardinality(s.question_ids) then
      return jsonb_build_object('done', true,
        'result', public._ranked_complete(p_run));
    end if;
    insert into public.ranked_answers (run_id, idx, question_id)
    values (p_run, coalesce(a.idx + 1, 0),
      s.question_ids[coalesce(a.idx + 1, 0) + 1])
    returning * into a;
  end if;

  select * into q from public.questions where id = a.question_id;
  return jsonb_build_object(
    'done', false,
    'index', a.idx,
    'total', cardinality(s.question_ids),
    'remaining_ms', greatest(0,
      (extract(epoch from r.deadline_at - now()) * 1000)::integer),
    'question', jsonb_build_object('id', q.id, 'subject', q.subject,
      'prompt', q.prompt, 'options', to_jsonb(q.options)));
end;
$$;

-- Lock in the answer to the question served at p_index. Accepted once,
-- only for that question, only while the match is open. Marked on the
-- server and never reported back before the result.
-- Returns {locked: true} or {error}.
create or replace function public.ranked_answer(
  p_run uuid, p_index integer, p_answer integer,
  p_client_answered_at timestamptz default null
)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  r public.ranked_runs%rowtype;
  a public.ranked_answers%rowtype;
begin
  if p_answer is null or p_answer not between 0 and 3 then
    raise exception 'answer must be 0 to 3' using errcode = '22023';
  end if;
  select * into r from public.ranked_runs
  where id = p_run and player_id = auth.uid() for update;
  if not found or r.status <> 'playing' then
    return jsonb_build_object('error', 'not_playing');
  end if;
  if now() > r.deadline_at + make_interval(secs => (select c.grace_ms
    from public.ranked_config c) / 1000.0) then
    perform public._ranked_complete(p_run);
    return jsonb_build_object('error', 'deadline');
  end if;
  select * into a from public.ranked_answers
  where run_id = p_run and idx = p_index for update;
  if not found then
    return jsonb_build_object('error', 'not_served');
  end if;
  if a.resolved_at is not null then
    return jsonb_build_object('error', 'already_answered');
  end if;

  update public.ranked_answers set resolved_at = now(),
    server_received_at = now(),
    client_answered_at = p_client_answered_at,
    answer = p_answer,
    correct = p_answer = (select q.answer_index from public.questions q
      where q.id = a.question_id),
    elapsed_ms = (extract(epoch from now() - a.served_at) * 1000)::integer
  where run_id = p_run and idx = p_index;
  return jsonb_build_object('locked', true);
end;
$$;

-- The student's ranked runs, newest first, with results that arrived
-- later (when someone played their recorded run).
create or replace function public.my_ranked_runs(p_limit integer default 30)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
  perform public._ranked_housekeeping();
  return coalesce((select jsonb_agg(public._ranked_result(x.id)
      order by x.reserved_at desc)
    from (select r.id, r.reserved_at from public.ranked_runs r
      where r.player_id = auth.uid()
      order by r.reserved_at desc
      limit least(greatest(coalesce(p_limit, 30), 1), 100)) x), '[]'::jsonb);
end;
$$;

-- ------------------------------------------------------- privileges

revoke all on function public.ranked_answers_guard() from public, anon,
  authenticated;
revoke all on function public._ranked_snapshot(uuid, text) from public, anon,
  authenticated;
revoke all on function public._ranked_run_usable(uuid) from public, anon,
  authenticated;
revoke all on function public._ranked_result(uuid) from public, anon,
  authenticated;
revoke all on function public._ranked_complete(uuid) from public, anon,
  authenticated;
revoke all on function public._ranked_housekeeping() from public, anon,
  authenticated;
revoke all on function public.ranked_ladders() from public, anon;
grant execute on function public.ranked_ladders() to authenticated;
revoke all on function public.ranked_find_match(text) from public, anon;
grant execute on function public.ranked_find_match(text) to authenticated;
revoke all on function public.ranked_next(uuid) from public, anon;
grant execute on function public.ranked_next(uuid) to authenticated;
revoke all on function public.ranked_answer(uuid, integer, integer,
  timestamptz) from public, anon;
grant execute on function public.ranked_answer(uuid, integer, integer,
  timestamptz) to authenticated;
revoke all on function public.my_ranked_runs(integer) from public, anon;
grant execute on function public.my_ranked_runs(integer) to authenticated;
