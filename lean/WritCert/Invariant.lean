/-
Copyright (C) 2026 Alex Kunich
SPDX-License-Identifier: AGPL-3.0-or-later

# Invariants: a "never" without listing the situations

Past writ's state limit there is no graph to check. An *invariant* stands in
for it: a set of situations, given as a decision diagram, that holds the
initial one and that no move leaves. Every reachable situation is then in it
(`Invariant.sound`), so what holds of none of its members never happens
(`never_sound`, `law_sound`). The diagram comes from writ and is not trusted.

Guards and moves are first *lowered* to formulas over "slot c holds v"
(`lowerGuard_spec`, `lowerEffects_spec`). `chk` then walks the diagram and the
formula together. Its memo table stores a proof with each entry, so there is
nothing to trust about the table either.
-/
import WritCert.Semantics
import Std.Data.DHashMap

namespace Writ

/-! ## Formulas over slots -/

inductive Form where
  | tt
  | ff
  | atom (c : Nat) (v : Cell)
  | and (f g : Form)
  | or (f g : Form)
  | not (f : Form)
  deriving DecidableEq, Repr, Hashable, Inhabited

namespace Form

def eval (s : State) : Form → Bool
  | tt => true
  | ff => false
  | atom c v => s.getD c none == v
  | and f g => f.eval s && g.eval s
  | or f g => f.eval s || g.eval s
  | not f => !f.eval s

def mkAnd : Form → Form → Form
  | ff, _ => ff
  | _, ff => ff
  | tt, g => g
  | f, tt => f
  | f, g => .and f g

def mkOr : Form → Form → Form
  | tt, _ => tt
  | _, tt => tt
  | ff, g => g
  | f, ff => f
  | f, g => .or f g

def mkNot : Form → Form
  | tt => ff
  | ff => tt
  | f => .not f

theorem eval_mkAnd (s : State) (f g : Form) : (mkAnd f g).eval s = (f.eval s && g.eval s) := by
  unfold mkAnd; split <;> simp [eval]

theorem eval_mkOr (s : State) (f g : Form) : (mkOr f g).eval s = (f.eval s || g.eval s) := by
  unfold mkOr; split <;> simp [eval]

theorem eval_mkNot (s : State) (f : Form) : (mkNot f).eval s = !f.eval s := by
  unfold mkNot; split <;> simp [eval]

/-- The formula once slot `c` is known to hold `v`. -/
def assign (c : Nat) (v : Cell) : Form → Form
  | tt => tt
  | ff => ff
  | atom d w => if d = c then (if v = w then tt else ff) else atom d w
  | and f g => mkAnd (f.assign c v) (g.assign c v)
  | or f g => mkOr (f.assign c v) (g.assign c v)
  | not f => mkNot (f.assign c v)

theorem eval_assign {s : State} {c : Nat} {v : Cell} (h : s.getD c none = v) (f : Form) :
    (f.assign c v).eval s = f.eval s := by
  induction f with
  | tt => rfl
  | ff => rfl
  | atom d w =>
    unfold assign
    split
    · subst_vars; split <;> simp_all [eval]
    · rfl
  | and f g hf hg => simp [assign, eval_mkAnd, eval, hf, hg]
  | or f g hf hg => simp [assign, eval_mkOr, eval, hf, hg]
  | not f hf => simp [assign, eval_mkNot, eval, hf]

def any : List Form → Form
  | [] => ff
  | f :: fs => mkOr f (any fs)

theorem eval_any (s : State) (fs : List Form) : (any fs).eval s = fs.any (·.eval s) := by
  induction fs with
  | nil => rfl
  | cons f fs ih => simp [any, eval_mkOr, ih]

end Form

/-- `f` or `g`, without working out `g` when `f` settles it. -/
def Form.orElse (f : Form) (g : Unit → Form) : Form :=
  match f with
  | .tt => .tt
  | f => f.mkOr (g ())

def Form.andThen (f : Form) (g : Unit → Form) : Form :=
  match f with
  | .ff => .ff
  | f => f.mkAnd (g ())

theorem Form.eval_orElse (s : State) (f : Form) (g : Unit → Form) :
    (f.orElse g).eval s = (f.eval s || (g ()).eval s) := by
  unfold orElse; split <;> simp [eval, eval_mkOr]

theorem Form.eval_andThen (s : State) (f : Form) (g : Unit → Form) :
    (f.andThen g).eval s = (f.eval s && (g ()).eval s) := by
  unfold andThen; split <;> simp [eval, eval_mkAnd]

