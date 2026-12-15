# Mind Arena competitive system

The record of competitive rules, and the starting point of the revised
product specification. Started 2026-12-13.

The specification is finished when it can be implemented without inventing
product rules or making major architectural decisions. Every rule carries
one of these labels:

- **Decided**: implementation must follow it.
- **Proposed**: a value or approach waiting to be checked.
- **Deferred**: postponed on purpose.
- **Implementation detail**: a technical choice that can be made during
  development without changing product behaviour.
- **Superseded**: a former decision, kept only as history. It is **not** a
  requirement. All superseded rules are listed in "Superseded decisions"
  at the end of the rating model.

Nothing is implemented until the open questions below are closed.

## Product direction (Decided)

Mind Arena is a competitive academic game first.

> Competition is the motivation. Learning is the advantage. Progression is
> the reward.

The pillars, in order of priority:

1. **Arena**: ranked matches and direct challenges.
2. **Daily Challenges**: shared daily competitions with their own
   leaderboard.
3. **Progression**: XP, levels, achievements, and school, regional and
   national rankings.
4. **Learning Centre**: curriculum, practice and revision, with optional
   mastery insights. It supports competition and never holds it up.

These systems measure different things and must never be merged:

| System | Measures | Changes by |
| --- | --- | --- |
| XP and level | Participation | Taking part, whatever the result |
| Competitive rating | Match ability | Rated match results and opponent strength |
| Rank tier | Competitive standing | Rating thresholds |
| Mastery | Knowledge of a topic | Learning evidence; never affects rating |
| Leaderboard position | Standing over a period | Comparing eligible results |

## Ratings (Decided)

- One overall rating, plus subject ladders. The launch ladders are
  Mathematics and Science. *(How the overall rating is earned is set out
  in "Ranked match types" below.)*
- **Glicko-2 (Decided, 2026-12-13).** Mind Arena's competitive rating
  system is Glicko-2. It uses the validated asynchronous adaptation
  ("variant D") with play-order replay. See Rating model below. Its
  configuration values are still Proposed: the Provisional threshold, the
  inactivity policy, matchmaking eligibility at high RD, and the
  constants.
- **Uncertainty (Decided):** rating deviation (RD) represents how sure the
  system is about a rating. Inactivity raises uncertainty. It never lowers
  a rating or counts as a penalty.
- **Provisional label (Decided):** new players show **Provisional** until
  their RD falls below a confidence threshold *(threshold Proposed,
  open)*. The label depends on RD, not on a fixed match count. Whether a
  returning player can become Provisional again is open.
- XP and activity never add to a rating.

## Match formats

| Format | Status |
| --- | --- |
| Ranked Arena: recorded opponents | **Decided**: the launch ranked mode |
| Direct challenges: named opponents | **Decided**: social mode at launch |
| Live 1v1 | **Decided**: later, once players can fill a queue |

All formats share one question engine, one validation path and one rating
service.

### Ranked match types (Decided 2026-12-13)

| Match type | Questions | Rating affected |
| --- | --- | --- |
| **All-rounder** | Questions from several subjects | The overall rating |
| **Specialist** | Questions from one selected subject | That subject's rating |

- Both types are ranked. Both use Glicko-2 with variant D and the
  play-order replay, but each rating has its **own separate history**.
  For each player there is one history for the overall rating and one
  for each subject rating.
- **Neither rating directly influences the other.** The overall rating is
  earned in all-rounder matches. It is **not** calculated from subject
  ratings.
- XP, mastery and participation never influence any competitive rating.
- Matchmaking, recorded runs and question sets are kept separate for each
  rating: an all-rounder run is matched only against all-rounder play,
  and a Maths run only against Maths play.
- Both types are part of the architecture. **Which formats launch first
  is open.**
- *Considered and rejected (2026-12-13):* making every ranked match
  single-subject and calculating the overall rating as the average of the
  best subject ratings. It would have narrowed the product, and the
  overall rating would not have measured all-round ability.
### Ranked subject eligibility (Decided 2026-12-13)

1. **Two separate eligibility decisions.** A subject can be eligible for
   Specialist competition without automatically becoming eligible for
   All-rounder competition.
2. **All-rounder pool: a compulsory core.** At launch, all-rounder
   questions come only from subjects that are compulsory for **the actual
   competition population**. Being compulsory in the national curriculum
   in general is not enough. The reason: giving both players the same
   questions makes a match fair, but it doesn't make the choice of
   subjects fair. A student who doesn't take a subject would be
   disadvantaged for reasons unrelated to all-round ability.
3. **Specialist pool.** Any eligible subject can have its own specialist
   ladder, including optional subjects. The criteria that make a subject's
   questions ranked-ready are open (area 4).
4. **All-rounder blueprint.** Every all-rounder set follows a fixed
   blueprint: subject proportions, question counts and difficulty
   distribution. *The values are open.*
5. **Pool changes.** Changes to either pool, or to the blueprint, are
   deliberate and versioned, and are made at season boundaries.

### Competition population (Decided 2026-12-13)

- **Every ladder belongs to one competition population.** This covers the
  overall rating and each subject rating. A population is defined by
  year group and curriculum. Ratings, leaderboards, the compulsory core
  and question eligibility are all scoped to it. Ratings from different
  populations are never compared.
- **Launch has a single population:** Form 4, one curriculum (the one
  the question bank is built for). More year groups or curricula can be
  added later as separate populations, without redesign.
- *Open:* what happens to a student's ratings when they move up a year
  (a season-boundary rule). Topics not yet taught early in the year are a
  question-eligibility issue for area 4.

## Ranked Arena: recorded opponents (Decided)

1. The player taps **Find match**.
2. The server picks an eligible recorded run by an opponent of similar
   rating. It widens the rating range step by step if none is found.
3. The player gets exactly the questions that opponent answered, with the
   same marking rules, time allowance and scoring.
4. **The opponent's performance stays hidden during play.** See Ranked
   match presentation below.
5. After the final answer, the server validates both performances and
   decides the result.
6. The results screen reveals the opponent and the result.
7. Both ratings update **exactly once**. XP and statistics are awarded.

Rules:

- **One rated match per recorded run.** When a run is matched, it is used
  up. No one else can be rated against it.
- **The selected run cannot change.** Once a run is chosen for a match, it
  is fixed. The server never swaps in a different run during play.
- **Fresh runs only.** A recorded run must be recent: within its set's
  7-day life *(initial proposal)*, and checked against its rating snapshot
  (see Run chaining).
