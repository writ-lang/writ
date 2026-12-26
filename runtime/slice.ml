(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Ground

(* The part of a system one question depends on. A cell matters if the
   question mentions it, or if a move that writes a cell that matters mentions
   it. The rest of the model can neither help nor stop such a move, so the
   slice reaches the question exactly when the whole model does, by the same
   moves, and in as few. *)

type t = {
  cells : int list;  (** in the whole system's numbering *)
  sys : Ground.t;
}

(* Which cells matter to [goal]. *)
let cone (sys : Ground.t) (goal : form) : bool array =
  let n = Array.length sys.sizes in
  let keep = Array.make n false in
  (* writers.(c): the moves that write c *)
  let writers = Array.make n [] in
  List.iter
    (fun (m : move) ->
      List.iter (fun (c, _) -> writers.(c) <- m :: writers.(c)) m.writes)
    sys.moves;
  let todo = Queue.create () in
  let mark c =
    if not keep.(c) then begin
      keep.(c) <- true;
      Queue.add c todo
    end
  in
  iter_cells mark goal;
  while not (Queue.is_empty todo) do
    List.iter
      (fun (m : move) -> iter_cells mark m.guard)
      writers.(Queue.pop todo)
  done;
  keep

(* The system over the kept cells only, renumbered. Moves that no longer
   differ are one move; the first keeps its name. *)
let cut (sys : Ground.t) (keep : bool array) : t =
  let n = Array.length keep in
  let cells = List.filter (fun c -> keep.(c)) (List.init n Fun.id) in
  let pos = Array.make n (-1) in
  List.iteri (fun i c -> pos.(c) <- i) cells;
  let at = Array.of_list cells in
  let seen = Hashtbl.create 64 in
  let moves =
    List.filter_map
      (fun (m : move) ->
        match
          List.filter_map
            (fun (c, v) -> if keep.(c) then Some (pos.(c), v) else None)
            m.writes
        with
        | [] -> None
        | writes ->
            let guard = map_atoms (fun c v -> Atom (pos.(c), v)) m.guard in
            if Hashtbl.mem seen (guard, writes) then None
            else begin
              Hashtbl.add seen (guard, writes) ();
              Some { m with guard; writes }
            end)
      sys.moves
  in
  {
    cells;
    sys =
      {
        names = Array.map (fun c -> sys.names.(c)) at;
        sizes = Array.map (fun c -> sys.sizes.(c)) at;
        init = Array.map (fun c -> sys.init.(c)) at;
        moves;
      };
  }

(* A question about the whole system, in the slice's numbering. *)
let restate (s : t) : form -> form =
  let pos = Hashtbl.create 64 in
  List.iteri (fun i c -> Hashtbl.replace pos c i) s.cells;
  map_atoms (fun c v -> Atom (Hashtbl.find pos c, v))
