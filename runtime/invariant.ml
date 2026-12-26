(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Writ_data

(* What writ-cert needs to check a "never" past the state cap: a set of
   states of the whole model that holds the initial one, that no move leaves,
   and that has no state of the kind asked about. The set is the [Diagram] of
   the part of the model the questions depend on, with every other cell free
   to hold any value it could ever take. *)

type level = {
  cell : int;  (** its slot in the layout *)
  values : int list;  (** the values that lead anywhere *)
  rows : int option array array;
      (** per node, per value: a node of the next level *)
}

type t = level list
(** from the root, which is node 0 of the first level *)

(* A cell nothing depends on: one node, which every value leads out of. *)
let free (can : bool array) cell : level =
  let values =
    List.filter (fun v -> can.(v)) (List.init (Array.length can) Fun.id)
  in
  {
    cell;
    values;
    rows = [| Array.of_list (List.map (fun _ -> Some 0) values) |];
  }

(* The part of [d] below its reachable set, one level of nodes at a time. *)
let levels (s : Slice.t) (d : Diagram.t) : level list =
  let cells = Array.of_list s.Slice.cells in
  let n = Array.length cells in
  let cell_at = Array.make (n + 1) 0 in
  Array.iteri (fun c l -> cell_at.(l) <- cells.(c)) d.Diagram.level_of;
  let rec go l nodes =
    if l = 0 then []
    else begin
      let number = Hashtbl.create 64 and next = ref [] in
      let index k =
        if k = 0 then None
        else
          match Hashtbl.find_opt number k with
          | Some i -> Some i
          | None ->
              let i = Hashtbl.length number in
              Hashtbl.add number k i;
              next := k :: !next;
              Some i
      in
      let kids = List.map (fun k -> d.Diagram.kids.(k)) nodes in
      let values =
        List.filter
          (fun v -> List.exists (fun ks -> ks.(v) <> 0) kids)
          (List.init (Array.length (List.hd kids)) Fun.id)
      in
      let rows =
        List.map
          (fun ks -> Array.of_list (List.map (fun v -> index ks.(v)) values))
          kids
        |> Array.of_list
      in
      { cell = cell_at.(l); values; rows } :: go (l - 1) (List.rev !next)
    end
  in
  go n [ d.Diagram.reach ]

(* The free cells come first, so that a move touching only those is settled
   before the diagram is entered. *)
let whole (t : Beyond.t) keep (inside : level list) : t =
  List.filter_map
    (fun c -> if keep.(c) then None else Some (free t.Beyond.can.(c) c))
    (List.init t.Beyond.total Fun.id)
  @ inside

(* The questions [r] answers with "never", as formulas. *)
let nevers (t : Beyond.t) (r : Beyond.report) : Ground.form list =
  let open Beyond in
  let ask (q : question) =
    match Lazy.force q.can_happen with
    | f -> Some (Ground.simplify t.can f)
    | exception Ground.Too_big -> None
  in
  let laws =
    List.filter
      (fun (eq : Schema.equation) ->
        (* A law missing from the report is one that cannot be broken. *)
        List.for_all
          (fun l ->
            l.name <> eq.Schema.name
            || match l.violated with Unreachable _ -> true | _ -> false)
          r.laws)
      t.model.Model.schema.Schema.equations
    |> List.filter_map (fun eq -> ask (violation t eq))
  in
  let props =
    List.filter_map
      (fun ((p : Claims.property), o) ->
        match o with
        | Holds (Unreachable _) | Fails (Unreachable _) ->
            ask (formula t p.Claims.formula)
        | _ -> None)
      r.props
  in
  laws @ props

(* Invariants that between them settle every "never" in [r]: one for all of
   them if its diagram can be built within [seconds], else one for each part of
   the model that fits. A question none covers is left for writ-cert to call
   uncertified. *)
let of_report ?(seconds = 10.) (t : Beyond.t) (r : Beyond.report) : t list =
  let stop = Sys.time () +. seconds in
  t.Beyond.lowering.Ground.deadline <- stop;
  let cones =
    List.map (Slice.cone t.Beyond.sys) (nevers t r) |> List.sort_uniq compare
  in
  let build ~until keep =
    if Beyond.size keep = 0 then Some (whole t keep [])
    else
      let s, d =
        match Beyond.covering t.Beyond.diagrams keep with
        | Some (s, Some d) -> (s, Some d)
        | _ ->
            let s = Slice.cut t.Beyond.sys keep in
            (s, Diagram.explore ~deadline:until s.Slice.sys)
      in
      Option.map
        (fun d ->
          let kept = Array.make t.Beyond.total false in
          List.iter (fun c -> kept.(c) <- true) s.Slice.cells;
          whole t kept (levels s d))
        d
  in
  match cones with
  | [] -> []
  | first :: rest -> (
      let all = List.fold_left (Array.map2 ( || )) first rest in
      match build ~until:(Sys.time () +. (seconds /. 2.)) all with
      | Some i -> [ i ]
      | None when rest = [] -> []
      | None ->
          (* The largest first: it may cover the others. *)
          let by_size =
            List.stable_sort
              (fun a b -> Int.compare (Beyond.size b) (Beyond.size a))
              cones
          in
          List.fold_left
            (fun (done_, acc) keep ->
              if List.exists (fun k -> Beyond.covers k keep) done_ then
                (done_, acc)
              else
                match build ~until:stop keep with
                | Some i -> (keep :: done_, i :: acc)
                | None -> (done_, acc))
            ([], []) by_size
          |> snd |> List.rev)