- **No farming.** A player is not rated repeatedly against the same
  opponent.
- **No practising the set.** A player never plays a ranked question set
  they have already seen.
- **The server is the authority.** The phone never decides who won or how
  much rating changed.
- Ties, abandoned matches, disputed results and unfinished direct
  challenges each need a defined outcome. These outcomes are **open**.

### Ranked match presentation: hidden opponent performance (Decided)

Asynchronous recorded-run ranked matches use a blind competition format.

During play, players can see their own answers, score, progress and time
left. They cannot see the opponent's score, answers, accuracy, progress or
relative standing.

The opponent's performance is revealed only after the player has finished
and submitted the match, and the server has validated the result.

The results screen reveals:

- the opponent's identity and profile;
- both players' final scores;
- the match outcome;
- the rating changes;
- the XP earned;
- a performance breakdown.

The purpose is to keep each performance independent, protect competitive
integrity and keep the suspense until the end of the match.

### Run chaining (Decided; the numbers are initial proposals)

Chaining keeps a steady supply of instant ranked matches without letting
any question set be seen too widely. Figures marked *(initial proposal)*
are starting values. They must be checked against real play and are not
permanent decisions.

1. Each recorded run can be used in exactly one rated match.
2. When a player finishes a match, their performance becomes a new recorded
   run on that question set, as long as the set is still eligible.
3. A question set supports at most **4 ranked matches** *(initial
   proposal)* and then retires. With the first run on the set, at most 5
   players see it.
4. A question set expires **7 days** after it is created *(initial
   proposal)*.
5. The server records every player who has seen a question set and never
   gives them that set again.
6. Where possible, students from the same school are not matched on the
   same question set.
