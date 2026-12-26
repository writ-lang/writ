(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Writ_data

(* Answers for a model with too many states to list. Each question, "can this
   ever happen?", is put to the part of the model it depends on, by the first
   of these that settles it:

   1. [Slice] and search that part: yes or no, by a shortest route
   2. a decision [Diagram] of that part: yes or no
   3. [Guided] search: yes, with a route; also run for the route when a
      diagram has said yes
   4. [Pairs]: no

   When none does, the answer is [Open], never a guess. A route is replayed on
   the whole model with [Eval] before it is reported. *)

type how =
  | Slice of { cells : int; states : int }
  | Guided of { cells : int }
  | Diagram of { cells : int; states : float }
  | Pairs of { cells : int }

type step = {
  move : string;
  origin : string option;
  before : State.t;
  after : State.t;
}

type answer =
  | Reached of { route : step list option; shortest : bool; how : how }
      (** [route] is [None] when it can happen but no route was found in time *)
  | Unreachable of how
  | Open of string

type t = {
  model : Model.t;
  ctx : State.ctx;
  initial : State.t;
  lowering : Ground.lowering;
  can : bool array array;
  sys : Ground.t;
  total : int;  (** cells in the whole model *)
  (* What was built for one question serves any other whose cells it covers. *)
  mutable diagrams : (bool array * Slice.t * Diagram.t option) list;
  mutable tables :
    (bool array * Slice.t * (Pairs.t * (Ground.form -> Pairs.need)) option) list;
}

let budget = 50.

(* [prepare m] lowers the model; [Error] says why it could not be. *)
let prepare ?deadline (m : Model.t) : (t, string) result =
  match State.build_ctx m.Model.schema m.Model.initial with
  | Error e -> Error e
  | Ok (ctx, initial) -> (
      let lowering = Ground.lowering ?deadline ctx in
      match Ground.system lowering initial m.Model.transitions with
      | exception Ground.Too_big ->
          Error "its guards read too many cells to be worked out one by one"
      | sys ->
          lowering.Ground.deadline <- infinity;
          let can = Ground.attainable sys in
          let simplify = Ground.simplify can in
          let moves =
            List.filter_map
              (fun (mv : Ground.move) ->
                match simplify mv.Ground.guard with
                | Ground.False -> None
                | guard -> Some { mv with Ground.guard })
              sys.Ground.moves
          in
          Ok
            {
              model = m;
              ctx;
              initial;
              lowering;
              can;
              sys = { sys with Ground.moves };
              total = Array.length sys.Ground.sizes;
              diagrams = [];
              tables = [];
            })

(* Does the model have more than [max] states? A small model is simply listed,
   and the listing returned. For a larger one [Search] counts far quicker than
   [Space.explore]; [`Unsure] when a few seconds of that do not settle it, which
   leaves it to the full search. *)
let first_look ?(max = Space.cap) (m : Model.t) :
    [ `Listed of Space.t | `Exceeds | `Unsure ] =
  match Space.explore ~max:(min max 5_000) m with
  | Ok sp -> `Listed sp
  | Error (`Model _) -> `Unsure
  | Error (`Cutoff _) -> (
      let deadline = Sys.time () +. 4. in
      match prepare ~deadline:(deadline -. 3.) m with
      | Error _ -> `Unsure
      | Ok t -> (
          match Search.run ~max ~deadline t.sys Ground.False with
          | Search.Stopped _, n when n >= max -> `Exceeds
          | _ -> `Unsure))

(* --- routes ----------------------------------------------------------------- *)

let label i (tr : Model.transition) =
  match tr.Model.name with Some n -> n | None -> "#" ^ string_of_int i

(* The route on the whole model, or [None] if it is not one or does not end
   where it should, which would be a bug in a technique. *)
let replay (t : t) (goal : State.t -> bool) (route : int list) :
    step list option =
  let trs = Array.of_list t.model.Model.transitions in
  let rec go s acc = function
    | [] -> if goal s then Some (List.rev acc) else None
    | i :: rest -> (
        let tr = trs.(i) in
        if not (Eval.guard_holds t.ctx s [] tr.Model.when_) then None
        else
          match Eval.apply t.ctx s tr.Model.effects with
          | `Next after ->
              go after
                ({
                   move = label i tr;
                   origin = tr.Model.origin;
                   before = s;
                   after;
                 }
                :: acc)
                rest
          | `Gap _ | `Blocked -> None)
  in
  go t.initial [] route

