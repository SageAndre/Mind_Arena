"""Checks the algebra-slice content files in content/maths/algebra-slice/.

Run from the project root:

    python tool/validate_algebra_slice.py            # structure checks
    python tool/validate_algebra_slice.py --maths    # also check every answer
    python tool/validate_algebra_slice.py --csv      # also write review.csv

--maths needs sympy (pip install sympy). Each question carries a `check`: a
sympy expression that is True when the keyed answer is right. A check of
"True" marks an item whose answer can only be checked by reading it (diagrams,
wording); those are listed so a reviewer looks at them.

review.csv is a flat copy of the questions for a teacher to review in a
spreadsheet. The JSON files stay the source of truth.

Nothing here touches the app or the database. The app does not read these
files yet.
"""

import csv
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "content" / "maths" / "algebra-slice"

QUALITIES = {"foundational", "application", "multi_step_reasoning", "misconception_check", "exam_style"}
TYPES = {"mcq", "numeric", "short"}
STATUSES = {"draft", "reviewed", "live", "retired"}
MIN_PER_OBJECTIVE = 8


def load(name):
    return json.loads((DIR / name).read_text(encoding="utf-8"))


def main(args):
    objectives = load("objectives.json")["objectives"]
    misconceptions = {m["id"] for m in load("misconceptions.json")["misconceptions"]}
    questions = load("questions.json")["questions"]
    errors = []

    def err(where, msg):
        errors.append(f"{where}: {msg}")

    objs = {}
    for o in objectives:
        if o["id"] in objs:
            err(o["id"], "duplicate objective id")
        objs[o["id"]] = o
        if o["tier"] not in {"core", "extended"}:
            err(o["id"], f"bad tier {o['tier']}")
        if o["tier"] == "extended" and o["papers"] != [3]:
            err(o["id"], "extended objectives are examined on Paper 3 only")
    for o in objectives:
        for p in o["prerequisites"]:
            if p["objective"] not in objs:
                err(o["id"], f"unknown prerequisite {p['objective']}")
            if p["type"] not in {"required", "supporting"}:
                err(o["id"], f"bad prerequisite type {p['type']}")

    # Prerequisite graph must not loop.
    state = {}

    def visit(oid, path):
        if state.get(oid) == 1:
            err(oid, "prerequisite cycle: " + " -> ".join(path + [oid]))
            return
        if state.get(oid) == 2:
            return
        state[oid] = 1
        for p in objs[oid]["prerequisites"]:
            if p["objective"] in objs:
                visit(p["objective"], path + [oid])
        state[oid] = 2

    for oid in objs:
        visit(oid, [])

    seen = set()
    used_tags = Counter()
    for q in questions:
        qid = q["id"]
        if qid in seen:
            err(qid, "duplicate question id")
        seen.add(qid)
        o = objs.get(q["objective"])
        if not o:
            err(qid, f"unknown objective {q['objective']}")
            continue
        if q["type"] not in TYPES:
            err(qid, f"bad type {q['type']}")
        if q["quality"] not in QUALITIES:
            err(qid, f"bad quality {q['quality']}")
        if q["status"] not in STATUSES:
            err(qid, f"bad status {q['status']}")
        if not 1 <= q["difficulty"] <= 5:
            err(qid, "difficulty must be 1 to 5")
        if not 5 <= q["expected_time_s"] <= 600:
            err(qid, "expected_time_s looks wrong")
        if not set(q["papers"]) <= set(o["papers"]):
            err(qid, f"papers {q['papers']} not allowed for objective papers {o['papers']}")
        if 1 in q["papers"] and q["calculator"]:
            err(qid, "Paper 1 is non-calculator")
        if not q.get("explanation"):
            err(qid, "missing explanation")
        if not q.get("mark_scheme"):
            err(qid, "missing mark scheme")
        if q["type"] == "mcq":
            opts = q["options"]
            if len(opts) != 4:
                err(qid, "multiple choice needs 4 options")
            if sum(1 for x in opts if x["correct"]) != 1:
                err(qid, "needs exactly one correct option")
            if len({x["text"] for x in opts}) != len(opts):
                err(qid, "duplicate option text")
            for x in opts:
                if not x["correct"]:
                    if x["misconception"] not in misconceptions:
                        err(qid, f"distractor '{x['text']}' has unknown misconception {x['misconception']}")
                    used_tags[x["misconception"]] += 1
        else:
            if "answer" not in q:
                err(qid, "missing answer")
            for w in q.get("common_wrong_answers", []):
                if w["misconception"] not in misconceptions:
                    err(qid, f"unknown misconception {w['misconception']}")
                used_tags[w["misconception"]] += 1

    by_obj = defaultdict(list)
    for q in questions:
        by_obj[q["objective"]].append(q)
    for oid in objs:
        n = len(by_obj[oid])
        if n < MIN_PER_OBJECTIVE:
            err(oid, f"only {n} questions (want at least {MIN_PER_OBJECTIVE})")
        diffs = {q["difficulty"] for q in by_obj[oid]}
        if len(diffs) < 2:
            err(oid, "all questions have the same difficulty")

    manual = []
    if "--maths" in args:
        manual = check_maths(questions, err)

    if "--csv" in args:
        write_csv(questions, objs)

    report(objs, questions, by_obj, used_tags, misconceptions, manual)
    if errors:
        print(f"\n{len(errors)} problem(s):")
        for e in errors:
            print("  " + e)
        return 1
    print("\nOK")
    return 0