7. Each recorded run stores a snapshot of its player's rating. Before a run
   is used, the server checks it is still suitable for matchmaking (for
   example, that the player's rating has not moved too far since).
8. The server enforces every rule on use, exposure, expiry and rating in a
   single transaction. If two players request the same run at the same
   moment, only one gets it.

**The first player on a new set (Decided).** Their XP is awarded
straight away, and the match shows "Result pending: waiting for an
opponent". It settles, with both rating changes, when someone is matched
against their run. If the set expires or retires before anyone plays the
run, the run is **voided**: there is no rating change, and the player keeps
the XP. Nobody loses rating because nobody else happened to be online.

These are three separate entities:

| Entity | What it is |
| --- | --- |
| Question set | The server-chosen questions, with their exposure list, match count and expiry |
| Recorded run | One player's validated performance on a set, with a rating snapshot; used at most once |
| Ranked match | One pairing of a player with a recorded run: the result, and each rating change |

### Rating snapshots: evaluation rating and current rating

A player has two kinds of rating in a ranked match. They must never be
confused:

- **Evaluation rating**: the frozen snapshot used to judge a performance.
  It fixes how strong the opponent was.
- **Current rating**: the player's live rating, which is what a match
  changes. For the expected result, a player's own rating is rebuilt from
  their settled history in play order (rule 3).

Decided:

1. A recorded run's snapshot sets the strength of that recorded
   performance. A challenger faces the owner's rating from when the run was
   played, never the owner's newer rating.
2. Each ranked match stores two snapshots that never change:
   - the run owner's snapshot, from when the run was created;
   - the challenger's snapshot, from when the match was assigned.
3. *(Amended 2026-12-13.)* Each player's expected result is worked out
   separately:
   - **Own rating:** the player's rating immediately before this match,
     rebuilt from their earlier settled matches in play order. Their own
     snapshot is not used for their own expected result.
   - **Opponent's strength:** the opponent's immutable snapshot (rating and
     deviation). For the challenger, that is the run owner's snapshot from
     when the recorded run was created. For the run owner, it is the
     challenger's snapshot from when the match was assigned.

   The two players' expected results therefore need not add up to 1. Each
   player's history is replayed on its own, with the play-order replay
   guarantees: settlement order makes no difference, and the ledger is
   append-only.
4. A run can't be used if its owner's current rating differs from its
   snapshot by more than **150 points** *(Proposed: a configuration
   value)*. The run is retired with no rating change.
5. A snapshot stores the whole rating state: rating, deviation and
   volatility.
6. Eligibility is checked when a run is **assigned** to a challenger, not
   when the match settles. Once assigned, the run is locked and the match
   always settles. A challenger never plays a full match only to have it
   voided.
7. *(Amended 2026-12-13.)* A player's own rating, deviation and volatility
   for a match all come from the same rebuilt state: their state
   immediately before the match in play order. Their deviation is first
   increased for the time elapsed since their previous match. Deviation
   grows with **elapsed time only**, never just because another match is
   processed.

Why it is built this way. In Glicko-2 the size of a change depends on the
player's own deviation, which shrinks with each game and grows with time
away. A stale own snapshot (taken while earlier results were still
pending) would mis-state both the player's rating and their uncertainty.
The simulation showed this: a new player with 5 pending wins was
overrated by about 170 points. The opponent's snapshot, by contrast, is
exactly what the challenger faced, so it stays frozen. Glicko-2 changes
are not equal and opposite: a new player moves more than an established
one, by design. Each match is its own single-game update.

### Matchmaking (Proposed)

1. **Search range.** In async play nobody waits in a queue, so one tap of
   Find match searches in steps. It looks for an eligible run within
   **±100** of the player's rating, then **±200**, **±300** and at most
   **±400** *(Proposed)*. The rating system already allows for an uneven
   pairing: a favourite gains less for winning.
2. **No suitable opponent.** If no eligible run is found within the widest
   range, the player starts a new question set and becomes its first
   player. The first-player rule applies: the result is pending, and the
   XP is kept if the set expires unplayed. A player can always play the
   moment they tap Find match.
3. **Reserved but never started.** A run is reserved when it is assigned,
   but the questions are sent only when the player presses Start. If play
   doesn't start within **2 minutes** *(Proposed)*, the reservation lapses
   and the run returns to the pool. Nothing is recorded against the
   player, and they are not marked as having seen the set. Once the
   questions have been sent, leaving counts as abandoning the match (see
   area 2 below).

### Match outcomes

1. **Equal scores (Decided).** When both players score the same, the
   match is a draw. Time never decides a ranked result. The results screen
   may still show each player's total time.
2. **Server-controlled clock (Decided).** Every match has a fixed deadline
   that the server sets and controls. Disconnecting or leaving the app does
   not pause it. A player can reconnect and carry on while time remains.
   When the deadline passes, unanswered questions count as incorrect.
   Submitting early ends that player's part in the match.
   - *Proposed:* how long the deadline is (for example, the questions'
     expected times added together).
   - *Implementation detail:* how the phone resumes a match, and how it
     shows the time left.
3. **Incomplete runs (Decided).** A match can settle using the answers
   submitted before the deadline. A run with any unanswered question never
   enters the recorded-run matchmaking pool.
4. **Suspicious results (principle Decided; detection and review
   Proposed).** The server can flag a result as suspicious and hold its
   rating changes until it is reviewed. **A flag is not proof of
   cheating.**
   - *Proposed, not yet specified:* the detection signals and their
     thresholds, for example matching answers between students at the same
     school, or correct answers faster than anyone can read. Also who
     reviews, how fast, and the possible final outcomes (confirm, or void
     the rating changes).
   - *Proposed:* a flagged run does not enter the matchmaking pool until it
     is cleared.
   - Wrong answer keys are covered in area 4 below.

**Settled and rating-held are separate states.** A match is **settled**
when the server has decided its result: who won, lost or drew. It settles
at the deadline, or when both runs are complete. Its **rating changes** are
a separate step. They are applied straight away, or **held** while the
match is under review. Holding rating changes never reopens or changes a
settled result. *Proposed:* while changes are held, the results screen
shows the outcome, with the rating change marked "pending review".

### Reviewing held rating changes

| Case | Outcome |
| --- | --- |
| Confirmed legitimate | The held rating changes are applied. |
| Confirmed integrity violation | The rating changes are voided for both players. The match and its history are kept, marked **voided**. |
| No review within the deadline | The held rating changes are applied automatically. |
| Escalated | Stays held until the reviewer records a decision. |

- **Review deadline (Proposed):** 7 days from when the rating changes are
  held. It stays Proposed until the operational policy is tested.
- **What "voided" means (Decided):** the match can't safely count towards
  competitive ratings. It does **not** mean both players cheated, and
  nothing in the app may say or imply that.
- **Escalation (Decided):** before the deadline, a reviewer may escalate a
  case when there is a credible, serious integrity concern. An escalation
  must record its reason and end in an explicit decision: confirm or void.
  It must never become an indefinite or unexplained hold.
- **Authority and audit (Decided for the architecture):** the architecture
  must state who may review, confirm, void and escalate. Every review
  action is recorded: who, when, what was decided and why. Players can't
  take review actions. A reviewer-only server function that changes a
  match's status without editing it, like adjudicate() in the mastery
  engine, fits this.
- Flags stay on a player's record even when the changes are applied, so a
  player flagged again and again still stands out.

### Rating model: asynchronous Glicko-2 (Decided)

Status in this section:
- **Decided:** Glicko-2 with the variant D update step, the play-order
  replay architecture, and the append-only ledger principles.
- **Proposed (open configuration):** the Provisional status and RD
  threshold, the inactivity policy and RD recovery, whether a player can
  become Provisional again, matchmaking eligibility at high RD, and the
  constants: initial rating 1500, initial RD 350, initial volatility 0.06,
  τ 0.5, a 7-day RD time unit, and the RD cap of 350.
- **Implementation detail:** ledger storage, indexing and how
  recalculation is executed (locking, transactions, batching). These
  follow the decided principles but are chosen during the technical
  architecture.

**The update step (Decided: variant D, validated 2026-12-13).** Each
settled match produces one single-game Glicko-2 update for each player.
Each player is updated separately, inside their own play-order replay:

1. **Start state:** the player's rating, RD and volatility immediately
   before this match in play order, rebuilt from their earlier settled
   matches.
2. **Elapsed time:** RD grows with the time since the player's previous
   match in play order: RD² + volatility² × (days ÷ 7), capped at 350.
   The rating itself never changes here. RD grows **only** with elapsed
   time, never just because another match is processed.
3. **Expected result:** the player's start-state rating (step 1) against
   the **opponent's immutable snapshot**, using the snapshot's rating and
   RD.
4. **Update:** the standard Glicko-2 single-game step. It computes the new
   volatility and then the new RD as 1 / √(1/RD² + 1/v), using the RD from
   step 2 with no further per-game increase. Then it updates the rating.

The opponent's side of every update comes only from immutable snapshots.
So updating one player never depends on another player's live rating, and
one update can't cascade into other players' ratings.

The original update step is **Superseded** (see "Superseded decisions").

**Decided 2026-12-13, as one set:**
- Glicko-2 as the competitive rating system;
- variant D's update method (above);
- play-order replay and settlement-order independence;
- immutable match snapshots;
- independent expected results for each player (snapshot rules 3 and 7);
- RD growth based on elapsed time;
- append-only match and recalculation ledger entries.

**First simulation (2026-12-13), the original specification.** A model,
not real data. 300 players with
hidden true skill play 10-question sets. Runs are chained and settle out
of order, with late joiners and a 3-week holiday gap.

| Check | Result |
| --- | --- |
| Settlement order, established player (RD 120), 8 pending matches, 2,000 random orders | Final rating varies by up to 11 points (sd 2.4). This is small against an RD of about 95. |
| Settlement order, **new player (RD 350)**, same test | Final rating varies by up to **121 points (sd 28)**. **Not acceptable.** |
| Ranking accuracy, about 2 matches a week (rank correlation with true skill) | Glicko-2 0.966; Elo (K=32) 0.939; Elo with a higher K for new players 0.956 |
| Late joiners, same volume | Glicko-2 0.944; Elo 0.886; Elo with a higher K for new players 0.920 |
| About 0.7 matches a week | Glicko-2 0.875; Elo 0.833; Elo with a higher K for new players 0.847 |
| Runs retired by the 150-point drift limit | About 2 in 4,300 matches: the limit rarely triggers |
| Matches until RD < 110 | 10 to 14 (median 12) |

**The finding.** Glicko-2 ranked players more accurately than either kind
of Elo at every volume tested, and most of all for late joiners. But plain
per-match updates make a new player's rating depend on the order in which
their matches happen to settle. The first results to settle count most,
because RD shrinks after each update.

**The fix: replay in play order (Decided).** A player's rating is defined
as their settled matches applied in the order **the player played them**,
not the order they settled. When a match settles out of order, the server
recomputes that player's rating from that point forward. Each update uses
only the player's own history and the opponents' immutable snapshots. So:

- the result is fully determined by play order, and settlement order makes
  no difference;
- recomputing one player never changes any other player's rating;
- it is the same approach as the mastery engine, which rebuilds state from
  stored evidence.

#### Play-order replay architecture: principles (Decided)

1. A player's rating state is fully determined by their settled rating
   events, applied in **play order**: (the player's own play time, match
   id). It never depends on the order in which matches settled.
2. A match that settles late is inserted at its place in play order. That
   player's history is recalculated from that point forward.
3. Each update reads only the player's own earlier events and immutable
   match data: the snapshots and the outcome. It never reads another
   player's live rating. So recalculating one player can never change
   another player's history.
4. A match always produces one rating event for each participant. Both
   come from the same immutable match record and mirror each other.
5. Match outcomes, match records, snapshots and each event's inputs are
   immutable. Recalculation rewrites only derived state (checkpoints and
   the current rating).
6. There is no fixed replay horizon. Any history can be recalculated from
   any point, or rebuilt from scratch, and the result must be identical.
7. Changing the formula is an explicit, versioned and recorded action,
   never a silent one.

The append-only ledger principles are Decided too (see "The rating
ledger"). The step inside the replay is the Decided variant D update
above.

#### Replay algorithm (Decided)

A player's rating state (rating, RD, volatility) is a fold over their
settled rating events, sorted by **(the player's own play time, match
id)**. The match id breaks ties, so the order is total and deterministic.
It starts from the initial state (1500, RD 350, volatility 0.06) at the
time the player joined.

When a match settles, for each of its two players:

1. Find where the new event belongs in the player's play order.
2. Load the stored state after the event just before that point (or the
   initial state).
3. Apply the new event and every later event again, in order, using the
   variant D update step. Each event starts from the state left by the one
   before it:
   - grow the RD for the elapsed time (the rating is unchanged);
   - work out the expected result from that state's rating against the
     opponent's snapshot;
   - apply the Glicko-2 step.
4. Store the new state after each replayed event. The last one is the
   player's current rating.
5. Append to the player's rating ledger (see below):
   - always a **match adjustment** for the new match;
   - a separate **recalculation adjustment** if the replay changed any
     later match's contribution.

The opponent's side of every step comes only from immutable snapshots.
So step 3 reads nothing but this player's own events.

#### What each rating event stores

There is one rating event per player per ranked match, so two per match.
The data each event must keep is **Decided**. How it is stored and
indexed (tables, columns, checkpoints) is an **implementation detail**.

| Field | Kind | Notes |
| --- | --- | --- |
| Match id, player id | Immutable | The match id is the tie-breaker in the play order. |
| Play time | Immutable, set by the server | When this player played their run, as recorded by the server clock. |
| Own snapshot (rating, RD, volatility) | Immutable | Taken when the run was played or assigned. It is the opponent's view of this player (their evaluation rating), and it is used for eligibility. It is not used in this player's own update. |
| Opponent snapshot (rating, RD, volatility) | Immutable | |
| Score (1, ½, 0) | Immutable | The match outcome. It never changes. |
| Settled at | Immutable | When the result entered the rating history. For held matches this is when the hold ended. |
| Formula version | Immutable | Which rating constants and code produced this event. |
| State after (rating, RD, volatility) | Derived, rewritten by replay | A checkpoint. It can always be rebuilt from the immutable fields. |
| Revision count, last replayed at | Derived | Kept for diagnostics and audit. |

The player's current rating row is a cache of the last event's "state
after". It can be rebuilt at any time from the event list.

#### The rating ledger

**Principles (Decided):**
- Original match adjustments are immutable.
- Recalculation adjustments are separate, append-only entries.
- Historical match outcomes and original adjustments are never silently
  rewritten.
- The ledger reconciles exactly with the current rating.

The entry design below follows those principles and is Proposed. Its
storage is an implementation detail.

The ledger is the player-facing record of how the rating moved. It is
separate from the events and is append-only: entries are written once and
never edited or deleted. There are two kinds of entry.

| Entry | Written when | Delta |
| --- | --- | --- |
| **Match adjustment** | Every time a match settles, once per player | The match's own contribution at its place in play order: the rating after this match minus the rating after the match before it. |
| **Recalculation adjustment** | Only when a match settles late and the replay changes the contribution of any later match | The change in the current rating that is *not* the late match's own: the sum of how much each later match's contribution moved. |

Each entry stores:
- its sequence number;
- its kind;
- the match id: the match itself, or the late match that caused the
  recalculation;
- when it was written;
- the delta;
- the running ledger total after it.

A recalculation entry also lists **every affected match**, with its
contribution before and after. Its reason is fixed: "an earlier match
settled late" (with the match id and how late). It can also carry the
reason for the hold, for example "released after review".

**Why the ledger stays consistent.** When a match settles late, the
player's current rating moves by (current after − current before). This
always splits exactly into:
- the new match's own contribution (the match adjustment);
- the sum of the changes to later matches' contributions (the
  recalculation adjustment).

So the two entries add up to exactly the real movement, every time. Over
the whole ledger the movements telescope: **1500 + the sum of all entries
= the current rating**. This is true by construction, and the simulation
confirmed it: the largest error was 3 × 10⁻¹² points over about 7,000
matches. Each recalculation entry also equals the sum of the per-match
changes it lists. When a match settles in order, no recalculation entry is
written, because nothing changes.

Example from the variant D simulation. A win, played early in the
player's history while they were still new, settled late:

| # | Entry | Delta | Ledger total |
| --- | --- | --- | --- |
| 81 | Match 7112 | +4.02 | 1502.9 |
| 82 | Match 1000000 (settled late) | +98.42 | 1601.3 |
| 83 | Recalculation caused by match 1000000: 76 later matches, e.g. #766 +63.4 → +42.9 | −93.37 | 1507.9 |

Current rating: 1507.9. The net effect was +5.05.

**Why the two entries often offset each other under variant D.** The
match adjustment is the late match's effect at its place in play order.
For an early match, that falls at a time when the player's RD was high,
so it is large. But every later match now starts from a rating that
includes the late result, so those later matches correct for it. The
recalculation entry records that correction. The net change to the
current rating is usually small, and it gets smaller the later the result
arrives, because more evidence has accumulated since (see Practicality).
This is the rating working as intended. But it affects how the pair
should be presented (see the open question under "Results screen").

#### Recalculation and concurrent settlements on the server

The outcomes are **Decided**:
- a settlement updates both participants, or neither;
- concurrent settlements give the same result in any order;
- snapshots are never corrected;
- rebuilds are exact.

The mechanism (locks, lock order, transactions, queues) is an
**implementation detail**. The points below describe one way to do it.

- **One transaction for each match.** Settling a match locks both
  players' rating rows, always in the same order (lower player id first,
  to avoid deadlocks). It then replays each player as above, writes the
  events and checkpoints, and commits. If anything fails, nothing is
  written.
