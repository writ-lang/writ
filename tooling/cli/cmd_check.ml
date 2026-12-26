(* Copyright (C) 2026 Alex Kunich *)
(* SPDX-License-Identifier: AGPL-3.0-or-later *)

(* [writ check]: the §15 build report, and with a [.claims] file the §16.3
   acknowledgments, §16.1 property outcomes and §16.2 queries. A finding makes
   the exit status 1. [--json] prints the same answers as one object. *)

open Writ_data
open Writ_runtime
open Cli_io

(* Everything `check` decides, computed before any rendering, so the prose,
   the JSON and the certificate cannot disagree. *)
type answers = {
  unadmitted : (string * string) list;
  stale : (string * string) list;
  props :
    (Claims.property * Checker.outcome * (Fiber.fiber * Checker.outcome) list)
    list;
  queries : (Claims.query * int * (string * string) list list) list;
  defined : Claims.query list;
  claims : Claims.t option;
  exit_code : int;
}

let answer ?(cells = []) resolve (m : Model.t) (sp : Space.t)
    (claims_path : string option) : answers =
  let failed =
    ref
      (List.exists
         (fun (l : Observe.law) -> l.violation <> None)
         (Observe.laws sp))
  in
  let unadmitted, stale, props, queries, defined, claims =
    match claims_path with
    | None -> ([], [], [], [], [], None)
    | Some c ->
        let claims = read_claims resolve m c in
        let unadmitted = Observe.unadmitted sp claims in
        let stale = Observe.stale sp claims in
        if unadmitted <> [] || stale <> [] then failed := true;
        let props =
          List.map
            (fun (p : Claims.property) ->
              let o = Checker.check sp p in
              (* An n/a is a question left unanswered — usually because an
                 edit deleted what it asked about — so it is a finding, as
                 compare and the MCP server already treat it. *)
              (match o with
              | Checker.Fails _ | Checker.Not_applicable _ -> failed := true
              | Checker.Holds _ -> ());
              let fs = if cells = [] then [] else Fiber.outcomes sp cells p in
              if
                List.exists
                  (fun (_, o) ->
                    match o with
                    | Checker.Fails _ | Checker.Not_applicable _ -> true
                    | Checker.Holds _ -> false)
                  fs
              then failed := true;
              (p, o, fs))
            claims.Claims.props
        in
        let queries =
          List.map
            (fun (q : Claims.query) -> (q, 0, Query.run sp q ()))
            claims.Claims.queries
        in
        (unadmitted, stale, props, queries, claims.Claims.queries, Some claims)
  in
  {
    unadmitted;
    stale;
    props;
    queries;
    defined;
    claims;
    exit_code = (if !failed then 1 else 0);
  }

let report_json (sp : Space.t) (a : answers) : Json.t =
  Report_json.check ~queries:a.defined ~sp ~unadmitted:a.unadmitted
    ~stale:a.stale
    ~props:(List.map (fun (p, o, _) -> (p, o)) a.props)
    ~answered:a.queries ~exit:a.exit_code

(* The certificate: the answers plus what a second checker needs to re-derive
   them (docs/certificates.md). Written by default as [MODEL.cert.json];
   a piped model gets one only with [--certificate FILE].

   An explicitly requested certificate that cannot be written is exit 2; the
   default one only warns, so a read-only checkout does not fail the check. *)
type certificate = Off | Beside | To of string

let certificate_path (model : string) = function
  | To f -> Some (f, true)
  | Beside when model <> stdin_name ->
      Some (Filename.remove_extension model ^ ".cert.json", false)
  | Beside | Off -> None

let write_certificate ~(file : string) ~(asked : bool) (j : Json.t) : bool =
  match open_out_bin file with
  | exception Sys_error e ->
      if asked then die 2 ("--certificate: " ^ e)
      else (
        prerr_endline ("writ: no certificate written (" ^ e ^ ")");
        false)
  | oc ->
      output_string oc (Json.to_string j);
      output_char oc '\n';
      close_out oc;
      true

(* Writes the certificate and has it checked at once ([Certifier]). *)
let certify model certificate (j : Json.t Lazy.t) : Certify_json.verdict option
    =
  match certificate_path model certificate with
  | Some (file, asked) when write_certificate ~file ~asked (Lazy.force j) ->
      Some (Certifier.run file)
  | _ -> None