def check_maths(questions, err):
    try:
        import sympy
    except ImportError:
        print("sympy is not installed: pip install sympy")
        sys.exit(2)
    ns = {k: getattr(sympy, k) for k in dir(sympy) if not k.startswith("_")}
    for name in "x y a b c d f g h k l m n p q r s t u v A C E F T V".split():
        ns[name] = sympy.Symbol(name, positive=True) if name in "ACEFTVglr" else sympy.Symbol(name)
    ns["eq"] = lambda e1, e2: sympy.simplify(e1 - e2) == 0
    ns["oo"] = sympy.oo
    manual = []
    for q in questions:
        chk = q.get("check", "")
        if chk.strip() == "True":
            manual.append(q["id"])
            continue
        try:
            ok = eval(chk, ns)  # content written in this repo, not user input
        except Exception as e:  # noqa: BLE001
            err(q["id"], f"check failed to run: {e}")
            continue
        if ok is not True and not (hasattr(ok, "__bool__") and bool(ok)):
            err(q["id"], f"answer check is false: {chk}")
    return manual


def answer_text(q):
    if q["type"] == "mcq":
        return next(x["text"] for x in q["options"] if x["correct"])
    a = q["answer"]
    if q["type"] == "numeric":
        s = f"{a['value']}"
        if a.get("tolerance"):
            s += f" (±{a['tolerance']})"
        if a.get("units"):
            s += f" {a['units']}"
        return s
    return " | ".join(a["accepted"])


def write_csv(questions, objs):
    path = DIR / "review.csv"
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "objective", "objective_title", "tier", "type", "difficulty", "quality",
                    "structure", "context", "reasoning", "papers", "calculator", "expected_time_s",
                    "prompt", "option_a", "option_b", "option_c", "option_d", "answer",
                    "wrong_answer_misconceptions", "mark_scheme", "explanation", "legacy_id",
                    "notes", "status", "reviewer", "reviewer_comments"])
        for q in questions:
            o = objs[q["objective"]]
            opts = [x["text"] for x in q.get("options", [])] + [""] * 4
            if q["type"] == "mcq":
                tags = "; ".join(f"{x['text']} = {x['misconception']}" for x in q["options"] if not x["correct"])
            else:
                tags = "; ".join(f"{w['answer']} = {w['misconception']}" for w in q.get("common_wrong_answers", []))
            v = q["variation"]
            w.writerow([q["id"], q["objective"], o["title"], o["tier"], q["type"], q["difficulty"],
                        q["quality"], v["structure"], v["context"], v["reasoning"],
                        " ".join(map(str, q["papers"])), "yes" if q["calculator"] else "no",
                        q["expected_time_s"], q["prompt"], *opts[:4], answer_text(q), tags,
                        q["mark_scheme"], q["explanation"], q.get("legacy_id") or "",
                        q.get("notes") or "", q["status"], q.get("reviewer") or "", ""])
    print(f"Wrote {path.relative_to(ROOT)}")


def report(objs, questions, by_obj, used_tags, misconceptions, manual):
    print(f"{len(objs)} objectives, {len(questions)} questions, {len(misconceptions)} misconception tags\n")
    print(f"{'objective':<11} {'tier':<8} {'n':>3}  diff 1-5        types            qualities")
    for oid, o in objs.items():
        qs = by_obj[oid]
        d = Counter(q["difficulty"] for q in qs)
        t = Counter(q["type"] for q in qs)
        ql = Counter(q["quality"][:4] for q in qs)
        print(f"{oid:<11} {o['tier']:<8} {len(qs):>3}  "
              + " ".join(str(d.get(i, 0)) for i in range(1, 6)) + "      "
              + ", ".join(f"{k} {v}" for k, v in sorted(t.items())).ljust(17)
              + ", ".join(f"{k} {v}" for k, v in sorted(ql.items())))
    unused = sorted(misconceptions - set(used_tags))
    if unused:
        print(f"\nMisconception tags not used yet: {', '.join(unused)}")
    if manual:
        print(f"\nAnswers to check by eye ({len(manual)}): {', '.join(manual)}")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
