(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

open Ground

(* Decision diagrams: a set of states held as a graph that asks one cell per
   level and shares every identical part, so a small graph can stand for
   billions of states. The reachable set is computed by saturation (Ciardo,
   Lüttgen, Siminiceanu 2001): moves are fired from the bottom level up, each
   as far as it will go before the next level is touched.

   Level 0 is the end of every path; node 0 is the empty set and node 1 the
   full one. In a set of states a path visits every level. In a guard it may
   skip levels, meaning that any value will do. *)

exception Too_large
exception Timeout

(* A map from non-negative int to int, open addressing: the caches hold
   millions of entries. *)
module Imap = struct
  type t = {
    mutable keys : int array;
    mutable vals : int array;
    mutable used : int;
  }

  let create () =
    { keys = Array.make 4096 (-1); vals = Array.make 4096 0; used = 0 }

  let slot keys k =
    let mask = Array.length keys - 1 in
    let h = k * 0x2545F4914F6CDD1D in
    let i = ref (h lxor (h lsr 32) land mask) in
    while keys.(!i) <> -1 && keys.(!i) <> k do
      i := (!i + 1) land mask
    done;
    !i

  let find t k =
    let i = slot t.keys k in
    if t.keys.(i) = k then t.vals.(i) else -1

  let rec set t k v =
    if 2 * t.used >= Array.length t.keys then begin
      let ks = t.keys and vs = t.vals in
      t.keys <- Array.make (2 * Array.length ks) (-1);
      t.vals <- Array.make (2 * Array.length ks) 0;
      t.used <- 0;
      Array.iteri (fun i k -> if k <> -1 then set t k vs.(i)) ks
    end;
    let i = slot t.keys k in
    if t.keys.(i) = -1 then t.used <- t.used + 1;
    t.keys.(i) <- k;
    t.vals.(i) <- v
end

module Unique = Hashtbl.Make (struct
  type t = int * int array

  let equal (l, a) (m, b) =
    l = m
    && Array.length a = Array.length b
    &&
    let rec go i = i < 0 || (a.(i) = b.(i) && go (i - 1)) in
    go (Array.length a - 1)

  let hash (l, a) =
    let h = Array.fold_left (fun h x -> h * 1000003 lxor x) l a in
    h lxor (h lsr 29) land max_int
end)

type event = {
  guard : int;
  writes : int array;  (** the value written at each level, or -1 *)
  low : int;  (** the lowest level written *)
}

type t = {
  level_of : int array;  (** each cell's level, from 1 *)
  mutable level : int array;  (** per node *)
  mutable kids : int array array;
  mutable nodes : int;
  unique : int Unique.t;
  unions : Imap.t;
  fires : Imap.t;
  saturated : Imap.t;
  mutable max_nodes : int;
  mutable deadline : float;
  mutable steps : int;
  mutable events : event array;
  mutable at_level : int list array;  (** the events whose top level it is *)
  mutable reach : int;  (** the reachable states *)
}

(* Node ids fit in 24 bits, so that a cache key packs into one int. *)
let node_limit = 1 lsl 23
let event_limit = 1 lsl 13

let node t level kids =
  match Unique.find_opt t.unique (level, kids) with
  | Some n -> n
  | None ->
      let n = t.nodes in
      if n >= t.max_nodes then raise Too_large;
      if n = Array.length t.level then begin
        t.level <- Array.append t.level (Array.make n 0);
        t.kids <- Array.append t.kids (Array.make n [||])
      end;
      t.level.(n) <- level;
      t.kids.(n) <- kids;
      t.nodes <- n + 1;
      Unique.add t.unique (level, kids) n;
      n

let all_same a = Array.for_all (fun x -> x = a.(0)) a
let is_empty a = Array.for_all (fun x -> x = 0) a

(* A node of a set of states, and one of a guard. *)
let set_node t level kids = if is_empty kids then 0 else node t level kids

let guard_node t level kids =
  if all_same kids then kids.(0) else node t level kids

let clock t =
  t.steps <- t.steps + 1;
  if t.steps land 1023 = 0 && Sys.time () > t.deadline then raise Timeout

(* --- guards ----------------------------------------------------------------- *)

(* [op] is 0 for and, 1 for or. *)
let rec combine t memo op a b =
  if a = b then a
  else if op = 0 && (a = 0 || b = 0) then 0
  else if op = 0 && a = 1 then b
  else if op = 0 && b = 1 then a
  else if op = 1 && (a = 1 || b = 1) then 1
  else if op = 1 && a = 0 then b
  else if op = 1 && b = 0 then a
  else
    let a, b = if a < b then (a, b) else (b, a) in
    let key = (((a lsl 24) lor b) lsl 1) lor op in
    let r = Imap.find memo key in
    if r >= 0 then r
    else begin
      clock t;
      let la = t.level.(a) and lb = t.level.(b) in
      let l = max la lb in
      let ka = t.kids.(a) and kb = t.kids.(b) in
      let n = Array.length (if la = l then ka else kb) in
      let r =
        guard_node t l
          (Array.init n (fun i ->
               combine t memo op
                 (if la = l then ka.(i) else a)
                 (if lb = l then kb.(i) else b)))
      in
      Imap.set memo key r;
      r
    end

(* Combined pairwise rather than left to right, so that long lists of
   unrelated conditions stay small on the way. *)
let rec combine_all t memo op = function
  | [] -> if op = 0 then 1 else 0
  | [ x ] -> x
  | xs ->
      let rec pairs = function
        | a :: b :: rest -> combine t memo op a b :: pairs rest
        | rest -> rest
      in
      combine_all t memo op (pairs xs)

let guard_of t memo (sizes : int array) : form -> int =
  let rec go sign = function
    | True -> if sign then 1 else 0
    | False -> if sign then 0 else 1
    | Atom (c, v) ->
        let kids =
          Array.init sizes.(c) (fun i -> if i = v = sign then 1 else 0)
        in
        guard_node t t.level_of.(c) kids
    | Not f -> go (not sign) f
    | And fs ->
        combine_all t memo (if sign then 0 else 1) (List.map (go sign) fs)
    | Or fs ->
        combine_all t memo (if sign then 1 else 0) (List.map (go sign) fs)
  in
  go true

(* --- sets of states --------------------------------------------------------- *)

let rec union t a b =
  if a = b || b = 0 then a
  else if a = 0 then b
  else
    let a, b = if a < b then (a, b) else (b, a) in
    let key = (a lsl 24) lor b in
    let r = Imap.find t.unions key in
    if r >= 0 then r
    else begin
      clock t;
      let ka = t.kids.(a) and kb = t.kids.(b) in
      let r =
        node t t.level.(a)
          (Array.init (Array.length ka) (fun i -> union t ka.(i) kb.(i)))
      in
      Imap.set t.unions key r;
      r
    end

(* The successors of [s] by event [e], whose guard from here down is [g], one
   array of kids. [below] continues a level down. *)
let step t (e : event) s g below =
  let l = t.level.(s) in
  let ks = t.kids.(s) in
  let split = t.level.(g) = l in
  let kg = t.kids.(g) in
  let moved i = below ks.(i) (if split then kg.(i) else g) in
  let n = Array.length ks in
  let w = e.writes.(l) in
  if w < 0 then Array.init n moved
  else begin
    let all = ref 0 in
    for i = 0 to n - 1 do
      all := union t !all (moved i)
    done;
    let r = Array.make n 0 in
    r.(w) <- !all;
    r
  end

(* [saturate t s]: everything reachable from [s] by moves that touch only its
   level and those below. *)
let rec saturate t s =
  if s <= 1 then s
  else
    let r = Imap.find t.saturated s in
    if r >= 0 then r
    else begin
      clock t;
      let l = t.level.(s) in
      let cur = ref (set_node t l (Array.map (saturate t) t.kids.(s))) in
      let again = ref true in
      while !again do
        let before = !cur in
        List.iter
          (fun id ->
            let e = t.events.(id) in
            let next = set_node t l (step t e !cur e.guard (fire t id e)) in
            cur := union t !cur next)
          t.at_level.(l);
        again := !cur <> before
      done;
      Imap.set t.saturated s !cur;
      Imap.set t.saturated !cur !cur;
      !cur
    end

(* The successors by [e] of the part of a state below the level it starts at,
   saturated again on the way back up. *)
and fire t id e s g =
  if s = 0 || g = 0 then 0
  else if g = 1 && t.level.(s) < e.low then s
  else
    let key = (((s lsl 24) lor g) lsl 13) lor id in
    let r = Imap.find t.fires key in
    if r >= 0 then r
    else begin
      clock t;
      let r =
        saturate t (set_node t t.level.(s) (step t e s g (fire t id e)))
      in
      Imap.set t.fires key r;
      r
    end

(* The states in both a set and a guard. *)
let meet t s g =
  let memo = Imap.create () in
  let rec go s g =
    if s = 0 || g = 0 then 0
    else if g = 1 then s
    else
      let key = (s lsl 24) lor g in
      let r = Imap.find memo key in
      if r >= 0 then r
      else begin
        clock t;
        let l = t.level.(s) in
        let ks = t.kids.(s) in
        let kg = t.kids.(g) and split = t.level.(g) = l in
        let r =
          set_node t l
            (Array.mapi (fun i k -> go k (if split then kg.(i) else g)) ks)
        in
        Imap.set memo key r;
        r
      end
  in
  go s g

(* How many states, as a float: the point is that they are too many. *)
let count t s =
  let memo = Hashtbl.create 1024 in
  let rec go s =
    if s <= 1 then float_of_int s
    else
      match Hashtbl.find_opt memo s with
      | Some r -> r
      | None ->
          let r = Array.fold_left (fun a k -> a +. go k) 0. t.kids.(s) in
          Hashtbl.replace memo s r;
          r
  in
  go s

(* --- which cell to ask first ------------------------------------------------ *)

(* A diagram stays small when cells that depend on one another are close, so
   the orders tried all follow the dependencies: a cell sits above the ones its
   moves read. Cells that depend on each other in a circle stay together. *)
let orders (sys : Ground.t) : int array list =
  let n = Array.length sys.sizes in
  let reads = Array.make n [] in
  List.iter
    (fun (m : move) ->
      let cells = ref (List.map fst m.writes) in
      iter_cells (fun c -> cells := c :: !cells) m.guard;
      let cells = List.sort_uniq compare !cells in
      List.iter
        (fun (c, _) -> reads.(c) <- List.rev_append cells reads.(c))
        m.writes)
    sys.moves;
  let reads = Array.map (List.sort_uniq compare) reads in
  let comp = Space.tarjan n reads in
  let members = Array.make n [] in
  for c = n - 1 downto 0 do
    members.(comp.(c)) <- c :: members.(comp.(c))
  done;
  (* Groups each group reads, itself excluded. *)
  let below g =
    List.concat_map
      (fun c -> List.map (fun d -> comp.(d)) reads.(c))
      members.(g)
    |> List.sort_uniq compare
    |> List.filter (fun h -> h <> g)
  in
  let depth = Array.make n (-1) and walked = ref [] in
  let rec visit g =
    if depth.(g) < 0 then begin
      let hs = below g in
      List.iter visit hs;
      depth.(g) <- List.fold_left (fun d h -> max d (depth.(h) + 1)) 0 hs;
      walked := g :: !walked
    end
  in
  for c = 0 to n - 1 do
    visit comp.(c)
  done;
  let spell gs = Array.of_list (List.concat_map (fun g -> members.(g)) gs) in
  let depth_first = List.rev !walked in
  let by_depth =
    List.stable_sort (fun g h -> Int.compare depth.(g) depth.(h)) depth_first
  in
  let flip a =
    let k = Array.length a in
    Array.init k (fun i -> a.(k - 1 - i))
  in
  (* FORCE (Aloul, Markov, Sakallah 2003): move each cell towards the middle
     of the moves it takes part in, repeatedly. It helps inside one tangle. *)
  let force start =
    let groups =
      List.map
        (fun (m : move) ->
          let cells = ref (List.map fst m.writes) in
          iter_cells (fun c -> cells := c :: !cells) m.guard;
          List.sort_uniq compare !cells)
        sys.moves
      |> List.sort_uniq compare
    in
    let pos = Array.make n 0. in
    let order = ref start in
    for _ = 1 to 30 do
      Array.iteri (fun i c -> pos.(c) <- float_of_int i) !order;
      let sum = Array.make n 0. and k = Array.make n 0 in
      List.iter
        (fun cells ->
          let mid =
            List.fold_left (fun a c -> a +. pos.(c)) 0. cells
            /. float_of_int (max 1 (List.length cells))
          in
          List.iter
            (fun c ->
              sum.(c) <- sum.(c) +. mid;
              k.(c) <- k.(c) + 1)
            cells)
        groups;
      let want =
        Array.mapi
          (fun c s -> if k.(c) = 0 then pos.(c) else s /. float_of_int k.(c))
          sum
      in
      let next = Array.copy !order in
      Array.stable_sort (fun a b -> Float.compare want.(a) want.(b)) next;
      order := next
    done;
    !order
  in
  let first = spell by_depth in
  [ first; spell depth_first; force first; flip first ]
  |> List.fold_left (fun acc o -> if List.mem o acc then acc else o :: acc) []
  |> List.rev

(* --- building --------------------------------------------------------------- *)

let build ~max_nodes ~deadline (sys : Ground.t) (cells : int array) : t =
  let n = Array.length cells in
  if List.length sys.moves > event_limit then raise Too_large;
  let level_of = Array.make n 0 in
  Array.iteri (fun i c -> level_of.(c) <- i + 1) cells;
  let t =
    {
      level_of;
      level = Array.make 4096 0;
      kids = Array.make 4096 [||];
      nodes = 2;
      unique = Unique.create 4096;
      unions = Imap.create ();
      fires = Imap.create ();
      saturated = Imap.create ();
      max_nodes = min max_nodes node_limit;
      deadline;
      steps = 0;
      events = [||];
      at_level = Array.make (n + 1) [];
      reach = 0;
    }
  in
  let memo = Imap.create () in
  let events =
    List.map
      (fun (m : move) ->
        let writes = Array.make (n + 1) (-1) in
        List.iter (fun (c, v) -> writes.(level_of.(c)) <- v) m.writes;
        let levels = List.map (fun (c, _) -> level_of.(c)) m.writes in
        let guard = guard_of t memo sys.sizes m.guard in
        ( { guard; writes; low = List.fold_left min max_int levels },
          List.fold_left max t.level.(guard) levels ))
      sys.moves
  in
  t.events <- Array.of_list (List.map fst events);
  List.iteri
    (fun id ((e : event), top) ->
      if e.guard <> 0 then t.at_level.(top) <- id :: t.at_level.(top))
    events;
  let init = ref 1 in
  Array.iteri
    (fun i c ->
      let kids = Array.make sys.sizes.(c) 0 in
      kids.(sys.init.(c)) <- !init;
      init := node t (i + 1) kids)
    cells;
  t.reach <- saturate t !init;
  t

(* The reachable set, trying each order with a small diagram before allowing
   any of them a large one. [None] when none fits in the time or the space. *)
let explore ?(deadline = infinity) (sys : Ground.t) : t option =
  let orders = orders sys in
  let attempt max_nodes cells =
    match build ~max_nodes ~deadline sys cells with
    | t -> Some t
    | exception Too_large -> None
  in
  try
    List.find_map
      (fun max_nodes -> List.find_map (attempt max_nodes) orders)
      [ 30_000; 300_000; 3_000_000 ]
  with Timeout -> None

(* Is any reachable state one of these? [None] when time ran out. *)
let reaches (t : t) ~deadline (sys : Ground.t) (goal : form) : bool option =
  t.deadline <- deadline;
  t.max_nodes <- node_limit;
  match meet t t.reach (guard_of t (Imap.create ()) sys.sizes goal) with
  | r -> Some (r <> 0)
  | exception (Timeout | Too_large) -> None
