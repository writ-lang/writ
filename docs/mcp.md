# Using ***Writ*** from an AI assistant

Ask an AI assistant "can a payment ever be charged twice?" and it will usually
answer confidently, and it may be wrong. With `writ-mcp`, the assistant writes
your *rules* down as a ***Writ*** *model*, ***Writ*** checks every case, and the
answer comes back with the steps that prove it. The assistant proposes;
***Writ*** decides.

It works with Claude Code, Claude Desktop, Cursor and any other client that
speaks MCP (the protocol assistants use to call tools).

## Why it helps

- **Answers you can check.** Every question comes back `holds` or `fails`,
  with the steps that show it, not a convincing paragraph.
- ***Never* means never.** ***Writ*** checks every reachable *state*, so "this
  can't happen" is a proof, not a guess.
- **The assistant can't fake a pass.** Asked to make a check pass, an
  assistant may quietly weaken the *model* or your questions instead of fixing
  the design. ***Writ*** catches both:
  - **your questions stay yours**: they can be kept where the assistant can't
    edit them (see [Keep your questions safe](#keep-your-questions-safe));
  - **every check says what the last change LOST**;
  - **every answer is checked twice**, the second time by an independent
    checker ([certificates.md](certificates.md)).

Here is the second safeguard at work. The assistant checks the
[river puzzle](examples/river), then "simplifies" it by deleting the move that
brings the goat back. The next check ends:

```
fails  solvable
  "everything can reach the right bank intact"
…
revision: against the previous model checked with river.claims — a guarantee was LOST
properties:  solvable  LOST
certified: every answer re-derived from the model (writ-cert)
```

The edit made the puzzle impossible, and the reply says so. The assistant
can't present it as done.

## Install

**Claude Code.** Install the plugin. It brings the server, and a skill that
tells Claude when ***Writ*** is the right tool. It needs only Docker:

```
/plugin marketplace add writ-lang/writ
/plugin install writ@writ
```

The first check downloads the ***Writ*** image. The assistant can read only the
folder you started Claude Code in, so keep your *models* inside it. To use a
***Writ*** installed on your machine instead of Docker, set
`WRIT_MCP_NATIVE=1`.

**Another client, with *Writ* installed** (from a release tarball or
`make install-writ`):

```json
{ "mcpServers": { "writ": { "command": "writ-mcp",
    "args": ["--root", "/path/to/project"] } } }
```

`--root` is the folder that file names like `shop.writ` are looked up in.
Without it they are looked up wherever the client started the server: Claude
Desktop through WSL, for example, starts it in `C:\Windows\System32`. The
server never writes to your project.

**Another client, with only Docker:**

```json
{ "mcpServers": { "writ": {
    "command": "docker",
    "args": ["run", "--rm", "-i", "-v", "/path/to/project:/path/to/project:ro",
             "-w", "/path/to/project", "--entrypoint", "writ-mcp",
             "ghcr.io/writ-lang/writ:0.5.0"] } } }
```

## Keep your questions safe

Your questions live in `.claims` files. Put them in a folder the assistant
doesn't edit, and tell the server where it is:

- **Claude Code plugin**: set `WRIT_CLAIMS_DIR=/path/to/questions` before you
  start Claude Code.
- **Other clients**: add `"--claims-dir", "/path/to/questions"` to `args`.

Every check then reads its questions from that folder, whatever the assistant
asks for, and says so: `claims: /path/to/questions/river.claims   (pinned)`.
The *model* is the assistant's to change; the questions stay yours.

## Using it

Describe the system and the question in plain words, and say you want it
checked with ***Writ***. The assistant writes the *model* and the questions,
checks them, and revises the *model* until your questions hold, or shows you
why they can't. You don't need to teach it the language: the server does that
itself.

When you read a reply, start at the end:

- **`LOST`** means the last change gave up something that used to hold.
- **`n/a`** means a question can no longer be answered, usually because what
  it asked about was deleted. Treat it as a failure.
- **`NOT CERTIFIED`** means ***Writ***'s second check disagreed with the first.
  That is a bug in ***Writ***: please report it.
- **`partly certified`** means the second check could not confirm the answers it
  lists. It found nothing wrong with them.

## When it doesn't work

- **"could not pull", or no Docker**: install Docker, or install ***Writ***
  and set `WRIT_MCP_NATIVE=1`.
- **A model "not found"** with the plugin: it is outside the folder Claude
  Code started in, which is all the plugin can see.
- **`not certified: writ-cert is not installed`**: a ***Writ*** built from
  source without its second checker. The answers stand, but nothing re-checks
  them. The Docker image and release tarballs include it.

---

## Reference

For setting up other clients, and for anyone building on the server.

### The tools

| Tool | What it does |
|---|---|
| `writ_guide` | teaches the language, by topic: syntax, meaning, idioms, worked examples, every error |
| `writ_validate` | checks that files are well-formed, instantly, without exploring any *states* |
| `writ_check` | answers every question `holds` / `fails` with its *route*; *laws*, *gaps*, *dead ends*; what the last change **LOST** |
| `writ_show` | shows one *state*, the one a *route* names as `#N` |
| `writ_compare` | which guarantees a change kept, lost and gained |
| `writ_query` | the rows a named query matches |
| `writ_derive` | a relation from a `.rules` file, or how it was derived |

**Files or text.** Every file argument (`model`, `claims`, `rules`,
`old_model`, `new_model`) can instead be given as text: `model_source`,
`claims_source` and so on, up to 256 KB each. An assistant in a chat app that
can't write to your disk can still work this way. Give text models a
`model_name` so the server keeps their history (while it runs); errors then
cite them as `inline:NAME.writ`. A `(load …)` inside one is looked up in the
server's folder first, then the library path. With `--claims-dir`, questions
given as text are refused.

**JSON.** Every tool takes `json: true` for the same answer as one JSON object
([json.md](json.md)).

### How the assistant learns the language

- On connecting, the server sends **instructions**: what ***Writ*** is, the
  order to use the tools in (`writ_validate`, `writ_check`, `writ_show`,
  `writ_compare`), and that `n/a` is a failure. Some clients ignore these, so
  nothing depends on them.
- **`writ_guide`** has the topics `index`, `syntax.model`, `syntax.claims`,
  `syntax.rules`, `semantics`, `idioms`, five worked examples
  (`examples.mutex`, `.webhooks`, `.consumer`, `.commit`, `.handoff`, each
  with the failing check, the fix and the compare) and `errors.<code>`. The
  same topics are MCP resources (`writ://guide/<topic>`), and the prompt
  `writ_model_system` walks a description through the steps. The topics live
  in `tooling/mcp/guide/`; a test re-runs every example and fails if its
  output changes.
- **`writ_check`'s description** includes one complete working model, so a
  client sees real syntax before calling anything.

### Errors

A failed call answers with one block per file in error:

```
error E_UNKNOWN_VALUE in model at inline:shop.writ:8:60
  value runing not in codomain stage-t
  found:    runing
  expected: one of running, done, queued
  hint:     Write `running` for `runing`. Use a value of the arrow's codomain type.
  fix:      (transition go (when (is a.stage queued)) (do (set a.stage running)))
  see:      writ_guide errors.E_UNKNOWN_VALUE
```

- `fix` is the corrected line, given when the mistake is a misspelt name.
- A misspelt name in the questions is an error in `writ_validate`. In
  `writ_check` it would make the question `n/a`, and a `why n/a` line names it.
- `writ_validate` reports up to 20 errors per file, one per top-level form. A
  syntax error, or one in the schema or instance, stops it there. While the
  *model* has errors, the questions and rules aren't read, and a note
  (`E_NOT_CHECKED`) says so.
- A file argument that names no file gives `E_FILE_NOT_FOUND`, with the path
  it looked at. `E_LOAD` is for a `(load …)` that fails.

### Limits

Past the default limit, `writ_check` still answers `never` and `possible`
questions, from the part of the *model* each depends on
([tractability.md](tractability.md) §7). What follows applies when it can't, to
the other tools, and to a `max_situations` set below the default.

A check stops at `max_situations` *states* (default 200 000, at most
2 000 000) or `timeout_ms` of CPU time (default 60 000, at most 600 000).
Then the answer is `E_STATE_LIMIT`. It says how many *states* were explored,
how many there could be, and which values grew the most: the ones to cut down.

`writ_check` also gives, under `decided`, the verdicts it had already reached,
written as a finished check writes them: a `never` that fails, a `possible` that
holds, a violated law, or a question that is n/a. Everything else is listed as
`undecided`, never as a pass.

The limits cover the search. Reading those verdicts comes after it, so with many
*states* and questions an answer can arrive some seconds past `timeout_ms`.

### Protocol versions

The server speaks MCP versions 2024-11-05, 2025-03-26 and 2025-06-18, and
answers in the client's version when it can, else the newest. Instructions on
connect arrived in 2025-03-26, so an older client may not show them;
`writ_guide`'s description carries the same steps for those.
