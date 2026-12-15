-- Mind Arena competitive foundation: the sealed question lifecycle and the
-- Glicko-2 rating engine (variant D, play-order replay, append-only ledger).
--
-- Implements the Decided parts of docs/competitive-system.md:
--   * "Question lifecycle and the sealed ranked pool"
--   * "Rating model: asynchronous Glicko-2", "Play-order replay architecture",
--     "The rating ledger", "Rating history events"
-- Ranked matches themselves (question sets, recorded runs, serving
-- questions, answers, settlement) come in a later file and call
-- _rating_apply_match() here.
--
-- Run order: schema.sql, topics.sql, questions.sql, THIS FILE, mastery.sql.
-- (mastery.sql's submit_attempts() relies on the lifecycle column.) Safe to
-- run again: it only adds tables, columns and rows and replaces functions.
--
-- Security model
--   * Questions in Unreleased, Ranked active or Retiring are invisible to the
--     app: the only read policy on questions admits Practice and Retired.
--     Every security-definer function that reads questions must check the
--     lifecycle itself, because those functions bypass row security.
--   * Rating tables have row security on and no policies: the app reads
--     ratings only through my_ratings() and my_rating_ledger().
--   * Every function that changes ratings is internal (no execute grant to
--     anon or authenticated) and is called by other server functions or by a
--     reviewer with database access.
--
-- Numbers marked "Proposed" in rating_config are open configuration values
-- (docs: area 3). Changing them means a new formula_version, applied by an
-- explicit, recorded rebuild, never by editing a row in place.

-- ================================================== question lifecycle

-- unreleased     never exposed; answers server-side; may be promoted
-- ranked_active  in new ranked sets; never in practice
-- retiring       no new sets; existing sets finish
-- retired        permanently out of ranked play; practice material
-- practice       never meant for ranked play
-- First run only: existing rows become 'practice', except the draft bank
-- (ids like MA-1.1-01-Q01). bank.sql was loaded on 2026-12-12, before the
-- lifecycle existed, so those rows are sealed as 'unreleased' here. Whether
-- they count as exposed is an open decision (docs: "Open: the Form 4 bank's
-- exposure"); unreleased keeps both outcomes possible, practice would not.
do $$
begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'questions'
      and column_name = 'lifecycle'
  ) then
    alter table public.questions
      add column lifecycle text not null default 'practice';
    update public.questions set lifecycle = 'unreleased'
    where id ~ '^[A-Z]{2}-.+-Q[0-9]+$';
  end if;
end;
$$;
alter table public.questions
  add column if not exists lifecycle_changed_at timestamptz,
  add column if not exists ranked_promoted_at timestamptz;
-- From now on a row inserted without a lifecycle is sealed: forgetting the
-- column must fail closed.
alter table public.questions alter column lifecycle set default 'unreleased';
alter table public.questions drop constraint if exists questions_lifecycle_check;
alter table public.questions add constraint questions_lifecycle_check check (
  lifecycle in ('unreleased', 'ranked_active', 'retiring', 'retired',
                'practice')
);
create index if not exists questions_lifecycle_idx
  on public.questions (lifecycle);

-- Allowed moves, and the content freeze once a question has been ranked.
create or replace function public.questions_lifecycle_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  -- Columns that may still change after promotion: they never affect
  -- marking. Everything else (prompt, options, answers, tags, format...) is
  -- frozen, so a question in an immutable set can never change under it.
  v_free text[] := array['explanation', 'tip', 'active', 'updated_at',
    'lifecycle', 'lifecycle_changed_at', 'ranked_promoted_at'];
begin
  if tg_op = 'DELETE' then
    if old.lifecycle in ('ranked_active', 'retiring', 'retired') then
      raise exception 'question % has been ranked and cannot be deleted',
        old.id using errcode = '42501';
    end if;
    return old;
  end if;

  if tg_op = 'INSERT' then
    if new.lifecycle not in ('unreleased', 'practice') then
      raise exception 'new questions start as unreleased or practice, not %',
        new.lifecycle using errcode = '23514';
    end if;
    new.lifecycle_changed_at := now();
    return new;
  end if;

  if new.lifecycle is distinct from old.lifecycle then
    if (old.lifecycle, new.lifecycle) not in (
      ('unreleased', 'ranked_active'),
      ('unreleased', 'practice'),
      ('ranked_active', 'retiring'),
      ('retiring', 'retired')
    ) then
      raise exception 'question % cannot move from % to %',
        old.id, old.lifecycle, new.lifecycle using errcode = '42501';
    end if;
    new.lifecycle_changed_at := now();
    if new.lifecycle = 'ranked_active' then
      new.ranked_promoted_at := now();
    end if;
  end if;

  if old.lifecycle in ('ranked_active', 'retiring', 'retired')
    and (to_jsonb(new) - v_free) is distinct from (to_jsonb(old) - v_free)
  then
    raise exception 'question % has been ranked; its content is frozen',
      old.id using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists questions_lifecycle_guard on public.questions;
create trigger questions_lifecycle_guard
  before insert or update or delete on public.questions
  for each row execute function public.questions_lifecycle_guard();

-- updated_at also moves when the lifecycle changes, so phones pick up a
-- question the moment it retires into practice. (mastery.sql redefines this
-- with its extra columns and keeps lifecycle.)
create or replace function public.questions_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (
    new.subject, new.topics, new.prompt, new.options, new.answer_index,
    new.explanation, new.tip, new.difficulty, new.active, new.lifecycle
  ) is not distinct from (
    old.subject, old.topics, old.prompt, old.options, old.answer_index,
    old.explanation, old.tip, old.difficulty, old.active, old.lifecycle
  ) then
    new.updated_at := old.updated_at;
  else
    new.updated_at := now();
  end if;
  return new;
end;
$$;

-- The boundary itself: the app can read only practice-eligible rows.
drop policy if exists "questions: anyone can read" on public.questions;
drop policy if exists "questions: practice-eligible only" on public.questions;
create policy "questions: practice-eligible only" on public.questions
  for select to anon, authenticated
  using (lifecycle in ('practice', 'retired'));

-- ============================================ populations and ladders

create table if not exists public.competition_populations (
  id text primary key check (id ~ '^[a-z0-9_]{1,40}$'),
  name text not null,
  curriculum text not null,
  -- players.study_level that belongs to this population
  study_level text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.ladders (
  id text primary key check (id ~ '^[a-z0-9_]{1,40}/[a-zA-Z0-9_]{1,40}$'),
  population_id text not null references public.competition_populations (id),
  kind text not null check (kind in ('overall', 'subject')),
  -- questions.subject for a subject ladder; null for overall
  subject text,
  -- Which formats launch first is open, so nothing is switched on yet.
  active boolean not null default false,
  created_at timestamptz not null default now(),
  check ((kind = 'subject') = (subject is not null)),
  unique (population_id, kind, subject)
);

-- Launch population (Decided): Form 4, BGCSE.
insert into public.competition_populations (id, name, curriculum, study_level)
values ('bgcse_form4', 'Form 4', 'BGCSE', 'form4')
on conflict (id) do nothing;
insert into public.ladders (id, population_id, kind, subject) values
  ('bgcse_form4/overall', 'bgcse_form4', 'overall', null),
  ('bgcse_form4/math', 'bgcse_form4', 'subject', 'math'),
  ('bgcse_form4/science', 'bgcse_form4', 'subject', 'science')
on conflict (id) do nothing;

alter table public.competition_populations enable row level security;
alter table public.ladders enable row level security;
drop policy if exists "populations: anyone can read"
  on public.competition_populations;
create policy "populations: anyone can read" on public.competition_populations
  for select to anon, authenticated using (true);
drop policy if exists "ladders: anyone can read" on public.ladders;
create policy "ladders: anyone can read" on public.ladders
  for select to anon, authenticated using (true);
revoke insert, update, delete on public.competition_populations
  from anon, authenticated;
revoke insert, update, delete on public.ladders from anon, authenticated;

-- ======================================================= rating config

create table if not exists public.rating_config (
  formula_version integer primary key,
  -- Proposed constants (open, area 3).
  initial_rating double precision not null,
  initial_rd double precision not null,
  initial_volatility double precision not null,
  tau double precision not null,
  rd_period_days double precision not null,
  max_rd double precision not null,
  -- Proposed: Provisional while RD >= this.
  provisional_rd double precision not null,
  note text not null,
  created_at timestamptz not null default now()
);

insert into public.rating_config (formula_version, initial_rating,
  initial_rd, initial_volatility, tau, rd_period_days, max_rd, provisional_rd,
  note)
values (1, 1500, 350, 0.06, 0.5, 7, 350, 110,
  'Glicko-2 variant D (Decided 2026-12-13); constants Proposed.')
on conflict (formula_version) do nothing;

alter table public.rating_config enable row level security;
revoke all on public.rating_config from anon, authenticated;

create or replace function public.rating_formula_version()
returns integer
language sql
immutable
set search_path = ''
as $$ select 1 $$;

-- ===================================================== rating tables

-- Current rating cache, one row per player per ladder. Rebuildable from
-- rating_events at any time; locked during settlement.
create table if not exists public.player_ratings (
  player_id uuid not null references public.players (id) on delete cascade,
  ladder_id text not null references public.ladders (id),
  formula_version integer not null,
  rating double precision not null,
  rd double precision not null,
  volatility double precision not null,
  -- Play time of the last counted event; RD grows from here.
  last_played_at timestamptz,
  matches integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (player_id, ladder_id)
);

-- One rating event per player per ranked match per ladder.
create table if not exists public.rating_events (
  id bigint generated always as identity primary key,
  ladder_id text not null references public.ladders (id),
  player_id uuid not null references public.players (id) on delete cascade,
  match_id uuid not null,
  -- Immutable inputs.
  played_at timestamptz not null,
  own_rating double precision not null,
  own_rd double precision not null,
  own_volatility double precision not null,
  opp_rating double precision not null,
  opp_rd double precision not null,
  opp_volatility double precision not null,
  score numeric not null check (score in (0, 0.5, 1)),
  settled_at timestamptz not null default now(),
  formula_version integer not null,
  -- Derived checkpoint, rewritten only by replay.
  rating_after double precision,
  rd_after double precision,
  volatility_after double precision,
  revision integer not null default 0,
  last_replayed_at timestamptz,
  unique (ladder_id, player_id, match_id)
);

create index if not exists rating_events_order_idx
  on public.rating_events (ladder_id, player_id, played_at, match_id);

-- Append-only corrections to how an earlier event counts in replay. 'void'
-- removes the match's contribution (area 4 decides when; recalculating
-- instead of removing is open).
create table if not exists public.rating_corrections (
  id bigint generated always as identity primary key,
  ladder_id text not null references public.ladders (id),
  match_id uuid not null,
  kind text not null check (kind in ('void')),
  reason text not null check (char_length(btrim(reason)) between 1 and 500),
  created_by text not null default current_user,
  created_at timestamptz not null default now(),
  unique (ladder_id, match_id, kind)
);

-- The player-facing ledger. Append-only; 1500 + sum(delta) = current rating.
create table if not exists public.rating_ledger (
  id bigint generated always as identity primary key,
  ladder_id text not null references public.ladders (id),
  player_id uuid not null references public.players (id) on delete cascade,
  seq integer not null,
  kind text not null check (kind in ('match', 'recalc', 'correction')),
  -- The match itself, or the match that caused the recalculation/correction.
  match_id uuid not null,
  delta double precision not null,
  rating_after double precision not null,
  -- [{match_id, before, after}] contributions that changed.
  affected jsonb not null default '[]',
  reason text,
  created_at timestamptz not null default now(),
  unique (ladder_id, player_id, seq)
);

create or replace function public.competitive_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception '% is append-only', tg_table_name using errcode = '42501';
end;
$$;

drop trigger if exists rating_ledger_append_only on public.rating_ledger;
create trigger rating_ledger_append_only
  before update or delete on public.rating_ledger
  for each row execute function public.competitive_append_only();
drop trigger if exists rating_corrections_append_only
  on public.rating_corrections;
create trigger rating_corrections_append_only
  before update or delete on public.rating_corrections
  for each row execute function public.competitive_append_only();

-- Rating events: inputs never change; only the checkpoint does. Deleting a
-- player still removes theirs (cascade), like attempts.
create or replace function public.rating_events_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (new.ladder_id, new.player_id, new.match_id, new.played_at,
      new.own_rating, new.own_rd, new.own_volatility, new.opp_rating,
      new.opp_rd, new.opp_volatility, new.score, new.settled_at,
      new.formula_version)
    is distinct from
     (old.ladder_id, old.player_id, old.match_id, old.played_at,
      old.own_rating, old.own_rd, old.own_volatility, old.opp_rating,
      old.opp_rd, old.opp_volatility, old.score, old.settled_at,
      old.formula_version)
  then
    raise exception 'rating event inputs are immutable'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists rating_events_guard on public.rating_events;
create trigger rating_events_guard
  before update on public.rating_events
  for each row execute function public.rating_events_guard();

alter table public.player_ratings enable row level security;
alter table public.rating_events enable row level security;
alter table public.rating_corrections enable row level security;
alter table public.rating_ledger enable row level security;
revoke all on public.player_ratings from anon, authenticated;
revoke all on public.rating_events from anon, authenticated;
revoke all on public.rating_corrections from anon, authenticated;
revoke all on public.rating_ledger from anon, authenticated;

-- ===================================================== Glicko-2 maths
-- Glickman (2012), on the Glicko-2 scale: mu = (r - 1500) / 173.7178,
-- phi = RD / 173.7178. Matches scratchpad rating_sim/variants.py, variant D.

create or replace function public.glicko_g(p_phi double precision)
returns double precision
language sql
immutable
set search_path = ''
as $$ select 1 / sqrt(1 + 3 * p_phi * p_phi / (pi() * pi())) $$;

create or replace function public._glicko_f(
  x double precision, a double precision, p_delta double precision,
  p_phi double precision, p_v double precision, p_tau double precision
)
returns double precision
language sql
immutable
set search_path = ''
as $$
  select exp(x) * (p_delta * p_delta - p_phi * p_phi - p_v - exp(x))
           / (2 * (p_phi * p_phi + p_v + exp(x)) ^ 2)
         - (x - a) / (p_tau * p_tau)
$$;

-- New volatility (Illinois algorithm, tolerance 1e-6).
create or replace function public.glicko_volatility(
  p_sigma double precision, p_phi double precision, p_v double precision,
  p_delta double precision, p_tau double precision
)
returns double precision
language plpgsql
immutable
set search_path = ''
as $$
declare
  a double precision := ln(p_sigma * p_sigma);
  va double precision;
  vb double precision;
  vc double precision;
  fa double precision;
  fb double precision;
  fc double precision;
  k integer := 1;
begin
  va := a;
  if p_delta * p_delta > p_phi * p_phi + p_v then
    vb := ln(p_delta * p_delta - p_phi * p_phi - p_v);
  else
    while public._glicko_f(a - k * p_tau, a, p_delta, p_phi, p_v, p_tau) < 0
    loop
      k := k + 1;
    end loop;
    vb := a - k * p_tau;
  end if;
  fa := public._glicko_f(va, a, p_delta, p_phi, p_v, p_tau);
  fb := public._glicko_f(vb, a, p_delta, p_phi, p_v, p_tau);
  while abs(vb - va) > 1e-6 loop
    vc := va + (va - vb) * fa / (fb - fa);
    fc := public._glicko_f(vc, a, p_delta, p_phi, p_v, p_tau);
    if fc * fb <= 0 then
      va := vb;
      fa := fb;
    else
      fa := fa / 2;
    end if;
    vb := vc;
    fb := fc;
  end loop;
  return exp(va / 2);
end;
$$;

-- RD grows with elapsed time only; the rating never moves (Decided).
create or replace function public.rating_inflate_rd(
  p_rd double precision, p_volatility double precision,
  p_from timestamptz, p_to timestamptz, p_formula integer default 1
)
returns double precision
language sql
stable
set search_path = ''
as $$
  select least(
    sqrt(p_rd * p_rd + (p_volatility * 173.7178) ^ 2
      * greatest(0, extract(epoch from (p_to - p_from)) / 86400.0)
      / c.rd_period_days),
    c.max_rd)
  from public.rating_config c where c.formula_version = p_formula
$$;

-- One variant D update. p_rd is already inflated to the match's play time.
-- Expected result: own rating (from replay) against the opponent's
-- snapshot. No per-game RD increase.
create or replace function public.glicko_step_d(
  p_rating double precision, p_rd double precision,
  p_volatility double precision,
  p_opp_rating double precision, p_opp_rd double precision,
  p_score double precision, p_formula integer default 1,
  out rating double precision, out rd double precision,
  out volatility double precision
)
language plpgsql
stable
set search_path = ''
as $$
declare
  s constant double precision := 173.7178;
  mu double precision := (p_rating - 1500) / s;
  phi double precision := p_rd / s;
  gg double precision := public.glicko_g(p_opp_rd / s);
  e double precision;
  v double precision;
  phi_new double precision;
  v_tau double precision;
begin
  select c.tau into v_tau from public.rating_config c
  where c.formula_version = p_formula;
  e := 1 / (1 + exp(-gg * (mu - (p_opp_rating - 1500) / s)));
  v := 1 / (gg * gg * e * (1 - e));
  volatility := public.glicko_volatility(p_volatility, phi, v,
    v * gg * (p_score - e), v_tau);
  phi_new := 1 / sqrt(1 / (phi * phi) + 1 / v);
  rating := 1500 + s * (mu + phi_new * phi_new * gg * (p_score - e));
  rd := s * phi_new;
end;
$$;

-- ===================================================== play-order replay

-- Counted events (not voided) of a player on a ladder, in play order, with
-- each one's contribution (its rating_after minus the previous counted one).
create or replace function public._rating_contributions(
  p_player uuid, p_ladder text
)
returns table (match_id uuid, played_at timestamptz, contribution double precision)
language sql
stable
set search_path = ''
as $$
  select e.match_id, e.played_at,
    e.rating_after - coalesce(
      lag(e.rating_after) over (order by e.played_at, e.match_id),
      (select c.initial_rating from public.rating_config c
       where c.formula_version = public.rating_formula_version()))
  from public.rating_events e
  where e.player_id = p_player and e.ladder_id = p_ladder
    and not exists (
      select 1 from public.rating_corrections rc
      where rc.ladder_id = e.ladder_id and rc.match_id = e.match_id
        and rc.kind = 'void')
$$;

-- Replay a player's ladder history from play-order key (p_from_at,
-- p_from_match) onwards (null = from the start). Writes each event's
-- checkpoint when p_write; otherwise only compares and returns the number of
-- checkpoints that would change (0 = stored history is exact). Voided events
-- are skipped as if never played: their checkpoint carries the state
-- forward and RD keeps growing from the last counted event.
create or replace function public._rating_replay(
  p_player uuid, p_ladder text, p_from_at timestamptz, p_from_match uuid,
  p_write boolean
)
returns integer
language plpgsql
set search_path = ''
as $$
declare
  cfg public.rating_config%rowtype;
  st_rating double precision;
  st_rd double precision;
  st_vol double precision;
  st_at timestamptz;
  ev record;
  nxt record;
  v_rd double precision;
  v_changed integer := 0;
  v_counted integer := 0;
