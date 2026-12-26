(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

(* The techniques that answer past the state cap, each held to the full search
   on models small enough for both. Besides each model's own properties they
   are asked for every move's guard, every law's violation and every value of
   every cell, so chains, [some] and vacant cells all come up. A full search
   stopped early is held to the finished one too ([cut_short]).

   Runs on the fixtures and on random models; given arguments, on those models instead:
     dune exec tests/unit/test_beyond.exe -- ../writ-problems/*/*.writ *)

open Writ_data
open Writ_syntax
open Writ_runtime

let asked = ref 0
let model = ref ""

let check what cond =
  if not cond then begin
    print_string ("FAIL: " ^ !model ^ ": " ^ what ^ "\n");
    exit 1
  end

let read_file path =
  match open_in_bin path with
  | exception Sys_error e -> Error e
  | ic ->
      let s = really_input_string ic (in_channel_length ic) in
      close_in ic;
      Ok s

let resolve base name =
  match
    List.find_map
      (fun p -> Result.to_option (read_file p))
      (Writ_loadpath.Load_path.candidates ~base name
      @ [ "../../core/stdlib/" ^ name; "../models/" ^ name ])
  with
  | Some s -> Ok s
  | None -> Error (Writ_loadpath.Load_path.not_found name)

(* The questions, each with the state test it must agree with. *)
let questions (t : Beyond.t) (m : Model.t) (claims : Claims.t option) =
  let named =
    match claims with
    | None -> []
    | Some c ->
        List.filter_map
          (fun (p : Claims.property) ->
            if Checker.guard_ok t.Beyond.ctx [] p.Claims.formula then
              Some (p.Claims.name, Beyond.formula t p.Claims.formula)
            else None)
          c.Claims.props
  in
  let guards =
    List.mapi
      (fun i (tr : Model.transition) ->
        ("guard of " ^ Beyond.label i tr, Beyond.formula t tr.Model.when_))
      m.Model.transitions
  in
  let laws =
    List.map
      (fun (eq : Schema.equation) ->
        ("law " ^ eq.Schema.name, Beyond.violation t eq))
      m.Model.schema.Schema.equations
  in
  let lay = t.Beyond.ctx.State.layout in
  let values =
    List.concat
      (List.init (Array.length lay.State.cells) (fun c ->
           List.init
             (Array.length lay.State.domains.(c))
             (fun v ->
               ( t.Beyond.sys.Ground.names.(c) ^ " value " ^ string_of_int v,
                 {
                   Beyond.can_happen = lazy (Ground.Atom (c, v));
                   test =
                     (fun s -> Value.equal_cell s.(c) lay.State.domains.(c).(v));
                 } ))))
  in
  named @ guards @ laws @ values

(* A search cut short at [partial] settles [p] only as the full one, [sp], does,
   and leaves nothing open that it had seen. *)
let settled_as_full (sp : Space.t) (partial : Space.t) (p : Claims.property) =
  match Checker.settled partial p with
  | Some o ->
      check
        (p.Claims.name ^ ": cut short, as the full search")
        (o = Checker.check sp p)
  | None ->
      let holds s = Eval.guard_holds sp.Space.ctx s [] p.Claims.formula in
      check
        (p.Claims.name ^ ": cut short, open but seen")
        (not (Array.exists holds partial.Space.states))

(* The claims' formulas and every move's guard, each as a [never] and a
   [possible], to a search stopped early, half-way and one state short. *)
let cut_short (m : Model.t) (claims : Claims.t option) (sp : Space.t) =
  let claimed =
    match claims with
    | None -> []
    | Some c ->
        List.map
          (fun (p : Claims.property) -> (p.Claims.name, p.Claims.formula))
          c.Claims.props
  in
  let guards =
    List.mapi
      (fun i (tr : Model.transition) ->
        ("guard of " ^ Beyond.label i tr, tr.Model.when_))
      m.Model.transitions
  in
  let props =
    List.concat_map
      (fun (name, formula) ->
        List.map
          (fun modality ->
            { Claims.name; text = ""; modality; formula; show = [] })
          [ Claims.Never; Claims.Possible ])
      (claimed @ guards)
  in
  let n = Array.length sp.Space.states in
  let stops = if n < 5_000 then [ 1; n / 2; n - 1 ] else [ n / 2 ] in
  List.iter
    (fun max ->
      match Space.explore ~max m with
      | Error (`Cutoff { Space.partial; _ }) ->
          List.iter (settled_as_full sp partial) props
      | _ -> check "cut short: stops" false)
    (List.filter (fun k -> 0 < k && k < n) stops)

let run_model path (m : Model.t) (claims : Claims.t option) =
  model := path;

  match
    ( Space.explore ~max:130_000 m,
      Beyond.prepare ~deadline:(Sys.time () +. 1.) m )
  with
  | Error _, _ -> print_string ("  (skipped, too large: " ^ path ^ ")\n")
  | Ok _, Error e -> print_string ("  (not lowered: " ^ path ^ ": " ^ e ^ ")\n")
  | Ok sp, Ok t ->
      let n = Array.length sp.Space.states in
      cut_short m claims sp;
      let started = Sys.time () in
      let r, seen =
        Search.run ~deadline:(started +. 20.) t.Beyond.sys Ground.False
      in
      if r <> Search.Exhausted then
        print_string ("  (skipped, too slow: " ^ path ^ ")\n")
      else
        let () = check "search: state count" (seen = n) in
        let diagram =
          if Array.length t.Beyond.sys.Ground.sizes = 0 then None
          else Diagram.explore ~deadline:(Sys.time () +. 10.) t.Beyond.sys
        in
        Option.iter
          (fun d ->
            check "diagram: state count"
              (Diagram.count d d.Diagram.reach = float_of_int n))
          diagram;
        let pairs = Pairs.build ~deadline:(Sys.time () +. 10.) t.Beyond.sys in
        let one (name, (q : Beyond.question)) =
          match Lazy.force q.Beyond.can_happen with
          | exception Ground.Too_big ->
              if Array.length Sys.argv > 1 then
                print_string ("  (not lowered: " ^ name ^ ")\n")
          | f -> (
              incr asked;
              let f = Ground.simplify t.Beyond.can f in
              let truth =
                Option.map
                  (fun s -> State.M.find s sp.Space.dist)
                  (Checker.nearest sp q.Beyond.test)
              in
              (* Alone: the slice, with room to finish. *)
              (match
                 Beyond.sliced t ~max:100_000_000 ~deadline:infinity
                   q.Beyond.test f
               with
              | Beyond.Settled (Beyond.Reached { route = Some r; shortest; _ })
                ->
                  check
                    (name ^ ": slice, shortest route")
                    (truth = Some (List.length r) && shortest)
              | Beyond.Settled (Beyond.Unreachable _) ->
                  check (name ^ ": slice says never") (truth = None)
              | _ -> check (name ^ ": slice left open") false);
              (match
                 Guided.run ~max:5_000
                   ~deadline:(Sys.time () +. 1.)
                   t.Beyond.sys f
               with
              | Some r ->
                  check
                    (name ^ ": guided route replays")
                    (Beyond.replay t q.Beyond.test r <> None);
                  check (name ^ ": guided says yes") (truth <> None)
              | None -> ());
              Option.iter
                (fun d ->
                  check (name ^ ": diagram")
                    (Diagram.reaches d ~deadline:infinity t.Beyond.sys f
                    = Some (truth <> None)))
                diagram;
              Option.iter
                (fun p ->
                  if Pairs.excludes p f then
                    check (name ^ ": pairs say never") (truth = None))
                pairs;
              (* Together, with the slice starved so the others must answer. *)
              match Beyond.ask ~budget:4. ~max:1 t [ q ] with
              | [ Beyond.Reached _ ] ->
                  check (name ^ ": answered yes") (truth <> None)
              | [ Beyond.Unreachable _ ] ->
                  check (name ^ ": answered never") (truth = None)
              | _ -> ())
        in
        let qs = questions t m claims in
        let before = Sys.time () in
        List.iter (fun q -> if Sys.time () -. before < 40. then one q) qs;
        if Array.length Sys.argv > 1 then
          Printf.printf "ok %7d states  %-14s %-9s %5.1fs  %s\n%!" n
            (if diagram = None then "no diagram" else "diagram")
            (if pairs = None then "no pairs" else "pairs")
            (Sys.time () -. before)
            path

let run_file path =
  match Loader.read_model (resolve path) path with
  | Error e ->
      (* A library is no model by itself, and some fixtures are broken. *)
      if Array.length Sys.argv > 1 then
        print_string ("  (no model: " ^ path ^ ": " ^ e.Errors.msg ^ ")\n")
  | Ok m ->
      let c = Filename.remove_extension path ^ ".claims" in
      run_model path m
        (if Sys.file_exists c then
           Result.to_option (Loader.read_claims (resolve c) m c)
         else None)

(* --- random models ---------------------------------------------------------- *)

(* Small worlds made mostly of what is easiest to get wrong: chains through
   cells that change and may be vacant, [some] with chains under it, moves that
   write where a chain points, and moves that copy one chain to another. *)
let random_model seed : Model.t =
  let rng = Random.State.make [| seed |] in
  let pick xs = List.nth xs (Random.State.int rng (List.length xs)) in
  let chance k = Random.State.int rng 100 < k in
  let nodes = [ "x"; "y"; "z" ] and colours = [ "red"; "green"; "blue" ] in
  let arrow name cod fixed vacatable : Schema.arrow =
    { name; dom = "node"; cod; fixed; vacatable }
  in
  let arrows =
    [
      arrow "next" "node" false true;
      arrow "peer" "node" true false;
      arrow "col" "colour" false (chance 50);
    ]
  in
  let path env last : Value.path =
    let hops =
      List.init (Random.State.int rng 3) (fun _ ->
          pick [ "next"; "next"; "peer" ])
    in
    { root = pick (env @ nodes); steps = hops @ [ last ] }
  in
  let rec guard env depth : Model.guard =
    match Random.State.int rng (if depth = 0 then 4 else 8) with
    | 0 -> Model.Is (path env "col", Model.Lit (pick colours))
    | 1 -> Model.Is (path env "next", Model.Lit (pick nodes))
    | 2 -> Model.Defined (path env "next")
    | 3 ->
        let a = pick [ "next"; "col" ] in
        Model.Is (path env a, Model.Chain (path env a))
    | 4 -> Model.Not (guard env (depth - 1))
    | 5 -> Model.And [ guard env (depth - 1); guard env (depth - 1) ]
    | 6 -> Model.Or [ guard env (depth - 1); guard env (depth - 1) ]
    | _ ->
        let v = "v" ^ string_of_int depth in
        Model.Some_ (v, "node", guard (v :: env) (depth - 1))
  in
  let effect () =
    match Random.State.int rng 5 with
    | 0 -> Model.Set (path [] "col", Model.Lit (pick colours))
    | 1 -> Model.Set (path [] "next", Model.Lit (pick nodes))
    | 2 -> Model.Vacate (path [] "next")
    | 3 -> Model.Set (path [] "next", Model.Chain (path [] "next"))
    | _ -> Model.Set (path [] "col", Model.Chain (path [] "col"))
  in
  let transition i : Model.transition =
    {
      name = Some ("m" ^ string_of_int i);
      when_ = guard [] 2;
      effects =
        (List.init (1 + Random.State.int rng 2) (fun _ -> effect ())
        @ if chance 5 then [ Model.Gap "silent" ] else []);
      origin = None;
    }
  in
  let cell a src v : Instance.cellref * Value.cell =
    ({ Instance.arrow = a; src }, v)
  in
  let subject = Value.{ root = "node"; steps = [ "next"; "col" ] } in
  {
    schema =
      {
        name = "s";
        types =
          [
            { name = "colour"; flavor = Schema.Enumerated colours; arrows = [] };
            { name = "node"; flavor = Schema.Open; arrows };
          ];
        arrows;
        equations =
          [
            {
              name = "law";
              body = Model.Not (Model.Is (subject, Model.Lit (pick colours)));
              origin = None;
            };
          ];
      };
    initial =
      {
        name = "i";
        schema = "s";
        rosters = [ { ty = "node"; entities = nodes } ];
        valuation =
          List.concat_map
            (fun n ->
              [
                cell "next" n
                  (if chance 40 then Value.Vacant else Value.Filled (pick nodes));
                cell "peer" n (Value.Filled (pick nodes));
                cell "col" n (Value.Filled (pick colours));
              ])
            nodes;
      };
    transitions = List.init (3 + Random.State.int rng 4) transition;
  }

(* --- the reports ------------------------------------------------------------ *)

(* Twenty lamps, each lit and then broken or not: 3^20 states. *)
let lamps : Model.t =
  let n = 20 in
  let lamp i = "l" ^ string_of_int i in
  let is i v = Model.Is ({ root = lamp i; steps = [ "at" ] }, Model.Lit v) in
  let set i v = Model.Set ({ root = lamp i; steps = [ "at" ] }, Model.Lit v) in
  let at : Schema.arrow =
    {
      name = "at";
      dom = "lamp";
      cod = "at-t";
      fixed = false;
      vacatable = false;
    }
  in
  let move name when_ effects : Model.transition =
    { name = Some name; when_; effects; origin = Some name }
  in
  {
    schema =
      {
        name = "lamps";
        types =
          [
            {
              name = "at-t";
              flavor = Schema.Enumerated [ "off"; "lit"; "broken" ];
              arrows = [];
            };
            { name = "lamp"; flavor = Schema.Open; arrows = [ at ] };
          ];
        arrows = [ at ];
        equations = [];
      };
    initial =
      {
        name = "i";
        schema = "lamps";
        rosters = [ { ty = "lamp"; entities = List.init n lamp } ];
        valuation =
          List.init n (fun i ->
              ({ Instance.arrow = "at"; src = lamp i }, Value.Filled "off"));
      };
    transitions =
      List.concat
        (List.init n (fun i ->
             [
               move ("light-" ^ lamp i) (is i "off") [ set i "lit" ];
               move ("break-" ^ lamp i) (is i "lit") [ set i "broken" ];
             ]));
  }

let reports () =
  model := "lamps";
  let lamp v x = Model.Is ({ root = x; steps = [ "at" ] }, Model.Lit v) in
  let some v = Model.Some_ ("x", "lamp", lamp v "x") in
  let prop name modality formula : Claims.property =
    { name; text = ""; modality; formula; show = [] }
  in
  let claims : Claims.t =
    {
      props =
        [
          prop "one-breaks" Claims.Never (some "broken");
          prop "all-break" Claims.Possible
            (Model.Not
               (Model.Some_ ("x", "lamp", Model.Not (lamp "broken" "x"))));
          prop "ends" Claims.Live (some "broken");
          prop "wrong" Claims.Never (lamp "melted" "l0");
        ];
      queries = [];
      accepts = [];
    }
  in
  check "past the cap"
    (match Beyond.first_look lamps with `Exceeds -> true | _ -> false);
  let t = Result.get_ok (Beyond.prepare lamps) in
  let r = Beyond.report t (Some claims) in
  let outcomes = List.map snd r.Beyond.props in
  (match outcomes with
  | [
   Beyond.Fails
     (Beyond.Reached { route = Some a; shortest = true; how = Beyond.Slice s });
   Beyond.Holds (Beyond.Reached { route = Some b; _ });
   Beyond.Unknown _;
   Beyond.Not_applicable _;
  ] ->
      check "one breaks in two moves" (List.length a = 2);
      check "from one cell" (s.cells = 1);
      check "all break in forty" (List.length b = 40)
  | _ -> check "the four outcomes" false);
  check "an open question is not a pass" (Beyond.failed r);
  let only p =
    Beyond.report t
      (Some { claims with Claims.props = [ List.nth claims.Claims.props p ] })
  in
  check "open alone is not a pass" (Beyond.failed (only 2));
  check "a clean one is" (not (Beyond.failed (only 1)));
  (* Out of time: possibly an answer, never the wrong one. *)
  (match
     (Beyond.report ~budget:0. ~max:1 t
        (Some { claims with Claims.props = [ List.nth claims.Claims.props 1 ] }))
       .Beyond.props
   with
  | [ (_, (Beyond.Unknown _ | Beyond.Holds _)) ] -> ()
  | _ -> check "out of time" false);
  let p = List.nth claims.Claims.props 0 in
  check "a question left open is unknown"
    (Beyond.outcome p (Beyond.Open "why") = Beyond.Unknown "why");
  check "and says so"
    (Report_beyond.outcome t r p (Beyond.Unknown "why")
    = "don't know  one-breaks\n  why")

let () =
  let models =
    if Array.length Sys.argv > 1 then List.tl (Array.to_list Sys.argv)
    else
      List.concat_map
        (fun dir ->
          Sys.readdir dir |> Array.to_list |> List.sort compare
          |> List.filter (fun f -> Filename.check_suffix f ".writ")
          |> List.map (Filename.concat dir))
        [ "fixtures"; "../models" ]
  in
  List.iter run_file models;
  if Array.length Sys.argv = 1 then begin
    reports ();
    for seed = 1 to 150 do
      run_model ("random model " ^ string_of_int seed) (random_model seed) None
    done
  end;
  if !asked = 0 && Array.length Sys.argv = 1 then begin
    print_string "FAIL: no model was checked\n";
    exit 1
  end;
  Printf.printf "test_beyond: all passed (%d questions)\n" !asked
