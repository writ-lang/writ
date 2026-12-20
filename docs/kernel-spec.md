# ***Writ*** — Language Specification

*New to **Writ**? Start with **[the tour](tour.md)** — ten runnable steps, each a
complete model, ending in a one-page cheat sheet of all twenty-six words.
This document is the reference: precise, normative, and not meant to be read
front to back first.*

## Contents

- [**Prologue**](#prologue)
- [**Part I — Introduction**](#part-i--introduction)
  1. [Pivotal ideas](#1-pivotal-ideas)
  2. [Language design](#2-language-design) — [the olog](#21-the-starting-point-an-olog) ·
     [generated meaning](#22-the-meaning-is-generated-not-written) ·
     [partial arrows](#23-the-arrows-are-partial) ·
     [no computation](#24-the-language-stops-short-of-computation) ·
     [s-expressions](#25-the-notation-is-s-expressions)
  3. [Three scenarios](#3-three-scenarios)
  4. [The running example](#4-the-running-example)
- [**Part II — The language**](#part-ii--the-language-normative) *(normative)*
  5. [Lexical structure](#5-lexical-structure)
  6. [Files](#6-files)
  7. [Names](#7-names)
  8. [Schemas](#8-schemas)
  9. [Instances](#9-instances)
  10. [Transitions](#10-transitions)
  11. [Forms](#11-forms)
  12. [The meaning of a model](#12-the-meaning-of-a-model)
  13. [Errors](#13-errors)
  14. [Conformance](#14-conformance)
- [**Part III — Standard tool interface**](#part-iii--standard-tool-interface-normative-for-tools) *(normative for tools)*
  15. [Required reporting](#15-required-reporting)
  16. [Claims files](#16-claims-files)
  17. [Comparison, search, and export](#17-comparison-search-and-export)
  18. [Command line](#18-command-line)
- **Appendices**
  - [A — Collected grammar](#appendix-a--collected-grammar)
  - [B — Keyword index](#appendix-b--keyword-index)
  - [C — The river](#appendix-c--the-river)
  - [D — The island](#appendix-d--the-island)
  - [E — Why seven ideas](#appendix-e--why-seven-ideas-no-more-no-fewer)
  - [F — The wish list, answered](#appendix-f--the-wish-list-answered)
  - [G — Problems tractable with ***Writ***](#appendix-g--problems-tractable-with-writ)
  - [H — Design notes: neighbouring languages](#appendix-h--design-notes-neighbouring-languages)
  - [I — ***Writ*** as a category-theory workbench](#appendix-i--writ-as-a-category-theory-workbench)
  - [J — Categorical cheat-sheet](#appendix-j--categorical-cheat-sheet)

## Prologue

**The river.** *A farmer stands on the left bank with a wolf, a goat,
and a cabbage. The boat holds the farmer and at most one passenger.
Whenever the farmer is not on a bank, appetite takes over there: the
wolf eats the goat; the goat eats the cabbage. Can everything reach the
right bank intact?*

**The island.** *On Raymond Smullyan's island, every native is a knight
or a knave: knights always tell the truth, knaves always lie. Three
natives are interviewed; each says something about themselves. Two say
"I am a knight" — either kind could say that, and the rules leave both
readings open. But one native says: **"I am a knave."** A knight cannot
say it (it would be a lie); a knave cannot say it (it would be the
truth).*

Suppose we wanted one tool for both — not solvers with the river or
the island built in, but a tool where **each puzzle is written down**
and questions are put to it. Between them, the puzzles dictate the wish
list:

1. A way to write **what kinds of pieces there are** and what each one
   points at — banks and positions; natives, their kinds, their
   recorded statements. *(both)*
2. A way to write **one starting arrangement** — and a way to say a
   slot holds *nothing*, as itself: the eaten goat is *gone*, the
   uninterviewed native's kind is *not yet known*. Neither is a trick
   value on an imaginary third bank. *(both)*
3. A way to write **the moves** as a condition and a change: "only if
   the farmer and the goat stand on the same bank, they may cross
   together"; "a native who said *knight* may be recorded as either
   kind". *(both)*
4. The tool should **try every sequence of moves there is** — all of
   them — so that "no solution exists" is a proved fact, not a failure
   to find one. *(river)*
5. Every verdict should **show its route**: the crossing that works, or
   the exact sequence of moves that ruins everything. *(river)*
6. Some questions want a **list**, not a yes or no: *which natives
   could be knights? which arrangements are consistent?* — answered
   with the satisfying cases themselves. *(island)*
7. The **laws should be written as laws** — "a knight's statement is
   true" — and an arrangement violating a law should be flagged and
   traced, never silently deleted. *(island)*
8. The tool should detect **points of no return**: arrangements still
   reachable, from which winning is gone forever. *(river)*
9. Where the rules are **silent** — the native who says "I am a
   knave" — the tool should mark the hole rather than invent an
   answer. *(island)*
10. We will want **variants**: a bigger boat, a fourth native, a
    removed move — and a comparison: what became possible, what was
    lost. *(both)*
11. We will want to **name compound moves** — "ferry the goat" —
    without extending the tool itself. *(both)*
12. The **questions should live apart from the puzzles**, so the same
    questions can be put to every variant unchanged. *(both)*

---

***Writ*** is a language for modelling rule-governed worlds and proving facts
about their consequences. A ***Writ*** model consists of:

- a **schema** — the kinds of things that exist, the typed arrows
  between them, and the laws that certain arrow-chains must agree;
- an **instance** — one concrete filling of the schema, with some slots
  allowed to be empty;
- **transitions** — moves, each stating where it exists and what it
  changes.

The meaning of a model is the complete space of situations its moves can
generate. That space is finite and fully defined by this specification
(§12), independent of any implementation.

*In mathematical terms: a finitely presented category; a finite instance
in Par(FinSet) — finite sets and partial functions; and a formula syntax
presenting partial maps. Mathematical names appear in parentheses after
the plain statement they name; they are never required to read on.*

---

# Part I — Introduction

## 1. Pivotal ideas

The Prologue asked for twelve things; the language commits to seven
ideas. A wish states a demand in the puzzles' terms; an idea states the
commitment that answers it — so the texts differ on purpose, and the
counts do too: an idea often grants several wishes, and some wishes
need two ideas at once. That the seven are independent — none
derivable from the rest — is Appendix E.

1. **The absent is representable.** *(grants wishes 2, 9)*
   An office may be vacant; a rule may be silent. Both are first-class:
   a slot may be *empty* (§8.3), and a move may end the model
   (§10.4) — no placeholder members, no artificial "end" states.
   Whatever holds of absence can be stated and checked.
2. **Law is an observable, not a filter.** *(grants wish 7)*
   Declaring a law (§8.6) does not make it true. Situations that
   violate it remain in the model's meaning and are reported (§15).
   Illegality is thereby *data*: which move can break which law, in
   which situations, reached by which route.
3. **A small text denotes a large, fully known object.** *(grants wishes 1, 3, 4, 5, 8)*
   The model is a finite presentation — a page of rules; its meaning is
   every situation those rules can produce (§12). Because every list in
   the language is finite (§1 of Part II onward: no numbers, no
   recursion, no unbounded chains), that meaning is finite, and any
   question about it can be answered by exhaustion, with a concrete
   route as evidence.
4. **Definition and interrogation are separate documents.** *(grants wishes 5, 6, 8, 12)*
   A model contains no questions. Questions — "can this ever happen",
   "can this always still happen", "does this law hold" — live in
   separate files (§16) and cannot change what the model is. One
   question suite can be asked of many models; one model can face many
   suites.
5. **Two kinds of time, two systems.** *(grants wish 10)*
   Time *inside* the world is a chain of moves — derived from the
   model, never written (§12). Time *of authorship* — amendments,
   versions, history — belongs to version control (§9.3), and the two
   never mix. Comparing versions means comparing what holds of
   world-time before and after an authorship-time change (§17).
6. **Rules, not actors.** *(grants wish 3)*
   The language has no notion of who performs a move. Where agency
   affects what can happen, it is world-state — an arrow, tested in a
   guard. Where it does not, it is a name or a comment. This is why one
   form — a condition and a change — covers everything that happens:
   the farmer's ferrying and the wolf's appetite are the same kind of
   move.
7. **Vocabulary grows; meaning does not.** *(grants wish 11)*
   The extension mechanism (§11) can only rename and paste — it cannot
   compute. Entire domain vocabularies are libraries built from it,
   while the semantic core stays at twenty-six words (Appendix B),
   and every error still points at a line the author wrote. It shrinks:
   `=` was a kernel word until a law could hold a guard (§8.6), and is a
   library form now.

## 2. Language design

The seven ideas say what ***Writ*** commits to; this section says why the
language has the shape it does. Everything follows from one demand: **a
model must denote a finite object the tool can hold entire** — one that
can be built, walked, exported and diffed.

**No numbers, no loops, no recursion.** That sounds like a language able
to model almost nothing.

**Writ is not Turing-complete, and that is on purpose.**

In a language that can express any computation, most questions about what
a program does have no general answer. "Can it ever reach this state?" is
the plain example: no tool can settle that for every program. A tool
working on such a language therefore has two ways out. It can ask the
author to supply the proof. Or it can explore for a while and report what
it found — and when it finds nothing, that is not the same as there being
nothing.

***Writ*** gives up that expressive power. What it gets back is answers. A model
denotes one finite object, the tool builds all of it, and a question is
settled by looking at every situation once.

Take the river. Two questions. The tool answers both by building every
arrangement the rules allow, then looking at all of them:

- **Can everything reach the far bank intact?**
  Yes — and the answer arrives with a crossing to follow.

- **From every arrangement, can the crossing still succeed?**
  No. One careless first move is enough:

      the farmer rows across alone

      left:  wolf  goat  cabbage          right:  farmer

  The wolf has been left alone with the goat, and nothing after that
  gets everything across.

Both answers are about every arrangement there is, because the tool built
them all. That makes *there is no crossing* a finding you can act on,
exactly like *here is one*.

Building all of it is only possible when there is a finite amount to
build. That is what the missing numbers and loops are for: nothing you
can write in this language describes unboundedly many situations, so the
tool can always finish.

The burden that takes off the tool lands on you. The language will not
stretch to fit a domain, having no arithmetic to offer, so the domain has
to arrive already cut down — finitely many things, each with a name, and
the questions asked about those names.

So the first question is about your domain, not about the language:

> Can my domain be cut down to finitely many named distinctions?

Answering it is the work.

At first almost every domain looks like it needs arithmetic: payments
have amounts, a timetable has hours, a shelf has a height. But numbers
tend to arrive in a model in only two ways — as *how many of something
there are*, and as *how one thing compares with another* — and each of
the two has a substitution that gets rid of it.

**Counting becomes naming. Calculating becomes writing down.**

Those two do most of the work of fitting a domain into this language.
Take a payment waiting on sign-off:

- **Counting becomes naming.**
  "A payment needs two signatures" is not the number two. It is two
  slots, either of which may be empty:

      payment 4471    first-sign  → nobody
                      second-sign → nobody

  *Fully signed* is then both slots answering: a question about things,
  with nothing to add up. Nothing in the model holds the number two — the
  two named slots do all the work it would have done.

- **Calculating becomes writing down.**
  "Is this over the limit?" is arithmetic. What the rules turn on is only
  which side of the limit the payment falls on, so that is what the model
  carries:

      payment 4471    band → large            not:   amount → 12,400

  Any calculation with finitely many answers can be settled once, in
  advance, and written into the model — so that a rule looks the answer
  up instead of working it out.

Some domains go through neither substitution. A quantity that genuinely
has to be added up, a probability, a duration measured rather than named,
a population of no fixed size — for these there is no honest set of
names, and the domain does not fit (§2.4).

Cutting your domain down is your half of the arrangement. The language's
half begins with what you are left holding once the cutting is done.

Look at the payment. There is the payment itself, the people who might
sign it, the departments they belong to; the two named slots; a band
where an amount used to be. Four decisions follow from that pile, and
each has a section of its own below:

- **The things in the pile point at each other, so the language is boxes
  and arrows.** A payment points at whoever signed it, a person points at
  a department. Kinds of things, and named connections between them, is
  exactly what an *olog* is — a notation that already exists for this —
  so ***Writ*** starts there rather than inventing one, and then lets the
  arrangement change (§2.1, §2.2).
- **Some of the pointing is missing, and that is part of the domain.**
  An unsigned payment has a signer slot with nothing in it. That is not a
  defect in the model; it is what most payments look like on the day they
  arrive. So an arrow is allowed to answer nothing (§2.3).
- **The pile has to stay finite, whatever you write.** That is the
  restriction already argued for: no numbers, no loops, no recursion
  (§2.4).
- **You will want your own words for the pile** — *payment*, *sign-off*,
  *band* — without those words changing what a model means. So everything
  is written in one shape, a parenthesised list with a word at its head,
  and new vocabulary is new words in that shape rather than new grammar
  (§2.5).

Two of the four lean on each other. Refusing to compute is what keeps a
model's meaning finite. Partial arrows are what keep it honest at that
size: the alternative is to invent a value meaning "nothing" and hand it
to every arrow, which spoils the types and enlarges the object at the
same time.

### 2.1 The starting point: an olog

An **olog** ("ontology log") is a way of writing a domain down as boxes
and arrows, taken from category theory. A box is a kind of thing. An
arrow is one named way that a kind of thing points at another. The river
begins like this:

    a wolf  ──at──▶  a bank
    a goat  ──at──▶  a bank

That is the whole notation. Four things follow from it, and they are why
***Writ*** starts here rather than anywhere else.

**You cannot avoid saying what exists.** There is no way to write that
arrow without first admitting there is such a thing as a bank. Most
modelling failures are failures to say what kinds of things there are,
and this notation will not let you past that step.

**Arrows join up, so a relationship becomes a path you can follow.** If a
payment points at the person who signed it, and a person points at the
department they work in, then

    payment 4471  ──first-sign──▶  a person  ──department──▶  a department

is a path across the map, written `4471.first-sign.department`. Reading
it is following arrows one at a time. Nothing is worked out.

**A rule is two paths that have to end in the same place.** "The
investigating agency and the prosecuting agency must be the same" is not
a remark in the margin: it is two routes out of one box, required to
agree. That is what an olog offers in place of prose, and ***Writ*** keeps it
(§8.6).

**The shape and one filling of it are separate documents.** The kinds of
things and their arrows are one text; which wolf, which bank, and where
everything stands is another. So "is this arrangement a legal filling of
this shape" is a question with an answer, and one shape can be
translated into another — including into an older version of itself —
with the translation itself checkable (§16.4).

***Writ*** keeps all four whole. What it does not get from an olog is
everything the Prologue's puzzles ask for beyond the map, because an olog
is a **photograph**:

- **No time.** The farmer can row, but a photograph does not change:
  there is no way to say the goat is on the left bank now and the right
  bank next. *(**Writ** adds transitions, §10.)*
- **No possibility.** "Can everything reach the far bank?" cannot be put
  to a photograph at all. It is a question about what might follow, and
  nothing follows a photograph. *(The generated space, §12; the
  questions, §16.)*
- **No absence.** Every arrow must answer, so there is nowhere to put an
  eaten goat, and no way to record that a native has not been
  interviewed yet. *(Empty slots and `gap`, §8.3, §10.4.)*
- **No violation.** An arrangement that breaks a rule is simply not a
  filling of the map, so the broken case cannot be examined — and the
  island's whole subject is the case that breaks. *(Law as an
  observable, §15.)*
- **No evidence.** A rule that fails leaves nothing behind: no crossing
  to print, no route to the blunder. *(Witnesses, §15–16.)*

***Writ*** is the olog kept whole, plus exactly these five changes and nothing
else. Appendix F maps them back to the Prologue's twelve wishes one by
one.

**Four of the five are additions.** Time, possibility, violation and
evidence are all structure an olog does not carry, and ***Writ*** brings them.

**The third is not an addition. It is a subtraction.** An olog's arrows
must answer, for every thing: ask any wolf where it is and there has to
be a bank at the end of the arrow. ***Writ*** drops that requirement, and an
arrow is allowed to answer nothing at all.

That sounds like a small liberty. It is the one that mattered most: in
the domains this language is for, having no answer is ordinary rather
than exceptional — the goat is eaten, the office is unfilled, the statute
says nothing about the case in front of you. An olog with that
requirement removed is a **partial** olog, and that is what a ***Writ*** schema
is (§2.3).

*The name is from §1's third idea rather than from any of this: a model
is a small text, and its meaning is that text — **Writ** large.*

### 2.2 The meaning is generated, not written

Nothing in a model is a situation, and nothing in it is an edge. Both
follow from the three documents:

| What is written | What it determines |
| --- | --- |
| `schema` | what a situation *is*: one filling of every non-`fixed` arrow, so the situation space is the product of those arrows' targets — fixed before a single move is written (§12.1) |
| `instance` | which situation is initial, and the wiring every situation shares (§9, §12.1) |
| `transition` | not an edge but a *rule* for edges — one from every situation its guard admits, so a single datum may mean thousands of edges, or none (§12.2) |

The meaning is the initial situation closed under those edges (§12.3).
Appendix C's river: the schema admits 2 × 3 × 3 × 3 = 54 arrangements
(the farmer on a bank; each cargo on a bank *or nowhere*), the twelve
transitions generate 76 edges over the 36 reachable ones, and no line of
the file mentions 54, 76 or 36.

So "a model is a state machine" and "a model is a page of declarations"
are one statement: questions are answered against the object, never
against the page — idea 3 of §1, read operationally. The object is also
*fully* known rather than sampled — no depth bound to raise, no seed to
vary, no coverage figure.

### 2.3 The arrows are partial

An olog's arrows are total: every arrow answers, for every thing. A ***Writ***
arrow may be declared `vacatable`, and then answer nothing (§8.3). That
relaxation is the first of the seven ideas (§1), and the one the rest of
this section prices.

The alternative is to **totalise** — add a member meaning *none*: a
`nobody` person, a third bank for the eaten goat. The river prices it.
An eaten cargo is `at` nothing; give `bank` a third member `eaten`
instead, and:

- **the type stops meaning what it says.** `bank` no longer means a
  bank, because the *farmer*'s `at` points at the same type — so
  `farmer.at = eaten` becomes a representable arrangement, and only a
  guard written by hand keeps it out;
- **the object being enumerated grows.** 2 × 3 × 3 × 3 = 54 becomes
  3⁴ = 81, and the 27 new arrangements carry no information: the object
  of §2.2 inflated by the device meant to simplify it;
- **the placeholder answers questions it has no business answering.**
  `nobody.employer` returns a bureau. This is the general form: a
  placeholder leaks into every type a chain can reach, and a box that
  says *a person* while meaning *a person or nothing* has stopped saying
  what it contains (§8.3, design note).

Partiality buys three statements a total map cannot make:

1. **Absence becomes askable, not merely encodable.** A chain through an
   empty slot has no answer from that step on (§8.5), so with the bench
   unstaffed `(is docket.judge.employer watchdog)` and
   `(is docket.judge.employer prosecutions)` are *both* false — the
   signature of an empty slot, not a contradiction — while
   `(defined docket.judge.employer)` separates the two cases. "The bench
   must always be staffable" is then a property the tool decides:
   `(live (defined docket.judge))`.
2. **A move is undefined, not merely unused.** A guard *is* a move's
   domain of definition: a transition denotes a **partial** endo-map of
   the situation space (§12.2, Appendix I.2). Availability is structure,
   not a side condition — which is why the move list can be exported and
   mapped as data (§17) without the guards being left behind.
3. **The rules themselves may run out.** `gap` (§10.4) ends the model
   instead of inventing a successor, so the native who says "I am a
   knave" is reported as a hole with the shortest route into it.
   Partiality of the *arrows* fits a world with vacancies; partiality of
   the *dynamics* fits a rulebook with silences.

*In mathematical terms: instances live in Par(FinSet) — finite sets and
partial functions — rather than in FinSet, and the dynamics functor
lands in partial endo-maps (Appendix I.2).*

Vacancy, non-applicability and silence are the ordinary case in the
domains this language is for: an office is empty, a clause does not
apply, a statute says nothing. A total map misreports all three.

### 2.4 The language stops short of computation

***Writ*** is not Turing-complete, and not by oversight. There are no numbers
and no arithmetic; no recursion and no iteration; no unbounded chains —
a chain is a literal finite word (§8.5); `some` ranges over a roster;
and forms expand once, against earlier forms only (§11.1). Every list in
the language is finite, so the situation space is bounded by a product
of finite domains (§12.4). **Termination is not a property a model can
lose. It is a property of the grammar** — there is no such thing as a
***Writ*** model that fails to have a meaning.

**What that buys is the negative answer.** By Rice's theorem every
non-trivial semantic question about a Turing-complete language is
undecidable, which leaves a tool two options: ask the author to supply
the proof (a proof assistant), or search and report what it found (a
bounded checker, which cannot distinguish *no counterexample exists*
from *none found within the bound*). "One lawful move can destroy
accountability forever" is worth nothing from a tool that might merely
have looked less far. Because the object of §2.2 is finite and fully
generated, `never` is a census, `possible` prints its route, and "no
solution exists" is a proved fact rather than a failure to find one
(wish 4).

Three further returns, none available over an unbounded space:

- **Cost is legible, and inverted.** What an answer costs is set by how
  many answers there are, not by how much vocabulary was on offer: a
  guard that rejects candidates makes the search *smaller*. A model is
  too big precisely when its answer set was too big to have wanted.
- **The meaning is an artifact.** A finite object can be emitted as data
  (`writ control`, `writ schema`), diffed against another version
  (`writ compare`, §17), and re-derived by a second engine — one
  question, two implementations, so a disagreement is a bug in one of
  them rather than a number to adjust.
- **Every verdict has evidence of one kind.** A route is the universal
  currency: a holding `possible` shows its solution, a failing `live`
  shows the move that ruined it, a violated law shows the situation and
  the way in (§15).

**What it costs:** no arithmetic, no unbounded structures, no
quantification over infinitely many cases, no "for every *n*". A domain
with genuine numeric content must be abstracted to the finitely many
distinctions its questions turn on; where no such abstraction is honest,
***Writ*** is the wrong tool (Appendix G). The bet is that rule-governed
worlds — statutes, architectures, protocols, procedures — are made of
distinctions rather than of computation.

*(This is idea 3 of §1. Appendix E names the language you get by
dropping it: unbounded domains with bounded checking or sampling, and
"no counterexample found" in place of "impossible".)*

### 2.5 The notation is s-expressions

Everything in ***Writ*** is one shape: a parenthesised list whose head is a
word. There is no expression sub-language, no operator table, no
precedence, no order of evaluation; the collected grammar is Appendix A,
and it is a page. There is no exception and no infix token: a form's
pattern and its template sit side by side (§11.1), told apart by position
like every other datum's parts. `=>` was that exception until the template
became positional, and survives only in the map files of §16.4 — a tool
file format, not the language.

**The object being written down is a finitely presented category —
generators and relations** (Appendix I.1): labelled nodes, each with a
head naming its kind and a body naming its parts, plus containment where
one thing belongs to another. That is what a datum is. `(arrow
independence (to indep-status))` inside `(type bureau …)` does not
*encode* ownership; the nesting **is** the ownership — so there is
nothing to translate, and nowhere to drift.

Which is why:

- **The kernel can stay at twenty-six words.** A new vocabulary is new
  *heads*, not new grammar — so an entire domain language (ordering,
  quantifier duals, constitutional verbs) is a library of forms (§11),
  and Part II does not change to admit it. With a bespoke grammar per
  construct, "vocabulary grows; meaning does not" (idea 7) would be an
  aspiration; on a uniform tree surface it is mechanical.
- **The extension mechanism can be weaker than a macro system, and is
  therefore safe.** `form` renames and pastes; it cannot compute
  (§11.1). A rewrite that weak is only *definable* over a uniform tree
  surface, and its weakness is what keeps every error pointing at a line
  the author wrote, with the expansion shown. ***Writ*** takes Lisp's surface
  and refuses Lisp's power — Appendix E names computing macros as the
  neighbour this declines.
- **A model can be data for another model.** `writ control` emits the
  move list as an instance of the standard library's `quiver` schema;
  `writ schema` emits a model's map as an instance of the `olog` schema
  (§17). These are not serialisers to be kept in step with the language:
  they are the language describing itself, because presentation and data
  already share one syntax.
- **Authorship time stays outside the language.** A line-oriented,
  parenthesis-delimited file diffs meaningfully, which is what lets
  `writ compare --git` be a thin tool over an ordinary revision pair
  (idea 5, §17) instead of a history feature built into the notation.

**How do we know the fit is good?** Checkably, rather than by taste:

- *A primitive left the kernel and the grammar did not notice.* `=` was
  a kernel word until §8.6 let a law hold a guard; it became a
  standard-library form, and not a line of Appendix A changed.
- *There is no shadow syntax.* No construct needed an operator, a
  precedence rule, or a second parser — including guards, which are
  exactly where a separate expression grammar appears in most
  specification languages.
- *It states its own structure.* The `olog` and `quiver` exports above
  are ordinary instances read by the ordinary grammar; a notation unable
  to describe its own shape would need a second format.
- *One text, two readings, agreeing.* Every scenario in the worked-models
  suite states its properties twice — once as claims read in branching
  time, once relationally as rules — and a cross-check runs both
  instruments over all of them.

The cost is familiarity: a reader new to parenthesised notation sees the
parentheses before the sentences. Against that, there is nothing else to
learn — no precedence, no grammar beyond Appendix A — and the form layer
lets a domain read in its own words: `(ferry goat left right)` is one
sentence, and expands to a transition without author or reader meeting
the machinery.

## 3. Three scenarios

**Institutional architecture.** *A state builds independent oversight —
anti-corruption agencies, prosecutorial pipelines — while its
legislature retains powers over those bodies: appointment, dismissal,
capture, restoration. The law also declares structural requirements:
the investigating and prosecuting agencies must stand on equal footing;
an assigned judge must be seconded from the proper body. Questions and
their mechanisms:*

| Question                                                                  | Mechanism                                                                                        |
| ------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| Can one lawful move permanently destroy accountability?                   | `live` (§16) — the answer carries the exact move sequence                                    |
| This amendment looks procedural — what does it actually change?          | `writ compare` (§17): preserved / lost / gained                                                |
| Which of our own powers can violate our own declared laws?                | equation observation (§15); `accept` records ownership                                         |
| Does this architecture have any reading in an external framework's terms? | schema dictionary checks (§16); an untranslatable arrow is named                                |
| Where do the written rules run out?                                       | `gap` (§10.4), listed with the shortest route in                                              |
| Is the bench staffed, and must it be?                                     | `vacatable` + `defined` (§8.3, §10.2); "always still staffable" is `(live (defined …))` |

**Regulated workflow.** *A claims or KYC operation: cases wired to
their reviewer and unit of record; a law that the approving officer
belongs to the unit of record; an assignee slot that may be empty; an
escalation boundary where the automated process ends.*

| Question                                                                     | Mechanism                                                |
| ---------------------------------------------------------------------------- | -------------------------------------------------------- |
| Can a case get stuck — reachable, but never settleable?                     | `live` (§16.1)                                        |
| Which reassignment moves can break the unit-of-record law?                   | equation observation (§15); `accept` records ownership |
| Did last quarter's process change quietly lose the settle-ability guarantee? | `writ compare` (§17): preserved / lost / gained        |
| May the assignee slot be empty here — and must it be filled?                | `vacatable` + `defined` (§8.3, §10.2)              |
| Where does the automated process end and a human take over?                  | `gap` (§10.4), listed with the shortest route in      |

**Access and privilege.** *Roles, grants, revocations; a law that
every admin-capable account traces to the security root.*

| Question                                                                                            | Mechanism                                                                                            |
| --------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Is revocation always still possible, or is some privilege permanent after the right grant sequence? | `live` (§16.1) — an irreversible grant is a designed latch or a defect; the model must say which |
| Which grant moves can break the root-tracing law?                                                   | equation observation (§15)                                                                          |
| Which accounts hold a given privilege now?                                                          | queries (§16.2)                                                                                     |
| Does this configuration occur, structure preserved, inside the approved reference model?            | morphism search (§17)                                                                               |

## 4. The running example

Used by every *Example* in Parts II–III: an oversight system with two
agencies, one case, one (possibly vacant) judge.

```lisp
(load "stdlib.writ")          ; `=` is a library form (§8.6); no implicit prelude

(schema oversight
  (type indep-status (independent captured))
  (type stage-t (open concluded))
  (type person
    (arrow employer (to bureau) fixed))
  (type bureau
    (arrow independence (to indep-status)))
  (type case
    (arrow stage        (to stage-t))
    (arrow investigator (to bureau) fixed)
    (arrow prosecutor   (to bureau) fixed)
    (arrow judge        (to person) vacatable))
  (equation same-agency
    (= case.investigator.independence case.prosecutor.independence)))

(instance day-one oversight
  (bureau watchdog (independence independent))
  (bureau prosecutions (independence independent))
  (person alice (employer watchdog))
  (case docket (investigator watchdog)
               (prosecutor prosecutions)
               (stage open)
               (judge vacant)))

(use oversight)
(initial day-one)

(transition capture-watchdog
  (when (is watchdog.independence independent))
  (do (set watchdog.independence captured)))

(transition restore-watchdog
  (when (is watchdog.independence captured))
  (do (set watchdog.independence independent)))

(transition conclude
  (when (and (is docket.stage open)
             (is docket.prosecutor.independence independent)))
  (do (set docket.stage concluded)))

(transition assign-judge
  (when (not (defined docket.judge)))
  (do (set docket.judge alice)))
```

The schema, drawn — boxes are types, arrows are how things point at each
other.

![Schema as an Olog: boxes are types, arrows are how things point at each other](diagrams/schema-olog.svg)

- dashed arrow — the slot may be empty (`vacatable`);
- `(f)` — set once, never changes (`fixed`);
- all other arrows — state.

The equation, drawn — two routes from `case` to `indep-status` that must
give the same answer (`bureau` appears twice, once per route):

![The same-agency equation as a commuting square](diagrams/same-agency-square.svg)

*(When two routes of a diagram must give the same answer, mathematicians
say the diagram commutes; an equation is a demand that a diagram
commute.)*

---

# Part II — The language *(normative)*

## 5. Lexical structure

### 5.1 Datums

- ***Writ*** text is s-expressions: **atoms** and parenthesised **lists**,
  collectively **datums**.
- `;` begins a comment running to end of line.
- Quoted atoms (`"…"`) carry spaces and punctuation; escapes are
  `\n \t \r \" \\`.
- Every datum carries its source position `line:col`; every error names
  one.

### 5.2 Chain atoms

- An atom containing `.` is a **chain atom**: the reader splits it on
  `.` into a chain (§8.5) before parsing.
- **Constraints**
  - Segments are bare atoms.
  - A chain atom may not begin or end with `.` (`.judge`, `docket.` —
    read errors).

*Example. `docket.investigator.independence` is one atom, read as the
chain `docket → investigator → independence`.*

## 6. Files

### 6.1 Roles

A `.writ` file is a flat sequence of top-level datums. Its role is
determined by content:

- **library** — contains only declarations: `schema`, `instance`,
  `form`, `load`.
- **model** — additionally contains exactly one `use`, exactly one
  `initial`, and any number of transitions.

**Constraints**

- A model contains exactly one `(use …)` and exactly one
  `(initial …)`.
- A loaded file must be a library (§6.2).

### 6.2 `load`

- **Syntax** — `(load "FILE")`.
- **Constraints**
  - The named file must exist and be a library.
  - Load edges must be acyclic; a cycle is an error naming the cycle.
- **Meaning**
  - The file's datums enter the loaded universe at this point, **once
    per file** regardless of how many load paths reach it.
  - Names are global across the loaded universe (§7); the
    once-per-file rule means a repeated-name error always signals two
    *different* declarations claiming one name — never the same file
    arriving twice.

*Example — the diamond. A model loads `stdlib.writ` and a domain library
`domain.lib.writ`; the domain library itself loads `stdlib.writ`. The
stdlib's datums enter once.*

> ![The load diamond: two paths reach stdlib.writ, its datums enter once](diagrams/load-diamond.svg)

*Design note.* Inclusion is irreducibly about files — nothing in-file
can reach the filesystem. The once-per-file rule is gluing along the
shared part (*a pushout*); plain textual inclusion would make every
shared base library a wall of spurious repeated-name errors.

### 6.3 Versions

- **One file is one version of one model.** The filename names the
  model.
- Everything historical belongs to version control: the commit dates a
  version; a `Cite:` trailer carries its sources; the log is the
  history; comparison across versions is a tool operation over two
  files or two commits (§17).
- The language contains no construct referring to time, versions, or
  provenance.

*Example.*

```bash
git commit -m "amendment: judicial assignment reform" \
           -m "Cite: Amendment No. 12 of 2031"
writ compare --git HEAD~1 HEAD oversight.writ
```

## 7. Names

- **Global names** — types, entities, forms, equations. One namespace
  across the loaded universe; declaring an existing name is an error.
  There is no shadowing.
- **Arrow names** — scoped to the type that owns the arrow. A chain
  segment resolves through the type of the value before it.

*Example. `bureau` and `case` may each own an arrow named `status`; in
`watchdog.status` the segment resolves via `bureau`, in `docket.status`
via `case`. But a second `(type person …)` anywhere in the universe is
an error at the second declaration.*

## 8. Schemas

### 8.1 `schema`

- **Syntax** — `(schema NAME DECL…)` where each DECL is a `type`,
  `arrow`, or `equation`.
- **Constraints** — NAME is fresh (§7).
- **Meaning** — opens a named world map: the container that types,
  arrows, and equations belong to. Dictionaries, comparisons, and
  imports (§16–17) run between named schemas.

### 8.2 `type`

- **Syntax**
  - enumerated: `(type NAME (VALUE…))`
  - open: `(type NAME BODY…)` — BODY a sequence of `arrow` datums,
    possibly empty.
- **Constraints** — NAME fresh; VALUEs distinct.
- **Meaning**
  - A type is a kind of thing.
  - **Enumerated**: its possible values are exactly those listed —
    fixed by the schema.
  - **Open**: its members are supplied by the instance's roster
    (§9.2) — the schema does not know who exists.
  - There is no ordering among values and there are no numbers.

*Example. `(type indep-status (independent captured))` — every
independence value the model will ever mention.
`(type person (arrow employer (to bureau) fixed))` — persons exist only
once an instance names them.*

*Design note.* The enumerated/open split is the schema/instance
division of labour at the type level. Ordered scales are enumerated
types plus library forms spelling out their comparisons (§11, Example).

### 8.3 `arrow`, `to`, `fixed`, `vacatable`

- **Syntax**
  - in the body of the type that owns it: `(arrow NAME (to TYPE) FLAG…)`
  - FLAG is `fixed` or `vacatable`, each at most once.
- **Constraints**
  - The `to` TYPE must be a *named*, declared type.
  - NAME fresh among the owner's arrows (§7).
- **Meaning**
  - An arrow says how one kind of thing points at another: from its
    owner (`of`, or the enclosing type) to its target (`to`).
  - Each entity's arrow has **one** answer — or none, if the arrow is
    `vacatable`. (Many-to-many relationships are modelled as a junction
    type with two fixed arrows; *a span*.)
  - `fixed` — the answer is set once by the instance and never changes:
    wiring.
  - default (no `fixed`) — the answer may change: state.
  - `vacatable` — the slot may be empty (§8.4, §9.3).

*Example. `investigator` is wiring: in every reachable situation the
docket's investigator is `watchdog`. `stage` is state: it is what
`conclude` changes. An inline target — `(arrow stage (to (open concluded)))` — is an error: an unnamed value set could not own further
arrows, so every chain would silently end there.*

*Design note.* Named targets are what make chains checkable. The
wiring/state split defines what a situation *is* (§12.1) — it is
meaning, not annotation. The alternative to `vacatable` — a placeholder
member such as `nobody` — must leak into every type any chain reaches,
and a box labelled "a person" that means "a person or nothing" no
longer says what it contains.

### 8.4 Slots

- **Definition** — a **slot** is one entity paired with one arrow: the
  cell holding that entity's answer for that arrow. Slots are not
  declared. The schema says which arrows a type owns (§8.3), the
  instance's roster says which entities exist (§9.2), and the slots are
  every pairing the two permit.
- **Contents** — exactly one member of the arrow's target type, or
  nothing. Nothing is permitted only where the arrow is `vacatable`;
  there is no null member and no placeholder (§2.3).
- **Kind** — a slot of a `fixed` arrow is **wiring**: the instance sets
  it (§9.3) and no effect may write it. Every other slot is **mutable**,
  and carries state. A situation is one assignment to all the mutable
  slots (§12.1), so this is the split that decides what varies.
- **Use** — a valuation clause fills a slot (§9.3); `set` and `vacate`
  rewrite one (§10.3); `is` and `defined` read one (§10.2); a chain is a
  walk from slot to slot, and an empty slot ends the walk (§8.5).

*Example — every slot of `day-one` (§4). Columns are the arrows a type
owns, rows are the entities the instance named; each cell is a slot.*

```
                stage  investigator  prosecutor    judge
                state  wiring (f)    wiring (f)    state, vacatable
               ┌───────┬──────────────┬──────────────┬──────────────────┐
        docket │ open  │ watchdog     │ prosecutions │ ∅                │
               └───────┴──────────────┴──────────────┴──────────────────┘

                independence
                state
               ┌──────────────┐
      watchdog │ independent  │
  prosecutions │ independent  │
               └──────────────┘

                employer
                wiring (f)
               ┌────────────┐
         alice │ watchdog   │
               └────────────┘
```

*Seven slots. Three are wiring — `investigator`, `prosecutor`,
`employer` — and hold the same answers in every situation. The other
four are mutable, and their domains multiply out to the situation space
of §12.1: 2·2·2·2 = 16, `judge` counting empty as one of its two.*

*Design note.* The set of slots is fixed once the schema and the
instance are read: no move creates an entity, so no move creates or
destroys a slot. A move changes only what a slot holds. That is what
makes the situation space a finite product (§12.4) rather than
something to be searched for.

### 8.5 Chains

- **Form** — `E.a₁.….aₙ`: start at an entity (or a variable bound by
  `some` or `where`), follow arrows; each arrow must start where the
  previous one landed.
- **Constraints** — chain typing is checked at read time: each segment
  must be an arrow owned by the type of the preceding value.
- **Meaning**
  - A chain has an **answer** in a given situation, or **no answer** —
    and no-answer propagates: a chain through an empty slot has no
    answer from that step on.
  - There is no operator for "follow this arrow any number of times": a
    chain is a literal finite word. "Can we ever reach…" is a question
    about moves (§16), not a chain.

*Example. With `docket.judge` vacant:
`(is docket.judge.employer watchdog)` — false;
`(is docket.judge.employer prosecutions)` — also false — both false is
the signature of an empty slot, not a contradiction;
`(defined docket.judge.employer)` — false, and tells the cases apart.*

### 8.6 `equation`

- **Syntax** — `(equation NAME GUARD)`, GUARD as in §10.2.
- **Constraints**
  - The guard has exactly **one free root** — a root no enclosing `some`
    binds. That root is the law's *subject*, and it must be a declared
    type. Chains are written from the *type*, not an entity:
    `case.investigator.independence` here means "for every case…".
  - Two compared chains must land in one type (§10.2).
  - NAME fresh.
- **Meaning**
  - A law: for every entity of the subject type, in every situation, the
    guard holds with the subject bound to that entity.
  - Declaring a law does **not** make it true. Situations violating it
    are part of the model's meaning (§12) and are reported (§15). A law
    is a claim the world is measured against, not a filter on the
    world.

**`=` is not a kernel word.** Equality of two chains is a standard-library
form, and its *Kleene* reading — vacuously satisfied where either side has
no answer — is spelled out of the strict primitives §10.2 provides:

```lisp
(form (= A B) (not (and (defined A) (defined B) (not (is A B)))))
```

There is no implicit prelude (§0.7), so a model that writes `(= …)` must
load the library that defines it. `differ` is its sibling, and the two are
**not** duals: `is` is strict, so an undefined side makes `differ` true.

*Example. A second law: the judge must be seconded from the
investigating agency —*

```lisp
(equation judge-from-investigating-bureau
  (= case.judge.employer case.investigator))    ; both: case → bureau
```

> ![judge ; employer = investigator](diagrams/judge-seconding.svg)

*While the bench is vacant the upper route has no answer, so the law
holds vacuously — an unstaffed bench breaks no seconding rule. After
`assign-judge`: upper route `alice.employer = watchdog`, lower route
`watchdog` — the law holds substantively. That a judge must also
exist is a separate question: `(live (defined docket.judge))` (§16).*

*Design note.* A law is *written* as a guard but is not *used* as one: a
guard asks about one situation, while a law ranges over every entity of
its subject and every situation, is checked move-by-move (can this move
break it? §15) and is observed everywhere. Sharing the syntax is what
lets a law say anything a move can test — difference, disjunction,
`some` — and is why `=` needs no kernel word. What it must not share is
the *status*: the claims-not-axioms behaviour (Pivotal idea 2) requires
laws to be **declared** datums, which is why `equation` remains a word
while `=` does not.

*Example — a law that was unsayable while a law was a pair of chains.
Separation of duty is a difference, and difference has no equation:*

```lisp
(equation separation-of-duty
  (differ case.approver case.preparer))
```

*Being a law rather than a derived relation is the whole of its value:
§15 reports which moves can break it, and §16.3 lets each be
acknowledged. A rules-engine relation (interrogator extension §2) can
find the cases that violate it today, but no move is analysed against a
relation and none can be `accept`ed.*

## 9. Instances

### 9.1 `instance`

- **Syntax** — `(instance NAME SCHEMA CLAUSE…)`; each CLAUSE is a
  roster clause or a valuation clause.
- **Constraints** — NAME fresh; SCHEMA declared.
- **Meaning** — one concrete filling of the schema: every open type
  gets its members, every arrow gets its answers, empty only where
  permitted. (*A functor Schema → Par(FinSet) — the pattern "a
  consistent, structure-respecting assignment", which recurs at §10
  and §16.*)

### 9.2 Roster clauses

- **Syntax** — `(TYPE ENTITY…)`, TYPE open.
- **Constraints** — each entity name fresh (§7); each entity belongs to
  exactly one type.
- **Meaning** — declares the members of the open type.

### 9.3 Valuation clauses, `vacant`

- **Syntax** — `(ARROW (ENTITY V)…)`, V a value, an entity, or
  `vacant`.
- **Constraints**
  - ENTITY belongs to the arrow's owner type; V belongs to the target
    type (or is `vacant`, permitted only for vacatable arrows).
  - Every `fixed` slot is set — wiring must be complete.
  - An unset mutable slot: defaults to empty if vacatable; otherwise an
    error.
- **Meaning** — fills the slots. `vacant` records an empty slot
  explicitly.

*Example. In `day-one` (§4):*

| Schema piece     | Assigned                                                   |
| ---------------- | ---------------------------------------------------------- |
| `bureau`       | {watchdog, prosecutions}                                   |
| `person`       | {alice}                                                    |
| `case`         | {docket}                                                   |
| `indep-status` | {independent, captured} — enumerated, fixed by the schema |

| Arrow            | Assigned                                             |
| ---------------- | ---------------------------------------------------- |
| `investigator` | docket ↦ watchdog                                   |
| `independence` | watchdog ↦ independent, prosecutions ↦ independent |
| `judge`        | docket ↦*no answer* (the empty slot)              |

*Omitting `(investigator (docket …))` — error: fixed slot unset.
Omitting `(judge …)` — legal: defaults to vacant.
Omitting `(stage …)` — error: mutable, not vacatable, no value.*

### 9.4 `use`, `initial`

- **Syntax** — `(use SCHEMA)` · `(initial INSTANCE)`, each exactly once
  per model.
- **Meaning** — `use` binds the model to its schema; `initial` names
  the situation everything starts from. The model's meaning (§12) is
  defined relative to both.

*Design note.* Several schemas may be loaded (a domain library plus
reference frameworks); which one is *this model's world*, and which
filling is the start, are irreducible acts of naming.

## 10. Transitions

### 10.1 `transition`, `when`, `do`

- **Syntax** — `(transition [NAME] (when GUARD) (do EFFECT…))`.
- **Constraints** — NAME, if present, fresh; exactly one `when`,
  exactly one `do`.
- **Meaning**
  - One move. The `when` states exactly which situations the move
    exists in; in situations where the guard is false the move is
    absent — not failed, absent.
  - The `do` states what the move changes there, as an ordered effect
    list, applied atomically: no situation exists "between" two effects
    of one move.
  - **Every effect reads the situation the move started from.** A `do`
    block is therefore a *simultaneous* assignment, and the order of
    effects within one move is not observable:
    `(do (set a.x b.y) (set b.y a.x))` is a swap. This became sayable
    only when §10.3 let `set` take a chain — before that no effect read
    anything, so the question had no answer to give.
  - A move is **absent** where any effect's chain has no answer, exactly
    as if its guard were false (§10.3).
  - A move's meaning is, in substance, a table — situation in,
    situation out; the `when`/`do` formula is that table written
    compactly, and is the language's only formula syntax.
  - NAME is optional; unnamed moves are identified by source position
    in reports. Acknowledgments (§15) require named moves.

### 10.2 Guards

| Guard                 | True when                                                      |
| --------------------- | -------------------------------------------------------------- |
| `(and G…)`         | every G true; `(and)` is true                                 |
| `(or G…)`          | some G true; `(or)` is false                                  |
| `(not G)`           | G false                                                        |
| `(is CHAIN RHS)`    | the chain has an answer and it equals RHS — a literal, or a second chain that also has one |
| `(defined CHAIN)`   | every step of the chain has an answer                          |
| `(some (x TYPE) G)` | some member of TYPE, bound to `x`, satisfies G                |
| bare `NAME`          | the nullary form NAME (§11)                                   |

**Constraints** — chains typed per §8.5; TYPE declared. RHS is a **chain**
if the atom contains a dot and a **literal** otherwise, decided lexically
(§5.2 splits a dotted atom already) — so a literal element or entity name,
having no dot, reads as it always did, and a bare `some`-binder is not
comparable: it is **rejected**, not read as a literal nothing answers to.
A literal must lie in the chain's target domain — an element of an
enumerated one, an entity of an open one — and a type name is never
either, since §7 gives types and entities one namespace. Two chains must
land in one type. `is` is **strict on both sides**: no answer on
either makes it false, never vacuously true — that reading is `=`'s
(§8.6), and the two are deliberately distinct.

*Example. In situation `S = (watchdog: captured, prosecutions: independent, stage: open, judge: vacant)`:*

```lisp
(is watchdog.independence captured)                  ; true
(is docket.judge alice)                              ; false — empty slot
(defined docket.judge)                               ; false
(some (b bureau) (is b.independence captured))       ; true — b := watchdog
(not (some (b bureau) (is b.independence captured))) ; false
(and)                                                ; true — vacuous
```

*Design note.* `not` is irreducible; `and`/`or` cannot be built from
each other by a form, because the De Morgan rewrite would wrap `not`
around each item of a captured list, and forms cannot transform
captures (§11). "For all" *is* buildable at fixed shape and lives in
the standard library:
`(form (all (X T) G) (not (some (X T) (not G))))`. `some` is the one
quantifier, and `defined` is not a disjunction over values: for open-type
targets the possible values are the roster — instance data no schema form
can see.

### 10.3 Effects — `set`, `vacate`

| Effect             | Does                                           | Constraints                                                                               |
| ------------------ | ---------------------------------------------- | ----------------------------------------------------------------------------------------- |
| `(set CHAIN RHS)` | writes the slot named by the chain's last step | last step mutable; earlier steps have answers at application time; RHS a literal in the target domain, or a **chain landing in it** |
| `(vacate CHAIN)` | empties the slot                               | last step mutable and vacatable                                                           |

RHS is read exactly as §10.2 reads the right of `is`: a dotted atom is a
chain, anything else a literal. A chain is read in the situation the move
started from (§10.1).

**Where the chain has no answer, the move is absent** — not a no-op, and
not a vacated target. `(set q.at q.at.next)` at the top of a ladder simply
does not exist there, exactly as if the guard were false.

*Example. `(set docket.stage concluded)` — legal.
`(set docket.stage docket.next-stage)` — legal: a chain landing in `stage-t`.
`(set docket.investigator prosecutions)` — error: fixed.
`(vacate docket.judge)` — legal (a recusal).
`(vacate docket.stage)` — error: not vacatable.
`(set docket.stage pending)` — error: `pending` ∉ `stage-t`.
`(set docket.stage docket.judge)` — error: that chain lands in `person`.*

*Design note.* `set` is the single generator of change; richer effects
(ordered step-up, toggles, latches) are guarded `set`s, written as
library forms. `vacate` is not a `set`: `vacant` is not a member of the
target type — an empty slot is the absence of an answer.

*Design note.* Permitting a chain is what lets a value be **moved** rather
than only assigned by name, which removes the floor of one transition per
destination: a ladder is walked by one move instead of one per rung. Two
rules make it safe. **Absent, not no-op**, because a no-op would still be an
edge — a self-loop — and a situation with a self-loop would never be
reported as a dead end (§15), so a stuck model would quietly stop looking
stuck. **Absent, not vacated**, because writing `vacant` through `set` is
precisely what the note above forbids. Finiteness is untouched: a chain
writes a value that already exists in some slot, so no move can invent a
member and §12.1's space is still a product of finite domains.

### 10.4 `gap`

- **Syntax** — `(gap "MSG")`, as an effect; halts the remaining effects
  of the move.
- **Meaning** — the move fires and there is **no next situation**: the
  rules are declared silent past this point. A gap is reported (§15)
  with its message and the shortest route in; it is distinct from a
  **dead end** — a situation where no move exists at all, which the
  rules never announced.

*Example.*

```lisp
(transition emergency-without-text
  (when (is watchdog.independence captured))
  (do (gap "both oversight paths blocked: the written rules end here")))
```

*Design note.* A declared boundary is a fact about the world; an
unannounced dead end is usually a defect in the model — a forgotten
move. The two are different findings, so they are different constructs.
The alternative encoding — a special "end" state — must be excluded by
every other guard and still differs observably: an "end" state accepts
do-nothing moves; a gap has no next situation at all.

## 11. Forms

### 11.1 `form`, `&rest`, `@`

- **Syntax**
  - `(form PATTERN TEMPLATE…)`
  - nullary: `(form NAME DATUM)`, referenced as the bare atom NAME.
- **PATTERN** — a literal list headed by the form's name:
  - ALL-CAPS atoms are **blanks**;
  - at most one `&rest BLANK`, in last position, captures the remainder;
  - everything else must match literally.
- **TEMPLATE** — one or more datums; blanks are replaced by what they
  matched; `@BLANK` pastes a `&rest` capture item by item.
- **Constraints**
  - A form's name is fresh and is not a kernel word.
  - A template may mention only kernel words and *earlier-declared*
    forms.
  - A blank's name may not collide with any name in scope at the
    declaration.
- **Meaning**
  - **Expansion** rewrites outermost form-headed lists, repeatedly,
    until none remain — before parsing. The earlier-declared rule makes
    expansion terminate.
  - A form can only rename and paste: no conditionals, no repetition,
    no transformation of captures.
  - Expanded output is parsed by the ordinary grammar; an error names
    the invocation the author wrote, with the expansion shown.

*Note.* A blank is a hole in a template, not a **slot** (§8.4): it holds
a piece of source text before parsing, where a slot holds an entity's
answer to an arrow in a situation. Nothing connects them but the shape of
the word, which is why they no longer share one.

*Example — nullary.*

```lisp
(form oversight-blocked 
  (and (is watchdog.independence captured)
       (is prosecutions.independence captured)))

(transition seize (when oversight-blocked) (do (gap "…")))
```

*Example — blanks; an editorial slot.*

```lisp
(form (captured-by SUBJECT HOLDER)
  (transition (when (is SUBJECT.independence independent))
       (do (set SUBJECT.independence captured))))

(captured-by prosecutions assembly)
; expands to:
; (transition (when (is prosecutions.independence independent))
;   (do (set prosecutions.independence captured)))
; HOLDER is bound (to assembly) and unused.
```

*Example — `&rest` and paste.*

```lisp
(form (does &rest ES) (do @ES))
(does (set docket.stage concluded) (vacate docket.judge))
; expands to: (do (set docket.stage concluded) (vacate docket.judge))
```

*Example — an error, traced to its source.*

```lisp
(captured-by docket assembly)     ; a case, not a bureau
; ERROR at 1:1 — in expansion of (captured-by docket assembly):
;   (is docket.independence independent)
;   `case` has no arrow `independence`
```

*Design note.* Whole domain vocabularies — ordering comparisons,
quantifier duals, constitutional verbs — are libraries of forms;
because a form can only rename and paste, every error still points at a
line the author wrote, and the semantic core stays at twenty-six
words — one fewer than it began with, since `=` became one of these
libraries the moment §8.6 let a law hold a guard.

## 12. The meaning of a model

This section defines what a model denotes. The definition is closed:
it references nothing outside this specification.

### 12.1 Situations

- The **wiring** of a model: the rosters and the values of all `fixed`
  arrows, as given by the initial instance. Wiring never varies.
- A **situation** (state): one assignment of answers to all mutable
  slots (§8.4) over the wiring — each slot holding a member of its
  target domain, or empty where vacatable.
- The **situation space**: all situations. It is finite: the product of
  finitely many finite domains.

### 12.2 Steps

- A move is **enabled** in situation *s* iff its guard is true in *s*
  (guard truth per §10.2, chain answers per §8.5).
- Applying an enabled move's effects in order yields either:
  - a **successor situation** *s′* — an edge *s* →(move) *s′*; or
  - **no successor**, if a `gap` fires — a **gap edge** from *s*,
    carrying the message.
- Effects are atomic: only *s* and *s′* exist; no intermediate
  situation does.

### 12.3 The generated space

- **Reachable** situations: the least set containing the initial
  situation and closed under successor edges.
- The **meaning of the model** is the labelled graph of reachable
  situations, move edges, and gap edges.
- Law violation does not restrict this graph: a situation violating an
  equation is reachable if the edges reach it. (Equation *reporting* is
  §15.)

*Example. The running example's mutable slots are
`watchdog.independence` (2), `prosecutions.independence` (2),
`docket.stage` (2), `docket.judge` (2: alice or empty) — the situation
space has at most 2·2·2·2 = 16 members; the meaning is the reachable
part with its edges.*

Drawn — the move list, and a fragment of what it generates
(judge dimension omitted; `!` marks situations violating
`same-agency`):

![The move list as a quiver: four self-loops on one node](diagrams/control-quiver.svg)

![A fragment of the generated situation space, with same-agency violations double-bordered](diagrams/state-category.svg)

*(The math names: the move list is a quiver; a model assigns each edge a
partial map of the situation space — a functor; the generated graph,
with move sequences as routes, is the free category on it. A route is a
morphism; "can we get from here to there" is a question about
hom-sets.)*

### 12.4 Finiteness

Every construct denotes a finite object: enumerated types and rosters
are finite lists; chains are literal words; forms expand once,
referencing only earlier forms; `some` ranges over a roster. The
situation space is bounded by a product of finite domains;
consequently:

- generation of the meaning terminates;
- any property of the meaning can be decided by exhaustion;
- evidence for any verdict is a finite route or a finite set of
  situations.

## 13. Errors

Every error belongs to one stage and names a `line:col`:

| Stage  | Detects                                                                        |
| ------ | ------------------------------------------------------------------------------ |
| read   | malformed datums; malformed chain atoms; load cycles                           |
| expand | unknown forms; pattern mismatch; self- or forward-reference                    |
| parse  | unknown names; chain typing; domain violations; arity; role violations (§6.1) |
| static | unset fixed slots; invalid valuations; duplicate names                         |

## 14. Conformance

A conforming processor:

1. reads files and resolves `load` (§6.2);
2. expands forms to fixpoint (§11);
3. parses and checks all constraints of Part II;
4. on success, realises the meaning of §12 exactly — every reachable
   situation, edge, and gap edge; nothing more, nothing less;
5. rejects any file violating a constraint, with the prescribed stage
   and position (§13).

An implementation limit on situation count (at least 200 000) is
permitted; exceeding it is a distinct error, not a silent truncation.

---

# Part III — Standard tool interface *(normative for tools)*

The language defines what a model **is** (Part II). Questions about a
model live outside it, in the formats of this Part. A tool implementing
this Part is called an **interrogator** here; its files share the
reader and form expander of Part II and never alter a model's meaning.

## 15. Required reporting

On any successful build, an interrogator reports:

- **size** — reachable situations and edges;
- **regime** — whether any situation can return to itself: `committing`
  when none can (every situation is a prefix of a design, and adding
  vocabulary costs nothing), else `reversible` with how many lie on
  cycles;
- **gaps** — every gap edge, with message and minimal route in;
- **dead ends** — situations where no move is enabled (gap edges do not
  count as moves out — they are exits from the model, not moves within
  it). The report counts them and routes to them, each line led by the
  situation's index and ended by its cells; it does not say which are
  the endings the model is for, because it does not know what the model was
  meant to reach. That is a question, and `(inevitable F)` (§16.1) is where
  it is put;
- **laws** — for every (move, equation) pair, whether the move *can*
  break the law (guard-and-effect analysis); and every reachable
  situation violating an equation, with a minimal route.
- **provenance** — a `; writ:origin TEXT` comment on the line above a
  `transition` or `equation` datum (or above a form invocation, for every
  move it expands into) attaches TEXT to what the datum declares, and the
  interrogator echoes it in brackets wherever that move or law is named.
  A comment is nothing to the language (§5): the model means the same with
  every pragma deleted. It is how a model generated from a foreign artifact
  names the source line each step and each law came from
  ([docs/bridges.md](bridges.md)).

```
states: 12   edges: 31
gaps: 1
  emergency-without-text — "both oversight paths blocked: …" (min 2 moves)
dead ends: none
equation same-agency
  can be broken by: capture-watchdog, restore-watchdog   (acknowledge in claims)
  violated in 4 reachable situations   witness: 1. capture-watchdog → #3
```

## 16. Claims files

A `.claims` file holds questions; it may `load` libraries of question
forms.

### 16.1 Properties

- **Syntax** — `(property NAME ["DOC"] MODALITY [(show QUERY…)])` with
  MODALITY one of:

| Modality         | Holds when                                                        |
| ---------------- | ----------------------------------------------------------------- |
| `(never F)`    | no reachable situation satisfies F                                |
| `(possible F)` | some reachable situation satisfies F                              |
| `(live F)`     | from every reachable situation, an F-situation is still reachable |
| `(inevitable F [(fair MOVE…)])` | from every reachable situation, no whole run avoids F |

- F is a guard (§10.2), closed or with `some`-bound variables.
- A **run** is maximal: it continues forever, or it stops where the model
  stops — at a situation with no move, or at one whose only move is a `gap`,
  the model's own admission that its rules have run out (§10.4). A run that
  ends at a `gap` has not reached F.
- `(fair MOVE…)` — only on `inevitable` — narrows the runs the question is
  about: a run in which a named move is available again and again, for ever,
  and never taken, is not one of them. It names **moves**, because what it
  constrains is the scheduler, and the scheduler picks transitions. Naming a
  move the model does not have is **n/a**, like a formula naming a missing
  arrow. Only runs that go on for ever are affected: a run that STOPS is
  finite, nothing is available for ever in it, and so a model that can
  deadlock fails `inevitable` under every assumption there is.
- The assumption belongs to the question and not to the model, which is what
  lets one model face both: *does this terminate whatever the network does*
  and *does it terminate if a message is not refused for ever* are two
  questions about one protocol, and a model that carried the answer to the
  second could not be asked the first. An interrogator reports the assumption
  beside the verdict, so a verdict cannot be quoted without it.
- `inevitable` is strictly stronger than `live`, and the gap between them is
  one-directional: a situation has at least one run, so a situation every run
  of which reaches F is one F is reachable from. Nothing satisfies
  `inevitable` and fails `live`. What lies between the two is a world that
  can always still arrive and need never do it — the river, where the farmer
  may row back and forth for ever.
- A failing property is reported with a **shortest witness** — a route,
  printed as numbered moves, each with the index of the situation it lands
  in and the cells it changed (`SRC.ARROW: before → after`, `∅` for a
  vacant side). A `stuck at:` line leads with that same index. One numbering
  runs through the whole tool, so a witness can be followed with `writ show
  --at N` without counting.
- A failing **`inevitable`** also says how a run avoids F from the stuck
  situation: `avoids: the run stops at #N` when no move is left, or `loop:` a
  shortest cycle back to it, every situation on it outside F. Under
  `(fair …)` a single cycle could starve a fair move, so the line is `loops
  among:` the situations a fair run circles in. The prose report carries this;
  `--json` does not.
- A holding **`possible`** also carries a witness: the shortest route to a
  satisfying situation — the example the question asked for (Appendix C's
  solvable river prints its crossing). The other three hold with no single
  witness.
- A property naming structure the schema lacks is **n/a** — never a
  pass, and a finding: `check` exits 1 on it, as on a failure.
- **`(show QUERY…)`** names queries of the same file (§16.2) to answer at
  the situation the verdict singles out: the stuck situation of a failing
  `live` or `inevitable`, the violating situation of a failing `never`, the
  satisfying situation of a holding `possible`. The witness says how the
  world got there; the queries say who is affected once it has. A verdict
  that singles out no situation — a holding `never`, `live` or
  `inevitable`; an `n/a` — answers none of them. A name no query in the
  file declares is an error at the name.

*Example.*

```lisp
(property conviction-possible "the docket can conclude"
  (possible (is docket.stage concluded)))

(property accountability "the docket can always still conclude"
  (live (is docket.stage concluded)))

(property conclusion "the docket cannot stay open for ever"
  (inevitable (is docket.stage concluded)))
```

*Against the running example with a `capture-prosecutions` move added
and no restoration for it:*

```
holds  conviction-possible
  "the docket can conclude"
fails  accountability
  "the docket can always still conclude"
  stuck at: #4 (prosecutions.independence=captured docket.stage=open …)
  witness:  1. capture-prosecutions   → #4   prosecutions.independence: independent → captured
```

*Capture is a trap: one move, and no continuation ever concludes the
case. `possible` cannot see this; `live` can, and `inevitable` fails
here too — a run that takes the capture never concludes. The two part
company where nothing is lost and nothing is settled: the river's farmer
may row back and forth for ever, so the crossing stays available from
every arrangement (`live` holds) and no run is obliged to make it
(`inevitable` fails, naming the arrangement the rowing circles in).*

### 16.2 Queries

- **Syntax** — `(query NAME (where (x TYPE)…) GUARD)`.
- **Meaning** — variables range over rosters; the answer is the set of
  satisfying bindings, at the initial situation or any addressed one.

```lisp
(query captured-bureaus
  (where (b bureau))
  (is b.independence captured))
```

```
captured-bureaus  (at state 7)
  b = watchdog
```

### 16.3 Acknowledgments — `accept`

- **Syntax** — `(accept TRANSITION EQUATION…)`.
- **Meaning** — records that the named move is known to be able to
  break the named laws.
  - can-break without `accept` → reported **unadmitted**;
  - `accept` naming a move that cannot break → reported **stale**;
  - acknowledged breakage still produces violation findings.

```lisp
(accept capture-watchdog same-agency)
(accept assign-judge same-agency)
; stale — assign-judge writes only case.judge and cannot affect same-agency
```

### 16.4 Dictionaries — `functor`, `check … via`

- **Syntax**

```lisp
(functor NAME (from SCHEMA) (to SCHEMA)
  [(over TYPE…)]
  (map X Y)…)

(check SCHEMA.PROPERTY via NAME)
```

- **Meaning** — a dictionary from one schema into another: each type
  and arrow in scope mapped to a counterpart. Three checks, all
  mechanical:
  - **totality** — nothing in scope left untranslated;
  - **shape** — an arrow's translation runs between the translations of
    its endpoints;
  - **laws** — the image of each in-scope equation holds in the target's
    instance (checked there; marked `semantic`: a statement about this
    pair of models).
- `check … via` translates a property of the target schema back through
  the dictionary and evaluates it against this model.
  (*The dictionary is a functor — the same "consistent assignment"
  pattern as §9.1.*)

*Example. A later commit adds `(arrow reassigns (to case))` to `bureau`:*

```
functor eu-view: TOTALITY FAILS
  in-scope arrow `reassigns` (added in this version) has no image
```

*— the new power has no reading in the target's terms; the error names
the arrow.*

## 17. Comparison, search, and export

- **`writ compare OLD NEW [--map M]`** — builds both models and reports
  each equation and property **preserved / lost / gained** across the
  pair. An equation declared alike in both is still **lost** when no
  reachable situation of OLD breaks it and one of NEW's does, with NEW's
  route to the violation. Where schemas differ, M contains bare `(map X Y)` datums;
  identity is assumed where names coincide; the pair is given by the
  invocation (old → new).

```
equations:   same-agency          preserved
properties:  conviction-possible  preserved
             accountability       LOST      witness: 1. capture-prosecutions
```

- **`writ control MODEL`** — emits the move list as data (an instance of
  the standard library's `quiver` schema), so dynamics can be queried
  and mapped with the same machinery; a dictionary between two models'
  move lists is a simulation map.
- **`writ schema MODEL`** — emits the model's **schema** as data (an
  instance of the standard library's `olog` schema), the sibling of
  `writ control` one level up: where that makes a model's dynamics
  ordinary data, this makes its map ordinary data. Types become `ob`,
  arrows become `hom` with `dom`/`cod`, laws appear as `eqn` entities
  **by name**.

  A law's *body* is not encoded, and deliberately: since §8.6 it holds a
  guard rather than a pair of chains, and the two §16.4 dictionary checks
  this export exists to collapse — totality, and shape, which is the
  naturality square for `dom` and `cod` — read only the endpoints. The
  third, equation preservation, is `semantic` and no structural encoding
  would make it otherwise. Arrow names are scoped to their dom (§7), so a
  `hom` entity takes a name the emitter makes unique.

- **Fiber reporting** — a model gating its moves on a mode arrow can be
  interrogated per mode value:

```
live accountability:
  fiber regime=normal      holds
  fiber regime=emergency   FAILS   witness: …
```

- **`writ solve --morphism SMALL LARGE`** — searches for structure-
  preserving maps of SMALL's initial instance into LARGE's: one component
  per type, commuting with every arrow. Over finite rosters the search is
  complete — it reports every such map, or that provably none exists.
  This is the *morphism search* answering "does this configuration occur,
  structure preserved, inside that one?"
- **`writ check MODEL --symmetries`** — the same search from a model's
  initial instance to itself, reporting the structure-preserving
  automorphisms. Interchangeable entities are found this way, and the
  situation space may then be enumerated modulo them.
- **`writ check MODEL --universal TYPE`** — TYPE must be a junction type
  (§8.3) carrying an equation. Reports whether its roster is
  **exhaustive**: whether every tuple of the legs' rosters satisfying the
  equation is actually present as a member. The equation alone gives
  soundness — every rostered member satisfies it; this check gives
  completeness. A missing tuple is named.

```
writ check oversight.writ --universal joint-delegation
NOT UNIVERSAL: satisfying pair (mp-7, senator-3) has no element
```

- **`writ migrate --along F MODEL`** — re-expresses the instance of F's
  *target* schema in the terms of F's *source* schema, so a reference
  framework's configuration can be interrogated in a model's own
  vocabulary. F is a dictionary (§16.4). The direction reverses: a
  dictionary from S into T migrates instances from T back to S.

*(The categorical reading of all four — morphism search as natural
transformation, universality as a limit, migration as the pullback
functor Δ — is Appendix I.)*

`writ solve` has further modes — `--functor`, searching for maps between
*schemas*, and `--simulation`, searching between two models' control
quivers — specified by the relational extension, not here. They exit by
the same per-flag rule (§18).

## 18. Command line

```bash
writ check    MODEL.writ [--claims F.claims]
writ check    MODEL.writ --universal TYPE
writ check    MODEL.writ --symmetries
writ query    MODEL.writ NAME [--at STATE]
writ show     MODEL.writ [--at STATE]…
writ compare  OLD.writ NEW.writ [--map M.writ]
writ compare  --git REV1 REV2 MODEL.writ [--map M.writ]
writ control  MODEL.writ
writ schema   MODEL.writ
writ solve    --morphism SMALL.writ LARGE.writ
writ migrate  --along F.writ MODEL.writ
```

Exit status: `0` — clean · `1` — a finding (failed or n/a property;
violated, unadmitted, or stale law result; lost-in-compare; non-universal
roster)
· `2` — unreadable input.

**A search that finds nothing is a finding only where the absence is the
bad news.** The searches ask different questions, so they exit
differently, and each mode states which it is:

| Search                    | Asks                                                  | Nothing found |
| ------------------------- | ----------------------------------------------------- | ------------- |
| `writ solve --morphism`    | does this configuration occur inside that one?        | `0` — an answer |
| `writ solve --functor`     | has this structure any compliant reading in the target's terms? | `1` — with the obstruction |
| `writ solve --simulation`  | does every move of A have a counterpart in B?         | `1` — with the obstruction |
| `writ check --symmetries`  | which entities are interchangeable?                   | `0` — an answer |

A model that embeds nowhere, and one with no interchangeable entities,
are both ordinary negative answers. A structure with no reading in a
reference framework is the finding the interrogator exists to surface
(§16.4). The `--functor` and `--simulation` modes are specified by the
relational extension.

---

# Appendix A — Collected grammar

A convenience collection; the authoritative grammar is the **Syntax**
block of each construct in Part II.

Notation: `CAPS` are placeholders; `…` repeats the preceding item;
`[x]` is optional; everything else is literal.

```
file        ::= datum…
library     ::= (load-d | schema-d | instance-d | form-d)…
model       ::= library-datums… use-d initial-d transition-d…

load-d      ::= (load "FILE")
use-d       ::= (use SCHEMA)
initial-d   ::= (initial INSTANCE)

schema-d    ::= (schema NAME (type-d | equation-d)…)
type-d      ::= (type NAME)
              | (type NAME (VALUE…))
              | (type NAME arrow-d…)
arrow-d     ::= (arrow NAME (to TYPE) flag…)              ; owned by the enclosing type
flag        ::= fixed | vacatable
equation-d  ::= (equation NAME guard)                      ; §8.6, one free root

instance-d  ::= (instance NAME SCHEMA clause…)
clause      ::= (TYPE ENTITY… slot…)                      ; entities are atoms, slots lists
slot        ::= (ARROW value)                            ; §8.4; needs exactly one entity
value       ::= VALUE | ENTITY | vacant
rhs         ::= CHAIN | VALUE | ENTITY               ; CHAIN iff it has a dot

transition-d::= (transition [NAME] (when guard) (do effect…))
guard       ::= (and guard…) | (or guard…) | (not guard)
              | (is CHAIN rhs) | (defined CHAIN)
              | (some (VAR TYPE) guard)
              | NAME                                      ; nullary form
effect      ::= (set CHAIN rhs) | (vacate CHAIN) | (gap "MSG")

form-d      ::= (form PATTERN TEMPLATE…)
              | (form NAME DATUM)
PATTERN     ::= (NAME pat-item…)
pat-item    ::= BLANK | &rest BLANK | literal-datum       ; §11.1; a blank is not a slot
TEMPLATE    ::= datum with BLANK substitution and @BLANK splice

CHAIN       ::= ATOM.ATOM[.ATOM…]                         ; lexical (§5.2)
```

# Appendix B — Keyword index

| Word          | Section | Word                   | Section |
| ------------- | ------- | ---------------------- | ------- |
| `load`      | §6.2   | `transition`         | §10.1  |
| `use`       | §9.4   | `when`               | §10.1  |
| `initial`   | §9.4   | `do`                 | §10.1  |
| `schema`    | §8.1   | `set`                | §10.3  |
| `type`      | §8.2   | `vacate`             | §10.3  |
| `arrow`     | §8.3   | `gap`                | §10.4  |
| `to`        | §8.3   | `and` `or` `not` | §10.2  |
| `fixed`     | §8.3   | `is`                 | §10.2  |
| `vacatable` | §8.3   | `defined`            | §10.2  |
| `equation`  | §8.6   | `some`               | §10.2  |
| `instance`  | §9.1   | `form`               | §11.1  |
| `vacant`    | §9.3   | `&rest`              | §11.1  |

Twenty-six words, and the count has only ever gone down. `=` was the
twenty-eighth until §8.6 let a law hold a guard, which made equality
expressible as a standard-library form. `of` was the twenty-seventh until
the instance header became positional and the schema-top arrow form — which
nothing used, and which could reach no type its owner's schema did not
already hold — was deleted. The Part III vocabulary — `property`, `never`,
`possible`, `live`, `query`, `where`, `accept`, `check`, `via`,
`functor`, `from`, `over`, `map` — belongs to tool file formats, not to
the language. Ordering, quantifier duals, relations, and domain words
belong to libraries; dates, citations, versions, and history belong to
version control.

# Appendix C — The river

*The Prologue's river crossing.*

```lisp
(schema river
  (type bank (left right))
  (type traveler
    (arrow at (to bank)))
  (type cargo
    (arrow at (to bank) vacatable)))     ; eaten: nowhere — Wish 2

(instance start river
  (traveler farmer (at left))
  (cargo wolf (at left))
  (cargo goat (at left))
  (cargo cabbage (at left)))

(use river)
(initial start)

; SAFE: no predator is stranded with its prey — no danger pair shares a bank the
; farmer has left. Appetite is not a move the farmer may decline, so he may act
; only from a safe arrangement; strand prey and he is frozen, leaving the eat as
; the only move. (Without this guard `(possible solvable)` "solves" the puzzle by
; a shorter path that merely never *chooses* to let anything be eaten.)
(form safe 
  (not (or (and (is wolf.at left)  (is goat.at left)     (is farmer.at right))
           (and (is wolf.at right) (is goat.at right)    (is farmer.at left))
           (and (is goat.at left)  (is cabbage.at left)  (is farmer.at right))
           (and (is goat.at right) (is cabbage.at right) (is farmer.at left)))))

; compound moves, named once — Wish 11
(form (row FROM TO)
  (transition (when (and safe (is farmer.at FROM))) (do (set farmer.at TO))))

(form (ferry C FROM TO)
  (transition
       (when (and safe (is farmer.at FROM) (is C.at FROM)))
       (do (set farmer.at TO) (set C.at TO))))

(row left right)            (row right left)
(ferry wolf left right)     (ferry wolf right left)
(ferry goat left right)     (ferry goat right left)
(ferry cabbage left right)  (ferry cabbage right left)

; nature's move: on a bank the farmer has left, appetite acts — and from an
; unsafe arrangement it is the ONLY enabled move, so it fires.
(form (eats P Q BANK OTHER)
  (transition
       (when (and (is P.at BANK) (is Q.at BANK) (is farmer.at OTHER)))
       (do (vacate Q.at))))              ; the eaten piece is gone

(eats wolf goat left right)     (eats wolf goat right left)
(eats goat cabbage left right)  (eats goat cabbage right left)
```

*The questions, kept apart from the puzzle (Wish 12) — `river.claims`:*

```lisp
(property solvable
  "everything can reach the right bank intact"
  (possible (and (is farmer.at right) (is wolf.at right)
                 (is goat.at right)   (is cabbage.at right))))

(property no-blunders
  "from every reachable arrangement, the crossing can still succeed"
  (live (and (is farmer.at right) (is wolf.at right)
             (is goat.at right)   (is cabbage.at right))))
```

*The report:*

```
holds  solvable
  witness:
  1. ferry goat left→right      5. ferry cabbage left→right
  2. row right→left             6. row right→left
  3. ferry wolf left→right      7. ferry goat left→right
  4. ferry goat right→left

fails  no-blunders
  stuck at: (farmer.at=right wolf.at=left goat.at=left cabbage.at=left)
  witness:
  1. row left→right             ; the farmer crosses alone, stranding all three —
                                ;   frozen now, appetite is the only move left
```

*Design note.* Appetite is **forced**, not optional: the `safe` guard lets the
farmer act only from an arrangement where no predator is stranded with its prey,
so a careless crossing freezes him and the eat fires. This is what makes
`solvable`'s witness a real, safe crossing — bringing the goat *back* on move 4 —
rather than a shorter route that reaches the far bank only by never *choosing* to
let anything be eaten; and it is why `no-blunders` fails one move in, the instant
prey is stranded. Modelling nature as an ordinary move that the search may
decline is the trap the guard closes.

*Variants are commits (Wish 10): add a two-passenger `ferry2` form;
`writ compare --git HEAD~1 HEAD river.writ` reports whether `no-blunders`
was gained.*

# Appendix D — The island

*The Prologue's knights and knaves. The kind of a native is a
**vacatable** slot (Wish 2).*

```lisp
(schema island
  (type kind-t  (knight knave))
  (type claim-t (said-knight said-knave))
  (type native
    (arrow claims (to claim-t) fixed)      ; the recorded utterance
    (arrow kind   (to kind-t) vacatable))) ; unclassified until read

(instance census island
  (native abe (claims said-knight)
              (kind vacant))
  (native bea (claims said-knight)
              (kind vacant))
  (native cal (claims said-knave)
              (kind vacant)))

(use island)
(initial census)

; the island's law, applied as moves:
; "I am a knight" is consistent with either kind — two readings, two moves
(form (read-knight-sayer N)
  (transition
       (when (and (is N.claims said-knight) (not (defined N.kind))))
       (do (set N.kind knight)))
     (transition
       (when (and (is N.claims said-knight) (not (defined N.kind))))
       (do (set N.kind knave))))

; "I am a knave" is consistent with neither — the rules are silent
(form (read-knave-sayer N)
  (transition
       (when (and (is N.claims said-knave) (not (defined N.kind))))
       (do (gap "no consistent kind exists for this speaker: the island's rules are silent"))))

(read-knight-sayer abe)
(read-knight-sayer bea)
(read-knave-sayer cal)
```

*`island.claims`:*

```lisp
(property census-completable
  "every native can be assigned a kind"
  (possible (and (defined abe.kind) (defined bea.kind) (defined cal.kind))))

(query possible-knights
  (where (n native))
  (is n.kind knight))
```

*The report:*

```
states: 9   edges: 12
gaps: 1
  read-knave-sayer cal — "no consistent kind exists for this speaker:
  the island's rules are silent" (min 1 move)                 ; Wish 9
dead ends: none

fails  census-completable
  ; cal.kind can never be defined: the only move that reads cal
  ; is a declared hole

possible-knights  (at state 5)
  n = abe                                                      ; Wish 6
  n = bea
```

# Appendix E — Why seven ideas, no more, no fewer

*Seven is the size of an independent set: drop any one idea, and a
coherent language remains that satisfies the other six — a language
that exists. Each idea is therefore a genuine decision, witnessed by
the neighbour you get without it:*

| Dropped idea                                   | The language you get instead                                                                                                                            |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1 — the absent is representable               | sentinel members and explicit "end" states — most UML and state-chart practice; `null` everywhere                                                     |
| 2 — law is an observable                      | laws that prune: an Alloy `fact` deletes violating worlds — "which move breaks the law" can no longer be asked, the broken world is gone              |
| 3 — a small text denotes a fully known object | unbounded domains, bounded checking or sampling — TLA+ over infinite state, property-based testing; "no counterexample found" in place of "impossible" |
| 4 — definition apart from interrogation       | assertions inline in the model — TLA+ theorems, Alloy `check` blocks beside the spec                                                                  |
| 5 — two times, two systems                    | in-language version blocks — model files carrying their own history and dates                                                                          |
| 6 — rules, not actors                         | actor-annotated moves — process calculi; multi-agent frameworks with `by`-clauses                                                                     |
| 7 — vocabulary grows, meaning does not        | computing macros — Lisp: expressive, and errors stop pointing at lines the author wrote                                                                |

*Two witnesses separate ideas that look mergeable. TLA+ satisfies
idea 2 — invariants are checked, not assumed — while violating idea 4:
theorems live in the spec file. So "the model is inviolate" is two
decisions, not one. A language with in-file version blocks satisfies
idea 3 while violating idea 5 — so "time is derived" and "authorship
time belongs to version control" are separable too.*

*The count is pinned from both sides. Not fewer: each idea has a
nearby-language witness, so none is derivable from the others —
removing one does not shorten the list, it changes the language into
one of the seven neighbours above. Not more: the grant-tags of §1
cover all twelve wishes, so an eighth idea would either grant nothing
or grant something no puzzle asked for.*

# Appendix F — The wish list, answered

*Each wish of the Prologue, and the construct that answers it:*

| Wish                                                      | In the language                             | Where               |
| --------------------------------------------------------- | ------------------------------------------- | ------------------- |
| 1 — kinds of pieces, and what each points at             | `schema`, `type`, `arrow`             | §8                 |
| 2 — one starting arrangement; "nothing" stated as itself | `instance`; `vacant`, `vacatable`     | §9, §8.3          |
| 3 — moves as a condition and a change                    | `transition`, `when`, `do`            | §10                |
| 4 — every sequence tried; "impossible" is proved         | the meaning of a model                      | §12                |
| 5 — every verdict shows its route                        | witnesses                                   | §13–16            |
| 6 — list answers: which cases satisfy this               | queries                                     | §16.2              |
| 7 — laws declared; violations flagged and traced         | `equation`; violation reports; `accept` | §8.6, §15, §16.3 |
| 8 — points of no return detected                         | `live`                                    | §16.1              |
| 9 — silent rules marked as holes                         | `gap`                                     | §10.4              |
| 10 — variants compared: gained and lost                  | git; `writ compare`                         | §6.3, §17         |
| 11 — compound moves named, tool unchanged                | `form`                                    | §11                |
| 12 — questions kept apart from the puzzles               | claims files                                | §16                |

# Appendix G — Problems tractable with ***Writ***

*A problem fits when its world has finitely many kinds of pieces, its
rules read as "only if … then this changes", its laws read as "these two
routes must agree", and its questions are reachability, liveness, lists,
or silence. Out of scope: quantities, probabilities, continuous time, and
unbounded populations — unless honestly reduced to small named scales.*

Every domain below asks the same six shapes of question — trap, law
violation, vacancy, silence, comparison, embedding — of different
furniture; §3 works three of them through to their mechanisms.

**Constitutional design.** Organs, powers, and the laws between them.

- Can lawful moves alone permanently disable the anti-corruption pipeline?
- Which single appointment creates a veto pair that blocks every remaining path?
- Once emergency powers are invoked, can normal order always still be restored?
- Which powers can violate the separation law, and is every one acknowledged?
- Does the proposed amendment preserve the impeachment path, or quietly close it?
- Is there a sequence of vacancies after which no organ can convene the appointments that would fill them?
- Does the architecture have any reading in the accession framework's terms — and if not, which power broke it?

**Legislative procedure.** A bill against the standing orders.

- Can a bill be enacted while skipping committee review — and which standing orders does that route break?
- Is enactment always still reachable after a veto, at every support level the model names?
- Which motion sequences leave the chamber with no move enabled?
- Which parliamentary situations have no covering rule at all?
- Did the rules reform lose the minority's ability to force a recorded vote?
- Does each chamber's procedure translate honestly into the union's joint procedure?

**Regulated case-work** (KYC, claims, dockets). Cases, reviewers, units of record.

- Can a case reach a state that is neither settleable nor closable — alive forever?
- Which reassignment moves can break the approver-belongs-to-unit law?
- With the reviewer slot vacant, can every open case still complete?
- Which cases violate separation of duty now, and by what route did each get there?
- Which case configurations hit the escalation hole where the automated process ends?
- Did the new triage step lose the guarantee that every complaint reaches a decision?

**Access and privilege.** Grants, revocations, delegation chains.

- Is there a grant sequence after which some privilege can never be revoked?
- Which grant or delegate moves can break the every-admin-traces-to-root law?
- Can an account reach admin capability without ever holding the auditor-visible role?
- With the security root vacated, is recovery of control still possible?
- Does the production configuration embed, structure preserved, in the approved reference model?
- Which accounts hold conflicting duties now, and through which grants?

**Safety interlocks and operating procedures.** Machine states and lockout rules.

- Can the door be open while the beam is on — and by which move sequence?
- Is safe shutdown always still available from every reachable state?
- Which maintenance moves can break the lockout law, and are they acknowledged?
- Are there machine states with no enabled move and no declared hole — silence nobody wrote?
- Did the retrofit lose the guarantee that venting is reachable from every fault state?

**Clinical and trial protocols.** Subjects through screening, arms, completion, withdrawal.

- Can a subject be randomized twice under any sequence of protocol moves?
- After a withdrawal — the subject gone, as itself — can the cohort still reach completion?
- Which transfers between arms can break the eligibility law?
- Is completion always still reachable after each deviation the protocol names?
- Which subject states does the protocol text not cover?
- Does the site's local procedure translate honestly into the sponsor's protocol?

**Succession and titles.** Offices, heirs, regencies; vacancy is native.

- Can the title become permanently vacant under the written succession law?
- Which sequence of deaths and renunciations leaves no lawful successor — and how short is the shortest?
- Once declared, can a regency always still be ended?
- Which acts of the council can break the primogeniture law?
- Is there a reachable state with two lawful claimants at once?
- Does the cadet branch's rule embed in the main line's?

**Incident-response runbooks.** Alert states, containment moves, communication gates.

- From every reachable incident state, is recovery still reachable?
- Can containment be entered so that forensics becomes unreachable afterwards?
- Which steps can break the notify-before-disclose law?
- Which incident states hit the runbook's declared end — and which hit silence nobody declared?
- Did the revision lose the ability to roll back after failover?

**Game and puzzle design.** Boards, pieces, moves, endings.

- Is the puzzle solvable — and what is the shortest solution?
- Does a first-move blunder exist that makes winning unreachable?
- Is every dead end a designed ending rather than an accident?
- Does the two-player variant preserve solvability?
- Which piece configurations violate the game's own placement law?
- Does the tutorial level embed in the full game, moves preserved?

# Appendix H — Design notes: neighbouring languages

The niche is partially occupied. The nearest neighbours, and where each
parts ways with the Prologue's wish list and the ideas of §1:

| Neighbour                            | Covers                                                                                                                                             | Parts ways                                                                                                                                                     |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Alloy 6 (with temporal operators)    | signatures/relations ≈ schema; `lone` ≈ `vacatable`; exhaustive instances and traces at exact scopes; `var` fields as state                        | a `fact` prunes — the axiom semantics idea 2 rejects; linear-time operators cannot state `live`; claims live in the model file; no `gap`/dead-end distinction |
| Event-B + ProB                       | guarded events ≈ `when`/`do`; partial functions native; invariants checked, not assumed; ProB speaks CTL, so `live` is expressible; refinement ≈ a disciplined `compare` | heavyweight tooling; a set-theoretic surface domain experts cannot read; claims in-machine; refinement is proof-ordered, not diff-shaped                       |
| TLA+ / TLC                           | actions are exactly a condition and a change; exhaustive at finite configuration; invariants checked                                                | linear-time only — `live` (AG EF) not expressible in the checker; no partiality (sentinels); theorems live in the spec file                                    |
| NuSMV, mCRL2                         | CTL / mu-calculus — `live` native; state space exported as an artifact; simulation and bisimulation checks                                         | no ontology layer: flat variables or process algebra; no partiality; no surface a lawyer reads                                                                 |
| Answer-set programming (clingo)      | list answers native; weak constraints ≈ law as observable; absence representable                                                                   | everything encodable, nothing given: no schema or translation story, no route witnesses                                                                        |
| Catlab.jl / ACSets                   | the mathematical lineage itself: Ologs, instances, functors, migrations; rewriting as dynamics                                                      | a library, not a notation; total functors; no claims layer, no witness discipline                                                                              |

Two things fall out. **Branching time is the sharpest divide.** `live` —
"from every reachable situation the goal remains reachable" — is a
branching-time property; the mainstream temporal tools are linear-time,
and the tools that do speak branching time have no ontology surface. The
trap-detector wish sits in that gap. **Five things appear in no
neighbour, in any combination:** the `accept` ledger of owned
law-breakage; declared silence distinguished from an unannounced dead
end; claims as separate files reusable across models; version control as
the version axis, with preserved / lost / gained reports; and a
vocabulary layer that cannot compute, so every error points at an
authored line.

**Build versus adopt.** The closest adoption path is Alloy 6 under
discipline: a style rule of "no facts — laws are checked predicates
only", a reified step relation whose transitive closure approximates
`live` within bounds, and a thin wrapper turning git pairs into
`compare` reports. That reaches most of wishes 1–8 and 10, partially.
Not recoverable there: `gap`, a template layer whose errors point at
authored lines, and a path-equation surface a domain expert can read.
The alternative is Event-B with ProB — the one neighbour with both
partiality and branching time — at the cost of every reader who is not a
formal-methods practitioner. Weighing those two costs against a new
small language is the build-versus-adopt decision; this specification is
the build branch.

# Appendix I — ***Writ*** as a category-theory workbench

*How each classical categorical concept — category, functor, natural
transformation, limit, pullback, colimit, adjunction — is expressed in
Writ. The thesis in one sentence:*

> **Writ never spells these concepts as keywords. Each one is either the
> *semantics* of an existing construct, a *pattern* written with existing
> words, or a *verb* of the interrogator — and knowing which is which is
> knowing the design.**

All examples use the running example of §4.

**Where each concept lives:**

| Concept                | Home                                       | Spelled as                                            |
| ---------------------- | ------------------------------------------ | ----------------------------------------------------- |
| Category               | language (semantics)                       | `schema`; the derived state category                  |
| Functor                | language (semantics) ×2, interrogator ×3   | `instance`, `transition`; `functor` / `compare` / `solve` |
| Natural transformation | interrogator                               | `writ solve --morphism`                                |
| Limit / Pullback       | language (pattern) + interrogator          | span + `equation`; `writ check --universal`            |
| Colimit / Pushout      | language (semantics of `load`)             | idempotent `load`                                     |
| Adjunction             | theory + interrogator                      | `writ migrate --along` (Δ of Δ ⊣ Σ ⊣ Π)                |

## I.1 Categories

***Writ*** contains **three** categories per model — two presented, one derived.

**The world category** is what `schema` declares (§8): objects are types,
morphisms are arrows and their composites (paths), and equations impose
the relations. This is precisely a finitely presented category — an Olog:

![The schema as an Olog: a finitely presented category](diagrams/schema-olog.svg)

**The control quiver** is the second presented structure: one edge per
`transition` (§10). It is deliberately just a quiver (a graph, no
equations) — the free category on it is generated, not written.

**The derived state category** is what the interrogator computes: objects
are reachable situations, morphisms are move sequences, composition is
concatenation, identities are "do nothing". It is the free category on
the reachable transition graph (§12.3). Nobody writes it; everybody
interrogates it — every modality is a hom-set question about it, and
every witness is one of its morphisms.

![The state category: reachable situations and the moves between them, with same-agency violations double-bordered](diagrams/state-category.svg)

## I.2 Functors

***Writ*** contains **five** functors, in three homes. None is a kernel keyword.

**Functor 1 — the instance.** `instance` *is* a functor from the world
category to Par(FinSet) (§9.1): open types go to rosters, enumerated
types to their declared sets, arrows to (partial) functions.
Functoriality is what the build checks when it validates every cell
against dom and cod:

![The instance as a functor from the world category into Par(FinSet)](diagrams/instance-functor.svg)

**Functor 2 — the dynamics.** The set of `transition` datums *is* a
functor from the control quiver to partial endo-maps of the instance
space: each edge is sent to the map whose domain of definition is the
`when` and whose action is the `do`. A transition datum is the
tabulation of this functor at one edge:

![The dynamics functor sending a quiver edge to a partial endo-map of the instance space](diagrams/dynamics-functor.svg)

(Note the partiality drawn: the map is undefined at the situations
already captured — no arrow leaves them.)

**Functors 3–5 — the interrogator's.** Between *schemas*, functors are
declared in claims files (§16.4) and used three ways: **transport** (pull
a reference schema's properties back along the map), **compare** (a map
file of bare `(map X Y)` datums relating two versions' schemas, §17),
and **solve** (search for the maps rather than write them, §17):

```lisp
(functor eu-view (from oversight) (to eu-accession)
  (over bureau case)
  (map bureau watchdog-body)
  (map independence autonomy))

(check eu-accession.accountability via eu-view)
```

![A schema map from oversight to eu-accession](diagrams/schema-map.svg)

What the tool checks is exactly functoriality made finite: totality over
the scope, dom/cod preservation, and equation preservation (semantic —
evaluated against the target's instance). A failed totality check is the
early-warning system: a new arrow with no image *names the power that has
no compliant reading in the target's terms*.

## I.3 Natural transformations

Between two instances X, Y of one schema — two functors to Par(FinSet) —
a natural transformation is an **instance homomorphism**: one component
map per type, commuting with every arrow. The naturality square,
concretely:

![The naturality square for a natural transformation between instances](diagrams/naturality-square.svg)

Both routes from "docket in X" to the bottom-right must agree: mapping
the case and then taking its investigator equals taking the investigator
and then mapping the bureau. That *is* naturality, and over finite
rosters it is a finite check — so the interrogator searches for such maps
completely (§17):

```bash
writ solve  --morphism small.writ large.writ   # embeddings, all of them or provably none
writ check  model.writ --symmetries           # natural automorphisms → enumerate modulo symmetry
```

Three uses, one mechanism: **embedding** (does this configuration occur,
structure preserved, inside that one?), **symmetry reduction** (a natural
automorphism of the initial instance — two interchangeable bureaus —
induces a symmetry of the whole state category; enumerate the quotient),
and **translations between readings** (a natural transformation between
two functors to a common target relates two compliance interpretations
systematically).

## I.4 Limits and pullbacks

The kernel deliberately has no `pullback` keyword — because the *shape*
is already writable, and only the *universal property* needs a tool.

**Declaring the shape** is a span plus an equation. "A joint delegation
is an MP and a senator from the same region":

```lisp
(type joint-delegation
  (arrow p1 (to mp) fixed)
  (arrow p2 (to senator) fixed))
(equation same-region
  (= joint-delegation.p1.region joint-delegation.p2.region))
```

![A relation as a span: joint-delegation with two fixed legs](diagrams/span-joint-delegation.svg)

The equation gives **soundness**: every rostered delegation really is
same-region. What no declaration can give is **completeness** — that the
roster contains *all* same-region pairs. That is the universal property
of the pullback `mp ×_region senator`, and over finite rosters it is one
scan (§17):

```bash
writ check oversight.writ --universal joint-delegation
# NOT UNIVERSAL: satisfying pair (mp-7, senator-3) has no element
```

Products (span, no equation) and equalizers (one arrow pair, one
equation) follow the identical pattern: shape in the language,
universality in the tool. The split is principled, not accidental — the
shape is *ontology* (what a joint delegation is), universality is a
*claim about an instance* (this roster is exhaustive), and ***Writ*** keeps
ontology and claims in different places by design (Pivotal idea 4).

## I.5 Colimits and pushouts

One colimit is load-bearing in the kernel itself: **`load` computes the
pushout of libraries along their shared base** (§6.2). Loading is
idempotent per file — each file's datums enter the universe once, however
many load paths reach it — which is exactly gluing along the shared part
rather than a coproduct that would explode every diamond into
redeclaration errors:

![The load diamond: two load paths reach stdlib.writ, its datums enter once](diagrams/load-diamond.svg)

Two libraries with *no* shared base glue along the empty library — the
pushout degenerates to the coproduct, which is why loading two unrelated
libraries is also just correct. The general lesson repeats the thesis:
the colimit is not a keyword; it is the *semantics of an existing word*,
and getting it wrong (textual inclusion) was a bug the categorical
reading diagnosed.

Colimits of *instances* (two configurations glued along a shared part)
are writable by hand — rosters and valuations union, shared entities
listed once — and deliberately have no dedicated verb: the finite case is
plain bookkeeping.

## I.6 Adjunctions

Adjunctions in ***Writ*** are **theory that guarantees the verbs compose** —
never syntax. Two of them are present.

**Data migration: Δ ⊣ Σ ⊣ Π.** A schema functor F : S → T induces, on
instances, the *pullback migration* Δ_F going the other way —
re-expressing a T-instance in S's terms. That is `writ migrate --along F`
(§17), used to import a reference framework's configuration into a
model's own vocabulary for side-by-side interrogation:

![Migration: a schema map F upstairs induces a functor on instances downstairs](diagrams/migration-functor.svg)

Note the reversal of direction between the two rows — the signature of a
contravariant induced map, and the thing the adjunction organizes: Δ_F
has a left adjoint Σ_F (freely add what's missing) and a right adjoint
Π_F (demand unique matches), and the adjunction laws are what guarantee
the three compose coherently when Σ and Π arrive as verbs. The adjunction
is never declared; it is the *correctness argument* for the tooling.

**Free ⊣ forgetful.** The second adjunction is already silently at work:
the derived state category is the **free category** on the reachable
transition graph — the left adjoint of the forgetful functor from
categories to graphs, applied by the interrogator every time it
enumerates. "Time is the free category on what the moves generate" is
this adjunction, stated as semantics.

# Appendix J — Categorical cheat-sheet

| Concept                      | ***Writ*** expression                                   | Checked / computed by                               |
| ---------------------------- | ------------------------------------------------ | --------------------------------------------------- |
| Category (presented)         | `schema` — types, arrows, equations              | build: dom/cod chains, path typing                  |
| Category (derived)           | state category — free on the reachable graph     | interrogator: enumeration                           |
| Functor (instance)           | `instance` : Schema → Par(FinSet)                | build: cells vs dom/cod, totality of fixed          |
| Functor (dynamics)           | `transition` datums : quiver → partial endo-maps | build: guard/effect validation                      |
| Functor (schemas)            | `functor` in claims; map files; solved           | interrogator: totality, dom/cod, semantic equations |
| Natural transformation       | instance homomorphism                            | `writ solve --morphism`, `--symmetries`              |
| Pullback / limit             | span + `equation` (the shape)                    | `writ check --universal` (the universality)          |
| Pushout / colimit            | idempotent `load` along shared base              | build: the gluing itself                            |
| Adjunction Δ ⊣ Σ ⊣ Π         | `writ migrate --along` (Δ today)                  | interrogator; adjunction = correctness argument     |
| Adjunction free ⊣ forgetful  | the state category's very existence              | interrogator: enumeration                           |

Reading the table columnwise is reading the design: the *language* column
contains only what defines a model; the *tool* column contains every
question and every search; and no row needed a new kernel word — the
twenty-six are enough.