let reached t goal ~shortest ~how route =
  match replay t goal route with
  | Some steps -> Reached { route = Some steps; shortest; how }
  | None ->
      Open
        "a route was found but does not replay on the full model: a bug in \
         writ, please report it"

(* --- one question ----------------------------------------------------------- *)

let size keep = Array.fold_left (fun n b -> if b then n + 1 else n) 0 keep
let covers big small = Array.for_all2 (fun b s -> b || not s) big small

(* The alternatives of a question, grouped by the cells they depend on, the
   fewest cells first. "Can some task write twice?" asks about each task, and
   each depends on its own part of the model. *)
let split (t : t) (f : Ground.form) : (bool array * Ground.form) list =
  let parts = match f with Ground.Or fs -> fs | f -> [ f ] in
  let tbl = Hashtbl.create 16 and order = ref [] in
  List.iter
    (fun p ->
      let keep = Slice.cone t.sys p in
      let key = String.init t.total (fun i -> if keep.(i) then '1' else '0') in
      match Hashtbl.find_opt tbl key with
      | Some (_, ps) -> Hashtbl.replace tbl key (keep, p :: ps)
      | None ->
          order := key :: !order;
          Hashtbl.replace tbl key (keep, [ p ]))
    parts;
  List.rev_map
    (fun key ->
      let keep, ps = Hashtbl.find tbl key in
      (keep, Ground.disj (List.rev ps)))
    !order
  |> List.stable_sort (fun (a, _) (b, _) -> Int.compare (size a) (size b))

type first =
  | Settled of answer
  | Left of (bool array * Ground.form) list
      (** the alternatives whose part was too big to search *)

(* Step 1. The searches share [max] states between them. *)
let sliced (t : t) ~max ~deadline (goal : State.t -> bool) (f : Ground.form) :
    first =
  let groups = split t f in
  let max = Stdlib.max 1000 (max / Stdlib.max 1 (List.length groups)) in
  let best = ref None and left = ref [] in
  let cells = ref 0 and states = ref 0 in
  let shortest_so_far () =
    match !best with Some (r, _) -> List.length r | None -> max_int
  in
  List.iter
    (fun (keep, f) ->
      let s = Slice.cut t.sys keep in
      (* Only a shorter route than the one in hand is of any use. *)
      let depth = shortest_so_far () - 1 in
      if depth >= 0 then
        match
          Search.run ~max ~deadline ~depth s.Slice.sys (Slice.restate s f)
        with
        | Search.Found r, n ->
            best := Some (r, Slice { cells = size keep; states = n })
        | Search.Exhausted, n ->
            cells := !cells + size keep;
            states := !states + n
        | Search.Stopped d, _ -> left := (d, (keep, f)) :: !left)
    groups;
  match !best with
  | Some (route, how) ->
      let shortest =
        List.for_all (fun (d, _) -> d >= List.length route - 1) !left
      in
      Settled (reached t goal ~shortest ~how route)
  | None when !left = [] ->
      Settled (Unreachable (Slice { cells = !cells; states = !states }))
  | None -> Left (List.rev_map snd !left)

(* What [cache] holds for these cells, else what [build] makes of them. *)
let covering cache keep =
  List.find_opt
    (fun (k, _, x) -> k = keep || (Option.is_some x && covers k keep))
    cache
  |> Option.map (fun (_, s, x) -> (s, x))

(* Steps 2 to 4, on the part all the leftover alternatives need together. A
   diagram is usually done at once or not at all, so it gets a [quick] turn, then
   guided search does, and only then does either get the time that is left. *)
