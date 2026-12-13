# Algebra vertical slice: draft question bank

**Status: DRAFT. Every question needs a Mathematics teacher's review before it
counts towards mastery.** Nothing here is wired into the app or the database
yet. The app still uses `supabase/seed/questions.csv` and
`lib/data/question_bank.dart`, which this folder does not change.

This is the question set for the first vertical slice in the Foundational
Architecture spec v1.1 (Mathematics pilot section): about 18 connected
objectives from 1.1 Number and 3 Algebra, with about 10 varied questions each.

## What is here

| File | What it holds |
| --- | --- |
| `objectives.json` | 20 draft learning objectives with tier, papers, prerequisites (required or supporting, all or advanced), the app topic they map to, and a draft form and term |
| `questions.json` | 181 questions. The source of truth |
| `misconceptions.json` | 94 misconception tags. Every wrong option, and the common wrong answers for typed questions, points to one |
| `review.csv` | A flat copy of the questions for a teacher to review in Excel or Google Sheets. It has empty `reviewer` and `reviewer_comments` columns |

## Objectives and counts

| Id | Objective | Tier | Questions |
| --- | --- | --- | --- |
| MA-1.1-01 | Calculate with directed (negative) numbers | core | 10 |
| MA-1.1-02 | Laws of indices: whole-number, zero and negative indices | core | 10 |
| MA-1.1-03 | Fractional indices and surds | extended | 9 |
| MA-3.1-01 | Substitute into formulae and expressions | core | 9 |
| MA-3.1-02 | Change the subject (subject appears once) | core | 9 |
| MA-3.1-03 | Change the subject (appears twice, or in a power or root) | extended | 9 |
| MA-3.2-01 | Collect like terms | core | 9 |
| MA-3.2-02 | Expand single and double brackets | core | 9 |
| MA-3.2-03 | Factorise by common factors | core | 9 |
| MA-3.2-04 | Factorise quadratics x² + bx + c and ax² + bx + c | core | 9 |
| MA-3.2-05 | Factorise a difference of two squares | core | 9 |
| MA-3.2-06 | Algebraic fractions | extended | 9 |
| MA-3.3-01 | Solve linear equations | core | 9 |
| MA-3.3-02 | Solve equations with fractions | core | 9 |
| MA-3.3-03 | Form and solve equations from words | core | 9 |
| MA-3.3-04 | Simultaneous linear equations | core | 9 |
| MA-3.3-05 | Quadratic equations by factorisation | core | 9 |
| MA-3.3-06 | Quadratic equations by the formula | extended | 9 |
| MA-3.3-07 | Linear inequalities and number lines | core | 9 |
| MA-3.3-08 | Inequalities as regions in the plane | extended | 8 |

The 3.3 objectives are the eight in the spec's worked example. The 1.1, 3.1
and 3.2 ones are new drafts, split so each is small enough to measure.

## How each question is tagged

Every question has the metadata fields from the spec: primary objective,
authored difficulty (1 to 5), quality category (foundational, application,
multi-step reasoning, misconception check, exam style), variation tags
(structure, abstract or worded context, direct or problem-solving reasoning,
representation), question type, papers and calculator flag, expected time in
seconds, mark scheme, explanation, source, reviewer and status (all `draft`).

Question types:

- **mcq** (137): 4 options, the type the app supports today. Every wrong
  option is a plausible error and carries a misconception tag.
- **numeric** (27): a number with a tolerance and units rule.
- **short** (17): a fixed list of accepted forms. Some are multi-mark with
  M1/A1 schemes.

The app can only show `mcq` today. Numeric and short questions are ready for
when it can mark them.

## Existing Maths questions

Of the 54 Maths questions in the app, 9 belong to this slice and are included
here with `legacy_id` set: `m2`, `m6`, `0563-007`, `0563-008`, `0563-018`,
`0563-019`, `0563-020`, `0563-021` and `0563-022`. Seven keep their prompt,
options and option order, and gain tags and fuller explanations. Two (`m2` and `0563-021`) keep their
prompt and answer but have new wrong options that point to specific errors;
the old ones were arbitrary numbers. The other 45 Maths questions sit outside
the slice (mensuration, geometry, statistics and so on) and are unchanged.

## Checking the content

```
python tool/validate_algebra_slice.py            # structure
python tool/validate_algebra_slice.py --maths    # also checks every answer (needs: pip install sympy)
python tool/validate_algebra_slice.py --csv      # also rewrites review.csv
```

The structure check covers unique ids, known objectives and misconception tags,
no prerequisite loops, one correct option out of four, no calculator on Paper 1,
extended objectives on Paper 3 only, at least 8 questions and more than one
difficulty per objective.

With `--maths`, each question's `check` field (a sympy expression) is
evaluated, so every keyed answer has been confirmed by computer algebra. Four
answers depend on a described diagram or on wording and are listed to check by
eye: MA-3.3-07-Q04, MA-3.3-08-Q02, MA-3.3-08-Q03 and MA-3.3-08-Q07.

## For the reviewing teacher

Please check, and note anything in `review.csv`:

1. The objectives: wording, tier, papers, prerequisites and form/term. All
   are guesses from the BEC 0563 syllabus, and that syllabus's currency is
   itself unconfirmed.
2. That each question tests its objective at the stated difficulty.
3. That the wrong options are errors Botswana learners actually make.
4. Items flagged in `notes`: possible syllabus gaps (grouping, the
   discriminant), items that need a diagram, and items that lean on topics
   outside the slice.

A question moves from `draft` to `reviewed` only when a named reviewer has
checked it.