begin
  select * into cfg from public.rating_config c
  where c.formula_version = public.rating_formula_version();

  -- State before the replay point: the last counted event before it.
  select e.rating_after, e.rd_after, e.volatility_after, e.played_at
  into st_rating, st_rd, st_vol, st_at
  from public.rating_events e
  where e.player_id = p_player and e.ladder_id = p_ladder
    and p_from_at is not null
    and (e.played_at, e.match_id) < (p_from_at, p_from_match)
    and not exists (select 1 from public.rating_corrections rc
      where rc.ladder_id = e.ladder_id and rc.match_id = e.match_id
        and rc.kind = 'void')
  order by e.played_at desc, e.match_id desc
  limit 1;
  if not found then
    st_rating := cfg.initial_rating;
    st_rd := cfg.initial_rd;
    st_vol := cfg.initial_volatility;
    st_at := null;
  end if;

  for ev in
    select e.id, e.match_id, e.played_at, e.opp_rating, e.opp_rd, e.score,
      e.rating_after, e.rd_after, e.volatility_after,
      exists (select 1 from public.rating_corrections rc
        where rc.ladder_id = e.ladder_id and rc.match_id = e.match_id
          and rc.kind = 'void') as voided
    from public.rating_events e
    where e.player_id = p_player and e.ladder_id = p_ladder
      and (p_from_at is null
        or (e.played_at, e.match_id) >= (p_from_at, p_from_match))
    order by e.played_at, e.match_id
  loop
    if not ev.voided then
      v_rd := case when st_at is null then st_rd
        else public.rating_inflate_rd(st_rd, st_vol, st_at, ev.played_at)
        end;
      select * into nxt from public.glicko_step_d(st_rating, v_rd, st_vol,
        ev.opp_rating, ev.opp_rd, ev.score::double precision);
      st_rating := nxt.rating;
      st_rd := nxt.rd;
      st_vol := nxt.volatility;
      st_at := ev.played_at;
      v_counted := v_counted + 1;
    end if;
    if (ev.rating_after, ev.rd_after, ev.volatility_after)
      is distinct from (st_rating, st_rd, st_vol) then
      v_changed := v_changed + 1;
      if p_write then
        update public.rating_events
        set rating_after = st_rating, rd_after = st_rd,
          volatility_after = st_vol,
          revision = revision + case when ev.rating_after is null then 0
            else 1 end,
          last_replayed_at = now()
        where id = ev.id;
      end if;
    end if;
  end loop;

  if p_write then
    -- Refresh the cache from the last counted event.
    update public.player_ratings pr
    set rating = coalesce(x.rating_after, cfg.initial_rating),
      rd = coalesce(x.rd_after, cfg.initial_rd),
      volatility = coalesce(x.volatility_after, cfg.initial_volatility),
      last_played_at = x.played_at,
      matches = (select count(*) from public._rating_contributions(
        p_player, p_ladder)),
      formula_version = cfg.formula_version,
      updated_at = now()
    from (select null::int as dummy) d
    left join lateral (
      select e.rating_after, e.rd_after, e.volatility_after, e.played_at
      from public.rating_events e
      where e.player_id = p_player and e.ladder_id = p_ladder
        and not exists (select 1 from public.rating_corrections rc
          where rc.ladder_id = e.ladder_id and rc.match_id = e.match_id
            and rc.kind = 'void')
      order by e.played_at desc, e.match_id desc
      limit 1
    ) x on true
    where pr.player_id = p_player and pr.ladder_id = p_ladder;
  end if;
  return v_changed;
