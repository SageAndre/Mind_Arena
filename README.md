# Mind Arena

A daily brain-training and learning app for students. Each day players get a
challenge that mixes **trivia, a mini-game and a strategy duel**. Scores rank
them against their **school, region and nation**. A learning mode turns every
wrong answer into a lesson, and study-skill notes teach how to revise and how
to approach exam questions.

**Stack:** Flutter (Dart 3.14), `material_ui`, `shared_preferences`, bundled
Barlow font (OFL, `assets/fonts/`).
**Platforms:** Android, iOS.

## Features (prototype)

| Area | What's there |
| --- | --- |
| Daily Challenge | 3 rounds (Knowledge Sprint trivia → Speed Maths *or* Memory Grid → Stone Duel). The same set for everyone each day, seeded by date. Only the first attempt counts. Builds a streak. |
| Learn | Untimed subject quizzes (the BGCSE subjects Mathematics, Science Double Award, English, Geography and Social Studies). Every answer shows an explanation; wrong answers add a study tip. 6 study-skills notes. |
| Arena | Live 1v1 trivia duel (matchmaking, speed-based scoring) and practice versions of each mini-game with personal bests. |
| Ranks | Leaderboards by School / Region / National, Today and All-time. |
| Profile | Level, XP, streak, accuracy, duel record, profile edit and reset. |

## Running

```sh
flutter pub get
flutter run          # on an Android emulator / iOS simulator / device
flutter test         # unit + widget tests
flutter analyze
```

## Structure

```text
lib/
├── main.dart                 # entry point; picks the backend
├── app.dart                  # MaterialApp, onboarding gate, bottom-nav shell
├── core/
│   ├── theme.dart            # design tokens, light + dark themes (context.arena)
│   ├── catalog.dart          # game/subject presentation (titles, colours, art)
│   ├── progress.dart         # achievements, streaks, skills (derived, not stored)
│   └── models.dart, daily.dart
├── data/                     # bundled question bank and study notes
├── games/                    # trivia, speed maths, memory grid, stone duel
├── screens/                  # home, learn, arena, duel, ranks, profile…
├── services/
│   ├── backend.dart          # ArenaBackend interface (server contract)
│   ├── mock_backend.dart     # simulated players, rankings and matchmaking
│   └── app_state.dart        # profile, XP, streaks, persistence
└── widgets/
    ├── ui.dart               # Panel, Tag, rings, bars, tabs, empty/error states
    ├── art.dart              # original illustrations drawn in code
    ├── common.dart           # activity intro, countdown, results + XP/level-up
    └── nav_bar.dart          # floating bottom navigation
test/                         # logic, widget and redesign (layout sweep) tests
```

## Design system

Colours, spacing and radii live in `lib/core/theme.dart`. Read theme-aware
colours with `context.arena` (e.g. `context.arena.surface`) rather than
hard-coding them, so every screen works in light and dark. `ink(color)` returns
a text-safe variant of any brand colour (4.5:1 contrast). The appearance choice
is stored under the `settings.themeMode` preference; recently opened activities
under `recent.v1`. The profile format (`profile.v1`) is unchanged.

## Backend status

Online features go through the `ArenaBackend` interface in
`lib/services/backend.dart`.

- **Supabase (default).** `SupabaseBackend` stores players and Daily
  Challenge scores in Postgres and reads ranked boards from the
  `leaderboard()` database function. Connection settings are in
  `lib/services/supabase_config.dart` (publishable key only; never the
  secret/service_role key). Each device signs in anonymously.
- **Database setup.** Paste `supabase/schema.sql` into the Supabase SQL
  Editor and run it, and turn on *Authentication > Sign In / Providers >
  Allow anonymous sign-ins*. Then run `supabase/topics.sql` the same way to
  load the syllabus topics, `supabase/questions.sql` to load the
  questions, `supabase/mastery.sql` for the mastery engine, and then
  `supabase/bank.sql` for the draft question bank. All five files are safe
  to re-run.
- **Mastery engine.** Every quiz answer is stored as evidence (an attempt)
  and turned into a level per topic by mastery model v0 from the
  architecture spec: `lib/core/mastery_engine.dart` on the phone and the
  same formula in `supabase/mastery.sql` on the server. The server marks
  answers itself, its figures replace the phone's once answers are sent,
  and attempts are never edited (corrections go through `adjudicate()`,
  which only the service role can call). Until curriculum objectives are
  written, syllabus topics (e.g. `0563/1/1.1`) stand in for objectives.
  `test/mastery_engine_test.dart` holds the spec's model acceptance tests;
  one that v0 fails is kept, skipped, with the finding.
