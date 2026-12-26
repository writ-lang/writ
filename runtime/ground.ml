(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Writ_data

(* The model lowered to integers, for the techniques that answer past the
   state cap ([Beyond]). A cell is its slot in [State.layout], a value its
   position in that cell's domain. Every chain and every [some] is resolved
   here, into and/or/not over "cell c holds value v", so nothing downstream has
   to know which cells a guard could read: they are the ones it mentions.

   Lowering is exact. A move whose effects read cells ([(set a.x b.y)]) is
   split into cases, one per outcome, each with constant writes. *)

type form =
  | True
  | False
  | Atom of int * int  (** cell, value *)
  | And of form list
  | Or of form list
  | Not of form

type move = {
  tr : int;  (** position in [Model.transitions] *)
  guard : form;
  writes : (int * int) list;  (** cell, value; one per cell, by cell *)
}

type t = {
  names : string array;  (** SRC.ARROW, per cell *)
  sizes : int array;  (** domain size, per cell *)
  init : int array;
  moves : move list;  (** in transition order; gap exits are left out *)
}

(* The model needs more cases than are worth writing out, or more time than
   there is. *)
exception Too_big

let work_cap = 5_000_000

(* --- formulas --------------------------------------------------------------- *)

let conj fs =
  let rec go acc = function
    | [] -> (
        match acc with [] -> True | [ f ] -> f | _ -> And (List.rev acc))
    | True :: rest -> go acc rest
    | False :: _ -> False
    | And gs :: rest -> go acc (gs @ rest)
    | f :: rest -> go (f :: acc) rest
  in
  go [] fs

let disj fs =
  let rec go acc = function
    | [] -> (
        match acc with [] -> False | [ f ] -> f | _ -> Or (List.rev acc))
    | False :: rest -> go acc rest
    | True :: _ -> True
    | Or gs :: rest -> go acc (gs @ rest)
    | f :: rest -> go (f :: acc) rest
  in
  go [] fs

let neg = function True -> False | False -> True | Not f -> f | f -> Not f

let rec map_atoms (at : int -> int -> form) = function
  | True -> True
  | False -> False
  | Atom (c, v) -> at c v
  | And fs -> conj (List.map (map_atoms at) fs)
  | Or fs -> disj (List.map (map_atoms at) fs)
  | Not f -> neg (map_atoms at f)

(* Calls [f] on every cell the formula mentions. *)
let rec iter_cells f = function
  | True | False -> ()
  | Atom (c, _) -> f c
  | And gs | Or gs -> List.iter (iter_cells f) gs
  | Not g -> iter_cells f g

let rec holds (s : int array) = function
  | True -> true
  | False -> false
  | Atom (c, v) -> s.(c) = v
  | And fs -> List.for_all (holds s) fs
  | Or fs -> List.exists (holds s) fs
  | Not f -> not (holds s f)

(* --- lowering --------------------------------------------------------------- *)

type lowering = {
  ctx : State.ctx;
  slot : (Instance.cellref, int) Hashtbl.t;
  value : (Value.cell, int) Hashtbl.t array;
  mutable work : int;
  mutable deadline : float;  (** in [Sys.time] seconds *)
}

let lowering ?(deadline = infinity) (ctx : State.ctx) : lowering =
  let lay = ctx.State.layout in
  let slot = Hashtbl.create 64 in
  Array.iteri (fun i cr -> Hashtbl.replace slot cr i) lay.State.cells;
  let value =
    Array.map
      (fun d ->
        let h = Hashtbl.create (2 * Array.length d) in
        Array.iteri (fun i v -> Hashtbl.replace h v i) d;
        h)
      lay.State.domains
  in
  { ctx; slot; value; work = 0; deadline }

let tick l =
  l.work <- l.work + 1;
  if l.work > work_cap || (l.work land 1023 = 0 && Sys.time () > l.deadline)
  then raise Too_big

(* Everything a chain can answer, each with the condition under which it does;
   [None] is "no answer". The conditions exclude one another and cover every
   state, since each splits on the value of one cell. *)
let answers (l : lowering) env (p : Value.path) : (form * string option) list =
  let root =
    match List.assoc_opt p.Value.root env with
    | Some e -> e
    | None -> p.Value.root
  in
  let out = ref [] in
  let rec walk cond cur steps =
    tick l;
    match steps with
    | [] -> out := (conj (List.rev cond), Some cur) :: !out
    | step :: rest -> (
        let cr = { Instance.arrow = step; src = cur } in
        let next cond = function
          | Value.Vacant -> out := (conj (List.rev cond), None) :: !out
          | Value.Filled v -> walk cond v rest
        in
        match Hashtbl.find_opt l.slot cr with
        | None -> next cond (l.ctx.State.fixed cr)
        | Some c ->
            Array.iteri
              (fun i v -> next (Atom (c, i) :: cond) v)
              l.ctx.State.layout.State.domains.(c))
  in
  walk [] root p.Value.steps;
  List.rev !out

(* The answers, one entry per distinct answer. *)
let grouped (alts : (form * 'a) list) : (form * 'a) list =
  let tbl = Hashtbl.create 16 in
  let order = ref [] in
  List.iter
    (fun (c, a) ->
      match Hashtbl.find_opt tbl a with
      | None ->
          Hashtbl.replace tbl a [ c ];
          order := a :: !order
      | Some cs -> Hashtbl.replace tbl a (c :: cs))
    alts;
  List.rev_map (fun a -> (disj (List.rev (Hashtbl.find tbl a)), a)) !order

let rec guard (l : lowering) env (g : Model.guard) : form =
  tick l;
  match g with
  | Model.And gs -> conj (List.map (guard l env) gs)
  | Model.Or gs -> disj (List.map (guard l env) gs)
  | Model.Not g -> neg (guard l env g)
  | Model.Defined p ->
      disj
        (List.filter_map
           (fun (c, a) -> if a = None then None else Some c)
           (answers l env p))
  | Model.Is (p, Model.Lit v) ->
      disj
        (List.filter_map
           (fun (c, a) -> if a = Some v then Some c else None)
           (answers l env p))
  | Model.Is (p, Model.Chain q) ->
      let right = grouped (answers l env q) in
      disj
        (List.filter_map
           (fun (c, a) ->
             if a = None then None
             else
               List.find_map
                 (fun (d, b) -> if a = b then Some (conj [ c; d ]) else None)
                 right)
           (grouped (answers l env p)))
  | Model.Some_ (x, ty, g) ->
      disj
        (List.map
           (fun e -> guard l ((x, e) :: env) g)
           (Eval.entities_of_type l.ctx ty))

(* A closed guard, as a question about the whole model. Each has its own
   allowance of work. *)
let question (l : lowering) (g : Model.guard) : form =
  l.work <- 0;
  guard l [] g

(* A law over its subject type, as [Eval.eq_holds] reads it. *)
let law (l : lowering) (eq : Schema.equation) : form =
  l.work <- 0;
  match Guard.free_roots eq.Schema.body with
  | [ root ] ->
      conj
        (List.map
           (fun e -> guard l [ (root, e) ] eq.Schema.body)
           (Eval.entities_of_type l.ctx root))
  | _ -> True

(* The cases of a move's effects, following [Eval.apply]: a chain with no
   answer blocks the move, a target naming no cell is a no-op, a later write to
   a cell wins, and a gap has no successor. *)
let cases (l : lowering) (effects : Model.effect list) :
    (form * (int * int) list) list =
  let target (p : Value.path) : (form * int option) list =
    match List.rev p.Value.steps with
    | [] -> [ (True, None) ]
    | last :: prefix ->
        answers l [] { p with Value.steps = List.rev prefix }
        |> List.map (fun (c, a) ->
            ( c,
              Option.bind a (fun src ->
                  Hashtbl.find_opt l.slot { Instance.arrow = last; src }) ))
        |> grouped
  in
  let encode c v =
    match Hashtbl.find_opt l.value.(c) v with
    | Some i -> i
    | None -> raise Too_big (* a write outside the domain: not ours to judge *)
  in
  let write cell_value (cond, ws) (c, slot) =
    tick l;
    match slot with
    | None -> (conj [ cond; c ], ws)
    | Some i ->
        (conj [ cond; c ], (i, encode i cell_value) :: List.remove_assoc i ws)
  in
  let is_gap = List.exists (function Model.Gap _ -> true | _ -> false) in
  if is_gap effects then []
  else
    List.fold_left
      (fun acc e ->
        match e with
        | Model.Gap _ -> acc
        | Model.Vacate p ->
            let ts = target p in
            List.concat_map
              (fun case -> List.map (write Value.Vacant case) ts)
              acc
        | Model.Set (p, r) ->
            let ts = target p in
            let vs =
              match r with
              | Model.Lit v -> [ (True, Some v) ]
              | Model.Chain q -> grouped (answers l [] q)
            in
            List.concat_map
              (fun (cond, ws) ->
                List.concat_map
                  (fun (cv, v) ->
                    match v with
                    | None -> []
                    | Some v ->
                        List.map
                          (write (Value.Filled v) (conj [ cond; cv ], ws))
                          ts)
                  vs)
              acc)
      [ (True, []) ]
      effects
    |> List.filter (fun (c, _) -> c <> False)

let system (l : lowering) (init : State.t) (trs : Model.transition list) : t =
  let lay = l.ctx.State.layout in
  let moves =
    List.concat
      (List.mapi
         (fun i (tr : Model.transition) ->
           match guard l [] tr.Model.when_ with
           | False -> []
           | g ->
               List.filter_map
                 (fun (c, ws) ->
                   if Sys.time () > l.deadline then raise Too_big;
                   match conj [ g; c ] with
                   | False -> None
                   | guard ->
                       Some { tr = i; guard; writes = List.sort compare ws })
                 (cases l tr.Model.effects))
         trs)
  in
  {
    names =
      Array.map
        (fun (cr : Instance.cellref) ->
          cr.Instance.src ^ "." ^ cr.Instance.arrow)
        lay.State.cells;
    sizes = Array.map Array.length lay.State.domains;
    init = Array.mapi (fun c v -> Hashtbl.find l.value.(c) v) init;
    moves;
  }

(* --- values that can never be taken ----------------------------------------- *)

(* Which values each cell could ever hold, judging every cell on its own: an
   overestimate, so a value outside it is held in no reachable state. *)
let attainable (sys : t) : bool array array =
  let can = Array.map (fun n -> Array.make n false) sys.sizes in
  Array.iteri (fun c v -> can.(c).(v) <- true) sys.init;
  let other c v =
    let r = ref false in
    Array.iteri (fun i b -> if b && i <> v then r := true) can.(c);
    !r
  in
  let rec may_hold = function
    | True -> true
    | False -> false
    | Atom (c, v) -> can.(c).(v)
    | And fs -> List.for_all may_hold fs
    | Or fs -> List.exists may_hold fs
    | Not f -> may_fail f
  and may_fail = function
    | True -> false
    | False -> true
    | Atom (c, v) -> other c v
    | And fs -> List.exists may_fail fs
    | Or fs -> List.for_all may_fail fs
    | Not f -> may_hold f
  in
  let pending = ref sys.moves and changed = ref true in
  while !changed do
    changed := false;
    pending :=
      List.filter
        (fun m ->
          if may_hold m.guard then begin
            List.iter
              (fun (c, v) ->
                if not can.(c).(v) then begin
                  can.(c).(v) <- true;
                  changed := true
                end)
              m.writes;
            false
          end
          else true)
        !pending
  done;
  can

(* Rewrites formulas using [attainable]: an atom that is never true, or always
   true, disappears, and with it a dependency. *)
let simplify (can : bool array array) : form -> form =
  let only =
    Array.map
      (fun vs -> Array.fold_left (fun n b -> if b then n + 1 else n) 0 vs = 1)
      can
  in
  map_atoms (fun c v ->
      if not can.(c).(v) then False else if only.(c) then True else Atom (c, v))
