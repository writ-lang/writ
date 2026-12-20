# ***Writ***

<img src="docs/images/writ-mark-200.png" alt="writ" width="120" align="left" hspace="16" vspace="4">

**Write down the rules. See everything they allow, and how.**

***Writ*** is a declarative, Turing-incomplete modelling language with an
exhaustive model checker. It describes *rules* rather than computing, so every
*model* is finite and every *state* gets checked. Each answer is then confirmed
by an independent checker (proved correct in Lean).

Put simply, ***Writ*** is a *small domain modelling language* and a *checker*
for systems that run on rules: approvals, access rights, deployments,
database migrations, protocols. You describe what exists and which *moves*
are allowed. ***Writ*** tries every possible sequence of *moves*, then answers
your questions: *yes, and here are the steps*, or *no, this can never
happen*.

<br clear="left">

## Why

Rule-based systems rarely fail because of one bad rule. They fail when good
rules combine:

- A large expense needs two approvals. One person with two roles approves it
  twice.
- Offboarding removes a leaver from every group. The admin access they were
  once given directly, not through a group, stays.
- A payment is retried after a lost reply, and the customer pays twice.
- The runbook says a release can always be rolled back. But the release's
  migration drops a column the old version reads, so once it has run, the
  rollback can only fail.

Reviews check one rule at a time. Tests check the cases someone thought of.
Neither can promise *this never happens*. ***Writ*** can, because it checks
every case.

## What you can ask

| Question | Answer |
|---|---|
| Can this bad thing ever happen? | the steps that lead to it, or *never* |
| Is there a way to reach this goal? | the shortest list of steps |
| Can we get stuck for good? | every *point of no return* |
| Does this rule always hold? | which *moves* break it, and how |
| Where do the rules say nothing? | each place they stop |
| What did my change break? | promises kept, lost and gained |