let hard (t : t) ~deadline ~quick (goal : State.t -> bool)
    (left : (bool array * Ground.form) list) : answer =
  let keep =
    List.fold_left
      (fun a (k, _) -> Array.map2 ( || ) a k)
      (Array.make t.total false) left
  in
  let f = Ground.disj (List.map snd left) in
  let cells = size keep in
  let slice = lazy (Slice.cut t.sys keep) in
  let ( |? ) a b = match a with Some _ -> a | None -> b () in
  let guided until () =
    let s = Lazy.force slice in
    Guided.run ~deadline:(Float.min until deadline) s.Slice.sys
      (Slice.restate s f)
    |> Option.map (reached t goal ~shortest:false ~how:(Guided { cells }))
  in
  let diagram ~last until () =
    let s, d =
      match covering t.diagrams keep with
      | Some e -> e
      | None ->
          let s = Lazy.force slice in
          let d =
            Diagram.explore ~deadline:(Float.min until deadline) s.Slice.sys
          in
          if last || Option.is_some d then
            t.diagrams <- (keep, s, d) :: t.diagrams;
          (s, d)
    in
    Option.bind d (fun d ->
        Diagram.reaches d ~deadline s.Slice.sys (Slice.restate s f)
        |> Option.map (fun yes ->
            let how =
              Diagram
                {
                  cells = List.length s.Slice.cells;
                  states = Diagram.count d d.Diagram.reach;
                }
            in
            if yes then
              Option.get
                ( guided deadline () |? fun () ->
                  Some (Reached { route = None; shortest = false; how }) )
            else Unreachable how))
  in
  let pairs () =
    let s, p =
      match covering t.tables keep with
      | Some e -> e
      | None ->
          let s = Lazy.force slice in
          let p = Pairs.build ~deadline s.Slice.sys in
          t.tables <- (keep, s, p) :: t.tables;
          (s, p)
    in
    match p with
    | Some p when Pairs.excludes ~deadline p (Slice.restate s f) ->
        Some (Unreachable (Pairs { cells = List.length s.Slice.cells }))
    | _ -> None
  in
  let now = Sys.time () in
  let answer =
    diagram ~last:false (now +. quick) ()
    |? guided (now +. (2. *. quick))
    |? diagram ~last:true (now +. ((deadline -. now) *. 0.6))
    |? pairs |? guided deadline
  in
  match answer with
  | Some a -> a
  | None ->
      Open
        ("too large: it depends on " ^ string_of_int cells ^ " of "
       ^ string_of_int t.total ^ " cells")

type question = {
  can_happen : Ground.form Lazy.t;
  test : State.t -> bool;  (** the same, on a state *)
}

let formula (t : t) (g : Model.guard) : question =
  {
    can_happen = lazy (Ground.question t.lowering g);
    test = (fun s -> Eval.guard_holds t.ctx s [] g);
  }

let violation (t : t) (eq : Schema.equation) : question =
  {
    can_happen = lazy (Ground.neg (Ground.law t.lowering eq));
    test = (fun s -> not (Eval.eq_holds t.ctx s eq));
  }

(* Every question's answer, within [budget] seconds of CPU time in all. The
   easy ones go first, so that a hard one cannot starve them, and they share
   [max] states: a model with many questions is not listed many times over. *)
let ask ?(budget = budget) ?(max = Space.cap) (t : t) (qs : question list) :
    answer list =
  let stop = Sys.time () +. budget in
  let max = Stdlib.max (min max 2000) (max / Stdlib.max 1 (List.length qs)) in
  let rec first = function
    | [] -> []
    | q :: rest ->
        let now = Sys.time () in
        let deadline = now +. ((stop -. now) /. 4.) in
        t.lowering.Ground.deadline <- deadline;
        let r =
          match Lazy.force q.can_happen with
          | exception Ground.Too_big ->
              Settled
                (Open "it reads too many cells to be worked out one by one")
          | f -> sliced t ~max ~deadline q.test (Ground.simplify t.can f)
        in
        (q, r) :: first rest
  in
  let firsts = first qs in
  let waiting =
    ref
      (List.length
         (List.filter (function _, Left _ -> true | _ -> false) firsts))
  in
  List.map
    (fun (q, r) ->
      match r with
      | Settled a -> a
      | Left left ->
          let remaining = Float.max 0. (stop -. Sys.time ()) in
          let share = remaining /. float_of_int !waiting in
          decr waiting;
          hard t
            ~deadline:(Sys.time () +. Float.max share (remaining /. 2.))
            ~quick:(Float.min 5. (share /. 4.))
            q.test left)
    firsts

(* --- a whole report --------------------------------------------------------- *)

(* The initial state alone, for the parts of the engine that read a
   [Space.t] but need no more than its context and its start. *)
let start (t : t) : Space.t =
  {
    Space.ctx = t.ctx;
    states = [| t.initial |];
    index = State.M.singleton t.initial 0;
    edges = [];
    initial = t.initial;
    dist = State.M.singleton t.initial 0;
    parent = State.M.empty;
    transitions = t.model.Model.transitions;
  }

type outcome =
  | Holds of answer
  | Fails of answer
  | Not_applicable of string
  | Unknown of string

type law = { name : string; breakers : string list; violated : answer }

type report = {
  laws : law list;  (** as [Observe.laws]: those a move could break *)
  props : (Claims.property * outcome) list;
  unadmitted : (string * string) list;
  stale : (string * string) list;
  queries : (Claims.query * (string * string) list list) list;
      (** at the initial situation *)
}

