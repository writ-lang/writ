(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Ground

(* Breadth-first search of a lowered system: [Space.explore] for one yes/no
   question, on packed states and without keeping the edges. *)

(* A state is two bytes per cell. *)
let pack (s : int array) : string =
  let b = Bytes.create (2 * Array.length s) in
  Array.iteri (fun i v -> Bytes.set_uint16_le b (2 * i) v) s;
  Bytes.unsafe_to_string b

let get (s : string) c = String.get_uint16_le s (2 * c)

module H = Hashtbl.Make (struct
  type t = string

  let equal = String.equal

  (* Hashtbl.hash need not read all of a long key; this does. *)
  let hash s =
    let h = ref 0 in
    for i = 0 to (String.length s / 2) - 1 do
      h := !h * 1000003 lxor String.get_uint16_le s (2 * i)
    done;
    !h lxor (!h lsr 31) land max_int
end)

(* A formula as a closure over packed states. *)
let rec compile (f : form) : string -> bool =
  match f with
  | True -> fun _ -> true
  | False -> fun _ -> false
  | Atom (c, v) -> fun s -> get s c = v
  | Not (Atom (c, v)) -> fun s -> get s c <> v
  | Not f ->
      let f = compile f in
      fun s -> not (f s)
  | And fs ->
      let fs = Array.of_list (List.map compile fs) in
      fun s -> Array.for_all (fun f -> f s) fs
  | Or fs ->
      let fs = Array.of_list (List.map compile fs) in
      fun s -> Array.exists (fun f -> f s) fs

type fired = { tr : int; enabled : string -> bool; writes : (int * int) array }

let compile_moves (sys : Ground.t) : fired array =
  Array.of_list
    (List.map
       (fun (m : move) ->
         {
           tr = m.tr;
           enabled = compile m.guard;
           writes = Array.of_list m.writes;
         })
       sys.moves)

let fire (m : fired) (s : string) : string =
  let b = Bytes.of_string s in
  Array.iter (fun (c, v) -> Bytes.set_uint16_le b (2 * c) v) m.writes;
  Bytes.unsafe_to_string b

type result =
  | Found of int list  (** a shortest route, as transition positions *)
  | Exhausted  (** every state was seen and none is a goal *)
  | Stopped of int
      (** gave up; no goal is reachable in this many moves or fewer *)

(* [depth] bounds the route length looked for: past it the answer is
   [Stopped depth]. [deadline] is in [Sys.time] seconds. Returns the number of
   states seen as well. *)
let run ?(max = Space.cap) ?(deadline = infinity) ?(depth = max_int)
    (sys : Ground.t) (goal : form) : result * int =
  let moves = compile_moves sys and goal = compile goal in
  let seen = H.create 4096 in
  (* state, how it was reached: (parent's position, transition) *)
  let states = ref (Array.make 1024 "")
  and from = ref (Array.make 1024 (-1, -1))
  and count = ref 0 in
  let push s p =
    if !count = Array.length !states then begin
      let grow a x = Array.append a (Array.make (Array.length a) x) in
      states := grow !states "";
      from := grow !from (-1, -1)
    end;
    H.replace seen s ();
    !states.(!count) <- s;
    !from.(!count) <- p;
    incr count
  in
  let rec route i acc =
    match !from.(i) with -1, _ -> acc | p, tr -> route p (tr :: acc)
  in
  let exception Done of result in
  let init = pack sys.init in
  push init (-1, -1);
  let result =
    try
      if goal init then raise (Done (Found []));
      let next = ref 0 and level = ref 0 and level_end = ref 1 in
      while !next < !count do
        if !next = !level_end then begin
          incr level;
          level_end := !count
        end;
        (* Every state within [level] moves has been tested by now. *)
        if !level >= depth then raise (Done (Stopped !level));
        if !next land 15 = 0 && Sys.time () > deadline then
          raise (Done (Stopped !level));
        let i = !next in
        incr next;
        let s = !states.(i) in
        Array.iter
          (fun m ->
            if m.enabled s then begin
              let s' = fire m s in
              if not (H.mem seen s') then begin
                if goal s' then raise (Done (Found (route i [ m.tr ])));
                if !count >= max then raise (Done (Stopped !level));
                push s' (i, m.tr)
              end
            end)
          moves
      done;
      Exhausted
    with Done r -> r
  in
  (result, !count)
