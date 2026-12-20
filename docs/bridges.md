# Bridges: reading a foreign artifact as a model

A bridge reads something people already own (a database schema, an
architecture model, a solver's output, a parts catalogue) and writes a
`.writ` *model* of it, so `writ check` can test an artifact nobody wrote in
***Writ***. Four exist:

| bridge | reads | lives |
| --- | --- | --- |
| `writ sql` | a relational schema (DDL, `pg_dump`) | in this repository, `tooling/sql/` |
| [mgtt2writ](https://github.com/mgt-tool/mgtt2writ) | an mgtt architecture model | its own repository |
| `to_writ.py` in [writ-scheduling-verification](https://github.com/writ-lang/writ-scheduling-verification) | a curriculum and a CP-SAT timetable | its own repository |
| `writ-bank` in [writ-arch](https://github.com/writ-lang/writ-arch) | a Markdown catalogue of components | its own repository |

This page is their shared contract. A bridge is a pipe,
`bridge INPUT > model.writ`, followed by `writ check model.writ`; the engine
knows nothing of it. (`writ sql` lives in-tree only because SQL is a
notation, not a product.)

## 1. Cut each quantity at the constants the rules mention

***Writ*** has no numbers, so a bridge replaces each number with a range.
Split the value's span wherever some predicate in the artifact changes
truth, and make each piece a member of an enumerated type.
`connection_count < 500` gives `below-500` and `at-or-above-500`. Nothing is
lost: nothing in the artifact can tell two values in one piece apart
([tractability.md §3](tractability.md#3-numbers-fixed-limits-not-comparisons)).

A predicate that compares two varying quantities (`start < end`,
`spend <= budget`) cannot be split this way. Decline it.

## 2. Decline out loud, with line and reason

Report on stderr everything the artifact says and the *model* does not, each
with its line and reason. A schema imported silently turns "writ proved this
safe" into a claim about a schema nobody has. `--strict` makes any decline
exit 1, for CI.

A decline makes the *model* **looser** than the artifact, with one exception
the importer flags rather than hides. SQL's `NOT VALID` adds a constraint
the existing rows were never checked against; the *model* reads it as
holding for every row, which is stricter. `writ sql` keeps the constraint
and declines the clause, so `--strict` fails on it. Otherwise:

- a `never` that holds on the *model* holds on the artifact;
- a `possible` or `live` that holds may hold only in the *model*: its
  *witness* may pass through a configuration the artifact forbids;
- a violation found is always worth reading, and may be spurious.

Universal claims transfer; existential ones do not. Put that sentence in the
bridge's README.

## 3. Name every move so a witness reads as a sentence

An unnamed *transition* prints as `#7`, and a *witness* of `#3, #7, #2` is
an answer nobody can act on. Name *moves* in the artifact's vocabulary
(*the store fails saturated*, *release r2 is deployed*) by a convention a
reader can reverse. If the bridge also generates *rules*, derive *move*
names from one shared function: a rules file naming a *move* the *model*
lacks derives nothing, and so reports a clean bill of health.

## 4. Reserve the names the vocabulary already owns

Names are global across everything loaded and cannot be redeclared
([kernel §7](kernel-spec.md#7-names)). An artifact identifier that collides
with a type, arrow, member or `vacant` becomes a parse error its author never
wrote. Keep a reserved set and refuse a collision, naming the artifact's own
identifier in the message (`to_writ.py`'s `RESERVED`). Slugify identifiers
to ***Writ***'s atom syntax, keep display labels outside the *model*, and
never invent a name the artifact cannot be asked about.

## 5. Say where each move and law came from

A provenance pragma, a comment the language ignores and the interrogator
reads, makes a report name the source line:

```lisp
  ; writ:origin orders.sql:14
  (equation orders-shipped
    (not (and (is orders.status shipped) (not (defined orders.shipped-at)))))

; writ:origin iam.json: Statement[3]
(transition assume-dev-power
  (when …) (do …))
```

The text after `writ:origin` is free-form: `FILE:LINE`, an identifier, a
URL. It attaches to the *move* or *law* declared by the next datum (above a
form invocation, to every *move* it expands into), and is echoed in brackets
wherever that *move* or *law* is named:

```
equation orders-shipped   [orders.sql:14]
  violated in 2 reachable situations   witness: 1. ship → #5
fails  no-unapproved-exfil
  witness:  1. switch-to-auto       → #1   s.mode: ask → auto
            2. assume-dev-power     → #4   dev.assumed: ∅ → power   [iam.json: Statement[3]]
```

and as `origin` in `--json`. Pragmas are read only from the *model*'s own
file, not from loaded libraries, and never change a verdict. `writ sql`
emits one above every *law* it reads from a `CHECK`.

## A bridge is a reading

A bridge decides as little as it can and says what it decided. `to_writ.py`
decides only which hour of a subject a lesson is, and the claims catch it if
that is wrong. The questions stay in a `.claims` file the bridge does not
write, so the verdict is about the artifact, not the bridge's opinion of it.