end;
$$;

-- Snapshot of contributions as jsonb {match_id: contribution}.
create or replace function public._rating_contribution_map(
  p_player uuid, p_ladder text
)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(c.match_id::text, c.contribution), '{}')
  from public._rating_contributions(p_player, p_ladder) c
$$;

-- Append ledger entries after a change to one player's history.
--   p_kind 'match': p_match is a newly settled match. Writes its match
--     adjustment, plus a recalculation entry if later contributions changed.
--   p_kind 'correction': p_match was voided. Writes one correction entry for
--     the whole change, listing every affected contribution.
create or replace function public._rating_ledger_append(
  p_player uuid, p_ladder text, p_kind text, p_match uuid,
  p_before jsonb, p_reason text
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_after jsonb := public._rating_contribution_map(p_player, p_ladder);
  v_base double precision;
  v_seq integer;
  v_own double precision := 0;
  v_total double precision := 0;
  v_affected jsonb := '[]';
  k text;
  o double precision;
  n double precision;
begin
  select coalesce(max(l.seq), 0), coalesce(
      (select l2.rating_after from public.rating_ledger l2
       where l2.player_id = p_player and l2.ladder_id = p_ladder
       order by l2.seq desc limit 1),
      (select c.initial_rating from public.rating_config c
       where c.formula_version = public.rating_formula_version()))
  into v_seq, v_base
  from public.rating_ledger l
  where l.player_id = p_player and l.ladder_id = p_ladder;

  -- Every contribution that changed, old and new (absent = 0).
  for k in
    select key from jsonb_object_keys(p_before) key
    union
    select key from jsonb_object_keys(v_after) key
  loop
    o := coalesce((p_before ->> k)::double precision, 0);
    n := coalesce((v_after ->> k)::double precision, 0);
    v_total := v_total + (n - o);
    if p_kind = 'match' and k = p_match::text then
      v_own := n;
    elsif abs(n - o) > 1e-9 then
      v_affected := v_affected || jsonb_build_object(
        'match_id', k, 'before', o, 'after', n);
    end if;
  end loop;

  if p_kind = 'match' then
    insert into public.rating_ledger (ladder_id, player_id, seq, kind,
      match_id, delta, rating_after)
    values (p_ladder, p_player, v_seq + 1, 'match', p_match, v_own,
      v_base + v_own);
    if jsonb_array_length(v_affected) > 0 then
      insert into public.rating_ledger (ladder_id, player_id, seq, kind,
        match_id, delta, rating_after, affected, reason)
      values (p_ladder, p_player, v_seq + 2, 'recalc', p_match,
        v_total - v_own, v_base + v_total, v_affected,
        'an earlier match settled late');
    end if;
  else
    insert into public.rating_ledger (ladder_id, player_id, seq, kind,
      match_id, delta, rating_after, affected, reason)
    values (p_ladder, p_player, v_seq + 1, 'correction', p_match, v_total,
      v_base + v_total, v_affected, p_reason);
  end if;

  return jsonb_build_object('match', v_own, 'recalc', v_total - v_own,
    'net', v_total, 'rating_after', v_base + v_total);
end;
$$;

-- Lock both players' rating rows on a ladder, creating them if new. Always
-- in player-id order, so concurrent settlements cannot deadlock.
create or replace function public._rating_lock_pair(
  p_ladder text, p_a uuid, p_b uuid
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  cfg public.rating_config%rowtype;
begin
  select * into cfg from public.rating_config c
  where c.formula_version = public.rating_formula_version();
  insert into public.player_ratings (player_id, ladder_id, formula_version,
    rating, rd, volatility)
  values
    (p_a, p_ladder, cfg.formula_version, cfg.initial_rating, cfg.initial_rd,
     cfg.initial_volatility),
    (p_b, p_ladder, cfg.formula_version, cfg.initial_rating, cfg.initial_rd,
     cfg.initial_volatility)
  on conflict (player_id, ladder_id) do nothing;
  perform 1 from public.player_ratings pr
  where pr.ladder_id = p_ladder and pr.player_id in (p_a, p_b)
  order by pr.player_id
  for update;
end;
$$;

-- Settle one ranked match into both players' rating histories, in one
-- transaction (the caller's). Called by the ranked-match settlement
-- function, never by the app. Snapshots are the immutable ones stored on
-- the match. p_score_a is 1, 0.5 or 0 from player A's side.
create or replace function public._rating_apply_match(
  p_ladder text, p_match uuid,
  p_a uuid, p_a_played timestamptz,
  p_a_rating double precision, p_a_rd double precision,
  p_a_volatility double precision,
  p_b uuid, p_b_played timestamptz,
  p_b_rating double precision, p_b_rd double precision,
  p_b_volatility double precision,
  p_score_a numeric
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_before jsonb;
  v_out jsonb := '{}';
  side record;
begin
  if p_a = p_b then
    raise exception 'a player cannot play themselves' using errcode = '22023';
  end if;
  if p_score_a not in (0, 0.5, 1) then
    raise exception 'score must be 0, 0.5 or 1' using errcode = '22023';
  end if;
  if not exists (select 1 from public.ladders l where l.id = p_ladder) then
    raise exception 'unknown ladder %', p_ladder using errcode = '22023';
  end if;

  perform public._rating_lock_pair(p_ladder, p_a, p_b);

  for side in
    select * from (values
      (p_a, p_a_played, p_a_rating, p_a_rd, p_a_volatility,
       p_b_rating, p_b_rd, p_b_volatility, p_score_a),
      (p_b, p_b_played, p_b_rating, p_b_rd, p_b_volatility,
       p_a_rating, p_a_rd, p_a_volatility, 1 - p_score_a)
    ) t (player, played, own_r, own_rd, own_v, opp_r, opp_rd, opp_v, score)
  loop
    v_before := public._rating_contribution_map(side.player, p_ladder);
    insert into public.rating_events (ladder_id, player_id, match_id,
      played_at, own_rating, own_rd, own_volatility, opp_rating, opp_rd,
      opp_volatility, score, formula_version)
    values (p_ladder, side.player, p_match, side.played, side.own_r,
      side.own_rd, side.own_v, side.opp_r, side.opp_rd, side.opp_v,
      side.score, public.rating_formula_version());
    perform public._rating_replay(side.player, p_ladder, side.played,
      p_match, true);
    v_out := v_out || jsonb_build_object(side.player::text,
      public._rating_ledger_append(side.player, p_ladder, 'match', p_match,
        v_before, null));
  end loop;
  return v_out;
end;
$$;

-- Void an already-applied match's rating contribution for both players
-- (a rating correction event). The match and its events stay; replay skips
-- them; each ledger gets one correction entry. Reviewer-only.
create or replace function public.apply_rating_correction(
  p_ladder text, p_match uuid, p_reason text
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_players uuid[];
  v_before jsonb := '{}';
  v_out jsonb := '{}';
  v_played timestamptz;
  p uuid;
begin
  select array_agg(e.player_id order by e.player_id) into v_players
  from public.rating_events e
  where e.ladder_id = p_ladder and e.match_id = p_match;
  if v_players is null or cardinality(v_players) <> 2 then
    raise exception 'match % has no rating events on %', p_match, p_ladder
      using errcode = 'P0002';
  end if;
  if exists (select 1 from public.rating_corrections rc
    where rc.ladder_id = p_ladder and rc.match_id = p_match
      and rc.kind = 'void') then
    raise exception 'match % is already voided', p_match
      using errcode = '23505';
  end if;

  perform public._rating_lock_pair(p_ladder, v_players[1], v_players[2]);

  -- Contributions before, per player, then the correction, then replay.
  foreach p in array v_players loop
    v_before := v_before || jsonb_build_object(p::text,
      public._rating_contribution_map(p, p_ladder));
  end loop;

  insert into public.rating_corrections (ladder_id, match_id, kind, reason)
  values (p_ladder, p_match, 'void', p_reason);

  foreach p in array v_players loop
    select e.played_at into v_played from public.rating_events e
    where e.ladder_id = p_ladder and e.match_id = p_match
      and e.player_id = p;
    perform public._rating_replay(p, p_ladder, v_played, p_match, true);
    v_out := v_out || jsonb_build_object(p::text,
      public._rating_ledger_append(p, p_ladder, 'correction', p_match,
        v_before -> (p::text), p_reason));
  end loop;
  return v_out;
end;
$$;

-- Audit: recompute a player's ladder history from scratch without writing.
-- Returns the number of stored checkpoints that differ (0 = exact).
create or replace function public.rating_verify(p_player uuid, p_ladder text)
returns integer
language sql
set search_path = ''
as $$ select public._rating_replay(p_player, p_ladder, null, null, false) $$;

-- ================================================== app-facing reads

-- The signed-in player's ratings, RD grown to now for display.
create or replace function public.my_ratings()
returns table (
  ladder_id text, kind text, subject text, rating double precision,
  rd double precision, matches integer, provisional boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select pr.ladder_id, l.kind, l.subject, pr.rating,
    case when pr.last_played_at is null then pr.rd
      else public.rating_inflate_rd(pr.rd, pr.volatility, pr.last_played_at,
        now(), pr.formula_version) end,
    pr.matches,
    (case when pr.last_played_at is null then pr.rd
      else public.rating_inflate_rd(pr.rd, pr.volatility, pr.last_played_at,
        now(), pr.formula_version) end) >= c.provisional_rd
  from public.player_ratings pr
  join public.ladders l on l.id = pr.ladder_id
  join public.rating_config c on c.formula_version = pr.formula_version
  where pr.player_id = auth.uid()
$$;

-- The signed-in player's ledger on one ladder, newest first.
create or replace function public.my_rating_ledger(
  p_ladder text, p_limit integer default 50
)
returns table (
  seq integer, kind text, match_id uuid, delta double precision,
  rating_after double precision, affected jsonb, reason text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select l.seq, l.kind, l.match_id, l.delta, l.rating_after, l.affected,
    l.reason, l.created_at
  from public.rating_ledger l
  where l.player_id = auth.uid() and l.ladder_id = p_ladder
  order by l.seq desc
  limit least(greatest(coalesce(p_limit, 50), 1), 200)
$$;

-- ======================================================= privileges

-- Internal: not callable by the app.
revoke all on function public._glicko_f(double precision, double precision,
  double precision, double precision, double precision, double precision)
  from public, anon, authenticated;
revoke all on function public.glicko_volatility(double precision,
  double precision, double precision, double precision, double precision)
  from public, anon, authenticated;
revoke all on function public.glicko_g(double precision)
  from public, anon, authenticated;
revoke all on function public.rating_inflate_rd(double precision,
  double precision, timestamptz, timestamptz, integer)
  from public, anon, authenticated;
revoke all on function public.glicko_step_d(double precision,
  double precision, double precision, double precision, double precision,
  double precision, integer) from public, anon, authenticated;
revoke all on function public._rating_contributions(uuid, text)
  from public, anon, authenticated;
revoke all on function public._rating_contribution_map(uuid, text)
  from public, anon, authenticated;
revoke all on function public._rating_replay(uuid, text, timestamptz, uuid,
  boolean) from public, anon, authenticated;
revoke all on function public._rating_ledger_append(uuid, text, text, uuid,
  jsonb, text) from public, anon, authenticated;
revoke all on function public._rating_lock_pair(text, uuid, uuid)
  from public, anon, authenticated;
revoke all on function public._rating_apply_match(text, uuid, uuid,
  timestamptz, double precision, double precision, double precision, uuid,
  timestamptz, double precision, double precision, double precision, numeric)
  from public, anon, authenticated;
revoke all on function public.apply_rating_correction(text, uuid, text)
  from public, anon, authenticated;
revoke all on function public.rating_verify(uuid, text)
  from public, anon, authenticated;
revoke all on function public.questions_lifecycle_guard()
  from public, anon, authenticated;
revoke all on function public.competitive_append_only()
  from public, anon, authenticated;
revoke all on function public.rating_events_guard()
  from public, anon, authenticated;

-- App-facing reads: signed-in players only.
revoke all on function public.my_ratings() from public, anon;
grant execute on function public.my_ratings() to authenticated;
revoke all on function public.my_rating_ledger(text, integer)
  from public, anon;
grant execute on function public.my_rating_ledger(text, integer)
  to authenticated;