- **Concurrency.** Two settlements that involve the same player are run
  one after the other by that lock. Their order doesn't matter: both
  orders produce identical states, which is check 1 below. Settlements for
  different players run in parallel.
- **Snapshots are not corrected after the fact.** A snapshot records the
  rating the server held at that moment. If replay later revises that
  player's history, existing snapshots and the matches they were used in
  stay as they are. This follows the evaluation-rating rule above.
- **Full rebuilds.** If a formula version changes, or for an audit, a
  player can be rebuilt from scratch. The rebuild must reproduce every
  stored checkpoint exactly (check 7). A version change is applied
  explicitly and recorded. It never happens silently.

#### Practicality as history grows

The "no fixed horizon" rule is Decided (principle 6). The figures below
are informational.

- **The replay has no fixed horizon.** Rating holds (7 days, longer if
  escalated) mean a result can enter the history weeks after it was
  played. The design must not assume a 7-day window, and there is no
  "frozen" cut-off. Any event can be replayed from any point.
- **Its cost is linear and small.** A replay costs one Glicko-2 step for
  each later event. For a heavy player (5 matches a day), measured in
  Python:
  - 30 days late: 150 events in 0.6 ms;
  - 120 days late: 600 events in 2.5 ms;
  - a full year, rebuilt from the start: 1,825 events in 7 ms.

  A database function will differ, but it stays linear. The real limit is
  how long holds can last, not the computation.
