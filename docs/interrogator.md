# ***Writ*** Interrogator — Relational Extension

`writ check` answers fixed questions; the interrogator answers yours. Write
*rules* in a `.rules` file; `writ derive` evaluates them over everything the
*model* can reach, with a proof tree for any answer. Here: who reports to
whom, directly or not?

```lisp
(relation subordinate 2)          ; name and arity

(rule (subordinate X Y)           ; head
  (is X.reports-to Y))            ; body: base case from the instance

(rule (subordinate X Y)           ; transitive closure — the recursion
  (is X.reports-to Z)             ; the language's paths deliberately
  (subordinate Z Y))              ; exclude; the tool is where it belongs
```

```bash
writ derive oversight.writ org.rules subordinate            # all rows
writ derive oversight.writ org.rules "(subordinate nabu X)" # bound query
writ derive oversight.writ org.rules --why "(subordinate nabu cabinet)"
```

`writ solve` (Extension §3) searches for maps between *models*. Both are
optional tooling ([kernel spec §14](kernel-spec.md#14-conformance)) and
change nothing in the language. §N means the kernel spec; this page's
sections are *Extension §N*.

## 0. Guarantees

Every answer is still a proof over a fully listed, finite space:

1. **The universe is finite and closed**: the schema's objects, rosters and
   cell values, and every reachable *situation* and *move*
   ([§12.3](kernel-spec.md#123-the-generated-space)).
2. **Answers are exact.** Recursion through negation is rejected when read.
3. **Every answer has a derivation**, as a property has a *route*
   ([§15](kernel-spec.md#15-required-reporting)).
4. **Values are atoms, never nested terms.** Binding a variable means trying
   each value of a finite list.

*Models* cannot recurse ([§8.5](kernel-spec.md#85-chains)); *rules* can,
because they only read the finished space (Extension §5).

## 1. The `.rules` file

A third file type beside `.writ` ([§6.1](kernel-spec.md#61-roles)) and
`.claims` ([§16](kernel-spec.md#16-claims-files)), with the same reader
([§5](kernel-spec.md#5-lexical-structure)) and forms
([§11](kernel-spec.md#11-forms)). It holds *relation* declarations and
*rules*, as above.

`(load "ct.rules")` brings the standard library: `reach`, `mutual` (groups of
mutually reachable *situations*), `before` and `one-way` (irreversible steps,
by *situation* and by *move*), `final-phase` and `dead-end`.

- **Declaration**: `(relation NAME ARITY)`, or `(relation NAME (T1 … Tn))` to
  sort each column as `Situation`, `Edge` or a schema type. Use the typed
  form when an arrow name is shared by several types
  ([§7](kernel-spec.md#7-names)) and so cannot type its root.

  ```lisp
  (relation subordinate (person person))   ; the declaration above, typed
  (relation across (Situation cargo))      ; sorts may be mixed
  ```

- **Head**: a declared *relation* applied to variables or constants.
- **Body**: an "and" of kernel guards ([§10.2](kernel-spec.md#102-guards)),
  *relations*, negated *relations* `(not (R …))`, and the built-ins of
  Extension §2.
- **Variables are ALL-CAPS atoms**; anything else is a constant. A *model*
  name in capitals (`KNIGHT`) would read as a variable, so a *rule* using one
  is rejected at that atom.
- **Variables are typed by use** (a roster, the reachable *situations*, the
  *transitions*) across the whole file: `Y` above is typed by the other
  *rule*. An untypable variable is an error. Constants are
  checked but never type a variable.
- **A body joins in written order.** Positive *relations*, built-ins and a
  top-level `(is PATH V)` bind variables; a negation or test may use only
  variables bound before it. An unbound variable is rejected where it occurs.
- **`(is PATH PATH)` compares two paths** in one *situation*, like the
  kernel's chain-against-chain test, so stdlib's `differ` over two cells reads
  the same here as in a claims file. It tests, never binds. Paths landing in
  different types are rejected: they could never be equal.
- **Evaluation** is semi-naïve least fixpoint, one stratum at a time
  (Extension §6).
- A `.rules` file may `load` libraries: their forms expand here too; their
  schemas are skipped.

The right of `is` is a variable or constant, not a chain. Equate two chains
through a shared variable:

```lisp
(rule (conflict C) (is C.approver P) (is C.preparer P))
```

## 2. Built-in relations: the state space as data

A *situation* is the kernel's ([§12.1](kernel-spec.md#121-situations)).

| Relation             | Holds when                                              |
| -------------------- | ------------------------------------------------------- |
| `(situation S)`      | S is a reachable situation                              |
| `(init S)`           | S is the initial situation                              |
| `(edge E S1 S2)`     | transition named E maps situation S1 to situation S2    |
| `(holds S G)`        | guard G is true in S (G a guard datum, not a variable)  |
| `(gap-edge E S)`     | transition E fires at S with no successor               |
| `(phase S P)`        | P names the phase S belongs to                          |
| `(phase-step P Q)`   | some move leads out of phase P into phase Q, P ≠ Q      |

A **phase** is a group of mutually reachable *situations*; a step between
phases can never be undone. P is the phase's lowest-numbered *situation*, so
it joins directly with the other *relations*. Phases are built in because
they take one linear pass, while deriving them from `reach` is quadratic
(`reach` and `before` stay quadratic: their answers are pairs). `phase-step`
also needs inequality on atoms, which *rules* lack.

These names are reserved: no `.rules` file may declare `edge`, `phase` or any
other built-in.

`(holds S G)` takes a guard datum, not a term. Its free variables are the
*rule*'s, so `(holds S (is X.a Y))` finds where a mutable arrow points in S.

**Each claims modality is two lines.** Given

```lisp
(relation can-reach 1)
(rule (can-reach S) (situation S) (holds S F))   ; the goal set itself
(rule (can-reach S) (edge E S T) (can-reach T))   ; and a move into it
```

`possible F` is `(init S) (can-reach S)`; `live F` is no reachable
*situation* outside `can-reach`; `never F` is `(situation S) (holds S F)`
being empty. That is one backward pass, where forward through `reach` is
quadratic. Binding the second argument of `edge` runs the dynamics backward.
The claims modalities stay normative
([§16.1](kernel-spec.md#161-properties)); *rules* add the variants a domain
needs.

## 3. `writ solve`: finding maps between models

> **Not built yet.** This section describes the planned design: neither
> `writ solve` nor the functor check exists in the CLI today.

A functor check ([§16.4](kernel-spec.md#164-dictionaries--functor-check--via))
verifies a schema map you supply; `writ solve` finds them all.

```bash
writ solve --functor SOURCE.writ TARGET.writ [--over T1 T2 …]
writ solve --simulation A.writ B.writ
```

- `--functor` finds every total schema map that preserves the equations
  (optionally over the `--over` types only) and prints each as `(map X => Y)`
  datums. Zero solutions is a finding, reported with the first obstruction.
- `--simulation` does the same between two *models*' move graphs
  (`writ control`), matching every *move* of A to one of B.

Answers are complete, all maps or provably none, each with its check
transcript. `writ solve --morphism`, between two instances of one schema, is
in [§17](kernel-spec.md#17-comparison-search-and-export).

## 4. Command line

```bash
writ derive  MODEL.writ RULES.rules RELATION
writ derive  MODEL.writ RULES.rules "(RELATION ARG…)"      # bound query
writ derive  MODEL.writ RULES.rules --why "(RELATION ARG…)" # derivation tree
writ solve   --functor SOURCE.writ TARGET.writ [--over T1 T2 …]
writ solve   --simulation A.writ B.writ
```

A *situation* is written as its bare index (the numbering of
`writ show --at N`), in answers and bound queries alike. `writ derive`
computes only the asked *relation* and its dependencies. Exit status
([§18](kernel-spec.md#18-command-line)): `writ derive` exits `0` for any
well-formed query, empty included; `writ solve` exits `1` on zero solutions;
unreadable input is `2`.

## 5. Deliberately absent

- **Unification and nested terms**: values are atoms (revisit if rosters ever
  become open).
- **Streams and fair interleaving**: no space is infinite
  ([§12.4](kernel-spec.md#124-finiteness)).
- **Rules as model content**: a *rule* never adds a *situation*, *move* or
  cell.
- **Arithmetic**: no numbers ([§8.2](kernel-spec.md#82-type)); counting is a
  finite "or".

<details>
<summary>6. The formal version</summary>

*Rules* are stratified Datalog. Each stratum (a layer that negation
separates from the ones it negates) is evaluated to its least fixpoint
semi-naïvely, adding only new facts each round. Recursion through negation
has no stratum order and is rejected at read time. The built-ins expose the
derived category (*situations* as objects, *transitions* as arrows);
`--simulation` works on control quivers.

The native query algebra for ologs is Δ ⊣ Σ ⊣ Π
([Appendix I.6](kernel-spec.md#i6-adjunctions); Δ is `writ migrate --along`).
Over finite instances Datalog matches it for these questions and gives better
witnesses.

</details>
