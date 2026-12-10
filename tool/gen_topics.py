"""Builds the syllabus topic tree from supabase/seed/topics.csv.

Run from the project root after editing the CSV:

    python tool/gen_topics.py

It writes two generated files (do not edit them by hand):
  * supabase/topics.sql           run in the Supabase SQL Editor after schema.sql
  * lib/data/syllabus_topics.dart the same tree, bundled in the app

Each CSV row is a path: module, then topic, then sub-topic. The tree has one
node per distinct path. A node's id is its subject code plus one segment per
level: the node's number if it has one ("1.1"), otherwise a slug of its name
("fractions"). So ids survive rewording of numbered topics, e.g.
"0563/1/1.1/fractions".

Clean-up rules:
  * "1.0 General Physics" and "11 Carbon Chemistry" both number as "1"/"11".
  * A child that only repeats its parent's name, and is its only child, is
    dropped ("18.0 Biotechnology" > "Biotechnology").
  * "(topics not retrieved)" rows are skipped; the module stays.
  * "(choose either)" / "(choose any two)" are stripped from the name and
    stored as choose = 1 / 2: students study only that many of the children,
    so unpractised ones must not count as weak areas.
  * English topics get a strand (listening, speaking, reading, writing,
    language), so the BSSE syllabus, whose modules are levels, can be
    reported by skill.
"""

import csv
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CSV_PATH = ROOT / "supabase" / "seed" / "topics.csv"
SQL_PATH = ROOT / "supabase" / "topics.sql"
DART_PATH = ROOT / "lib" / "data" / "syllabus_topics.dart"

PLACEHOLDER = "(topics not retrieved)"
NUMBER = re.compile(r"^(\d+(?:\.\d+)*)\s+(.+)$")
CHOOSE = re.compile(r"\s*\((choose either|choose any two)\)\s*$", re.I)

# BSSE English (1234) outcomes, by skill. Matched on the start of the name.
BSSE_ENGLISH_STRANDS = [
    ("Listen actively", "listening"),
    ("Evaluate what is heard", "listening"),
    ("Interpret features of pronunciation", "listening"),
    ("Respond to an exchange", "speaking"),
    ("Demonstrate understanding of basic concepts in oral", "speaking"),
    ("Speak fluently", "speaking"),
    ("Communicate", "speaking"),
    ("Display a culture of reading", "reading"),
    ("Demonstrate comprehension", "reading"),
    ("Demonstrate an understanding of referencing", "reading"),
    ("Develop ideas", "writing"),
    ("Write clearly", "writing"),
    ("Demonstrate understanding of written and spoken forms", "language"),
]


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def split_number(label):
    """'1.0 General Physics' -> ('1', 'General Physics')."""
    m = NUMBER.match(label.strip())
    if not m:
        return None, label.strip()
    number = re.sub(r"\.0$", "", m.group(1))
    return number, m.group(2).strip()


class Node:
    def __init__(self, code, parent, label, order):
        self.code = code
        self.parent = parent
        self.number, name = split_number(label)
        self.choose = None
        m = CHOOSE.search(name)
        if m:
            self.choose = 1 if "either" in m.group(1).lower() else 2
            name = name[: m.start()].strip()
        self.name = name
        self.order = order
        self.children = []
        self.strand = None
        self.id = None

    @property
    def depth(self):
        return 1 if self.parent is None else self.parent.depth + 1


def build(rows):
    subjects = {}  # code -> (name, [modules])
    index = {}  # (code, path tuple) -> Node
    order = 0
    for row in rows:
        code = row["Code"].strip()
        subject = row["Subject"].strip()
        if code not in subjects:
            subjects[code] = (subject, [])
        labels = [row["Module / section"], row["Topic"], row["Sub-topic"]]
        labels = [l.strip() for l in labels if l and l.strip()]
        labels = [l for l in labels if l != PLACEHOLDER]
        parent = None
        for depth in range(len(labels)):
            key = (code, tuple(labels[: depth + 1]))
            node = index.get(key)
            if node is None:
                order += 1
                node = Node(code, parent, labels[depth], order)
                index[key] = node
                (parent.children if parent else subjects[code][1]).append(node)
            parent = node
    return subjects


def collapse(nodes):
    for n in nodes:
        if len(n.children) == 1:
            only = n.children[0]
            if only.name.lower() == n.name.lower() and not only.children:
                n.children = []
        collapse(n.children)