- Delayed settlement in the league simulation, using the variant D update
  step: 300 players over 90 days, with players still playing while
  results are held.

| Hold | Share held | Events replayed for a late result (median / p95 / max) | Net change to current rating at late settlement (median / p95 / max) | Size of recalculation entry (p95 / max) | Order-independent |
| --- | --- | --- | --- | --- | --- |
| None | 0% | 1 / 1 / 5 | 13.0 / 85.6 / 286.0 | 0.0 / 55.9 | Yes |
| 7 days | 5% | 5 / 11 / 17 | 11.0 / 38.4 / 103.9 | 43.8 / 177.9 | Yes |
| 14 days | 5% | 9 / 16 / 22 | 10.1 / 33.0 / 73.9 | 51.8 / 166.4 | Yes |
| 30 days | 5% | 18 / 28 / 36 | 8.6 / 23.8 / 42.7 | 78.0 / 190.0 | Yes |
| 60 days | 5% | 35 / 49 / 63 | 6.4 / 15.6 / 19.5 | 94.9 / 186.0 | Yes |
| 30 days | 20% | 16 / 27 / 38 | 9.4 / 26.1 / 60.7 | 98.4 / 252.5 | Yes |

The "None" row covers every settlement: even with no holds, chained runs
already settle some matches out of order. The other rows cover only the
held results. The large maximum changes in the "None" row are new
players, whose first matches move them a long way by design. Ranking
accuracy was 0.980–0.986. The ledger matched the current rating in every
scenario.

- **Under variant D, longer holds change the current rating less, not
  more.** The 95th percentile falls from 38 points (7 days) to 16 (60
  days), because later matches have already taught the system about the
  player. What grows is the size of the offsetting pair of ledger entries.
  So long holds are mainly a fairness and presentation issue, not a
  rating-accuracy one. The opponent's rating change also waits for the
  hold. **This is an input for area 2: how long an escalated case may
  stay open.**

#### Results screen and rating history

The first two points are Decided, as ledger principles. The presentation
is Proposed.

- **Match outcomes never change.** The winner, scores and draw are fixed
  at settlement. Rating replay never alters them.
- **The ledger is append-only** (see "The rating ledger"). The original
  match adjustment is never edited. Any later effect appears as a separate
  recalculation entry that says which match caused it and lists the
  matches it affected.
- **The results screen shows two separate things:**
  - **Match adjustment:** the original change recorded for this match. It
    is fixed and shown the same way forever.
  - **Your rating now:** the current rating. If it has moved since then
    for reasons other than later matches, a line says so, for example
    "Recalculated since: +9.1 (an earlier match settled late)", with a
    link to the ledger.
- **A result released from a hold** shows its match adjustment and, if
  there is one, the recalculation it caused as two lines. Pending review
  is never shown as a rating change.
- The simulation shows why the two must be separate. In the heavy-player
  test under variant D, a match released a year late had a match
  adjustment of +135.7 and a recalculation of −135.7: the current rating
  did not move at all. Folding them into one number would hide what
  happened. Showing only the match adjustment would suggest a gain that
  never reached the current rating.
- **Late results lead with the net change (Decided 2026-12-13).** When a
  result settles late, the screen first shows the **net change to the
  current rating**. The match adjustment and the recalculation adjustment
  are available underneath as supporting detail. Both are always
  available and never merged into one ledger entry. The reason: under
  variant D the two entries are often large and nearly cancel out. The
  p95 of the recalculation entry was 44–98 points, while the p95 net
  change was at most about 38.

#### Validation (2026-12-13, second run): 8 of 8 checks passed

The table shows the original step. The re-run with variant D is
summarised below the table. The second run used the two-entry ledger and a league in which 5% of
matches were held for 14 days (7,184 matches). Tests 6 and 8 were
strengthened.

| # | Check | Result |
| --- | --- | --- |
| 1 | Settlement order is irrelevant | 7,184 matches (259 held 14 days) settled in 20 random orders gave bit-identical states for all 300 players. The ledger matched the current rating every time (error ≤ 3 × 10⁻¹²). The delayed-settlement table repeats this for every hold length. |
| 2 | New players (RD 350) are stable out of order | 200 players × 50 orders of 8 matches: replay gave one final state every time. Plain per-match updates varied by up to 780 points (median 429). |
| 3 | Inactivity raises RD only | RD 60 grows to 61, 64, 68, 96 and 245 after 1, 4, 10, 52 and 520 idle weeks. The rating never moves, and RD never exceeds 350. |
| 4 | Multiple pending matches replay correctly | With holds, checkpointed replay equalled a separate from-scratch calculation for every player, with zero difference. |
| 5 | Draws are sensible | Equal ratings: 0. Underdog (1400 v 1600): +5.3. Favourite: −5.3. Underdog win: +15.5. |
| 6 | Match records, event inputs, snapshots and ledger never change | Half the matches were settled and everything was recorded. Then the rest settled, including late held matches (3,628 events revised, 672 recalculation entries added), and 50 players were fully rebuilt. Match records were unchanged. Every player's earlier ledger was an unchanged prefix of the new one. Every event's inputs were unchanged. Writes to a match record, a snapshot and a ledger entry were all refused. |
| 7 | Replay is deterministic | 10 full replays produced one identical state. |
| 8 | A late two-player match is consistent and isolated | A real match between two players was played early in both histories and settled at day 90, replaying 78 events each. Settling player A first or player B first gave identical states and ledgers. Both equalled an independent calculation. The two events mirror each other (snapshots swapped, scores summing to 1). Each ledger got one match entry and one recalculation entry listing 76 affected matches. The 298 other players were unchanged. |

