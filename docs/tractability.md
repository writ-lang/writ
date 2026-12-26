# Does my problem fit ***Writ***?

***Writ*** fits a problem when four things are true:

1. **The cast is fixed.** Everything that exists is known up front.
2. **Numbers are only compared with fixed limits**, never with each other.
3. **Moves set values; they don't calculate them.**
4. **You would actually want to read the answer.**

The sections below explain each one, with examples and what to do when it
doesn't hold. For worked models, see
[writ-problems](https://github.com/writ-lang/writ-problems).

---

## 1. What a model is

A *model* lists the things that exist (people, documents, machines), what
each one holds or points to (a status, an owner, an approver), and the *moves*
that change those values. A *state* is one complete filling-in of all the
values.

***Writ*** starts from the first *state* and applies every allowed *move*,
again and again, until no new *states* appear. A fixed set of values can only
be filled in so many ways, so this always ends, and when it does, every
reachable *state* has been seen.

---

## 2. A fixed cast

Everything that exists is named in the *model*. What changes is how the
things relate: who approves what, which group someone is in, whether a post
is empty.

- **Fine:** a thousand named employees. "Up to five signatories": name five,
  and let some posts be empty.
- **Not fine:** "a new department is founded", "users keep signing up", when
  there is no upper limit.

**If there's no limit:** model a few typical members instead. A *never* then
covers those members only, so say so when you report it.

---

## 3. Numbers: fixed limits, not comparisons

***Writ*** has no numbers, and it doesn't need them as long as each number is
only compared with fixed limits. The number can then be replaced by which side
of each limit it is on.

If the rules only ever ask "are there 500 or more connections?", the count
becomes two values, `below-500` and `at-or-above-500`. Nothing is lost,
because no rule can tell 12 from 499. The SQL import (`writ sql`) and
[mgtt2writ](https://github.com/mgt-tool/mgtt2writ) do this for you.

- **Fine:** `x < 500`, at any range, even a continuous one.
- **Fine:** `x < 500 and y > 3`. Each number is checked against its own limit,
  which gives four combinations.
- **Not fine:** `x + y < 500`, `start < end`, "spending must not exceed the
  budget". Two changing numbers are compared with each other, so no fixed set
  of regions captures the rule.

**The workaround:** make the comparison itself a value, such as
`over-budget: yes / no`, set by the *move* that causes it. This is honest only
if some *move* in your rules really decides it.

---

## 4. Moves set values; they don't calculate them

A *move* writes a named value:

```
    (set store.band large)          ✓   names a value
    (set store.count (+ count 1))   ✗   calculates one: not in the language
```

A counter with a ceiling is fine: list its values (`zero one two three`). A
counter with no ceiling is not.

---

## 5. Every check finishes

There are no loops, no recursion and nothing that grows without limit, so a
check always ends. That is why a *no* from ***Writ*** means no: it looked at
everything.

Tools like Alloy and TLA+'s checker search up to a size you choose, so their
*no* means "not within that size". ***Writ*** takes the size from the *model*.

---

## 6. How big a model gets

`writ check` prints one of two lines under the size:

```
regime: committing — no move can be undone
```

**Committing:** each *move* fills something in for good, as when you make
design choices one at a time. These *models* stay small, and adding a rule
makes the search smaller, because it removes options. Design and
configuration problems look like this.

```
regime: reversible — 36 of 36 situations lie on cycles
```

**Reversible:** *moves* can be undone (the farmer can row back). Every value
that can change multiplies the number of *states*. Puzzles, protocols and
failure scenarios look like this. A small count means the *model* is mostly
one-way with a small part that can go back and forth.

**To keep a reversible model small**, mark the values that never change as
`fixed`.

---

## 7. Too big to check?

***Writ*** lists every *state* of a *model*, up to 200,000. Parts that run
side by side multiply, so a real system can go far past that: thirty tasks
feeding one join have about 10³⁴ *states*.

Past the limit, `writ check` stops listing and puts each `never` and
`possible` question, and each *law*, only to the part of the *model* it depends
on. "Can task 1 write twice?" doesn't depend on the tasks beside it, so a few
*states* answer it. Under each verdict, `answered by:` says how it was reached:

| `answered by:` | What it did | Can say |
|---|---|---|
| `searching 4 of 120 cells` | listed every *state* of the part that matters | yes and no |
| `a decision diagram of …` | explored that part with identical pieces stored once | yes and no |
| `guided search of …` | tried first the *moves* that seem to lead there | yes |
| `a table of possible pairs …` | worked out which two facts can ever hold together | no |

These answers are exact, with a few differences from a full check:

- **`don't know`** means none of the four settled it in about a minute. It
  makes the exit status 1, like a failed *property*: it is never a pass.
- `live` and `inevitable` questions always get `don't know` past the limit.
- A *witness* is always a real *route*, replayed on the whole *model*, but it
  may not be the shortest; the report says so when that is the case.
- *Dead ends* and *gaps* are not looked for.
- Every "yes" and "no" is still certified by the second checker, except the
  claim that a *route* is the shortest ([certificates.md](certificates.md)).

If a question comes back `don't know`, narrow the *model*: fewer people, fewer
values per slot, more `fixed`.

---

<details>
<summary>The formal version, for readers of the kernel spec</summary>

A schema is a finitely presented category whose object carriers are constant
across states. An instance is a functor to Set with a fixed object part. Arrows
marked `fixed` are wiring; the rest are cells, one per individual of the
source. The state space is

```
    S  =  ∏  ( T_c  +  [vacatable_c] )
        cells
```

A transition is a partial endomorphism of S, defined on its guard. The machine
is the reachable part `R*(s₀)`, and questions are CTL over that finite Kripke
structure.

Condition 3 is a finite-index congruence: for a fact with range `V_f` and the
predicates `Φ_f` that guards, laws and claims apply to it, let
`v ~ v'` iff every `φ ∈ Φ_f` agrees on them. ***Writ*** holds the domain
exactly when `~` has finite index on every fact's range, and carrying
`V_f / ~` is then a quotient, not an over-approximation. `Φ` must factor
through a product of per-fact quotients, which is why `x + y < 500` fails.

In the committing regime, with `aᵢ` candidates surviving at step i:

```
    situations = Σ    ∏  aᵢ            designs = ∏ aᵢ
                k≤n  i≤k                        i≤n
```

so `situations < 2 × designs` once every step keeps two or more candidates.
The reversible regime pays the sub-product `∏_c |T_c|`. The regime is measured
from the phase partition that `writ graph` draws.

See [kernel spec §2](kernel-spec.md#2-language-design) for why the language
stops where it does, and
[Appendix G](kernel-spec.md#appendix-g--problems-tractable-with-writ) for the
domains that fit.

</details>
