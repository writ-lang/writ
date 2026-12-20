# How ***Writ*** compares

Most specification tools aim to describe anything, and pay for it: their
answers only hold up to a size you pick. ***Writ*** is built for one job,
systems that run on *rules*, and makes the opposite trade. It gives up
computation, so every answer covers every case.

## What you get only from ***Writ***

- **A *no* is a proof.** Other checkers search up to a size you choose, so
  their *no* means "not within that size". A ***Writ*** *model* is finite by
  design, so ***Writ*** checks every reachable *state*, and *never* means
  never.
- **Points of no return.** ***Writ*** asks "wherever we end up, can we still
  reach the goal?" That one question finds traps, deadlocks and rollbacks that
  can no longer happen. TLA+'s checker and Alloy cannot ask it.
- **Broken *laws* are shown, not hidden.** An Alloy `fact` deletes every case
  that breaks it; TLA+'s checker stops at the first one by default. ***Writ*** keeps them
  all and tells you which *moves* can break the *law*, how many reachable
  *states* break it, and the shortest *route* to one. A break you accept on
  purpose is written down (`accept`), and any other break is flagged.
- **Silence is visible.** Where the *rules* say nothing, ***Writ*** shows it.
  A *gap* someone declared is kept apart from a *dead end* nobody noticed.
- **Questions live outside the *model*.** A `.claims` file can't change what
  the *model* means. The same questions can be put to every version of the
  *model*.
- **Changes show what they broke.** `writ compare`, also across git revisions,
  lists which guarantees an edit kept, **LOST** and gained.
- **Every answer is checked twice**, the second time by an independent checker
  proved correct in Lean ([certificates.md](certificates.md)).
- **The people who own the rules can read it.** The language has 26 words. A
  compliance officer or an architect can review a *model* without learning
  temporal logic.
- **Safe to hand to an AI assistant.** Through `writ-mcp` an assistant checks a
  system instead of guessing, and it cannot quietly weaken your questions to
  make them pass ([mcp.md](mcp.md)).

## Tool by tool

**State machines (UML, XState).** You draw the *states* yourself, and the bugs
hide in the ones you didn't draw. In ***Writ*** you write the *rules*, and it
builds every *state* for you, including the ones nobody thought of.

**TLA+.** A TLA+ action is the same idea as a ***Writ*** *move*: a condition
and a change. But TLA+ is a general specification language, with numbers,
sequences and unbounded data. That is why its checker needs you to pick a
size, and why its answers stop at that size. Its properties are written inside
the spec, and it has no way to ask about points of no return, no record of
accepted breaks, and no diff of guarantees between versions. ***Writ*** gives
up the general language to get all of these.

**Alloy.** Close to ***Writ*** in how it describes things and links between
them, but it also checks up to a size you choose, and an Alloy `fact` deletes
every case that breaks it. Once a rule is written as a fact, "which step breaks
this rule?" can no longer be asked. In ***Writ*** it always can.

**Tests and property-based testing.** Tests try the cases someone thought of;
property-based testing tries random ones. Both can find a bug; neither can show
there isn't one. ***Writ*** tries every case. It checks your *rules*, not your
code, so use it on the policy, the design or the runbook, where these bugs
start, and keep your tests for the code.

**Solvers (Z3, clingo).** They find one answer that fits a set of constraints,
and you build the encoding yourself. ***Writ*** works on systems that change
step by step, and every answer is a *route* you can replay.

## At a glance

| | State machine | TLA+ | Alloy | Tests | ***Writ*** |
|---|---|---|---|---|---|
| Every *state* found for you | no | yes | yes | no | **yes** |
| *Never* holds for every case | no | up to a size | up to a size | no | **yes** |
| Finds points of no return | no | no | no | no | **yes** |
| Shows every broken *law*, with the *route* | no | first one, by default | not for a `fact` | the cases tried | **yes** |
| Questions kept apart from the *model* | no | no | no | yes | **yes** |
| Shows what a change broke | no | no | no | partly | **yes** |
| Answers re-checked independently | no | no | no | no | **yes** |
| Arithmetic between changing values | — | yes | some | yes | no |

## Where ***Writ*** stops

***Writ*** has no arithmetic between changing values, a fixed set of things,
and no timing or probabilities. If your rules need those, use TLA+ for
arithmetic, UPPAAL for timing and PRISM for probabilities.
[tractability.md](tractability.md) says whether your problem fits.

For the formal comparison, see
[kernel spec, Appendix H](kernel-spec.md#appendix-h--design-notes-neighbouring-languages).