**Re-run with the Decided variant D step: 8 of 8 passed.** This run had
7,185 matches, 237 of them held 14 days. All the results above held. The
differences: plain per-match updates without replay now varied by up to
144 points (check 2); draws gave ±5.1 and an underdog win +15.1 (check
5); and 3,426 events were revised, with 636 recalculation entries (check
6).

Ranking accuracy was about the same with or without replay (0.963–0.967
vs 0.959–0.965 in the first run). So replay makes ratings stable and
order-independent without costing accuracy. The suite is a model, not
real data. The final calibration must use real match data after launch.

#### Network validation (2026-12-13, third run): 15 of 15 checks passed

The earlier checks used isolated histories or a single late two-player
match. This run used a densely connected network:
- 40 players, with staggered start dates, over 90 days;
- about 675 matches per seed, across three seeds;
- about 435 of the 780 possible pairings played, with a median of 22
  different opponents per player;
- a quarter of matches held for 7, 14 or 30 days while play continued.

Each seed was settled in 27 different orders:
- 15 random orders;
- 10 orders in which held results arrived shuffled among the on-time ones;
- held results last, in reverse;
- everything in reverse.

| # | Check | Result (each of 3 seeds) |
| --- | --- | --- |
| N1 | Final ratings don't depend on settlement order | 0 player states differed across all 27 orders. |
| N2 | Both participants' histories stay consistent for every match | In every order, every match had exactly one event per participant. Each matched the match record, the pair mirrored each other, and no event lacked a match record. 0 inconsistencies. |
| N3 | Every ledger reconciles with the current rating | Largest error 2.5 × 10⁻¹² points, over 28 runs × 40 players. |
| N4 | Replaying one player's history leaves others untouched | All 40 players were each fully rebuilt and replayed from a third of the way in. Their own checkpoints were reproduced exactly, and 0 other histories changed, including every past opponent's. |
| N5 | A new late match changes only its two participants | Only the two participants changed. |

What this proves, and what it doesn't. Order independence holds **for a
given set of recorded matches**. In live play, *which* runs a player was
offered, and the snapshot values captured, depend on what had settled at
the time. That is intended: a snapshot records what the server knew. It
is not something replay should undo.

#### Comparison with conventional Glicko-2 (the evidence for variant D)

Conventional Glicko-2 (Glickman, 2012) works in batches. It collects
every result of a rating period, rates them together using everyone's
ratings at the start of the period, then moves on. My reference
implementation reproduces the published worked example: 1464.06, RD
151.52, volatility 0.05999.

The original hybrid (now superseded) differed from it in four ways:
1. one update per game instead of one per period;
2. the opponent's strength comes from their snapshot, not their live
   rating;
3. RD grows with elapsed time, and also per game;
4. the player's own rating in the expected result comes from their own
   snapshot.

Controlled tests isolated each difference.

| Test | Finding | Why |
| --- | --- | --- |
| C1 Glickman's example, the 3 games one at a time | 1463.8 vs 1464.1 | Single-game updates in sequence are almost identical to one batch for an established player. |
| C2 Volume: true skill 1700, 12 weeks, 1 to 15 games a week | Ratings agree closely. But **RD stays too high for frequent players: 68 vs 37 at 15 games a week.** | The hybrid adds RD growth twice: once for elapsed time and once more per game, through Glicko-2's per-period step. Conventional adds it once per period. Frequent players are left looking more uncertain than they are. |
| C3 A new player plays 5 runs before any result settles | **5 wins: 2011 vs 1794 conventional.** W L W L W: 1634 vs 1559. | Every expected result used the same stale own snapshot of 1500. Each win was scored as a surprise against "1500", while the RD-driven step size stayed large. The new information was counted again and again. |
| C4 Opponent improved after their snapshot | A win over a 1500 snapshot gives +10.2. Against the opponent's live 1700 it would give +15.5. | By design (evaluation-rating rule 1). The 150-point drift limit bounds the gap. |
| C5 Inactivity, 4 idle weeks | Identical RD (82.671406) and rating. | Time-based RD growth equals conventional's one increase per idle period. |
| C6 Late results | Conventional can't rate a period until all of it has settled. A late result changes every later period, both for that player and, through live ratings, for everyone they met afterwards. | Conventional isn't designed for asynchronous play. This is why the snapshot hybrid exists. |

**Two corrections, both accepted 2026-12-13 (together they make variant
D):**
- **(a) RD grows only with elapsed time.** The extra per-game increase is
  dropped.
- **(b) The player's own rating in the expected result comes from the
  play-order replay**: their rating just before this match in play order,
  not their own snapshot. The opponent's side still comes from the
  snapshot. When nothing was pending at play time, the two are the same.
  Snapshot rules 3 and 7 were amended to match.

Both corrections keep every replay guarantee: the update still reads only
the player's own earlier events and immutable match data. With variant D,
the network checks were re-run and passed 15 of 15, and the second-run
suite passed 8 of 8.

| Scenario | Original | (a) only | (b) only | **(a) + (b) = variant D** | Conventional, same pairings |
| --- | --- | --- | --- | --- | --- |
| C2 RD at 15 games a week (rating gap vs conventional) | 68 (24.9) | 38 (1.0) | 68 (24.9) | **38 (1.0)** | 37 |
| C3 five wins from a stale snapshot | 2011 | 2009 | 1837 | **1837** | 1794 |
| Accuracy, sparse league, 14-day holds 5% | 0.981 | 0.980 | 0.981 | **0.981** | 0.978 |
| Accuracy, sparse league, 30-day holds 20% | 0.974 | 0.976 | 0.982 | **0.981** | 0.975–0.981 |
| Accuracy, dense network, seed 1 | **0.930** | 0.927 | 0.964 | **0.962** | 0.963 |
| Accuracy, dense network, seed 2 | 0.964 | 0.963 | 0.970 | **0.971** | 0.974 |
| Median RD, dense network, seed 1 | 93 | 87 | 91 | **85** | 84 |

