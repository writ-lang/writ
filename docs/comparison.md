# How ***Writ*** compares

***Writ*** borrows from tools that already exist. This page says what it
shares with each one and what it does differently. The formal version is
[kernel spec, Appendix H](kernel-spec.md#appendix-h--design-notes-neighbouring-languages).

**State machines (UML, XState).** You draw the states yourself, and bugs hide
in the ones you didn't draw. In ***Writ*** you write the *rules*, and it builds
every *state* for you, including the ones nobody thought of.

**TLA+.** The closest tool, and the more powerful one: it has numbers, lists
and proofs. ***Writ*** gives that up and gets back:

- **"Never" means never.** TLA+ checks up to a size you choose. A ***Writ***
  *model* is finite by design, so every case gets checked.
- **Points of no return.** ***Writ*** asks "wherever we end up, can we still
  reach the goal?" TLA+'s checker can't ask that.
- **Readable.** The language has 26 words. Someone who doesn't program can
  review a *model*.
- **Changes show what they broke.** `writ compare` lists what an edit lost.
- **Answers checked twice**, the second time by a separate checker proved
  correct ([certificates.md](certificates.md)).

**Alloy.** Also checks up to a size you choose. And when an Alloy rule is
broken, Alloy hides those cases; ***Writ*** keeps them and shows how they
happen.

**Tests.** Tests try some cases; ***Writ*** tries them all. But it checks your
*rules*, not your code, so keep your tests.

**Solvers (Z3, clingo).** They find one answer that fits the constraints.
***Writ*** works on systems that change step by step, and shows the steps
that lead to each answer.

| | State machine | TLA+ | Alloy | Tests | ***Writ*** |
|---|---|---|---|---|---|
| States written by hand | yes | no | no | — | **no** |
| "Never" is guaranteed | no | up to a size | up to a size | no | **yes** |
| Finds points of no return | no | no | no | no | **yes** |
| Shows what a change broke | no | no | no | partly | **yes** |
| Numbers and arithmetic | — | **yes** | some | **yes** | no |

## When to use something else

- You need numbers and arithmetic between changing values: TLA+.
- You need timing: UPPAAL. Probabilities: PRISM.
- You want to test the code itself: keep your tests. ***Writ*** checks the
  rules the code is meant to follow.

Whether a problem fits ***Writ***: [tractability.md](tractability.md).
