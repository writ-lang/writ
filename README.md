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

The *model* says what exists, where it starts, and which *moves* are allowed:

```lisp
;; river.writ
(schema river                              ; what exists
  (type bank (left right))
  (type traveler (arrow at (to bank)))
  (type cargo    (arrow at (to bank) vacatable)))   ; eaten: on no bank

(instance start river                      ; where everything starts
  (traveler farmer (at left))
  (cargo wolf (at left)) (cargo goat (at left)) (cargo cabbage (at left)))

(use river)
(initial start)

(form safe                                 ; nobody is left alone with its prey
  (not (or (and (is wolf.at left)  (is goat.at left)     (is farmer.at right))
           (and (is wolf.at right) (is goat.at right)    (is farmer.at left))
           (and (is goat.at left)  (is cabbage.at left)  (is farmer.at right))
           (and (is goat.at right) (is cabbage.at right) (is farmer.at left)))))

(form (row NAME FROM TO)                   ; the farmer crosses alone
  (transition NAME (when (and safe (is farmer.at FROM))) (do (set farmer.at TO))))

(form (ferry NAME C FROM TO)               ; ... or with one passenger
  (transition NAME
    (when (and safe (is farmer.at FROM) (is C.at FROM)))
    (do (set farmer.at TO) (set C.at TO))))

(form (eats NAME P Q BANK OTHER)           ; left alone, P eats Q
  (transition NAME
    (when (and (is P.at BANK) (is Q.at BANK) (is farmer.at OTHER)))
    (do (vacate Q.at))))

(row   cross-empty-LR left right)          (row   cross-empty-RL right left)
(ferry cross-wolf-LR    wolf    left right) (ferry cross-wolf-RL    wolf    right left)
(ferry cross-goat-LR    goat    left right) (ferry cross-goat-RL    goat    right left)
(ferry cross-cabbage-LR cabbage left right) (ferry cross-cabbage-RL cabbage right left)
(eats wolf-eats-goat-L    wolf goat    left right) (eats wolf-eats-goat-R    wolf goat    right left)
(eats goat-eats-cabbage-L goat cabbage left right) (eats goat-eats-cabbage-R goat cabbage right left)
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
states: 36   edges: 76
regime: reversible — 28 of 36 situations lie on cycles
gaps: none
dead ends: none
holds  solvable
  "everything can reach the right bank intact"
  witness:  1. cross-goat-LR      → #3   farmer.at: left → right, goat.at: left → right
            2. cross-empty-RL     → #8   farmer.at: right → left
            3. cross-wolf-LR      → #14   farmer.at: left → right, wolf.at: left → right
            4. cross-goat-RL      → #22   farmer.at: right → left, goat.at: right → left
            5. cross-cabbage-LR   → #30   farmer.at: left → right, cabbage.at: left → right
            6. cross-empty-RL     → #33   farmer.at: right → left
            7. cross-goat-LR      → #34   farmer.at: left → right, goat.at: left → right
fails  no-blunders
  "from every reachable arrangement, the crossing can still succeed"
  stuck at: #1 (farmer.at=right wolf.at=left goat.at=left cabbage.at=left)
  witness:  1. cross-empty-LR   → #1   farmer.at: left → right
certified: every answer re-derived from the model (writ-cert)
```

The crossing works, and ***Writ*** prints the steps. But one careless first
*move* leaves the wolf with the goat, and from there the crossing can't be
saved.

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