The original hybrid lost accuracy wherever players often played while
their own results were still pending (the dense network). Variant D
matches conventional Glicko-2 within the noise of the simulation, and it
stays asynchronous and order-independent.

The remaining differences under variant D are intended:
- **Per-game updates.** A new player moves after each game instead of
  once per period: 1837 vs 1794 after five wins.
- **Opponent snapshots** (rule 1, bounded by the drift limit).
- **Play order rather than settlement week.**

**Inactivity finding (open).** At volatility 0.06, a player idle for a
year comes back with an RD of about 96. That is below the candidate
Provisional threshold of 110, so they would not be shown as Provisional
again. This depends on the inactivity policy, which is still open.

**Provisional threshold (Proposed, open).** The candidate is Provisional
while RD ≥ 110. Re-measured under variant D, over 500 simulated new
players, the number of matches needed was about the same at 2 or 7
matches a week:

| Threshold | Matches needed: median (range) |
| --- | --- |
| RD < 150 | 7 (5–14) |
| RD < 110 | 13–14 (11–21) |
| RD < 90 | 20–21 (17–31) |

#### Superseded decisions (historical, not requirements)

These rules were once Decided or Proposed and have been replaced. They
are kept only so the history is clear. Implementation must not follow
them.

| Rule | Former wording | Replaced by | When and why |
| --- | --- | --- | --- |
| Snapshot rule 3 (Decided at the time) | "The expected result is worked out from those two snapshots, the same way for both players. The resulting changes are applied to each player's current rating when the match settles." | Amended rule 3: each player's own rating comes from their play-order replay, and the opponent's from their snapshot | 2026-12-13. Using a stale own snapshot overrated players with pending results: 5 wins gave 2011 vs 1794 conventionally. |
| Snapshot rule 7 (Decided at the time) | "Each player's own deviation and volatility come from their current state when the match settles … The expected result and the opponent's strength still come from the snapshots." | Amended rule 7: own rating, RD and volatility all come from the replayed state, and RD grows with elapsed time only | 2026-12-13, as above |
| Original asynchronous Glicko-2 step (Proposed at the time) | Inflate RD for elapsed time. Expected result from both snapshots. Standard single-game step, including the per-game RD increase √(RD² + volatility′²). | Variant D | 2026-12-13. Frequent players kept RD too high (68 vs 37), and dense-network accuracy fell to 0.930 vs 0.963. |
| Per-match updates in settlement order (first simulation) | Each settled match updates the current rating when it settles | Play-order replay | 2026-12-13. A new player's final rating varied by up to 121 points with settlement order. |
| "A replay is bounded by the life of a set" (Proposed at the time) | Events older than about 7 days are effectively frozen | Replay principle 6: no fixed horizon | 2026-12-13. Rating holds can last longer than 7 days. |
| Single "change at settlement" ledger entry (Proposed at the time) | One entry per match, including any knock-on recalculation | Separate match and recalculation entries | 2026-12-13, at the user's request |

## Direct challenges: named opponents (Decided)

- Challenge a friend or classmate, who is notified.
- Both play the same challenge within 24 hours.
- The result is published once both have finished. Rematches are
  supported.
- **Unrated.** Direct challenges never affect competitive rating, subject
  rankings, overall rankings or ranked matchmaking. Opponents are chosen by
  players, so a rated challenge could be farmed (friends trading wins) or
  used to pick easy opponents.
- **XP.** Each player who completes their part of a valid challenge gets
  participation XP. Creating a challenge earns no XP.
- **Head-to-head record.** The app keeps a record between each pair of
  players: wins, losses and draws. It counts **completed** challenges only.
- **Expiry.** If the opponent doesn't finish before the deadline, the
  challenge is marked **Expired**. No win, loss or draw is recorded, and no
  rating changes. XP already earned by a player who finished stays with
  them.

## Technical architecture (in progress, started 2026-12-13)

### Backend (Decided)

- **Postgres-first.** All authoritative competitive logic runs in Supabase
  Postgres, as server functions (security definer) called by the app,
  behind row-level security. No new server tier is assumed. One is added
  only if a specific need appears.
- **Security definer functions are not automatically safe.** Every
  competitive function must:
  - grant execute only to the roles that need it (revoked from public);
  - set an empty `search_path`;
  - check the caller's identity explicitly (`auth.uid()`);
  - check match ownership and state.

  The existing functions already pin the search path and restrict
  execute. That is a useful pattern, not a substitute for review. **The
  competitive functions get a separate security review before release.**
- *Implementation detail:* scheduled work runs through pg_cron (match
  deadlines, set expiry, auto-applying held results). Enabling it on the
  live project needs approval.

### Question lifecycle and the sealed ranked pool

- **Decided: eligibility is separate from storage.** Ranked and practice
  questions can live in the same bank. What differs is their state, and
  access is enforced by the server.
- **Decided: a question is sealed while it is ranked-active.** It is
  unavailable to practice, never readable by the app, and served only by
  ranked match functions.
- **Decided: retirement from ranked play is permanent.** A retired
  question becomes practice material and never returns to ranked play,
  because its answer is now available.
- **Decided: retirement never breaks an open match.** A question set
  already assigned stays immutable and usable. A question moves first to
  *retiring*: no new sets may include it. It becomes *retired* only when
  every set and run containing it has reached a terminal state (used up,
  expired or voided). A rating hold does not block retirement, because
  both performances are already complete.
- **Decided: the question lifecycle.**

  | State | Ranked play | Practice | Meaning |
  | --- | --- | --- | --- |
  | **Unreleased** | Eligible for promotion | No | Never exposed to players. Answers stay on the server. |
  | **Ranked active** | Yes, in new sets | No | Exposure and age limits apply. |
  | **Retiring** | No new sets | No | Existing sets finish or close. |
  | **Retired (practice)** | Never again | Yes | Permanently excluded from ranked play. |
  | **Practice** | Never | Yes | Never meant for ranked competition. |

  Promotion into ranked play is possible **only from Unreleased**. Once a
  question and its answer have been publicly available, nobody can
  establish that players haven't seen or kept them, so it can never enter
  ranked competition.
