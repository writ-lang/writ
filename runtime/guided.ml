(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Ground

(* Guided search: try first the moves that seem to lead to the goal. It finds
   a route quickly when there is one and can never show there is none.

   The estimate is the FF heuristic from automated planning (Hoffmann and
   Nebel 2001): pretend a cell keeps every value it has ever held, plan a route
   in that easier world, and count its moves. The moves of that plan that can
   be made now are tried before the others. *)

(* A formula over facts ("cell c holds v" is fact [base.(c) + v]) with the
   negations pushed into the leaves: a leaf is any one of several facts. *)
type need = All of need array | Any of need array | One of int array

type t = {
  base : int array;
  facts : int;
  moves : Search.fired array;
  needs : need array;  (** each move's guard *)
  adds : int array array;  (** the facts each move makes true *)
  users : int list array;  (** the moves whose guard mentions a fact *)
  goal : need;
}

let rec need base (sizes : int array) sign (f : form) : need =
  match f with
  | True -> if sign then All [||] else Any [||]
  | False -> if sign then Any [||] else All [||]
  | Atom (c, v) ->
      if sign then One [| base.(c) + v |]
      else
        One
          (Array.of_list
             (List.filter_map
                (fun w -> if w = v then None else Some (base.(c) + w))
                (List.init sizes.(c) Fun.id)))
  | Not f -> need base sizes (not sign) f
  | And fs | Or fs ->
      let ns = Array.of_list (List.map (need base sizes sign) fs) in
      let all = match f with And _ -> sign | _ -> not sign in
      if all then All ns else Any ns

let rec iter_facts f = function
  | One fs -> Array.iter f fs
  | All ns | Any ns -> Array.iter (iter_facts f) ns

let prepare (sys : Ground.t) (goal : form) : t =
  let n = Array.length sys.sizes in
  let base = Array.make n 0 in
  for c = 1 to n - 1 do
    base.(c) <- base.(c - 1) + sys.sizes.(c - 1)
  done;
  let facts = Array.fold_left ( + ) 0 sys.sizes in
  let moves = Search.compile_moves sys in
  let needs =
    Array.of_list
      (List.map (fun (m : move) -> need base sys.sizes true m.guard) sys.moves)
  in
  let users = Array.make facts [] in
  Array.iteri
    (fun i nd ->
      let seen = Hashtbl.create 16 in
      iter_facts
        (fun f ->
          if not (Hashtbl.mem seen f) then begin
            Hashtbl.replace seen f ();
            users.(f) <- i :: users.(f)
          end)
        nd)
    needs;
  {
    base;
    facts;
    moves;
    needs;
    adds =
      Array.map
        (fun (m : Search.fired) ->
          Array.map (fun (c, v) -> base.(c) + v) m.Search.writes)
        moves;
    users;
    goal = need base sys.sizes true goal;
  }

exception Timeout

let far = max_int / 4

let rec cost (at : int array) = function
  | One fs -> Array.fold_left (fun a f -> min a at.(f)) far fs
  | Any ns -> Array.fold_left (fun a n -> min a (cost at n)) far ns
  | All ns -> Array.fold_left (fun a n -> min far (a + cost at n)) 0 ns

(* The length of a plan in the easier world and the moves of it that can be
   made now, or [None] if even that world cannot reach the goal, so neither can
   this one. *)
let estimate ~deadline (h : t) (s : string) : (int * bool array) option =
  let at = Array.make h.facts far and by = Array.make h.facts (-1) in
  Array.iteri (fun c b -> at.(b + Search.get s c) <- 0) h.base;
  let n = Array.length h.moves in
  let queued = Array.make n true and todo = Queue.create () in
  for i = 0 to n - 1 do
    Queue.add i todo
  done;
  let pops = ref 0 in
  while not (Queue.is_empty todo) do
    incr pops;
    if !pops land 63 = 0 && Sys.time () > deadline then raise Timeout;
    let i = Queue.pop todo in
    queued.(i) <- false;
    let c = cost at h.needs.(i) in
    if c < far then
      Array.iter
        (fun f ->
          if c + 1 < at.(f) then begin
            at.(f) <- c + 1;
            by.(f) <- i;
            List.iter
              (fun j ->
                if not queued.(j) then begin
                  queued.(j) <- true;
                  Queue.add j todo
                end)
              h.users.(f)
          end)
        h.adds.(i)
  done;
  if cost at h.goal >= far then None
  else begin
    let planned = Array.make n false and wanted = Array.make h.facts false in
    let length = ref 0 in
    let best f xs =
      Array.fold_left (fun a x -> if f x < f a then x else a) xs.(0) xs
    in
    let rec want f =
      if not wanted.(f) then begin
        wanted.(f) <- true;
        let i = by.(f) in
        if i >= 0 && not planned.(i) then begin
          planned.(i) <- true;
          incr length;
          meet h.needs.(i)
        end
      end
    and meet = function
      | One fs -> want (best (fun f -> at.(f)) fs)
      | Any ns -> meet (best (cost at) ns)
      | All ns -> Array.iter meet ns
    in
    meet h.goal;
    Some (!length, planned)
  end

(* States waiting to be expanded, by estimate, first in first out. *)
module Buckets = struct
  type 'a t = { mutable rows : 'a Queue.t array; mutable low : int }

  let create () = { rows = Array.init 64 (fun _ -> Queue.create ()); low = 0 }

  let add b k x =
    let n = Array.length b.rows in
    if k >= n then
      b.rows <-
        Array.append b.rows (Array.init (k + 1) (fun _ -> Queue.create ()));
    Queue.add x b.rows.(k);
    if k < b.low then b.low <- k

  let rec take b =
    if b.low >= Array.length b.rows then None
    else
      match Queue.take_opt b.rows.(b.low) with
      | Some x -> Some x
      | None ->
          b.low <- b.low + 1;
          take b
end

(* A route to the goal, as transition positions, not necessarily a shortest
   one. [max] bounds the states kept. *)
let run ?(max = 1_000_000) ?(deadline = infinity) (sys : Ground.t) (goal : form)
    : int list option =
  let h = prepare sys goal in
  let is_goal = Search.compile goal in
  let from = Search.H.create 4096 in
  let rec route s acc =
    match Search.H.find from s with
    | None -> acc
    | Some (p, tr) -> route p (tr :: acc)
  in
  let init = Search.pack sys.init in
  Search.H.replace from init None;
  let exception Done of int list option in
  (* Two queues, taken in turn: every state, and those reached by a planned
     move, which get extra turns whenever the estimate improves. *)
  let every = Buckets.create () and planned = Buckets.create () in
  let best = ref max_int and bonus = ref 0 and tick = ref 0 in
  let expanded = Search.H.create 4096 in
  let expand s =
    if not (Search.H.mem expanded s) then begin
      Search.H.replace expanded s ();
      match estimate ~deadline h s with
      | None -> ()
      | Some (est, plan) ->
          if est < !best then begin
            best := est;
            bonus := !bonus + 100
          end;
          Array.iteri
            (fun i (m : Search.fired) ->
              if m.Search.enabled s then begin
                let s' = Search.fire m s in
                if not (Search.H.mem from s') then begin
                  Search.H.replace from s' (Some (s, m.Search.tr));
                  if is_goal s' then raise (Done (Some (route s' [])));
                  if Search.H.length from > max then raise (Done None);
                  Buckets.add every est s';
                  if plan.(i) then Buckets.add planned est s'
                end
              end)
            h.moves
    end
  in
  try
    if is_goal init then raise (Done (Some []));
    expand init;
    while true do
      if Sys.time () > deadline then raise (Done None);
      incr tick;
      let first, second =
        if !bonus > 0 || !tick land 1 = 0 then (planned, every)
        else (every, planned)
      in
      if !bonus > 0 then decr bonus;
      match Buckets.take first with
      | Some s -> expand s
      | None -> (
          match Buckets.take second with
          | Some s -> expand s
          | None -> raise (Done None))
    done;
    None
  with
  | Done r -> r
  | Timeout -> None
