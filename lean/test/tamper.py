# Copyright (C) 2026 Alex Kunich
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Tamper with a good certificate in every way a buggy writ could, and write
each variant out. Every one must make writ-cert say DISAGREES (exit 1); of a
version 3 certificate, past the state limit, it may instead say that an answer is
not certified (exit 3), since a wrong "never" has no route to refute it with.

    python3 test/tamper.py GOOD.json OUTDIR
"""
import copy, json, os, sys

good = json.load(open(sys.argv[1]))
out = sys.argv[2]
os.makedirs(out, exist_ok=True)

def variant(name, f):
    c = copy.deepcopy(good)
    f(c)
    json.dump(c, open(os.path.join(out, name + ".json"), "w"))

def prop(c, name):
    return next(p for p in c["report"]["properties"] if p["name"] == name)

def wrong_count(c):  c["report"]["states"] += 1
def wrong_edges(c):  c["report"]["edges"] -= 1
def flip_verdict(c):
    p = c["report"]["properties"][0]
    p["verdict"] = "fails" if p["verdict"] == "holds" else "holds"
def bad_witness(c):        # a witness move that does not land where it says
    for p in c["report"]["properties"]:
        if p["witness"]:
            p["witness"][0]["to"] = (p["witness"][0]["to"] + 1) % c["report"]["states"]
            return
    raise SystemExit("no witness to tamper with")
def long_witness(c):       # a route that is real but not shortest
    p = next(p for p in c["report"]["properties"] if len(p["witness"]) >= 1)
    first = p["witness"][0]
    back = {"flip": "flip-back", "wander": None}
    p["witness"] = [{"move": "flip", "to": 1, "origin": None},
                    {"move": "flip-back", "to": 0, "origin": None}] + p["witness"]
def wrong_stuck(c):        # a stuck situation writ never reached that way
    p = next(p for p in c["report"]["properties"] if p["stuck_at"] is not None)
    p["stuck_at"] = (p["stuck_at"] + 1) % c["report"]["states"]
def dead_end(c):     c["report"]["dead_ends"] = []

# --- version 3 ---

def eq(c, name):
    return next(e for e in c["report"]["equations"] if e["name"] == name)

def past_yes_to_never(c):  # a real violation, reported as impossible
    prop(c, "a-early").update(verdict="holds", witness=[])
def past_never_to_yes(c):
    prop(c, "b-early").update(verdict="fails", witness=[])
def past_law_kept(c):      # a law that is broken, reported as kept
    eq(c, "in-order")["violated"] = None
def past_law_unlisted(c):  # the same, by leaving it out
    c["report"]["equations"] = [e for e in c["report"]["equations"] if e["name"] != "in-order"]
def past_bad_route(c):     # a move that is not on offer there
    w = prop(c, "all-done")["witness"]
    w[0], w[1] = w[1], w[0]
def past_short_route(c):   # a real route that stops too soon
    prop(c, "all-done")["witness"].pop()
def past_unknown_move(c):
    prop(c, "a-early")["witness"][0]["move"] = "teleport"
def past_no_invariant(c):
    c["invariants"] = []
def past_leaky(c):         # a set some move leaves
    for row in c["invariants"][0]["levels"][-1]["rows"]:
        full = [i for i, k in enumerate(row) if k is not None]
        if len(full) > 1:
            row[full[-1]] = None
            return
    raise SystemExit("no row to cut")
def past_missing_value(c): # a value some move writes, left out
    for l in c["invariants"][0]["levels"]:
        if len(l["values"]) > 1:
            l["values"].pop()
            for row in l["rows"]: row.pop()
            return
def past_missing_cell(c):
    c["invariants"][0]["levels"].pop(0)
def past_not_initial(c):   # the start is not in the set
    c["model"]["initial"][0] = "done"
def past_everything(c):    # closed, but it holds what must never happen
    ls = c["invariants"][0]["levels"]
    types = {t["name"]: t["members"] for t in c["model"]["types"]}
    for l in ls:
        baton = c["model"]["layout"][l["cell"]]["arrow"] == "holder"
        l["values"] = types["first"] + [None] if baton else types["stage"]
        l["rows"] = [[0] * len(l["values"])]

past = good["version"] == 3
for name, f in list(globals().items()):
    if callable(f) and f.__code__.co_argcount == 1 and f is not variant:
        if name.startswith("past_") == past:
            variant(name.removeprefix("past_"), f)
