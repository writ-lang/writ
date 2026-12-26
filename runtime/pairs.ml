(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Ground

(* Pairs: a table of which two facts can ever hold in the same state, built by
   growing it from the initial state until no move adds to it (the h² mutexes
   of Haslum and Geffner 2000). It errs only towards allowing too much, so a
   question that needs a pair outside the table can never come true; one whose
   pairs are all there is left open. *)

module Bits = struct
  let width = 62
  let make n = Array.make ((n + width - 1) / width) 0
  let mem b i = b.(i / width) land (1 lsl (i mod width)) <> 0
  let add b i = b.(i / width) <- b.(i / width) lor (1 lsl (i mod width))
  let inter a b = Array.map2 ( land ) a b
  let union a b = Array.map2 ( lor ) a b

  let meets a b =
    let rec go i = i >= 0 && (a.(i) land b.(i) <> 0 || go (i - 1)) in
    go (Array.length a - 1)

  let iter f n b =
    for i = 0 to n - 1 do
      if mem b i then f i
    done
end

(* A condition, negations pushed in: [Within] bounds the facts of one cell (all
   other cells' facts are in the set as well). *)
type need = Within of int array | All of need list | Any of need list

exception Timeout

type t = {
  facts : int;
  base : int array;
  of_cell : int array array;  (** each cell's facts *)
  row : int array array;  (** row.(p): the facts that can hold beside p *)
}

let rec need of_cell full base sign (f : form) : need =
  let go = need of_cell full base in
  match f with
  | True -> if sign then All [] else Any []
  | False -> if sign then Any [] else All []
  | Atom (c, v) ->
      let p = base.(c) + v in
      let rest = Array.map2 (fun a b -> a land lnot b) full of_cell.(c) in
      if sign then begin
        Bits.add rest p;
        Within rest
      end
      else begin
        let all = Array.copy full in
        all.(p / Bits.width) <-
          all.(p / Bits.width) land lnot (1 lsl (p mod Bits.width));
        Within all
      end
  | Not f -> go (not sign) f
  | And fs ->
      let ns = List.map (go sign) fs in
      if sign then All ns else any of_cell ns
  | Or fs ->
      let ns = List.map (go sign) fs in
      if sign then any of_cell ns else All ns

(* Alternatives about one and the same cell are a single wider bound. *)
and any of_cell ns =
  let bounded b =
    (* the one cell this bound narrows *)
    let r = ref [] in
    Array.iteri (fun c fs -> if Bits.inter b fs <> fs then r := c :: !r) of_cell;
    match !r with [ c ] -> Some c | _ -> None
  in
  let cell = function Within b -> bounded b | All _ | Any _ -> None in
  match ns with
  | (Within _ as n) :: rest -> (
      match cell n with
      | Some c when List.for_all (fun m -> cell m = Some c) rest ->
          Within
            (List.fold_left
               (fun a -> function Within b -> Bits.union a b | _ -> a)
               (match n with Within b -> b | _ -> [||])
               rest)
      | _ -> Any ns)
  | _ -> Any ns

(* Could the facts in [d] (at least one per cell) meet the need? Each
   alternative is tried by itself, so this may say yes wrongly, never no. *)
let rec allows t d n =
  match narrow t d [ n ] with
  | None -> false
  | Some (d, choices) ->
      List.for_all (List.exists (fun n -> allows t d n)) choices

(* Applies every bound in the needs and returns the choices left over. *)
and narrow t d ns =
  let choices = ref [] in
  let rec go d = function
    | Within b -> Bits.inter d b
    | All ns -> List.fold_left go d ns
    | Any ns ->
        choices := ns :: !choices;
        d
  in
  let d = List.fold_left go d ns in
  if Array.for_all (fun fs -> Bits.meets d fs) t.of_cell then Some (d, !choices)
  else None

(* Drops every fact that has no partner left in some cell, until none does. *)
let settle t d =
  let rec go d =
    let d' = Array.copy d in
    Array.iter
      (fun fs ->
        let partners = Array.make (Array.length d) 0 in
        Bits.iter
          (fun p ->
            Array.iteri
              (fun i w -> partners.(i) <- partners.(i) lor w)
              t.row.(p))
          t.facts (Bits.inter d' fs);
        Array.iteri (fun i w -> d'.(i) <- d'.(i) land w) partners)
      t.of_cell;
    if d' = d then d else go d'
  in
  go d

let build ?(deadline = infinity) (sys : Ground.t) : (t * (form -> need)) option
    =
  let n = Array.length sys.sizes in
  let base = Array.make n 0 in
  for c = 1 to n - 1 do
    base.(c) <- base.(c - 1) + sys.sizes.(c - 1)
  done;
  let facts = Array.fold_left ( + ) 0 sys.sizes in
  let cell_of = Array.make facts 0 in
  let of_cell =
    Array.mapi
      (fun c k ->
        let b = Bits.make facts in
        for v = 0 to k - 1 do
          Bits.add b (base.(c) + v);
          cell_of.(base.(c) + v) <- c
        done;
        b)
      sys.sizes
  in
  let full = Array.fold_left Bits.union (Bits.make facts) of_cell in
  let row = Array.init facts (fun _ -> Bits.make facts) in
  let t = { facts; base; of_cell; row } in
  let present = Bits.make facts in
  let changed = ref true in
  let join p q =
    if not (Bits.mem row.(p) q) then begin
      Bits.add row.(p) q;
      Bits.add row.(q) p;
      Bits.add present p;
      Bits.add present q;
      changed := true
    end
  in
  let init = Array.to_list (Array.mapi (fun c v -> base.(c) + v) sys.init) in
  List.iter (fun p -> List.iter (join p) init) init;
  let needs = need of_cell full base true in
  let moves =
    List.map
      (fun (m : move) ->
        let written = List.map (fun (c, v) -> base.(c) + v) m.writes in
        let kept =
          List.fold_left
            (fun b (c, _) ->
              Array.map2 (fun x y -> x land lnot y) b of_cell.(c))
            full m.writes
        in
        (needs m.guard, written, kept))
      sys.moves
  in
  try
    while !changed do
      changed := false;
      List.iter
        (fun (guard, written, kept) ->
          if Sys.time () > deadline then raise Timeout;
          match narrow t present [ guard ] with
          | None -> ()
          | Some (d, choices)
            when List.for_all (List.exists (fun n -> allows t d n)) choices ->
              List.iter (fun p -> List.iter (join p) written) written;
              Bits.iter
                (fun q ->
                  if
                    List.exists (fun p -> not (Bits.mem row.(p) q)) written
                    && allows t (Bits.inter d row.(q)) guard
                  then List.iter (fun p -> join p q) written)
                facts (Bits.inter d kept)
          | Some _ -> ())
        moves
    done;
    Some (t, needs)
  with Timeout -> None

(* Is the goal shown to be out of reach? [false] proves nothing. *)
let excludes ?(deadline = infinity) ((t, needs) : t * (form -> need))
    (goal : form) : bool =
  let present = Bits.make t.facts in
  Array.iteri (fun p r -> if Bits.mem r p then Bits.add present p) t.row;
  let rec possible d ns =
    if Sys.time () > deadline then raise Timeout;
    match narrow t d ns with
    | None -> false
    | Some (d, choices) -> (
        let d = settle t d in
        Array.for_all (fun fs -> Bits.meets d fs) t.of_cell
        &&
        (* Branch on one choice; the others are tested one at a time. *)
        match choices with
        | [] -> true
        | c :: rest ->
            List.for_all (List.exists (fun n -> allows t d n)) rest
            && List.exists (fun n -> possible d [ n ]) c)
  in
  match possible present [ needs goal ] with
  | r -> not r
  | exception Timeout -> false
