# Certificates

A certificate lets a second program check ***Writ***'s answers. Every
`writ check` writes one and hands it straight to `writ-cert`, a checker built
from [`lean/`](../lean/) and shipped in ***Writ***'s image. Its verdict is the
last line of the report:

```console
$ writ check river.writ --claims river.claims
…the usual report…
certified: every answer re-derived from the model (writ-cert)
```

![Every answer, checked twice: writ check writes a certificate, writ-cert re-derives the answer in Lean, and its verdict is the report's last line](diagrams/certified-check.svg)

## Using it

- **File:** `MODEL.cert.json` beside the *model*, holding all a second
  checker needs. `--certificate FILE` puts it elsewhere; `--no-certificate`
  skips it.
- **Lookup:** `$WRIT_CERT`, then beside the `writ` executable, then the
  `PATH`. If missing, the line reads `not certified: writ-cert is not
  installed`.
- **Refuted:** the line reads `NOT CERTIFIED`, the refuted answers follow, and
  the exit status is 1.
- **Nothing decided:** if every *property* is `n/a` and there is no query,
  only the *situation* count was re-derived, and the line says so.
- **`--json`:** the result is the `certification` field ([json.md](json.md)).

Run by hand, `writ-cert` explains each line:

```console
$ writ-cert river.cert.json
writ 0.2.0 — certificate checked against the kernel semantics
certified    states  — 36 — exactly the reachable situations, pairwise distinct
certified    edges  — 76 — every move at every situation, as the semantics gives it
certified    dead ends  — none
certified    gaps  — none
certified    holds  solvable  — satisfied at #34; witness: a shortest route, 7 moves
certified    fails  no-blunders  — #1 is in a closed, F-free set of 26; witness: a shortest route to #1, 1 moves
verdict: every answer certified
```

## Why

Negative answers (*no* reachable *situation* breaks the *law*, *every* run
decides) would otherwise rest on one OCaml engine. The certificate lets
another program check them against the spec's semantics
([kernel-spec.md](kernel-spec.md) §10, §12, §16.1), so an engine bug is caught,
not believed.

## What is trusted, and what is checked

"Trusted" means taken on faith: if it is wrong, the certificate cannot tell.

| Trusted (not re-checked)                         | Checked                                                  |
|--------------------------------------------------|----------------------------------------------------------|
| ***Writ***'s reader, `load` resolution and form expansion: the certificate's `model` is what they produced | the state space: the checker builds its own and proves it is exactly the reachable one |
| ***Writ***'s `n/a` decision (a formula naming structure the schema lacks) | every `holds` / `fails` verdict, all four modalities, fairness included |
| the Lean kernel (the small core that checks every proof) and, for `writ-cert` itself, the Lean compiler | every *witness*: a real *route*, landing where ***Writ*** says, and shortest |
|                                                  | the counts: states (pairwise distinct), edges, *law* violations, *dead ends*, *gap* sites |

The checker's own search (breadth-first, Tarjan, Emerson–Lei) is unproved.
Only the conditions its evidence must meet are proved *sound*: they never
accept a wrong answer. A search bug can cost an answer (`uncertified`), never
produce a wrong one.

## The format (version 2)

One JSON object: the question, and ***Writ***'s answer.

```json
{
  "format": "writ-certificate", "version": 2, "writ": "0.2.0",
  "model": {
    "types":       [{"name": "bank", "members": ["left", "right"]}],
    "layout":      [{"src": "farmer", "arrow": "at"}],
    "fixed":       [{"src": "docket", "arrow": "investigator", "value": "watchdog"}],
    "initial":     ["left"],
    "transitions": [{"name": "cross-goat-LR", "guard": G, "effects": [E]}],
    "equations":   [{"name": "same-agency", "subject": "case", "body": G}]
  },
  "properties": [{"name": "solvable", "modality": "possible", "fair": [],
                  "formula": G, "applicable": true}],
  "report": { …exactly what `writ check --json` prints (docs/json.md)… }
}
```

- **model** is the *model* reduced to the kernel language (the core every
  form expands to): forms expanded, loads spliced in, the instance split into
  wiring (`fixed`) and mutable slots (`layout`, which fixes the order of every
  *situation*'s cells). `members` is
  each type's extent, which `some` ranges over. A *transition*'s `name` is the
  label *routes* carry: its name, or `#i` by position if it has none.
- **Guards** are tagged lists: `["and", G…]`, `["or", G…]`, `["not", G]`,
  `["is", PATH, RHS]`, `["defined", PATH]`, `["some", X, TYPE, G]`. A PATH is
  `[root, step…]`; an RHS is `{"lit": V}` or `{"chain": PATH}`.
- **Effects** are `["set", PATH, RHS]`, `["vacate", PATH]`, `["gap", MSG]`.
- **properties** are the questions, as guards; `applicable` is ***Writ***'s
  `n/a` test.
- **report** is the answer being certified, unchanged.

The certificate carries no state graph. The *model* determines it, and
`reach_iff` holds for any graph that passes the check. The checker explores
the *model* itself in ***Writ***'s breadth-first order, so a *situation* index
means the same *situation* to both. (Version 1 also carried ***Writ***'s graph,
which made certificates about 20 times larger.)

## The checker

See [`lean/README.md`](../lean/README.md): the reference semantics, the
soundness theorems, `writ-cert`, and `by writ`.