Worked examples for each:
[writ-problems](https://github.com/writ-lang/writ-problems).

## A taste

A farmer must ferry a wolf, a goat and a cabbage across a river. The boat
holds the farmer and one passenger. Left alone, the wolf eats the goat and the
goat eats the cabbage.

The vocabulary of the river world goes in a *library*, so other puzzles can
reuse it:

```lisp
;; river.lib.writ
;; A library: the vocabulary of the river world, written once. Any model can
;; `load` it, so many puzzles (a bigger boat, a fourth passenger) can share it.

;; ── What exists ─────────────────────────────────────────────────────────────
;; Two banks, and things that are each on one of them.
(schema river
  (type bank (left right))
  (type thing (arrow at (to bank))))

;; ── Rules, as named conditions ──────────────────────────────────────────────
;; A `form` gives a name to a piece of text, so it can be used by name later.
;; It adds nothing new; it only saves writing the same thing many times.

;; `alone`: A and B are on the same bank, and the farmer is not.
(form (alone A B BANK)
  (and (is A.at BANK) (is B.at BANK) (not (is farmer.at BANK))))

;; `safe`: the goat is not alone with the wolf, or with the cabbage.
(form safe
  (not (or (alone wolf goat left)    (alone wolf goat right)
           (alone goat cabbage left) (alone goat cabbage right))))

;; ── Kinds of move ───────────────────────────────────────────────────────────
;; A `transition` is a rule for one step: `when` says in which states the step
;; is allowed, and `do` says what it changes. You never list the states:
;; Writ applies the rule to every state where `when` holds.
;;
;; Two kinds of move, written once as templates:
;;   `cross`: when it is safe, the farmer crosses alone;
;;   `take`:  when it is safe, he takes one thing with him.
;; Once it is not safe, it is too late: no move is allowed.
(form (cross NAME FROM TO)
  (transition NAME
    (when (and safe (is farmer.at FROM)))
    (do (set farmer.at TO))))
(form (take NAME X FROM TO)
  (transition NAME
    (when (and safe (is farmer.at FROM) (is X.at FROM)))
    (do (set farmer.at TO) (set X.at TO))))
```

The *model* loads the library, then says where everything starts and which
*moves* are allowed:

```lisp
;; river.writ
;; One puzzle, built from the library: who is there, where they start,
;; and which moves are allowed.
(load "river.lib.writ")

;; ── Where it starts ─────────────────────────────────────────────────────────
;; One arrangement of the things: here, everyone on the left bank.
(instance everyone-left river
  (thing farmer (at left))
  (thing wolf (at left))
  (thing goat (at left))
  (thing cabbage (at left)))

;; Not commands, just labels: this model's world is `river`,
;; and its first arrangement is `everyone-left`.
(use river)
(initial everyone-left)

;; ── The moves ───────────────────────────────────────────────────────────────
;; Every move the puzzle allows: the farmer goes over or comes back,
;; alone or with the wolf, the goat or the cabbage.
(cross go-alone             left  right)
(cross back-alone           right left)
(take  go-wolf      wolf    left  right)
(take  back-wolf    wolf    right left)
(take  go-goat      goat    left  right)
(take  back-goat    goat    right left)
(take  go-cabbage   cabbage left  right)
(take  back-cabbage cabbage right left)
```

The questions live in their own file:

```lisp
;; river.claims
(property solvable
  "everything can reach the right bank intact"
  (possible (and (is farmer.at right) (is wolf.at right)
                 (is goat.at right)   (is cabbage.at right))))

(property no-blunders
  "from every reachable arrangement, the crossing can still succeed"
  (live (and (is farmer.at right) (is wolf.at right)
             (is goat.at right)   (is cabbage.at right))))
```

```console
$ writ check river.writ --claims river.claims
states: 16   edges: 30
regime: reversible — 10 of 16 situations lie on cycles
gaps: none
dead ends: 6
  #1   reached by: go-alone                                                                               (farmer.at=right wolf.at=left goat.at=left cabbage.at=left)
  #2   reached by: go-wolf                                                                                (farmer.at=right wolf.at=right goat.at=left cabbage.at=left)
  #4   reached by: go-cabbage                                                                             (farmer.at=right wolf.at=left goat.at=left cabbage.at=right)
  #8   reached by: go-goat, back-alone, go-wolf, back-alone                                               (farmer.at=left wolf.at=right goat.at=right cabbage.at=left)
  #10  reached by: go-goat, back-alone, go-cabbage, back-alone                                            (farmer.at=left wolf.at=left goat.at=right cabbage.at=right)
  #15  reached by: go-goat, back-alone, go-wolf, back-goat, go-cabbage, back-alone, go-goat, back-alone   (farmer.at=left wolf.at=right goat.at=right cabbage.at=right)
holds  solvable
  "everything can reach the right bank intact"
  witness:  1. go-goat      → #3   farmer.at: left → right, goat.at: left → right
            2. back-alone   → #5   farmer.at: right → left
            3. go-wolf      → #6   farmer.at: left → right, wolf.at: left → right
            4. back-goat    → #9   farmer.at: right → left, goat.at: right → left
            5. go-cabbage   → #12   farmer.at: left → right, cabbage.at: left → right
            6. back-alone   → #13   farmer.at: right → left
            7. go-goat      → #14   farmer.at: left → right, goat.at: left → right
fails  no-blunders
  "from every reachable arrangement, the crossing can still succeed"
  stuck at: #1 (farmer.at=right wolf.at=left goat.at=left cabbage.at=left)
  witness:  1. go-alone   → #1   farmer.at: left → right
certified: every answer re-derived from the model (writ-cert)
```

The crossing works, and ***Writ*** prints the steps: the goat goes *back* on
step 4. It also lists six *dead ends*, the arrangements where something gets
eaten, and shows that one careless first *move* (the farmer crossing alone)
already leads to one. You never wrote those 16 *states*; ***Writ*** found them
from the *rules*.

**To write your own, start with [the tour](docs/tour.md).**

## How it compares

How ***Writ*** differs from state machines, TLA+, Alloy and tests:
[docs/comparison.md](docs/comparison.md).

## When you don't need ***Writ***

- **Your rules do arithmetic.** A budget that shrinks with each purchase, or
  a total compared to a limit. (Checking one value against a fixed threshold,
  like "over 500", is fine.)
- **New things keep appearing.** Users sign up, orders get created, with no
  upper bound. (A fixed set is fine, even a large one: "up to five
  signatories" works.)
- **The question is about time or chance.** "Within 30 seconds", "99.9% of
  the time".
- **You want to test the code itself.** Use tests. ***Writ*** checks the
  *rules* the code is meant to follow.
- **Very many independent parts.** Thousands of machines, each with its own
  *state*, are too many combinations to check one by one.

Not sure? See [docs/tractability.md](docs/tractability.md).

## Install

**Release tarball** — static binaries for Linux x86_64 and aarch64, nothing
else needed:

```sh
v=writ-<version>-linux-$(uname -m)       # see the releases page
curl -fLO https://github.com/writ-lang/writ/releases/latest/download/$v.tar.gz
tar xzf $v.tar.gz && $v/install.sh       # -> ~/.local; or install.sh /usr/local
```

**Docker**

```sh
docker run --rm -v "$PWD":/w -w /w ghcr.io/writ-lang/writ check model.writ
```

**From source** — OCaml ≥ 4.14 and dune, nothing else:

```sh
opam pin add writ git+https://github.com/writ-lang/writ.git   # or, in a checkout:
make install-writ                                             # -> ~/.local
```

Every route installs `writ`, the language server `writ-lsp`, the MCP server
`writ-mcp` and the standard library. The tarball and image also carry
`writ-cert`; source builds add it with `make writ-cert-bin` (needs Docker).
Without it, reports end `not certified`.

## Using it

| Command | What it answers |
|---|---|
| `writ check MODEL [--claims F]` | size, *gaps*, *dead ends*, *law* violations; each *property* `holds` / `fails` with a *route* |
| `writ show MODEL --at N` | what *situation* N is, how to reach it, every *move* out |
| `writ compare OLD NEW` | which guarantees an edit kept, **LOST** and gained (`--git R1 R2 MODEL` across revisions) |
| `writ query MODEL NAME` | a named *query*'s matching bindings |
| `writ derive MODEL RULES R` | a relation from a `.rules` file; `--why` shows the derivation ([docs/interrogator.md](docs/interrogator.md)) |
| `writ graph MODEL` | the *state space* as a picture (D2, DOT or JSON) |
| `writ sql SCHEMA.sql` | a database schema read as a *model* — and `writ sql MODEL` back to DDL |

`writ help VERB` has the details; `--json` gives any answer as one object
([docs/json.md](docs/json.md)). Exit status: **0** clean, **1** a finding,
**2** unreadable input.

**In an editor**: `writ-lsp` gives diagnostics, completion, hover and an
outline. The [VS Code client](https://github.com/writ-lang/writ-vscode) finds
it on `PATH`.

**From an AI assistant**: `writ-mcp` lets an assistant check a system with
***Writ*** instead of guessing — and it cannot quietly cheat: your questions stay
pinned, every check reports what an edit **LOST**, and answers are certified.
In Claude Code:

```
/plugin marketplace add writ-lang/writ
/plugin install writ@writ
```

Other clients, pinning your questions, and what each tool does:
[docs/mcp.md](docs/mcp.md).

## Documentation

- [docs/tour.md](docs/tour.md) — learn the language, step by step.
- [docs/kernel-spec.md](docs/kernel-spec.md) — the language, normative.
- [docs/tractability.md](docs/tractability.md) — whether a problem fits.
- [docs/comparison.md](docs/comparison.md) — ***Writ*** next to other tools.
- [docs/mcp.md](docs/mcp.md) — using ***Writ*** from an AI assistant.
- [docs/interrogator.md](docs/interrogator.md) — `.rules` and `writ derive`.
- [docs/certificates.md](docs/certificates.md) and [lean/](lean/) — the certificate checker.
- [docs/json.md](docs/json.md), [docs/bridges.md](docs/bridges.md) — the JSON
  output, and how to import from another format.

## Developing

```sh
make build    # the engine, CLI and servers
make test     # the unit suites
make lint     # formatting and warnings-as-errors
```

Plain OCaml and dune, standard library only. The engine is three layered
libraries — data model, front end, interrogator — and only the three
executables (`tooling/cli`, `tooling/lsp/bin`, `tooling/mcp/bin`) do I/O.
Patches, the CLA and the release procedure: [CONTRIBUTING.md](CONTRIBUTING.md).

Not yet built: schema dictionaries (kernel spec §16.4) and `writ solve`.

## License

Copyright (C) 2026 Alex Kunich. [AGPL-3.0-or-later](LICENSE): if you
distribute a modified ***Writ***, or offer it to users over a network, its source
must be available under the same license. Your models are your own:
[LICENSE.exception](LICENSE.exception) covers them, everything the tool
emits, and the bundled standard library.
