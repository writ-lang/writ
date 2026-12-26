(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Writ_data

(* [Report] for a model past the state cap: the same lines where they apply,
   without situation numbers, which only a full listing gives, and with how
   each answer was reached. *)

let head ~(max : int) : string =
  "states: more than " ^ string_of_int max
  ^ ", too many to list; each question was put to the part of the model it \
     depends on\n\
     not searched: gaps, dead ends"

let how (t : Beyond.t) (h : Beyond.how) : string =
  let part cells =
    if cells >= t.Beyond.total then "the whole model"
    else string_of_int cells ^ " of " ^ string_of_int t.Beyond.total ^ " cells"
  in
  match h with
  | Beyond.Slice { cells = 0; _ } -> "reading the moves: none can change this"
  | Beyond.Slice { cells; states } ->
      "searching " ^ part cells ^ ", " ^ string_of_int states ^ " states"
  | Beyond.Diagram { cells; states } ->
      "a decision diagram of " ^ part cells ^ ", " ^ Space.show_bound states
      ^ " states"
  | Beyond.Guided { cells } -> "guided search of " ^ part cells
  | Beyond.Pairs { cells } -> "a table of possible pairs over " ^ part cells

let witness (t : Beyond.t) (route : Beyond.step list) : string list =
  let sp = Beyond.start t in
  let width =
    List.fold_left
      (fun w (s : Beyond.step) -> max w (String.length s.Beyond.move))
      0 route
  in
  List.mapi
    (fun i (s : Beyond.step) ->
      let m = s.Beyond.move in
      (if i = 0 then "  witness:  " else String.make 12 ' ')
      ^ string_of_int (i + 1)
      ^ ". " ^ m
      ^ String.make (width - String.length m) ' '
      ^ "   "
      ^ String.concat ", "
          (List.map Report.delta_text
             (Route.deltas sp s.Beyond.before s.Beyond.after))
      ^ Report.origin_tag s.Beyond.origin)
    route

(* The evidence for a yes or a no, and where it came from. *)
let evidence (t : Beyond.t) : Beyond.answer -> string list = function
  | Beyond.Open why -> [ "  " ^ why ]
  | Beyond.Unreachable h -> [ "  answered by: " ^ how t h ]
  | Beyond.Reached { route; shortest; how = h } ->
      (match route with
        | None ->
            [ "  witness:  it can happen, but no route was found in the time" ]
        | Some [] -> [ "  witness:  the initial situation" ]
        | Some r -> witness t r)
      @ [
          ("  answered by: " ^ how t h
          ^
          match route with
          | Some (_ :: _) when not shortest -> " (there may be a shorter route)"
          | _ -> "");
        ]

let law (t : Beyond.t) (l : Beyond.law) : string =
  let origin = Report.law_origin (Beyond.start t) l.Beyond.name in
  String.concat "\n"
    (("equation " ^ l.Beyond.name ^ Report.origin_tag origin)
     ::
     (match l.Beyond.breakers with
     | [] -> []
     | bs ->
         [
           "  can be broken by: " ^ String.concat ", " bs
           ^ "   (acknowledge in claims)";
         ])
    @ (match l.Beyond.violated with
      | Beyond.Reached _ -> [ "  violated" ]
      | Beyond.Unreachable _ -> [ "  never violated" ]
      | Beyond.Open _ -> [ "  violated: don't know" ])
    @ evidence t l.Beyond.violated)

let outcome (t : Beyond.t) (r : Beyond.report) (p : Claims.property)
    (o : Beyond.outcome) : string =
  let verdict, rest =
    match o with
    | Beyond.Holds a -> ("holds  ", evidence t a)
    | Beyond.Fails a -> ("fails  ", evidence t a)
    | Beyond.Not_applicable _ -> ("n/a  ", [])
    | Beyond.Unknown why -> ("don't know  ", [ "  " ^ why ])
  in
  let rows (q, rows) =
    let head = "  " ^ q.Claims.name ^ "  (where the witness ends)" in
    String.concat "\n"
      (head
      :: List.map
           (fun r ->
             "    "
             ^ String.concat ", " (List.map (fun (k, v) -> k ^ " = " ^ v) r))
           rows)
  in
  String.concat "\n"
    (((verdict ^ p.Claims.name) :: Report.description_line p)
    @ rest
    @ List.map rows (Beyond.shown t r p o))

(* Everything but what writ-cert said. *)
let all ~(max : int) (t : Beyond.t) (r : Beyond.report) : string list =
  (head ~max :: List.map (law t) r.Beyond.laws)
  @ (match Report.acks r.Beyond.unadmitted r.Beyond.stale with
    | "" -> []
    | acks -> [ acks ])
  @ List.map (fun (p, o) -> outcome t r p o) r.Beyond.props
  @ List.map (fun (q, rows) -> Report.query_rows q 0 rows) r.Beyond.queries