(* Is there anything here to answer? The size alone is not a question. *)
let asks (m : Model.t) (claims : Claims.t option) : bool =
  m.Model.schema.Schema.equations <> []
  || match claims with Some c -> c.Claims.props <> [] | None -> false

let outcome (p : Claims.property) (a : answer) : outcome =
  match (p.Claims.modality, a) with
  | _, Open why -> Unknown why
  | Claims.Possible, Reached _ | Claims.Never, Unreachable _ -> Holds a
  | _ -> Fails a

let report ?budget ?max (t : t) (claims : Claims.t option) : report =
  let sp = start t in
  let eqs = t.model.Model.schema.Schema.equations in
  let props = match claims with Some c -> c.Claims.props | None -> [] in
  (* What a property comes to before any search, or the question it asks. *)
  let ready (p : Claims.property) =
    let known =
      List.filter_map (fun (tr : Model.transition) -> tr.Model.name)
    in
    let missing =
      match p.Claims.modality with
      | Claims.Inevitable fair ->
          let known = known t.model.Model.transitions in
          List.find_opt (fun m -> not (List.mem m known)) fair
      | _ -> None
    in
    if not (Checker.guard_ok t.ctx [] p.Claims.formula) then
      Error
        (Not_applicable ("schema lacks structure named by " ^ p.Claims.name))
    else
      match (missing, p.Claims.modality) with
      | Some m, _ -> Error (Not_applicable ("model has no move named " ^ m))
      | None, (Claims.Never | Claims.Possible) ->
          Ok (formula t p.Claims.formula)
      | None, Claims.Live ->
          Error (Unknown "`live` is not answered past the state limit yet")
      | None, Claims.Inevitable _ ->
          Error
            (Unknown "`inevitable` is not answered past the state limit yet")
  in
  let ready = List.map (fun p -> (p, ready p)) props in
  let answers =
    ask ?budget ?max t
      (List.map (violation t) eqs
      @ List.filter_map (fun (_, r) -> Result.to_option r) ready)
  in
  let rec laws eqs answers =
    match (eqs, answers) with
    | (eq : Schema.equation) :: eqs, violated :: rest ->
        let breakers =
          List.filter_map
            (fun tr ->
              if Observe.can_break tr eq then Some (Observe.tr_name tr)
              else None)
            sp.Space.transitions
        in
        let ls, rest = laws eqs rest in
        let quiet =
          breakers = []
          && match violated with Unreachable _ -> true | _ -> false
        in
        ( (if quiet then ls
           else { name = eq.Schema.name; breakers; violated } :: ls),
          rest )
    | _ -> ([], answers)
  in
  let laws, answers = laws eqs answers in
  let rec settle ready answers =
    match (ready, answers) with
    | (p, Error o) :: ready, _ -> (p, o) :: settle ready answers
    | (p, Ok _) :: ready, a :: answers ->
        (p, outcome p a) :: settle ready answers
    | _ -> []
  in
  let on f = match claims with Some c -> f c | None -> [] in
  {
    laws;
    props = settle ready answers;
    unadmitted = on (Observe.unadmitted sp);
    stale = on (Observe.stale sp);
    queries =
      on (fun c -> List.map (fun q -> (q, Query.run sp q ())) c.Claims.queries);
  }

(* A finding, or a question left open, which must never read as a pass. *)
let failed (r : report) : bool =
  r.unadmitted <> [] || r.stale <> []
  || List.exists
       (fun l -> match l.violated with Unreachable _ -> false | _ -> true)
       r.laws
  || List.exists
       (fun (_, o) -> match o with Holds _ -> false | _ -> true)
       r.props

(* The situation a verdict points at, as [Report.singled_out]. *)
let singled_out (t : t) : outcome -> State.t option = function
  | Holds (Reached { route = Some r; _ })
  | Fails (Reached { route = Some r; _ }) ->
      Some (match List.rev r with [] -> t.initial | last :: _ -> last.after)
  | _ -> None

let shown (t : t) (r : report) (p : Claims.property) (o : outcome) :
    (Claims.query * (string * string) list list) list =
  match singled_out t o with
  | None -> []
  | Some st ->
      List.filter_map
        (fun name ->
          List.find_opt
            (fun ((q : Claims.query), _) -> q.Claims.name = name)
            r.queries
          |> Option.map (fun (q, _) -> (q, Query.run (start t) q ~at:st ())))
        p.Claims.show
