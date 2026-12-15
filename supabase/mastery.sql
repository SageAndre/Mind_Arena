-- Mind Arena academic engine: evidence and mastery model v0.
--
-- Implements the evidence, knowledge-model and explanation parts of
-- "Mind Arena Foundational Architecture & Product Specification v1.1".
-- Run after schema.sql and competitive.sql (submit_attempts() checks the
-- question lifecycle). Safe to run again: it only adds tables and replaces
-- functions, and never drops or rewrites data.
--
-- What is here
--   * sessions, attempts: one row per answer, append-only, written only by
--     submit_attempts(). The server marks every answer itself.
--   * attempt_adjudications: validity changes (excluded, voided, re-marked)
--     without editing attempts. Written only by adjudicate(), which is not
--     callable from the app.
--   * student_objective_state: the derived knowledge model, one row per
--     student per objective. Rebuildable from attempts at any time.
--   * explain_mastery(), recommend_next(): read-only views for the app.
--
-- Until curriculum objectives are authored (spec Phase 2), syllabus topics
-- (depth 2, e.g. 0563/1/1.1) stand in for objectives: a question tagged
-- with a sub-topic counts for its topic, because most sub-topics have one
-- question, too few for a level. The first tag is primary, the others
-- secondary. Objective, question and mark scheme
-- versions are all 1 for now and are stored so later versions can be told
-- apart.
--
-- The formula is lib/core/mastery_engine.dart, exactly; change both
-- together and bump mastery_formula_version().

-- ------------------------------------------------------------- tables

-- Typed questions (numeric, short) beside multiple choice. answer_key is
-- {value, tolerance, units} or {accepted: [...]}; mark_typed() marks it.
-- Phones too old for typed questions skip these rows.
alter table public.questions
  add column if not exists format text not null default 'mcq',
  add column if not exists answer_key jsonb;
-- Draft-bank ids keep their syllabus numbering (MA-1.1-01-Q01).
alter table public.questions drop constraint if exists questions_id_check;
alter table public.questions add constraint questions_id_check
  check (id ~ '^[A-Za-z0-9._-]{1,40}$');
alter table public.questions alter column options drop not null;
alter table public.questions alter column answer_index drop not null;
alter table public.questions drop constraint if exists questions_format_check;
alter table public.questions add constraint questions_format_check check (
  (format = 'mcq' and options is not null and answer_index is not null)
  or (format in ('numeric', 'short', 'structured')
    and answer_key is not null and options is null and answer_index is null)
);

-- updated_at moves only when a question really changes (as in schema.sql,
-- now including the typed-answer columns and, from competitive.sql, the
-- lifecycle, so a question retiring into practice reaches phones).
create or replace function public.questions_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (
    new.subject, new.topics, new.prompt, new.options, new.answer_index,
    new.explanation, new.tip, new.difficulty, new.active, new.format,
    new.answer_key, new.lifecycle
  ) is not distinct from (
    old.subject, old.topics, old.prompt, old.options, old.answer_index,
    old.explanation, old.tip, old.difficulty, old.active, old.format,
    old.answer_key, old.lifecycle
  ) then
    new.updated_at := old.updated_at;
  else
    new.updated_at := now();
  end if;
  return new;
end;
$$;