- **Decided: exposure means served, not completed.** A question counts as
  exposed to a player as soon as the server sends it, even if they then
  abandon the match. Otherwise players could manipulate the exposure
  limit.
- **Decided: Retiring stops new allocations immediately.** Existing
  immutable sets can finish, but the question can't enter another set.
- **Decided: the database enforces the boundary.** A lifecycle status
  column is not enough while the questions table can be read by anyone.
  Unreleased, Ranked active and Retiring questions, and their answers,
  must be impossible to reach through the practice app or any public
  policy. The practice interface receives only practice-eligible
  questions (Practice and Retired). Ranked delivery uses the protected
  server path.
- **Decided: bank.sql is on hold** until the lifecycle, the access
  policies and the delivery functions exist. Unreleased rows must not be
  added to a publicly readable table on the assumption that a status will
  protect them. The Form 4 draft bank (832 Mathematics and 550 Science
  Double Award questions) enters as Unreleased, **provided it has
  genuinely never been exposed**.
- **Open: the Form 4 bank's exposure.** Its source files
  (`supabase/seed/bank/*.json`, `supabase/bank.sql`), answers included,
  were pushed on 2026-12-13 to a GitHub repository that is **public**.
  The bank has not been in the app or the database, but it has been
  publicly readable on GitHub. See "Content storage" below.
- **Decided in principle: content storage.** Unreleased and ranked
  content must never be kept in a public location, including a public
  source repository. *Where ranked content is authored and stored is
  open.*
- *Proposed:* a ranked period ends automatically, when the question
  reaches an **exposure limit** (number of players served) or a **maximum
  ranked age**, whichever comes first. The values are open.

### Ranked question delivery and answers (Decided)

- Questions are sent **one at a time, after Start**. The server records
  which question is currently available to the player in that match. It
  accepts an answer only for the question it served, in sequence, and
  only from the match's player while the match is open.
- Correct answers are never sent to the app before the result is
  revealed.
- **Each answer is accepted once, validated against the active match, and
  immutable.**
- **Timestamps:**
  - `server_received_at` is generated by Postgres. It is authoritative and
    governs deadlines.
  - `client_answered_at` is optional and untrusted. It is evidence for
    investigating suspicious timing, never proof.

### Rating history events (Decided)

These three concepts are distinct and are never merged:

| Concept | What it is | Changes? |
| --- | --- | --- |
| **Match outcome** | What happened in the competition | Never |
| **Rating event** | How that match affected the rating history (one per player per match per ladder) | Its inputs never change. Its derived state is rewritten only by replay. |
| **Rating correction event** | A later, append-only event that changes how an earlier event counts in replay, for example removing a match's contribution because an answer key was wrong. It names the affected match and records the reason and the authority. | Never; it is appended |

- A correction never edits or deletes the original match or rating event.
  Replay applies the correction deterministically. The ledger records the
  resulting change as its own entry.
- *Open (area 4):* the policy for when a wrong answer key leads to a
  correction, and whether the correction removes or recalculates the
  match's contribution.

### Seasons (Decided as a distinction)

- A **season** and a **rating reset** are different things and must never
  be treated as the same. A season can simply be a leaderboard period,
  with ratings continuing across it.
- If ratings are ever reset or softened, the reset is an **explicit event
  in the rating history**, so replay stays deterministic.
- *Open:* whether seasons exist, their length, and whether any rating
  reset happens.

### Main entities (Proposed)

- competition population;
- ladder (population × overall or subject);
- question, with its lifecycle state;
- question set, with its blueprint version;
- recorded run;
- ranked match, with separate outcome and rating states;
- served question and answer records;
- rating event, rating correction event, and season reset event (if
  used);
- rating ledger entry;
- current rating cache (player × ladder);
- flags and review actions;
- season;
- formula version.

Tables, columns and indexes are implementation details.

## Open questions

The order of work: close the competitive rules (1 and 2), then the rating
and ranking model (3 and 5), then the technical architecture: entities,
server duties, transactions, security, failure handling, and review roles,
permissions and audit records.

### 1. Matchmaking and recorded-run eligibility

- Confirm the 150-point drift limit and the Matchmaking numbers. The
  rating system is now chosen (Glicko-2), so these are open configuration
  values. All other questions in this area are answered.
- Matchmaking eligibility when RD is high (see area 3).

### 2. Match outcomes and exceptional cases

- How long an escalated case may stay open before a decision is required.
  Replay handles any length. Under variant D, the net change to the
  current rating at release *shrinks* with longer holds (p95 38 points at
  7 days, 16 at 60 days). But the offsetting pair of ledger entries grows,
  and an innocent opponent's rating change waits too. So this is a
  fairness and presentation question, not a rating-accuracy one.
- Detection signals and their thresholds (they can be tuned after launch).
- How long a match's deadline is.

### 3. Rating and ranking (next)

Decided on 2026-12-13: Glicko-2 (variant D), the play-order replay
architecture, and the append-only ledger principles. Still open:

- **Glicko-2 configuration (Proposed):**
  - Provisional status and its RD threshold. The candidate is RD < 110,
    about 13–14 matches.
  - Inactivity policy and RD recovery. At volatility 0.06, a year idle
    only brings RD back to about 96.
  - Whether a returning player can become Provisional again.
  - Matchmaking eligibility when RD is high.
  - The constants: initial rating, RD and volatility; τ; the RD time unit;
    the RD cap.
- ~~How subject ratings combine into the overall rating.~~ Resolved: they
  don't. The overall rating is earned in all-rounder matches (see "Ranked
  match types").
- ~~Ranked subject pool.~~ Resolved: a compulsory core for All-rounder,
  and separate Specialist eligibility (see "Ranked subject eligibility").
- ~~Competition population.~~ Resolved: every ladder is scoped to a
  population, and launch has one population (Form 4, one curriculum).
- The values of the All-rounder blueprint: subject proportions, question
  counts and difficulty distribution.
- Which ranked formats launch first.
- Rank tiers and their thresholds.
- Seasons: whether to have them, their length and resets.

### 4. Question integrity

- How questions are selected and balanced in a set.
- Preventing exposure and answer sharing. Ranked sets come from the same
  bank as practice, and a ranked-only pool would strengthen "no practising
  the set".
- What happens to a set at its usage limit.
- Invalid questions and marking errors in matches already played.

### 5. Leaderboards and progression

- School, regional and national rankings.
- Showing subject rankings next to overall rankings.
- How XP, levels, achievements and ranks sit together without undermining
  one another.
- Keeping Daily Challenge rankings separate from Arena ratings.