def assign_ids(code, nodes, prefix):
    numbers = [n.number for n in nodes if n.number]
    for n in nodes:
        if n.number and numbers.count(n.number) == 1:
            seg = n.number
        elif n.number:  # duplicate number among siblings (Chemistry 4.5)
            seg = f"{n.number}-{slug(n.name)}"
        else:
            seg = slug(n.name)
        n.id = f"{prefix}/{seg}"
        assign_ids(code, n.children, n.id)
    ids = [n.id for n in nodes]
    dupes = {i for i in ids if ids.count(i) > 1}
    if dupes:
        sys.exit(f"duplicate topic ids: {sorted(dupes)}")


def assign_strands(code, nodes, module=None):
    for n in nodes:
        if code == "0561":
            n.strand = (module or n).name.lower()
        elif code == "1234" and n.depth > 1:
            for start, strand in BSSE_ENGLISH_STRANDS:
                if n.name.startswith(start):
                    n.strand = strand
                    break
            else:
                sys.exit(f"no strand for BSSE English topic: {n.name}")
        assign_strands(code, n.children, module or n)


def walk(nodes):
    for n in nodes:
        yield n
        yield from walk(n.children)


def sql_text(value):
    if value is None:
        return "null"
    if isinstance(value, int):
        return str(value)
    return "'" + value.replace("'", "''") + "'"


def dart_text(value):
    if value is None:
        return "null"
    return "'" + value.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$") + "'"


def main():
    with CSV_PATH.open(encoding="utf-8-sig", newline="") as f:
        subjects = build(csv.DictReader(f))
    nodes = []
    for code, (_, modules) in subjects.items():
        collapse(modules)
        assign_ids(code, modules, code)
        assign_strands(code, modules)
        nodes.extend(walk(modules))

    header = "Generated by tool/gen_topics.py from supabase/seed/topics.csv. Do not edit."

    sql = [
        f"-- {header}",
        "--",
        "-- Syllabus topics. Run in the Supabase SQL Editor after schema.sql.",
        "-- Safe to re-run: rows are upserted, and topics no longer in the CSV",
        "-- are removed.",
        "",
        "begin;",
        "",
        "insert into public.topics",
        "  (id, subject_code, parent_id, depth, number, name, choose, strand,",
        "   sort_order)",
        "values",
    ]
    values = []
    for n in nodes:
        values.append(
            "  ("
            + ", ".join(
                sql_text(v)
                for v in [
                    n.id,
                    n.code,
                    n.parent.id if n.parent else None,
                    n.depth,
                    n.number,
                    n.name,
                    n.choose,
                    n.strand,
                    n.order,
                ]
            )
            + ")"
        )
    sql.append(",\n".join(values))
    sql += [
        "on conflict (id) do update set",
        "  subject_code = excluded.subject_code,",
        "  parent_id = excluded.parent_id,",
        "  depth = excluded.depth,",
        "  number = excluded.number,",
        "  name = excluded.name,",
        "  choose = excluded.choose,",
        "  strand = excluded.strand,",
        "  sort_order = excluded.sort_order;",
        "",
        "delete from public.topics where id not in (",
        ",\n".join("  " + sql_text(n.id) for n in nodes),
        ");",
        "",
        "commit;",
        "",
    ]
    SQL_PATH.write_text("\n".join(sql), encoding="utf-8", newline="\n")

    dart = [
        f"// {header}",
        "",
        "import 'syllabus_topic.dart';",
        "",
        f"/// All {len(nodes)} syllabus topics, parents before children, in syllabus",
        "/// order. The same rows are in the database `topics` table.",
        "const syllabusTopics = <SyllabusTopic>[",
    ]
    for n in nodes:
        args = [dart_text(n.id), dart_text(n.code), dart_text(n.parent.id if n.parent else None), dart_text(n.name)]
        named = []
        if n.number:
            named.append(f"number: {dart_text(n.number)}")
        if n.choose:
            named.append(f"choose: {n.choose}")
        if n.strand:
            named.append(f"strand: {dart_text(n.strand)}")
        dart.append(f"  SyllabusTopic({', '.join(args + named)}),")
    dart += ["];", ""]
    DART_PATH.write_text("\n".join(dart), encoding="utf-8", newline="\n")
    subprocess.run(["dart", "format", str(DART_PATH)], check=True, shell=sys.platform == "win32")

    print(f"{len(subjects)} syllabi, {len(nodes)} topics")
    print(f"wrote {SQL_PATH.relative_to(ROOT)} and {DART_PATH.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