def Form.anyOf {α : Type} (f : α → Form) : List α → Form
  | [] => .ff
  | x :: xs => (f x).orElse fun _ => anyOf f xs

theorem Form.eval_anyOf {α : Type} (s : State) (f : α → Form) (xs : List α) :
    (anyOf f xs).eval s = xs.any fun x => (f x).eval s := by
  induction xs with
  | nil => rfl
  | cons x xs ih => simp [anyOf, eval_orElse, ih]

/-! ## Alternatives

What an expression can come to, each under a condition. -/

abbrev Alt (α : Type) := List (Form × α)

/-- At `s` the alternatives come to `a`, and to nothing else. -/
def Den {α : Type} (s : State) (xs : Alt α) (a : α) : Prop :=
  (∃ f, (f, a) ∈ xs ∧ f.eval s = true) ∧ ∀ f x, (f, x) ∈ xs → f.eval s = true → x = a

namespace Alt

def one {α : Type} (a : α) : Alt α := [(.tt, a)]

def bind {α β : Type} (xs : Alt α) (k : α → Alt β) : Alt β :=
  xs.flatMap fun (f, x) => (k x).filterMap fun (g, y) =>
    match Form.mkAnd f g with
    | .ff => none
    | h => some (h, y)

/-- "The answer satisfies `p`", as a formula. -/
def test {α : Type} (p : α → Bool) (xs : Alt α) : Form :=
  Form.any ((xs.filter fun x => p x.2).map (·.1))

variable {α β : Type} {s : State}

theorem den_one (a : α) : Den s (one a) a :=
  ⟨⟨.tt, by simp [one], rfl⟩, by simp [one]⟩

theorem mem_bind {xs : Alt α} {k : α → Alt β} {h : Form} {y : β} :
    (h, y) ∈ bind xs k ↔ ∃ f x g, (f, x) ∈ xs ∧ (g, y) ∈ k x ∧ Form.mkAnd f g = h ∧ h ≠ .ff := by
  simp only [bind, List.mem_flatMap, List.mem_filterMap, Prod.exists]
  constructor
  · rintro ⟨f, x, hx, g, y', hy, he⟩
    split at he
    · cases he
    · rename_i h' hne
      simp only [Option.some.injEq, Prod.mk.injEq] at he
      obtain ⟨rfl, rfl⟩ := he
      exact ⟨f, x, g, hx, hy, rfl, hne⟩
  · rintro ⟨f, x, g, hx, hy, rfl, hne⟩
    refine ⟨f, x, hx, g, y, hy, ?_⟩
    split
    · rename_i he; exact absurd he hne
    · rfl

theorem den_bind {xs : Alt α} {k : α → Alt β} {a : α} {b : β}
    (hx : Den s xs a) (hk : Den s (k a) b) : Den s (bind xs k) b := by
  obtain ⟨⟨f, hf, hfs⟩, hu⟩ := hx
  obtain ⟨⟨g, hg, hgs⟩, hv⟩ := hk
  constructor
  · have he : (Form.mkAnd f g).eval s = true := by simp [Form.eval_mkAnd, hfs, hgs]
    refine ⟨Form.mkAnd f g, mem_bind.mpr ⟨f, a, g, hf, hg, rfl, ?_⟩, he⟩
    intro h; rw [h] at he; cases he
  · intro h y hm he
    obtain ⟨f', x, g', hx', hy', rfl, _⟩ := mem_bind.mp hm
    simp only [Form.eval_mkAnd, Bool.and_eq_true] at he
    cases hu f' x hx' he.1
    exact hv g' y hy' he.2

theorem eval_test {xs : Alt α} {a : α} (h : Den s xs a) (p : α → Bool) :
    (test p xs).eval s = p a := by
  obtain ⟨⟨f, hf, hfs⟩, hu⟩ := h
  rw [test, Form.eval_any, Bool.eq_iff_iff]
  simp only [List.any_eq_true, List.mem_map, List.mem_filter, Prod.exists]
  constructor
  · rintro ⟨_, ⟨g, x, ⟨hm, hp⟩, rfl⟩, he⟩
    exact hu g x hm he ▸ hp
  · intro hp
    exact ⟨f, ⟨f, a, ⟨hf, hp⟩, rfl⟩, hfs⟩

end Alt

/-! ## The diagram -/