- **Subjects and topics.** `lib/data/exam_subjects.dart` lists the BGCSE and
  BSSE subjects with their BEC codes. Syllabus topics live in
  `supabase/seed/topics.csv`; after editing it, run
  `python tool/gen_topics.py` to regenerate `supabase/topics.sql` and
  `lib/data/syllabus_topics.dart`. Questions list the topics they test in
  `topics`.
- **Questions.** Syllabus questions live in `supabase/seed/questions.csv`
  (one row each, placed by module, topic and sub-topic as in topics.csv).
  After editing it, run `python tool/gen_questions.py`. It stops on any row
  that is not on a single syllabus topic, has a repeated option, or has a
  bad answer letter; otherwise it regenerates `lib/data/bec_questions.dart`
  (the copy built into the app) and `supabase/questions.sql`.
- **Draft question bank.** `supabase/seed/bank/` holds one questions.json
  per subject (Form 4 Mathematics and Science Double Award so far), with
  multiple-choice, numeric, short and structured questions. None has been
  checked by a teacher yet. Run `python tool/gen_bank_sql.py` after editing a
  file to regenerate `supabase/bank.sql`. It leaves out the questions in a
  file's `meta.excluded` and structured questions, which the app can't show
  yet. Typed answers are marked by `TypedAnswer` in `lib/core/models.dart`
  on the phone and by `mark_typed()` in `supabase/mastery.sql` on the server;
  change both together. `test/bank_test.dart` checks that every question
  marks its own answers right. These questions are practice only. Questions
  for ranked play go straight into the database and are never committed here.
- **Publishing a question fix without an app release.** Run the new
  `supabase/questions.sql` in the SQL Editor. Phones download the changed
  rows on their next sync (app start or sign-up) and keep them for offline
  use. Questions removed from the CSV are retired (`active = false`), and
  phones drop them. Edit the CSV rather than the table: the next
  `questions.sql` run replaces edits made in the dashboard. The next app
  release picks up the same changes in its built-in copy.
  Each syllabus code with questions needs a `Subject` in
  `lib/core/models.dart`, and its `learn_<name>` id in the scoring function
  in `schema.sql`. The Daily Challenge and duels only draw from
  `Subject.general`, so everyone gets a fair, shared set.
- **Schools are BEC examination centres.** Registration picks from
  `lib/data/bec_centres.dart`; the same list is seeded into the `centres`
  table, along with the BGCSE `subjects`. The profile still stores the
  centre's name and region, and the backend adds the centre code so school
  boards match on code.
- **Duels are still simulated** on the device (`simulatedDuels`), and the UI
  says so. Live matchmaking is a later step (Supabase Realtime).
- **Offline preview.** `flutter run --dart-define=USE_SUPABASE=false` uses
  `MockBackend`, which generates rival players on the device; the UI labels
  them as simulated (`simulatedRankings`). Tests use it too.
- **Server scoring.** Every finished activity goes to the
  `submit_activity()` database function, which checks it (known activity,
  possible score, believable duration, not a second Daily Challenge) and
  awards XP and weekly points within daily caps. The app shows XP
  instantly, then adopts the server's figure. Offline results queue on the
  phone (`pending.v1`) and are sent later (up to 48 hours). Rules live in
  `lib/core/scoring.dart` and the SQL function; change both together.
- **Boards.** "Today" ranks the Daily Challenge; "This week" ranks weekly
  points, which reset Friday 00:00 Botswana time, with last week's top 3
  kept. Independent learners (no school) appear on region and national
  boards.
- **Reset progress** clears the phone only. The server keeps XP, Daily
  Challenge scores and points, and restores them after sign-up, so a reset
  can't replay today's Daily Challenge.
- **Known limit.** Game scores are measured on the phone, so the server can
  reject impossible ones and cap rewards but cannot prove a score.

## Open decisions

- Account recovery (anonymous accounts are tied to one device).
- Question content for the remaining BGCSE subjects.
- Question content source: curriculum alignment, number of subjects, review
  process.
- Privacy for minors: what's shown on public leaderboards (full name vs
  nickname) and parental/school consent.
- Licence.