create table if not exists public.sessions (
  id uuid primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  mode text not null check (mode in (
    'quick_practice', 'topic_assessment', 'diagnostic', 'exam_drill',
    'mock', 'revision', 'duel'
  )),
  started_at timestamptz not null,
  last_seen_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index if not exists sessions_player_idx on public.sessions (player_id);

create table if not exists public.attempts (
  -- Made on the phone, so a resend is stored once.
  id uuid primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  session_id uuid not null references public.sessions (id) on delete cascade,
  question_id text not null references public.questions (id),
  question_version integer not null default 1,
  mark_scheme_version integer not null default 1,
  -- Copied at answer time so retagging never rewrites history. The first
  -- is the primary objective.
  objective_ids text[] not null,
  objective_version integer not null default 1,
  question_format text not null default 'mcq'
    check (question_format in ('mcq', 'numeric', 'short', 'structured')),
  difficulty text check (difficulty in ('easy', 'medium', 'hard')),
  -- Option chosen; null when time ran out or the question is typed.
  answer smallint check (answer between 0 and 3),
  -- What was typed, for a typed question; null when time ran out.
  response text check (char_length(response) <= 200),
  marks_earned numeric not null check (marks_earned >= 0),
  marks_available numeric not null default 1 check (marks_available > 0),
  response_ms integer not null check (response_ms between 0 and 3600000),
  mode text not null,
  hinted boolean not null default false,
  familiarity text not null
    check (familiarity in ('first', 'repeat', 'repeat_24h')),
  -- Phone time, accepted only within 5 minutes ahead and 72 hours behind
  -- the server's clock.
  answered_at timestamptz not null,
  received_at timestamptz not null default now(),
  check (marks_earned <= marks_available)
);
-- Databases built before typed answers have attempts without response.
alter table public.attempts
  add column if not exists response text check (char_length(response) <= 200);

create index if not exists attempts_player_question_idx
  on public.attempts (player_id, question_id, answered_at);
create index if not exists attempts_player_objectives_idx
  on public.attempts using gin (objective_ids);

-- Attempts are never edited. (Deleting a player still removes theirs.)
create or replace function public.attempts_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'attempts are append-only' using errcode = '42501';
end;
$$;

drop trigger if exists attempts_no_update on public.attempts;
create trigger attempts_no_update
  before update on public.attempts
  for each row execute function public.attempts_immutable();

create table if not exists public.attempt_adjudications (
  id uuid primary key default gen_random_uuid(),
  attempt_ids uuid[] not null check (cardinality(attempt_ids) >= 1),
  validity text not null check (validity in (
    'valid', 'under_review', 'remarked', 'excluded', 'voided'
  )),
  -- For 'remarked': the corrected marks earned.
  new_marks numeric check (new_marks >= 0),
  reason text not null check (char_length(btrim(reason)) between 1 and 500),
  question_id text,
  question_version integer,
  created_by text not null default current_user,
  created_at timestamptz not null default now(),
  check ((validity = 'remarked') = (new_marks is not null))
);

create index if not exists attempt_adjudications_ids_idx
  on public.attempt_adjudications using gin (attempt_ids);

create table if not exists public.student_objective_state (
  player_id uuid not null references public.players (id) on delete cascade,
  objective_id text not null,
  estimate numeric not null,
  confidence numeric not null,
  -- 0 none, 1 basic, 2 intermediate, 3 advanced.
  depth smallint not null,
  level text not null check (level in (
    'not_assessed', 'emerging', 'developing', 'secure', 'mastered'
  )),
  evidence_status text not null check (evidence_status in (
    'not_assessed', 'insufficient', 'supports', 'gap'
  )),
  counted_attempts integer not null,
  distinct_questions integer not null,
  -- Review schedule, from the first time the objective reached Developing.
  review_stage smallint check (review_stage between 0 and 6),
  next_review_at timestamptz,
  last_success_at timestamptz,
  -- Highest level ever recorded (for one-off milestone rewards later).
  best_level text not null default 'not_assessed',
  formula_version integer not null,
  computed_at timestamptz not null default now(),
  primary key (player_id, objective_id)
);

-- ------------------------------------------------------- row security

alter table public.sessions enable row level security;
alter table public.attempts enable row level security;
alter table public.attempt_adjudications enable row level security;
alter table public.student_objective_state enable row level security;

drop policy if exists "sessions: read own" on public.sessions;
create policy "sessions: read own" on public.sessions
  for select to authenticated
  using (player_id = (select auth.uid()));

drop policy if exists "attempts: read own" on public.attempts;
create policy "attempts: read own" on public.attempts
  for select to authenticated
  using (player_id = (select auth.uid()));

drop policy if exists "objective state: read own"
  on public.student_objective_state;
create policy "objective state: read own" on public.student_objective_state
  for select to authenticated
  using (player_id = (select auth.uid()));

-- Adjudications have no policies: students see their effect through
-- explain_mastery(), never the table.

revoke insert, update, delete on public.sessions from anon, authenticated;
revoke insert, update, delete on public.attempts from anon, authenticated;
revoke all on public.attempt_adjudications from anon, authenticated;
revoke insert, update, delete on public.student_objective_state
  from anon, authenticated;

-- ------------------------------------------------------------ formula

create or replace function public.mastery_formula_version()
returns integer
language sql
immutable
set search_path = ''
as $$ select 2 $$;

create or replace function public.mastery_level_rank(p_level text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case p_level
    when 'emerging' then 1 when 'developing' then 2
    when 'secure' then 3 when 'mastered' then 4 else 0 end
$$;

-- Every attempt on an objective with its weight before recency, in answer
-- order. Weight = mode x familiarity x help x format x rapid guess, halved
-- for a secondary tag, zero when excluded or voided.
create or replace function public.objective_evidence(
  p_player uuid,
  p_objective text
)
returns table (
  attempt_id uuid,
  question_id text,
  answered_at timestamptz,
  score numeric,
  validity text,
  mode text,
  familiarity text,
  hinted boolean,
  question_format text,
  difficulty text,
  response_ms integer,
  secondary boolean,
  m numeric,
  f numeric,
  h numeric,
  c numeric,
  g numeric,
  base_weight numeric
)
language sql
stable
set search_path = ''
as $$
  with a as (
    select at.*,
      coalesce((
        select adj.validity from public.attempt_adjudications adj
        where at.id = any (adj.attempt_ids)
        order by adj.created_at desc, adj.id desc limit 1
      ), 'valid') as validity,
      (
        select adj.new_marks from public.attempt_adjudications adj
        where at.id = any (adj.attempt_ids)
        order by adj.created_at desc, adj.id desc limit 1
      ) as new_marks
    from public.attempts at
    where at.player_id = p_player and p_objective = any (at.objective_ids)
  ), factors as (
    select a.*,
      case a.mode
        when 'quick_practice' then 0.5 when 'revision' then 0.5
        when 'duel' then 0 else 1.0 end as fm,
      case a.familiarity
        when 'first' then 1.0 when 'repeat' then 0.5 else 0.25 end as ff,
      case when a.hinted then 0.5 else 1.0 end as fh,
      case when a.question_format = 'mcq' then 0.6 else 1.0 end as fc,
      -- Faster than 20% of the expected time (30 s until questions carry
      -- their own) and under 5 s.
      case when a.answer is not null and a.response_ms < 5000
        and a.response_ms < 0.2 * 30000 then 0.25 else 1.0 end as fg,
      a.objective_ids[1] <> p_objective as sec
    from a
  )
  select x.id, x.question_id, x.answered_at,
    (case when x.validity = 'remarked' then x.new_marks
      else x.marks_earned end) / x.marks_available,
    x.validity, x.mode, x.familiarity, x.hinted, x.question_format,
    x.difficulty, x.response_ms, x.sec, x.fm, x.ff, x.fh, x.fc, x.fg,
    case when x.validity in ('excluded', 'voided') then 0
      else x.fm * x.ff * x.fh * x.fc * x.fg
        * case when x.sec then 0.5 else 1.0 end end
  from factors x
  order by x.answered_at, x.received_at, x.id
$$;

-- Mastery model v0 over the first p_n attempts (in answer order).
-- Arrays are parallel: base weight, score (0..1), question id, clean
-- (first sight and no hint), difficulty band (1..3) and multiple choice.
create or replace function public.mastery_v0(
  w numeric[],
  s numeric[],
  q text[],
  clean boolean[],
  band smallint[],
  mcq boolean[],
  p_n integer
)
returns table (
  estimate numeric,
  confidence numeric,
  depth smallint,
  level text,
  distinct_questions integer,
  counted integer,
  bands_seen integer
)
language plpgsql
immutable
set search_path = ''
as $$
declare
  sw numeric := 0;
  sws numeric := 0;
  ev numeric := 0;
  k integer := 0;
  r numeric;
  qs text[] := '{}';
  seen smallint[] := '{}';
  d smallint := 0;
  b smallint;
  cnt integer;
  has_open boolean;
  est numeric;
  conf numeric;
  dq integer;
  lvl text;
begin
  for i in reverse p_n..1 loop
    if w[i] > 0 then
      -- Recency: 0.85 to the power of the number of newer counted attempts.
      r := greatest(0.1, power(0.85::numeric, k));
      sw := sw + w[i] * r;
      sws := sws + w[i] * r * s[i];
      k := k + 1;
      if not (q[i] = any (qs)) then qs := qs || q[i]; end if;
      if not (band[i] = any (seen)) then seen := seen || band[i]; end if;
    end if;
  end loop;

  dq := coalesce(array_length(qs, 1), 0);
  est := 100 * (1 + sws) / (2 + sw);
  -- Recency shapes the estimate only, so old evidence still counts. Each
  -- distinct question counts once (its best weight): repeats show memory.
  select coalesce(sum(mx), 0) into ev from (
    select max(w[j]) as mx from generate_series(1, p_n) as j
    where w[j] > 0 group by q[j]
  ) as per_question;
  conf := ev / (ev + 4) * least(1, dq / 4.0);

  -- Depth: the highest band with at least two distinct questions scored
  -- 0.8+ at first sight without hints; Advanced also needs one that is not
  -- multiple choice.
  for b in 1..3 loop
    select count(distinct q[j]), coalesce(bool_or(not mcq[j]), false)
      into cnt, has_open
    from generate_series(1, p_n) as j
    where w[j] > 0 and clean[j] and band[j] = b and s[j] >= 0.8;
    if cnt >= 2 and (b < 3 or has_open) then d := b; end if;
  end loop;

  if dq < 3 or conf < 0.3 then lvl := 'not_assessed';
  elsif est >= 85 and d = 3 and conf >= 0.7 then lvl := 'mastered';
  elsif est >= 70 and d >= 2 and conf >= 0.5 then lvl := 'secure';
  elsif est >= 40 then lvl := 'developing';
  else lvl := 'emerging';
  end if;

  return query select est, conf, d, lvl, dq, k,
    coalesce(array_length(seen, 1), 0);
end;
$$;

-- Rebuilds one student's state for one objective from their evidence.
-- Deterministic: with no new evidence or adjudication it gives the same
-- row every time, whenever it runs.
create or replace function public.recompute_objective_state(
  p_player uuid,
  p_objective text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  intervals integer[] := array[1, 3, 7, 14, 30, 60, 120];
  w numeric[] := '{}';
  s numeric[] := '{}';
  q text[] := '{}';
  clean boolean[] := '{}';
  band smallint[] := '{}';
  mcq boolean[] := '{}';
  ts timestamptz[] := '{}';
  ev record;
  st record;
  n integer;
  stage smallint;
  next_at timestamptz;
  last_ok timestamptz;
  status text;
  prev_best text;
begin
  for ev in select * from public.objective_evidence(p_player, p_objective)
  loop
    w := w || ev.base_weight;
    s := s || ev.score;
    q := q || ev.question_id;
    clean := clean || (ev.familiarity = 'first' and not ev.hinted);
    band := band || (case ev.difficulty
      when 'hard' then 3 when 'medium' then 2 else 1 end)::smallint;
    mcq := mcq || (ev.question_format = 'mcq');
    ts := ts || ev.answered_at;
  end loop;
  n := coalesce(array_length(w, 1), 0);
  if n = 0 then
    delete from public.student_objective_state
    where player_id = p_player and objective_id = p_objective;
    return;
  end if;

  -- Review schedule: starts when the objective first reaches Developing.
  -- From then on, a counted attempt on or after the review date is a
  -- review: 0.8+ moves the stage up one, anything else down two.
  for i in 1..n loop
    if w[i] <= 0 then continue; end if;
    if s[i] >= 0.8 then last_ok := ts[i]; end if;
    if stage is null then
      select * into st from public.mastery_v0(w, s, q, clean, band, mcq, i);
      if public.mastery_level_rank(st.level) >= 2 then
        stage := 0;
        next_at := ts[i] + make_interval(days => intervals[1]);
      end if;
    elsif ts[i] >= next_at then
      stage := case when s[i] >= 0.8 then least(6, stage + 1)
        else greatest(0, stage - 2) end;
      next_at := ts[i] + make_interval(days => intervals[stage + 1]);
    end if;
  end loop;

  select * into st from public.mastery_v0(w, s, q, clean, band, mcq, n);

  status := case
    when st.counted = 0 then 'not_assessed'
    when st.level = 'not_assessed' then 'insufficient'
    -- A gap needs a low estimate, some confidence, and more than one kind
    -- of question (difficulty bands stand in for quality categories).
    when st.estimate < 55 and st.confidence >= 0.4 and st.bands_seen > 1
      then 'gap'
    when st.estimate >= 55 then 'supports'
    else 'insufficient' end;

  select sos.best_level into prev_best from public.student_objective_state sos
  where sos.player_id = p_player and sos.objective_id = p_objective;

  insert into public.student_objective_state as cur (
    player_id, objective_id, estimate, confidence, depth, level,
    evidence_status, counted_attempts, distinct_questions, review_stage,
    next_review_at, last_success_at, best_level, formula_version, computed_at
  ) values (
    p_player, p_objective, round(st.estimate, 2), round(st.confidence, 4),
    st.depth, st.level, status, st.counted, st.distinct_questions, stage,
    next_at, last_ok,
    case when public.mastery_level_rank(st.level)
      > public.mastery_level_rank(coalesce(prev_best, 'not_assessed'))
      then st.level else coalesce(prev_best, 'not_assessed') end,
    public.mastery_formula_version(), now()
  )
  on conflict (player_id, objective_id) do update set
    estimate = excluded.estimate,
    confidence = excluded.confidence,
    depth = excluded.depth,
    level = excluded.level,
    evidence_status = excluded.evidence_status,
    counted_attempts = excluded.counted_attempts,
    distinct_questions = excluded.distinct_questions,
    review_stage = excluded.review_stage,
    next_review_at = excluded.next_review_at,
    last_success_at = excluded.last_success_at,
    best_level = excluded.best_level,
    formula_version = excluded.formula_version,
    computed_at = excluded.computed_at;
end;
$$;

-- ------------------------------------------------------- typed marking
-- Must stay the same as TypedAnswer in lib/core/models.dart.

-- Lower case, one dash style, no punctuation, single spaces, no leading
-- article.
create or replace function public.normalise_answer(t text)
returns text
language sql
immutable
set search_path = ''
as $$
  select regexp_replace(
    btrim(regexp_replace(
      regexp_replace(translate(lower(coalesce(t, '')), '−–—', '---'),
        '[.,;:!?''"()]', ' ', 'g'),
      '\s+', ' ', 'g')),
    '^(a|an|the) ', '')
$$;

-- A maths-friendly form: brackets kept, spaces dropped except between
-- digits ("3 1/2" is not "31/2"), "*" as "×", "sqrt" as "√", "x²" as
-- "x^2", "½" as " 1/2", and no leading "x =".
create or replace function public.compact_answer(t text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  s text := lower(coalesce(t, ''));
begin
  s := translate(s, '−–—⁄', '---/');
  s := replace(replace(s, '*', '×'), 'sqrt', '√');
  s := replace(replace(replace(replace(s, '½', ' 1/2'), '⅓', ' 1/3'),
    '⅔', ' 2/3'), '¼', ' 1/4');
  s := replace(replace(replace(replace(s, '¾', ' 3/4'), '⅕', ' 1/5'),
    '⅖', ' 2/5'), '⅗', ' 3/5');
  s := replace(replace(replace(replace(s, '⅘', ' 4/5'), '⅙', ' 1/6'),
    '⅚', ' 5/6'), '⅛', ' 1/8');
  -- Superscript runs become ^ and plain digits.
  s := regexp_replace(s, '([⁰¹²³⁴⁵⁶⁷⁸⁹⁻]+)', '^\1', 'g');
  s := translate(s, '⁰¹²³⁴⁵⁶⁷⁸⁹⁻', '0123456789-');
  s := btrim(regexp_replace(s, '\s+', ' ', 'g'));
  s := regexp_replace(s, ' (?!\d)|(?<!\d) ', '', 'g');
  s := regexp_replace(s, '\.$', '');
  s := regexp_replace(s, '^[a-z]=', '');
  return s;
end;
$$;

-- The number typed, or null: thousands separators, any minus sign, a
-- fraction, standard form (7.2 x 10^-4, 7.2×10⁻⁴), a prefix such as "P" or
-- "x =", and any units after the number (mark schemes don't require them).
-- Two answers ("5 or 6") are not a number.
create or replace function public.parse_answer_number(t text)
returns numeric
language plpgsql
immutable
set search_path = ''
as $$
declare
  s text := lower(coalesce(t, ''));
  m text[];
  rest text;
  e integer;
begin
  if s ~ '\m(or|and)\M' then
    return null;
  end if;
  s := translate(s, '−–—', '---');
  s := regexp_replace(s, '[\s,]', '', 'g');
  s := regexp_replace(s, '\.$', '');
  s := regexp_replace(s, '^[a-z$£=]+', '');
  m := regexp_match(s,
    '^(?:([-+]?\d+)/(\d+)|([-+]?(?:\d+\.?\d*|\.\d+))'
    '(?:(?:x|×|\*)10(?:\^([-+]?\d+)|(⁻?[⁰¹²³⁴⁵⁶⁷⁸⁹]+)))?)(.*)$');
  if m is null then
    return null;
  end if;
  rest := m[6];
  if rest <> '' and (
    rest !~ '^[a-z°%$µμ][a-z0-9°%$/µμ^\-⁰¹²³⁴⁵⁶⁷⁸⁹⁻]*$' or rest ~ '\d\d|^(or|and)'
  ) then
    return null;
  end if;
  if m[1] is not null then
    return case when m[2]::numeric = 0 then null
      else m[1]::numeric / m[2]::numeric end;
  end if;
  if m[4] is null and m[5] is null then
    return m[3]::numeric;
  end if;
  e := coalesce(m[4], translate(m[5], '⁰¹²³⁴⁵⁶⁷⁸⁹⁻', '0123456789-'))::integer;
  return case when abs(e) > 300 then null
    else m[3]::numeric * power(10::numeric, e) end;
end;
$$;

-- Whether p_response earns the mark for a numeric or short question.
create or replace function public.mark_typed(
  p_format text,
  p_key jsonb,
  p_response text
)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  said text;
  tight text;
  hedged boolean;
  k text;
  v numeric;
  n numeric;
  words integer;
begin
  if p_response is null or p_key is null then
    return false;
  end if;
  if p_format = 'numeric' then
    v := (p_key ->> 'value')::numeric;
    n := public.parse_answer_number(p_response);
    return n is not null and v is not null and abs(n - v) <=
      abs(coalesce((p_key ->> 'tolerance')::numeric, 0)) + 1e-9 * (1 + abs(v));
  elsif p_format = 'short' then
    tight := public.compact_answer(p_response);
    said := public.normalise_answer(p_response);
    if said = '' or tight = '' then
      return false;
    end if;
    words := cardinality(string_to_array(said, ' '));
    hedged := said ~ '\mor\M';
    for k in
      select x from jsonb_array_elements_text(p_key -> 'accepted') as x
    loop
      if public.compact_answer(k) <> '' and public.compact_answer(k) = tight
      then
        return true;
      end if;
      -- Wording only for word answers: dropping brackets and spacing would
      -- make "(x+3)(x+4)" look like "x+3x+4".
      continue when k ~ '[()+*/×÷=^√<>≤≥±⁰¹²³⁴⁵⁶⁷⁸⁹⁻]';
      k := public.normalise_answer(k);
      continue when k = '';
      if said = k then
        return true;
      end if;
      -- A short sentence around a worded answer counts, a list of guesses
      -- ("x or y") does not.
      if not hedged and k ~ '[a-z]'
        and words <= cardinality(string_to_array(k, ' ')) + 3
        and strpos(' ' || said || ' ', ' ' || k || ' ') > 0 then
        return true;
      end if;
    end loop;
  end if;
  return false;
end;
$$;

-- ------------------------------------------------------- app functions

-- The only way to write evidence. p_session: {id, mode, started_at}.
-- p_attempts: [{id, question_id, answer (option; null when timed out or
-- typed), response (typed text, if any), response_ms, hinted,
-- answered_at}], at most 100. Marks every answer on
-- the server, stores each attempt once by id, and recomputes the objectives
-- touched. Returns {stored, duplicates, rejected: [{id, reason}], states}.
create or replace function public.submit_attempts(
  p_session jsonb,
  p_attempts jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_session uuid;
  v_mode text;
  v_owner uuid;
  v_started timestamptz;
  a jsonb;
  v_id uuid;
  v_at timestamptz;
  v_answer smallint;
  v_response text;
  v_format text;
  v_ms integer;
  v_prev timestamptz;
  qrow public.questions%rowtype;
  v_stored integer := 0;
  v_dupes integer := 0;
  v_rejected jsonb := '[]';
  v_touched text[] := '{}';
  v_obj text;
  v_objectives text[];
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if not exists (select 1 from public.players pl where pl.id = v_uid) then
    raise exception 'player profile missing' using errcode = 'P0002';
  end if;
  if jsonb_typeof(p_attempts) <> 'array'
    or jsonb_array_length(p_attempts) > 100 then
    raise exception 'attempts must be an array of at most 100'
      using errcode = '22023';
  end if;

  v_session := (p_session ->> 'id')::uuid;
  v_mode := p_session ->> 'mode';
  v_started := least((p_session ->> 'started_at')::timestamptz, now());
  if v_mode not in ('quick_practice', 'topic_assessment', 'diagnostic',
    'exam_drill', 'mock', 'revision', 'duel') then
    raise exception 'unknown mode %', v_mode using errcode = '22023';
  end if;

  insert into public.sessions (id, player_id, mode, started_at, last_seen_at)
  values (v_session, v_uid, v_mode, v_started, now())
  on conflict (id) do nothing;
  select se.player_id, se.mode into v_owner, v_mode
  from public.sessions se where se.id = v_session;
  if v_owner <> v_uid then
    raise exception 'session belongs to another student'
      using errcode = '42501';
  end if;

  for a in select * from jsonb_array_elements(p_attempts) loop
    v_id := (a ->> 'id')::uuid;
    if exists (select 1 from public.attempts at where at.id = v_id) then
      v_dupes := v_dupes + 1;
      continue;
    end if;

    v_at := (a ->> 'answered_at')::timestamptz;
    if v_at > now() + interval '5 minutes' then
      v_rejected := v_rejected || jsonb_build_object('id', v_id,
        'reason', 'future');
      continue;
    end if;
    if v_at < now() - interval '72 hours' then
      v_rejected := v_rejected || jsonb_build_object('id', v_id,
        'reason', 'too_old');
      continue;
    end if;

    -- Practice marks only practice-eligible questions. This function runs
    -- with definer rights and bypasses row security, so without the
    -- lifecycle check it would tell a student whether an answer to a
    -- sealed ranked question is right. Sealed ids are reported exactly
    -- like unknown ones.
    select * into qrow from public.questions qq
    where qq.id = a ->> 'question_id';
    if not found or not qrow.active
      or qrow.lifecycle not in ('practice', 'retired') then
      v_rejected := v_rejected || jsonb_build_object('id', v_id,
        'reason', 'unknown_question');
      continue;
    end if;

    v_format := coalesce(qrow.format, 'mcq');
    if v_format not in ('mcq', 'numeric', 'short') then
      v_rejected := v_rejected || jsonb_build_object('id', v_id,
        'reason', 'unsupported_format');
      continue;
    end if;
    v_response := case when v_format = 'mcq' then null
      else left(nullif(btrim(a ->> 'response'), ''), 200) end;
    v_answer := case when v_format = 'mcq'
      then nullif((a ->> 'answer')::integer, -1)::smallint end;
    if v_answer is not null and v_answer not between 0 and 3 then
      v_rejected := v_rejected || jsonb_build_object('id', v_id,
        'reason', 'bad_answer');
      continue;
    end if;
    v_ms := least(greatest(coalesce((a ->> 'response_ms')::integer, 0), 0),
      3600000);

    -- Stand-in objectives: each tag cut to its depth-2 topic, primary
    -- first, no repeats (objectivesFor() in mastery_engine.dart).
    select coalesce(array_agg(o order by pos), '{}') into v_objectives
    from (
      select array_to_string((string_to_array(u.t, '/'))[1:3], '/') as o,
        min(u.pos) as pos
      from unnest(qrow.topics) with ordinality as u (t, pos)
      group by 1
    ) x;

    -- First sight, a repeat, or a repeat within 24 hours.
    select max(at.answered_at) into v_prev from public.attempts at
    where at.player_id = v_uid and at.question_id = qrow.id
      and at.answered_at <= v_at;

    insert into public.attempts (
      id, player_id, session_id, question_id, objective_ids,
      question_format, difficulty, answer, response, marks_earned,
      marks_available, response_ms, mode, hinted, familiarity, answered_at
    ) values (
      v_id, v_uid, v_session, qrow.id, v_objectives, v_format,
      qrow.difficulty, v_answer, v_response,
      case
        when v_format = 'mcq' then
          case when v_answer = qrow.answer_index then 1 else 0 end
        when public.mark_typed(v_format, qrow.answer_key, v_response) then 1
        else 0 end, 1,
      v_ms, v_mode, coalesce((a ->> 'hinted')::boolean, false),
      case
        when v_prev is null then 'first'
        when v_at - v_prev < interval '24 hours' then 'repeat_24h'
        else 'repeat' end,
      v_at
    );
    v_stored := v_stored + 1;
    foreach v_obj in array v_objectives loop
      if not (v_obj = any (v_touched)) then
        v_touched := v_touched || v_obj;
      end if;
    end loop;
  end loop;

  update public.sessions set last_seen_at = now() where id = v_session;

  foreach v_obj in array v_touched loop
    perform public.recompute_objective_state(v_uid, v_obj);
  end loop;

  return jsonb_build_object(
    'stored', v_stored,
    'duplicates', v_dupes,
    'rejected', v_rejected,
    'states', coalesce((
      select jsonb_agg(to_jsonb(sos) - 'player_id')
      from public.student_objective_state sos
      where sos.player_id = v_uid and sos.objective_id = any (v_touched)
    ), '[]')
  );
end;
$$;

-- Why the signed-in student's mastery of an objective is what it is: every
-- attempt with its factors, recency and final weight, newest first.
-- Excluded and voided attempts are listed with weight 0.
create or replace function public.explain_mastery(p_objective text)
returns table (
  attempt_id uuid,
  question_id text,
  answered_at timestamptz,
  score numeric,
  validity text,
  mode text,
  familiarity text,
  hinted boolean,
  question_format text,
  difficulty text,
  response_ms integer,
  secondary boolean,
  m numeric,
  f numeric,
  h numeric,
  c numeric,
  g numeric,
  recency numeric,
  weight numeric
)
language sql
stable
security definer
set search_path = ''
as $$
  with ev as (
    select e.*, row_number() over (
      order by e.answered_at desc, e.attempt_id desc
    ) as pos
    from public.objective_evidence(auth.uid(), p_objective) e
  ), ranked as (
    select ev.*,
      -- k = newer counted attempts.
      coalesce(count(*) filter (where ev.base_weight > 0) over (
        order by ev.pos rows between unbounded preceding and 1 preceding
      ), 0) as k
    from ev
  )
  select r.attempt_id, r.question_id, r.answered_at, r.score, r.validity,
    r.mode, r.familiarity, r.hinted, r.question_format, r.difficulty,
    r.response_ms, r.secondary, r.m, r.f, r.h, r.c, r.g,
    case when r.base_weight > 0
      then greatest(0.1, power(0.85::numeric, r.k)) else 0 end,
    case when r.base_weight > 0
      then r.base_weight * greatest(0.1, power(0.85::numeric, r.k))
      else 0 end
  from ranked r
  where auth.uid() is not null
  order by r.pos
$$;

-- Ranked next steps for the signed-in student in one subject (BEC code),
-- each with its reason. Draft priorities from the spec that need data we
-- don't have yet (prerequisite gaps, misconceptions, declared status) are
-- left out until it exists.
create or replace function public.recommend_next(
  p_subject_code text,
  p_limit integer default 5
)
returns table (
  objective_id text,
  priority integer,
  reason text,
  detail text
)
language sql
stable
security definer
set search_path = ''
as $$
  select x.objective_id, x.priority, x.reason, x.detail
  from (
    select sos.objective_id,
      -- Below Secure with weak answers is needs_work; below Secure only
      -- for want of evidence (estimate 70+) is low_confidence.
      case
        when sos.next_review_at <= now() then 4
        when sos.level = 'emerging'
          or (sos.level = 'developing' and sos.estimate < 70) then 5
        when sos.level in ('not_assessed', 'developing') then 6
        when sos.level = 'secure' and sos.depth < 3 then 7
      end as priority,
      case
        when sos.next_review_at <= now() then 'due_for_review'
        when sos.level = 'emerging'
          or (sos.level = 'developing' and sos.estimate < 70)
          then 'needs_work'
        when sos.level in ('not_assessed', 'developing')
          then 'low_confidence'
        when sos.level = 'secure' and sos.depth < 3 then 'stretch'
      end as reason,
      case
        when sos.next_review_at <= now() then 'Due since '
          || to_char(sos.next_review_at at time zone 'Africa/Gaborone',
            'DD Mon')
        when sos.level = 'emerging'
          or (sos.level = 'developing' and sos.estimate < 70)
          then 'Estimate ' || round(sos.estimate) || ', below Secure'
        when sos.level in ('not_assessed', 'developing')
          then 'Strong so far, but too little evidence to be sure'
        else 'Secure: try harder questions'
      end as detail,
      sos.next_review_at, sos.estimate, sos.confidence
    from public.student_objective_state sos
    join public.topics t on t.id = sos.objective_id
    where sos.player_id = auth.uid() and t.subject_code = p_subject_code
  ) x
  where x.priority is not null
  order by x.priority,
    case when x.priority = 4 then extract(epoch from x.next_review_at) end,
    case when x.priority = 5 then x.estimate end,
    case when x.priority = 6 then x.confidence end desc,
    x.objective_id
  limit least(greatest(p_limit, 1), 20)
$$;

-- Reviewer-only: changes the validity of attempts (never the attempts) and
-- rebuilds every objective state they touch. Not callable from the app.
create or replace function public.adjudicate(
  p_attempt_ids uuid[],
  p_validity text,
  p_reason text,
  p_new_marks numeric default null,
  p_question_id text default null,
  p_question_version integer default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  pair record;
  n integer := 0;
begin
  insert into public.attempt_adjudications (
    attempt_ids, validity, new_marks, reason, question_id, question_version
  ) values (
    p_attempt_ids, p_validity, p_new_marks, p_reason, p_question_id,
    p_question_version
  );
  for pair in
    select distinct at.player_id, unnest(at.objective_ids) as objective_id
    from public.attempts at where at.id = any (p_attempt_ids)
  loop
    perform public.recompute_objective_state(pair.player_id,
      pair.objective_id);
    n := n + 1;
  end loop;
  return n;
end;
$$;

-- ------------------------------------------------------------ grants

revoke all on function public.attempts_immutable() from public, anon,
  authenticated;
revoke all on function public.objective_evidence(uuid, text)
  from public, anon, authenticated;
revoke all on function public.recompute_objective_state(uuid, text)
  from public, anon, authenticated;
revoke all on function public.adjudicate(
  uuid[], text, text, numeric, text, integer
) from public, anon, authenticated;
grant execute on function public.recompute_objective_state(uuid, text)
  to service_role;
grant execute on function public.adjudicate(
  uuid[], text, text, numeric, text, integer
) to service_role;

revoke all on function public.submit_attempts(jsonb, jsonb)
  from public, anon;
grant execute on function public.submit_attempts(jsonb, jsonb)
  to authenticated;
revoke all on function public.explain_mastery(text) from public, anon;
grant execute on function public.explain_mastery(text) to authenticated;
revoke all on function public.recommend_next(text, integer)
  from public, anon;
grant execute on function public.recommend_next(text, integer)
  to authenticated;
