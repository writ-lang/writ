# ***Writ*** in Lean

***Writ*** answers questions about a *model* by exploring every *situation* it
can reach. This package checks those answers independently. It holds three
things:

- **A reference semantics**: what a *Writ* *model* means, as plain Lean
  definitions ([WritCert/Semantics.lean](WritCert/Semantics.lean)).
- **`writ-cert`**: a checker, proved sound against those definitions, that
  re-derives every line of a `writ check` report. `writ check` runs it
  automatically ([docs/certificates.md](../docs/certificates.md)).
- **`by writ`**: a tactic that turns a ***Writ*** *property* into a Lean
  theorem, checked by Lean's kernel:

```lean
writ_model river from "river.writ" claims "river.claims"

theorem river_solvable : river.solvable.Holds river.model := by writ
```

## Build and test

Lean runs only in Docker (pinned to v4.33.1):

```sh
make build    # every proof and example
make test     # fixtures certify; tampered certificates are refused
make check F=river.cert.json
```

The static `writ-cert` binary shipped in ***Writ***'s tarball and image comes
from the `static` stage of the [Dockerfile](Dockerfile).

## What is proved

The key theorem is `checkCert_sound`. *Sound* means the checker never accepts
a wrong answer: if a certificate passes, its verdict is the *property*'s truth.
This holds for `possible`, `never`, `live` and fair `inevitable`.

A *model* with too many *situations* to list comes with an *invariant* instead of
a graph: a set of *situations* that holds the first one and that no *move*
leaves ([WritCert/Invariant.lean](WritCert/Invariant.lean)). `never_sound` and
`law_sound` prove that what an accepted invariant rules out never happens;
`possible_sound` that a replayed *route* shows it can.

The proofs use no `sorry` (Lean's placeholder for a missing proof) and only
Lean's three standard axioms. Lean's kernel, the small core that checks every
proof, is trusted.

The code that *searches* for evidence is not proved. A bug there can lose an
answer, never produce a wrong one.