(* A refuted report is a finding. *)
let exit_with certified code =
  match certified with Some (Certify_json.Disagrees _) -> 1 | _ -> code

let with_certification certified exit_code = function
  | Json.Assoc kvs when certified <> None ->
      Json.Assoc
        (List.map
           (fun (k, x) ->
             if k = "exit" then (k, Json.Int exit_code) else (k, x))
           kvs
        @ List.map
            (fun v -> ("certification", Certify_json.verdict_json v))
            (Option.to_list certified))
  | j -> j

(* [writ check] on a model with too many states to list ([Beyond]). Returns
   only if there is no question to put to it, or it cannot be lowered; the full
   search then reports the cap as it always has. *)
let run_beyond ~(json : bool) ~certificate ~version model resolve (m : Model.t)
    (claims_path : string option) : unit =
  let claims = Option.map (read_claims resolve m) claims_path in
  if Beyond.asks m claims then
    match Beyond.prepare ~deadline:(Sys.time () +. 10.) m with
    | Error _ -> ()
    | Ok t ->
        let r = Beyond.report t claims in
        let report = Report_json.beyond ~max:Space.cap t r in
        let certified =
          certify model certificate
            (lazy (Certify_json.past_cap ~version ~claims ~report t r))
        in
        let code = exit_with certified (if Beyond.failed r then 1 else 0) in
        if json then
          say (Json.to_string (with_certification certified code report))
        else begin
          List.iter say (Report_beyond.all ~max:Space.cap t r);
          Option.iter
            (fun v -> say (Certify_json.verdict_line ~past_cap:true v))
            certified
        end;
        flush stdout;
        exit code

let run ?(json = false) ?(fibers = []) ?(certificate = Off) ?(version = "")
    (model : string) (claims_path : string option) =
  let resolve = make_resolve model in
  let m = load_model resolve model in
  let sp =
    match Beyond.first_look m with
    | `Listed sp -> sp
    | `Unsure -> build_space model m
    | `Exceeds ->
        (* Fibers need the full listing. *)
        if fibers = [] then
          run_beyond ~json ~certificate ~version model resolve m claims_path;
        build_space model m
  in
  (* An unknown fiber cell is a bad command line. *)
  let cells =
    List.map
      (fun c ->
        match Fiber.cell_index sp c with
        | Some ci -> ci
        | None ->
            die 2
              ("--fiber names no mutable cell `" ^ c ^ "` (spell it SRC.ARROW)"))
      fibers
  in
  let a = answer ~cells resolve m sp claims_path in
  let certified =
    certify model certificate
      (lazy
        (Certify_json.certificate ~version ~sp ~model_:m ~claims:a.claims
           ~report:(report_json sp a)))
  in
  let props = a.props in
  let exit_code = exit_with certified a.exit_code in
  if json then
    let j = report_json sp a in
    (* The fibers ride on each property, by position. *)
    let with_fibers = function
      | Json.Assoc kvs when cells <> [] ->
          Json.Assoc
            (List.map
               (fun (k, v) ->
                 match (k, v) with
                 | "properties", Json.List ps ->
                     ( k,
                       Json.List
                         (List.map2
                            (fun pj (_, _, fs) ->
                              match pj with
                              | Json.Assoc pk ->
                                  Json.Assoc
                                    (pk
                                    @ [ ("fibers", Report_json.fibers sp fs) ])
                              | other -> other)
                            ps props) )
                 | _ -> (k, v))
               kvs)
      | other -> other
    in
    say
      (Json.to_string (with_certification certified exit_code (with_fibers j)))
  else begin
    say (Report.build sp);
    let acks = Report.acks a.unadmitted a.stale in
    if acks <> "" then say acks;
    List.iter
      (fun (p, o, fs) ->
        say (Report.outcome ~queries:a.defined sp p o);
        List.iter say (Report.fiber_lines sp fs))
      props;
    List.iter (fun (q, i, rows) -> say (Report.query_rows q i rows)) a.queries;
    let nothing_decided =
      Certify_json.nothing_decided
        (List.map (fun (_, o, _) -> o) props)
        ~queries:(List.length a.queries)
    in
    Option.iter
      (fun v -> say (Certify_json.verdict_line ~nothing_decided v))
      certified
  end;
  flush stdout;
  exit exit_code
