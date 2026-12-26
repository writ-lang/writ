# The JSON output

With `--json`, every verb that answers a question prints one JSON object
instead of prose. Both come from the same engine values
(`runtime/report.ml` and `tooling/report_json/report_json.ml`). The exit status
does not change, and is also given as `exit`.

Rules that hold in every object:

- **A *route* lists landings.** A *witness* is `[{"move": M, "to": N}, …]`:
  the *move*'s name and the index of the *situation* it lands in. That index is
  what `writ show --at N` and `writ query --at N` take.
- **A vacant cell is `null`.** The prose prints `∅`.
- **Names are the *model*'s**, spelled exactly as the *model* spells them.
- **Origins come along.** A *witness* step and an equation carry `origin`: the
  text of the `; writ:origin …` pragma above the *move* or *law*
  ([bridges.md](bridges.md) §5), or `null`.

`writ check … --certificate FILE` writes the `check` object into a certificate,
next to the *model*, so a second checker can re-derive it
([certificates.md](certificates.md)).

## `writ check MODEL [--claims F] --json`

```json
{
  "states": 36, "edges": 76,
  "gaps":      [{"move": "read-cal", "message": "…", "min_moves": 2}],
  "dead_ends": [{"state": 17, "route": [{"move": "…", "to": 17}]}],
  "equations": [{"name": "same-agency",
                 "breakers": ["capture-watchdog", "restore-watchdog"],
                 "violated": {"count": 4, "witness": [{"move": "capture-watchdog", "to": 3}]}}],
  "unadmitted": [{"move": "…", "law": "…"}],
  "stale":      [{"move": "…", "law": "…"}],
  "properties": [{"name": "no-blunders", "description": "…",
                  "modality": "live", "fair": [],
                  "verdict": "fails",
                  "witness": [{"move": "cross-empty-LR", "to": 1}],
                  "stuck_at": 1}],
  "queries": [{"name": "admins", "at": 0, "rows": [{"a": "mallory"}]}],
  "exit": 1
}
```

- `violated` is `null` when no reachable *situation* breaks the *law*.
- `verdict` is `"holds"`, `"fails"` or `"n/a"`. An `n/a` also carries `reason`.
- `witness`: a holding `possible` gives its solution; the other holding
  modalities give an empty list.
- `stuck_at` is where a failing `live` or `inevitable` gets stuck (the last
  `to` of its *witness*); otherwise `null`.
- `fair` lists the *moves* an `inevitable` assumes are not starved.
- `show` holds the answers to the *property*'s `(show QUERY…)` queries at the
  *situation* the verdict points to, as query objects (`{"name", "at",
  "rows"}`). It is empty if there is no such *situation*.
- `fibers`, only with `--fiber CELL`: one object per value the cell takes,
  `{"cells": {"gov.regime": "normal"}, "verdict", "witness", "stuck_at"}`. Each
  is the *property* asked of just the *situations* that hold that value
  ([kernel-spec.md](kernel-spec.md) §17).
- `certification`, present when a certificate was written: `writ-cert`'s
  verdict as `{"status", "lines"}`. `status` is `"certified"`,
  `"disagrees"`, `"partial"`, `"absent"` or `"failed"`; `lines` lists the
  refuted or unchecked answers, or the error ([certificates.md](certificates.md)).
- Past the state limit ([tractability.md](tractability.md) §7) the object has
  the same shape, with these differences. `more_states_than` gives the limit.
  `states`, `edges`, `regime`, `gaps` and `dead_ends` are `null`, meaning not
  looked for, not "none". A `verdict` can also be `"unknown"`, with a `reason`.
  A step's `to` is `null`, since *states* are not numbered. Each *property*
  adds `answered_by`, such as `{"technique": "slice", "cells": 4, "of_cells":
  120, "states": "12"}` (or `"diagram"`, `"guided"`, `"pairs"`), and `shortest`:
  whether its *witness* is known to be a shortest one. A `null` *witness* means
  that it can happen but no *route* was found in time. In `violated`, `count` is
  `null`, and the whole field is `"unknown"` if the question was left open.
  `certification` covers the answers given, not `shortest`.
- Without `--claims`, `unadmitted`, `stale`, `properties` and `queries` are
  empty lists.

## `writ compare OLD NEW --json`

```json
{
  "equations":  [{"name": "same-agency", "status": "preserved", "witness": []}],
  "properties": [{"name": "accountability", "status": "LOST",
                  "witness": [{"move": "capture-watchdog", "to": 2}]}],
  "exit": 1
}
```

`status` is `"preserved"`, `"LOST"` or `"gained"`. A LOST *property*'s
*witness* runs through the new *model*, with indices from its state space.

## `writ show MODEL [--at N]… --json`

```json
{"situations": [{
  "index": 3, "initial": false,
  "cells": {"alice.role": "user", "docket.judge": null},
  "route": [{"move": "delegate-alice-to-mallory", "to": 3}],
  "moves": [{"move": "grant-alice-admin", "to": 5},
            {"move": "escalate", "gap": "escalated to a human"}]
}]}
```

A *move* out that ends at a *gap* carries `gap` (the message) instead of `to`.

## `writ query MODEL NAME [--at N] --json`

```json
{"name": "captured-bureaus", "at": 7, "rows": [{"b": "watchdog"}]}
```

## `writ graph MODEL [--witness P]… [--states] --json`

```json
{"by": "phase",
 "nodes": [{"id": 0, "size": 12, "initial": true, "final": false,
            "gaps": ["the text is silent"], "lit": true}],
 "edges": [{"from": 0, "to": 3, "moves": ["capture-watchdog"], "lit": true}]}
```

- `by` is `"phase"` or `"situation"`.
- `id` is the node's *situation* index; for a phase, the lowest index in it.
- `size` counts the *situations* in a phase.
- `final` means nothing leads out.
- `gaps` lists the *gap* messages fired from inside the node.
- `lit` marks what a `--witness` *route* passes through.

## `writ derive MODEL RULES RELATION --json`

```json
{"relation": "reach", "columns": ["situation", "situation"],
 "rows": [["0", "0"], ["0", "1"]]}
```

Cells are strings; a *situation* is written as its index. `columns` names each
column's sort: `situation`, `edge`, or a schema type.

With `--why`, the derivation tree:

```json
{"fact": ["reach", "0", "2"], "derived": true,
 "premises": [
   {"fact": ["edge", "nabu-speaks", "0", "1"], "premises": []},
   {"fact": ["reach", "1", "2"], "premises": [ … ]},
   {"guard": "is nabu.reports-to mid"},
   {"absent": ["quiet", "mid"]}
 ]}
```

A fact with no `premises` is read straight off the *model*. A fact that does
not hold answers `{"fact": [...], "derived": false}` and exits 0.