/-- One slot of the diagram. `rows[i][k]` is where node `i` goes on the `k`-th
value: a node of the next level, or nowhere. -/
structure Level where
  cell : Nat
  vals : List Cell
  rows : Array (Array (Option Nat))
  deriving Repr, Inhabited

def Level.next (l : Level) (i : Option Nat) (v : Cell) : Option Nat :=
  match i, l.vals.idxOf? v with
  | some i, some k => (l.rows.getD i #[]).getD k none
  | _, _ => none

/-- Is the situation in the set that node `i` stands for? -/
def acc : List Level → Option Nat → State → Bool
  | _, none, _ => false
  | [], some _, _ => true
  | l :: ls, some i, s => acc ls (l.next (some i) (s.getD l.cell none)) s

theorem acc_none (ls : List Level) (s : State) : acc ls none s = false := by
  cases ls <;> rfl

def domOf (ls : List Level) (c : Nat) : List Cell :=
  match ls.find? (·.cell == c) with
  | some l => l.vals
  | none => []

theorem acc_vals {s : State} : ∀ {ls : List Level} {i : Option Nat}, acc ls i s = true →
    ∀ l ∈ ls, s.getD l.cell none ∈ l.vals
  | [], _, _, _, h => by cases h
  | l :: ls, none, h, _, _ => by simp [acc] at h
  | l :: ls, some i, h, l', hl => by
    simp only [acc] at h
    rcases List.mem_cons.mp hl with rfl | hl
    · refine Classical.byContradiction fun hn => ?_
      have : l'.vals.idxOf? (s.getD l'.cell none) = none := by
        simpa [List.idxOf?_eq_none_iff] using hn
      have hn' : l'.next (some i) (s.getD l'.cell none) = none := by
        unfold Level.next; rw [this]
      rw [hn', acc_none] at h
      cases h
    · exact acc_vals h l' hl

/-- Every slot below `n` holds one of its listed values. -/
def InDom (ls : List Level) (n : Nat) (s : State) : Prop :=
  ∀ c, c < n → s.getD c none ∈ domOf ls c

def covers (ls : List Level) (n : Nat) : Bool :=
  (List.range n).all fun c => (ls.find? (·.cell == c)).isSome

theorem inDom_of_acc {ls : List Level} {n : Nat} (hc : covers ls n = true) {i : Option Nat}
    {s : State} (h : acc ls i s = true) : InDom ls n s := by
  intro c hlt
  have := (List.all_eq_true.mp hc) c (List.mem_range.mpr hlt)
  obtain ⟨l, hl⟩ := Option.isSome_iff_exists.mp this
  have hm := acc_vals h l (List.mem_of_find?_eq_some hl)
  have hcell : l.cell = c := by simpa using List.find?_some hl
  rw [domOf, hl]
  rw [hcell] at hm
  exact hm

/-! ## Lowering -/

theorem indexOf_lt {k : Name × Name} : ∀ {l : List (Name × Name)} {i j : Nat},
    indexOf k l i = some j → j < i + l.length
  | [], _, _, h => by simp [indexOf] at h
  | x :: xs, i, j, h => by
    unfold indexOf at h
    split at h
    · cases h; simp
    · have := indexOf_lt h; simp; omega

section
variable (M : Model) (ls : List Level)

def cellAlt (a src : Name) : Alt Cell :=
  match indexOf (a, src) M.layout 0 with
  | some i => (domOf ls i).map fun v => (.atom i v, v)
  | none => .one ((M.fixed.lookup (a, src)).getD none)

def walkAlt : Name → List Name → Alt (Option Name)
  | cur, [] => .one (some cur)
  | cur, a :: rest => (cellAlt M ls a cur).bind fun
    | none => .one none
    | some v => walkAlt v rest

def pathAlt (env : List (Name × Name)) (p : Path) : Alt (Option Name) :=
  walkAlt M ls ((env.lookup p.root).getD p.root) p.steps

mutual
def lowerGuard (env : List (Name × Name)) : Guard → Form
  | .and gs => lowerAll env gs
  | .or gs => lowerAny env gs
  | .not g => .mkNot (lowerGuard env g)
  | .is p (.lit v) => (pathAlt M ls env p).test (· == some v)
  | .is p (.chain q) =>
    ((pathAlt M ls env p).bind fun x => (pathAlt M ls env q).bind fun y => .one (x, y)).test
      fun (x, y) => x.isSome && x == y
  | .defined p => (pathAlt M ls env p).test (·.isSome)
  | .some x ty g => .anyOf (fun e => lowerGuard ((x, e) :: env) g) (M.membersOf ty)

def lowerAll (env : List (Name × Name)) : List Guard → Form
  | [] => .tt
  | g :: gs => (lowerGuard env g).andThen fun _ => lowerAll env gs

def lowerAny (env : List (Name × Name)) : List Guard → Form
  | [] => .ff
  | g :: gs => (lowerGuard env g).orElse fun _ => lowerAny env gs
end

def targetAlt (p : Path) : Alt (Option Nat) :=
  match p.steps.getLast? with
  | none => .one none
  | some a => (pathAlt M ls [] ⟨p.root, p.steps.dropLast⟩).bind fun
    | some src => .one (indexOf (a, src) M.layout 0)
    | none => .one none

def rhsAlt : Rhs → Alt (Option Name)
  | .lit v => .one (some v)
  | .chain q => pathAlt M ls [] q

def lowerEffects : List Effect → Alt (Option (List Write))
  | [] => .one (some [])
  | .set p r :: rest => (rhsAlt M ls r).bind fun
    | none => .one none
    | some v => (targetAlt M ls p).bind fun
      | some i => (lowerEffects rest).bind fun ws => .one (ws.map (Write.write i (some v) :: ·))
      | none => lowerEffects rest
  | .vacate p :: rest => (targetAlt M ls p).bind fun
    | some i => (lowerEffects rest).bind fun ws => .one (ws.map (Write.write i none :: ·))
    | none => lowerEffects rest
  | .gap m :: rest => (lowerEffects rest).bind fun ws => .one (ws.map (Write.gap m :: ·))

end

section
variable {M : Model} {ls : List Level} {s : State}

theorem cellAlt_spec (h : InDom ls M.layout.length s) (a src : Name) :
    Den s (cellAlt M ls a src) (getCell M s a src) := by
  unfold cellAlt getCell
  cases hi : indexOf (a, src) M.layout 0 with
  | none => exact Alt.den_one _
  | some i =>
    have hlt : i < M.layout.length := by have := indexOf_lt hi; omega
    refine ⟨⟨.atom i (s.getD i none), ?_, by simp [Form.eval]⟩, ?_⟩
    · exact List.mem_map.mpr ⟨_, h i hlt, rfl⟩
    · intro f x hm he
      obtain ⟨v, _, hv⟩ := List.mem_map.mp hm
      cases hv
      simp only [Form.eval, beq_iff_eq] at he
      exact he.symm

theorem walkAlt_spec (h : InDom ls M.layout.length s) : ∀ (steps : List Name) (cur : Name),
    Den s (walkAlt M ls cur steps) (walk M s cur steps)
  | [], _ => Alt.den_one _
  | a :: rest, cur => by
    unfold walkAlt walk
    refine Alt.den_bind (cellAlt_spec h a cur) ?_
    cases getCell M s a cur with
    | none => exact Alt.den_one _
    | some v => exact walkAlt_spec h rest v

theorem pathAlt_spec (h : InDom ls M.layout.length s) (env : List (Name × Name)) (p : Path) :
    Den s (pathAlt M ls env p) (evalPath M s env p) :=
  walkAlt_spec h _ _

mutual
theorem lowerGuard_spec (h : InDom ls M.layout.length s) :
    ∀ (g : Guard) (env : List (Name × Name)),
      (lowerGuard M ls env g).eval s = evalGuard M s env g
  | .and gs, env => by simp only [lowerGuard, evalGuard]; exact lowerAll_spec h gs env
  | .or gs, env => by simp only [lowerGuard, evalGuard]; exact lowerAny_spec h gs env
  | .not g, env => by
    simp only [lowerGuard, evalGuard, Form.eval_mkNot, lowerGuard_spec h g env]
  | .is p (.lit v), env => by
    simp only [lowerGuard, evalGuard, Alt.eval_test (pathAlt_spec h env p)]
    cases evalPath M s env p <;> simp
  | .is p (.chain q), env => by
    simp only [lowerGuard, evalGuard]
    have hd : Den s ((pathAlt M ls env p).bind fun x => (pathAlt M ls env q).bind fun y =>
        .one (x, y)) (evalPath M s env p, evalPath M s env q) :=
      Alt.den_bind (pathAlt_spec h env p) (Alt.den_bind (pathAlt_spec h env q) (Alt.den_one _))
    rw [Alt.eval_test hd]
    cases evalPath M s env p <;> cases evalPath M s env q <;> simp
  | .defined p, env => by
    simp only [lowerGuard, evalGuard, Alt.eval_test (pathAlt_spec h env p)]
  | .some x ty g, env => by
    simp only [lowerGuard, evalGuard, Form.eval_anyOf]
    congr 1
    funext e
    exact lowerGuard_spec h g ((x, e) :: env)

theorem lowerAll_spec (h : InDom ls M.layout.length s) :
    ∀ (gs : List Guard) (env : List (Name × Name)),
      (lowerAll M ls env gs).eval s = evalAll M s env gs
  | [], _ => rfl
  | g :: gs, env => by
    simp only [lowerAll, evalAll, Form.eval_andThen, lowerGuard_spec h g env, lowerAll_spec h gs env]

theorem lowerAny_spec (h : InDom ls M.layout.length s) :
    ∀ (gs : List Guard) (env : List (Name × Name)),
      (lowerAny M ls env gs).eval s = evalAny M s env gs
  | [], _ => rfl
  | g :: gs, env => by
    simp only [lowerAny, evalAny, Form.eval_orElse, lowerGuard_spec h g env, lowerAny_spec h gs env]
end

theorem targetAlt_spec (h : InDom ls M.layout.length s) (p : Path) :
    Den s (targetAlt M ls p) (target M s p) := by
  unfold targetAlt target
  cases p.steps.getLast? with
  | none => exact Alt.den_one _
  | some a =>
    refine Alt.den_bind (pathAlt_spec h [] _) ?_
    cases evalPath M s [] ⟨p.root, p.steps.dropLast⟩ <;> exact Alt.den_one _

theorem rhsAlt_spec (h : InDom ls M.layout.length s) (r : Rhs) :
    Den s (rhsAlt M ls r) (readRhs M s r) := by
  cases r with
  | lit v => exact Alt.den_one _
  | chain q => exact pathAlt_spec h [] q

theorem lowerEffects_spec (h : InDom ls M.layout.length s) : ∀ (es : List Effect),
    Den s (lowerEffects M ls es) (resolve M s es)
  | [] => Alt.den_one _
  | .set p r :: rest => by
    unfold lowerEffects resolve
    refine Alt.den_bind (rhsAlt_spec h r) ?_
    cases readRhs M s r with
    | none => exact Alt.den_one _
    | some v =>
      refine Alt.den_bind (targetAlt_spec h p) ?_
      cases target M s p with
      | none => exact lowerEffects_spec h rest
      | some i => exact Alt.den_bind (lowerEffects_spec h rest) (Alt.den_one _)
  | .vacate p :: rest => by
    unfold lowerEffects resolve
    refine Alt.den_bind (targetAlt_spec h p) ?_
    cases target M s p with
    | none => exact lowerEffects_spec h rest
    | some i => exact Alt.den_bind (lowerEffects_spec h rest) (Alt.den_one _)
  | .gap m :: rest => by
    unfold lowerEffects resolve
    exact Alt.den_bind (lowerEffects_spec h rest) (Alt.den_one _)

end

/-! ## Writes -/

/-- What slot `c`, holding `v`, holds after the writes. -/
def written (c : Nat) : Cell → List Write → Cell
  | v, [] => v
  | v, .write i w :: ws => written c (if i = c then w else v) ws
  | v, .gap _ :: ws => written c v ws

theorem writeAll_length : ∀ (ws : List Write) (s : State), (writeAll s ws).length = s.length
  | [], _ => rfl
  | .write i c :: ws, s => by simp [writeAll, writeAll_length ws]
  | .gap _ :: ws, s => by simp [writeAll, writeAll_length ws]

/-- `written` is right for slots that exist. -/
theorem writeAll_getD : ∀ (ws : List Write) (s : State) (c : Nat), c < s.length →
    (writeAll s ws).getD c none = written c (s.getD c none) ws
  | [], _, _, _ => rfl
  | .write i w :: ws, s, c, h => by
    simp only [writeAll, written]
    rw [writeAll_getD ws (s.set i w) c (by simpa using h)]
    congr 1
    by_cases hi : i = c
    · subst hi; simp [List.getD_eq_getElem?_getD, h]
    · simp [List.getD_eq_getElem?_getD, List.getElem?_set_ne hi, hi]
  | .gap _ :: ws, s, c, h => by
    simp only [writeAll, written]; exact writeAll_getD ws s c h

def touches (ws : List Write) (c : Nat) : Bool :=
  ws.any fun
    | .write i _ => i == c
    | .gap _ => false

theorem written_untouched {c : Nat} : ∀ {ws : List Write} {v : Cell}, touches ws c = false →
    written c v ws = v
  | [], _, _ => rfl
  | .write i w :: ws, v, h => by
    simp only [touches, List.any_cons, Bool.or_eq_false_iff, beq_eq_false_iff_ne] at h
    simp only [written, if_neg h.1]
    exact written_untouched h.2
  | .gap _ :: ws, v, h => by
    simp only [touches, List.any_cons, Bool.false_or] at h
    exact written_untouched (ws := ws) h

/-! ## The walk -/

/-- Every situation under node `i` that meets `f` is under node `j` once the
writes are made. With `j = none`, no situation under `i` meets `f`. -/
def Good (ws : List Write) (ls : List Level) (i : Option Nat) (f : Form) (j : Option Nat) : Prop :=
  ∀ s s' : State, (∀ l ∈ ls, s'.getD l.cell none = written l.cell (s.getD l.cell none) ws) →
    acc ls i s = true → f.eval s = true → acc ls j s' = true

abbrev Key := Option Nat × Form × Option Nat

/-- What has been shown so far, per level, with its proof. -/
def Memo (ws : List Write) : List Level → Type
  | [] => Unit
  | l :: ls => Std.DHashMap Key (fun k => PLift (Good ws (l :: ls) k.1 k.2.1 k.2.2)) × Memo ws ls

def Memo.empty (ws : List Write) : (ls : List Level) → Memo ws ls
  | [] => ()
  | _ :: ls => (∅, Memo.empty ws ls)

abbrev Walk (ws : List Write) (ls : List Level) :=
  (i : Option Nat) → (f : Form) → (j : Option Nat) → Memo ws ls →
    Option (PLift (Good ws ls i f j)) × Memo ws ls

theorem good_none {ws ls f j} : Good ws ls none f j := by
  intro s s' _ h; simp [acc_none] at h

theorem good_ff {ws ls i j} : Good ws ls i .ff j := by
  intro s s' _ _ h; cases h

theorem acc_congr {s s' : State} : ∀ {ls : List Level} {i : Option Nat},
    (∀ l ∈ ls, s'.getD l.cell none = s.getD l.cell none) → acc ls i s' = acc ls i s
  | _, none, _ => by simp [acc_none]
  | [], some _, _ => rfl
  | l :: ls, some i, h => by
    simp only [acc]
    rw [h l (List.mem_cons_self ..)]
    exact acc_congr fun l' hl => h l' (List.mem_cons_of_mem _ hl)

/-- Nothing below here is written: a node stays itself. -/
theorem good_same {ws ls i f} (h : ls.all (fun l => !touches ws l.cell) = true) :
    Good ws ls i f i := by
  intro s s' hs ha _
  rw [acc_congr (s := s)]
  · exact ha
  · intro l hl
    rw [hs l hl]
    exact written_untouched (by simpa using (List.all_eq_true.mp h) l hl)

/-- Node `i`'s branches for the values `vs`, one after another. -/
def walkVals {ws : List Write} {l : Level} {ls : List Level} (rec : Walk ws ls)
    (i : Option Nat) (f : Form) (j : Option Nat) :
    (vs : List Cell) → Memo ws ls →
    Option (PLift (∀ v ∈ vs, Good ws ls (l.next i v) (f.assign l.cell v)
      (l.next j (written l.cell v ws)))) × Memo ws ls
  | [], m => (some ⟨by simp⟩, m)
  | v :: vs, m =>
    match rec (l.next i v) (f.assign l.cell v) (l.next j (written l.cell v ws)) m with
    | (none, m) => (none, m)
    | (some ⟨h⟩, m) =>
      match walkVals (l := l) rec i f j vs m with
      | (none, m) => (none, m)
      | (some ⟨hs⟩, m) => (some ⟨by
          intro w hw
          rcases List.mem_cons.mp hw with rfl | hw
          · exact h
          · exact hs w hw⟩, m)

theorem good_cons {ws l ls i f j}
    (h : ∀ v ∈ l.vals, Good ws ls (l.next i v) (f.assign l.cell v)
      (l.next j (written l.cell v ws))) : Good ws (l :: ls) i f j := by
  intro s s' hs ha hf
  have hv := acc_vals ha l (List.mem_cons_self ..)
  cases i with
  | none => simp [acc_none] at ha
  | some i =>
    have := h _ hv s s' (fun l' hl => hs l' (List.mem_cons_of_mem _ hl)) ha
      (by rw [Form.eval_assign rfl]; exact hf)
    cases j with
    | none => simp [Level.next, acc_none] at this
    | some j =>
      simp only [acc]
      rw [hs l (List.mem_cons_self ..)]
      exact this

def chk (ws : List Write) : (ls : List Level) → Walk ws ls
  | _, none, _, _, m => (some ⟨good_none⟩, m)
  | _, some _, .ff, _, m => (some ⟨good_ff⟩, m)
  | [], some _, _, some _, m => (some ⟨fun _ _ _ _ _ => rfl⟩, m)
  | [], some _, _, none, m => (none, m)
  | l :: ls, some i, f, j, (here, below) =>
    if h : j = some i ∧ (l :: ls).all (fun l => !touches ws l.cell) = true then
      (some ⟨h.1 ▸ good_same h.2⟩, (here, below))
    else
      match here.get? (some i, f, j) with
      | some p => (some p, (here, below))
      | none =>
        match walkVals (l := l) (chk ws ls) (some i) f j l.vals below with
        | (none, below) => (none, (here, below))
        | (some ⟨h⟩, below) =>
          let p : PLift (Good ws (l :: ls) (some i) f j) := ⟨good_cons h⟩
          (some p, (here.insert (some i, f, j) p, below))

/-! ## Invariants -/

/-- The set of situations: node `root` of the first level. -/
structure Invariant where
  levels : List Level
  root : Nat
  deriving Repr, Inhabited

def Invariant.nodes (I : Invariant) : Nat := I.levels.foldl (fun n l => n + l.rows.size) 0

/-- The situations of the invariant, as long as the layout says. -/
def Invariant.Mem (I : Invariant) (M : Model) (s : State) : Prop :=
  s.length = M.layout.length ∧ acc I.levels (some I.root) s = true

/-- One case of a move keeps to the invariant. -/
def caseOK (I : Invariant) (g : Form) : Form × Option (List Write) → Bool
  | (_, none) => true
  | (f, some ws) =>
    (firstGap ws).isSome ||
    (chk ws I.levels (some I.root) (.mkAnd g f) (some I.root) (Memo.empty ws _)).1.isSome

def moveOK (M : Model) (I : Invariant) (tr : Transition) : Bool :=
  (lowerEffects M I.levels tr.effects).all (caseOK I (lowerGuard M I.levels [] tr.guard))

/-- The first move that leaves the invariant, for a report. -/
def Invariant.leak (M : Model) (I : Invariant) : Option Nat :=
  M.transitions.findIdx? fun tr => !moveOK M I tr

def checkInvariant (M : Model) (I : Invariant) : Bool :=
  covers I.levels M.layout.length &&
  I.levels.all (fun l => decide (l.cell < M.layout.length)) &&
  M.init.length == M.layout.length &&
  acc I.levels (some I.root) M.init &&
  M.transitions.all (moveOK M I)

/-- **Every reachable situation is in the invariant.** -/
theorem Invariant.sound {M : Model} {I : Invariant} (h : checkInvariant M I = true)
    {s : State} (hr : Reach M s) : I.Mem M s := by
  simp only [checkInvariant, Bool.and_eq_true, beq_iff_eq] at h
  obtain ⟨⟨⟨⟨hcov, hcells⟩, hlen⟩, hinit⟩, hmoves⟩ := h
  induction hr with
  | init => exact ⟨hlen, hinit⟩
  | @step s s' t _ hs ih =>
    obtain ⟨hl, ha⟩ := ih
    have hd := inDom_of_acc hcov ha
    unfold Writ.step at hs
    split at hs
    · cases hs
    · rename_i tr htr
      split at hs
      · rename_i hg
        have hm := (List.all_eq_true.mp hmoves) tr (List.mem_of_getElem? htr)
        obtain ⟨⟨f, hf, hfs⟩, _⟩ := lowerEffects_spec hd tr.effects
        have hc := (List.all_eq_true.mp hm) _ hf
        unfold apply at hs
        split at hs
        · cases hs
        · rename_i ws hws
          rw [hws] at hc
          split at hs
          · cases hs
          · rename_i hgap
            cases hs
            simp only [caseOK, hgap, Option.isSome_none, Bool.false_or] at hc
            obtain ⟨⟨p⟩, _⟩ := Option.isSome_iff_exists.mp hc
            refine ⟨by rw [writeAll_length]; exact hl, p s _ ?_ ha ?_⟩
            · intro l hlm
              have := (List.all_eq_true.mp hcells) l hlm
              simp only [decide_eq_true_eq] at this
              exact writeAll_getD ws s l.cell (by omega)
            · rw [Form.eval_mkAnd, lowerGuard_spec hd, hg, hfs]; rfl
      · cases hs

/-- No situation of the invariant meets the formula. -/
def Invariant.excludes (I : Invariant) (f : Form) : Bool :=
  (chk [] I.levels (some I.root) f none (Memo.empty [] _)).1.isSome

theorem Invariant.excludes_sound {M : Model} {I : Invariant} {f : Form}
    (h : I.excludes f = true) {s : State} (hs : I.Mem M s) : f.eval s = false := by
  obtain ⟨⟨p⟩, _⟩ := Option.isSome_iff_exists.mp h
  refine Bool.eq_false_iff.mpr fun hf => ?_
  have := p s s (fun _ _ => rfl) hs.2 hf
  simp [acc_none] at this

theorem Invariant.inDom {M : Model} {I : Invariant} (h : checkInvariant M I = true)
    {s : State} (hs : I.Mem M s) : InDom I.levels M.layout.length s := by
  simp only [checkInvariant, Bool.and_eq_true] at h
  exact inDom_of_acc h.1.1.1.1 hs.2

/-- **A `never` that holds**, and equally a `possible` that fails. -/
theorem never_sound {M : Model} {I : Invariant} {F : Guard} (h : checkInvariant M I = true)
    (hF : I.excludes (lowerGuard M I.levels [] F) = true) : Never M F := by
  intro s hr hsat
  have hm := I.sound h hr
  have := Invariant.excludes_sound hF hm
  rw [lowerGuard_spec (Invariant.inDom h hm)] at this
  rw [Sat, this] at hsat
  cases hsat

/-- The violation of a law, as a formula. -/
def lowerViolation (M : Model) (ls : List Level) (eq : Equation) : Form :=
  match eq.subject with
  | none => .ff
  | some x => .anyOf (fun e => .mkNot (lowerGuard M ls [(x, e)] eq.body)) (M.membersOf x)

theorem lowerViolation_spec {M : Model} {ls : List Level} {s : State}
    (h : InDom ls M.layout.length s) (eq : Equation) :
    (lowerViolation M ls eq).eval s = !eqHolds M s eq := by
  unfold lowerViolation eqHolds
  cases eq.subject with
  | none => rfl
  | some x =>
    simp only
    rw [Form.eval_anyOf]
    simp only [Form.eval_mkNot, lowerGuard_spec h]
    induction M.membersOf x with
    | nil => rfl
    | cons e es ih =>
      simp only [List.any_cons, evalEach, Bool.not_and, ih]

/-- **A law no reachable situation breaks.** -/
theorem law_sound {M : Model} {I : Invariant} {eq : Equation} (h : checkInvariant M I = true)
    (hF : I.excludes (lowerViolation M I.levels eq) = true) :
    ∀ s, Reach M s → eqHolds M s eq = true := by
  intro s hr
  have hm := I.sound h hr
  have := Invariant.excludes_sound hF hm
  rw [lowerViolation_spec (Invariant.inDom h hm)] at this
  simpa using this

/-! ## Routes, replayed without a graph -/

def run (M : Model) : State → List Nat → Option State
  | s, [] => some s
  | s, t :: ts =>
    match step M s t with
    | .next s' => run M s' ts
    | _ => none

/-- **A route that replays is a route**, so where it ends is reachable. -/
theorem run_reach {M : Model} : ∀ {ts : List Nat} {s u : State}, Reach M s → run M s ts = some u →
    Reach M u
  | [], _, _, h, hr => by cases hr; exact h
  | t :: ts, s, u, h, hr => by
    unfold run at hr
    split at hr
    · rename_i s' hs; exact run_reach (.step h hs) hr
    · cases hr

theorem possible_sound {M : Model} {F : Guard} {ts : List Nat} {u : State}
    (hr : run M M.init ts = some u) (hF : evalGuard M u [] F = true) : Possible M F :=
  ⟨u, run_reach .init hr, hF⟩

end Writ
