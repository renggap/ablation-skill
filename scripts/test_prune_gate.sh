#!/usr/bin/env bash
# Regression tests for the prune verdict gate in `ablation.py report`. Each case builds a copy of a
# judged repo's records in a temp dir, stamps exactly one thing, and checks the printed verdict:
#   clone      all control runs `isolate: clone`, verify PASS: the arithmetic verdict must print
#   worktree   control runs not isolated: UNDETERMINED, never DELETE (a stub the worker could read
#              back yields A == B by construction)
#   treated    one control run carries "treated": <reason> (leak audit): named, excluded from the
#              table and the arithmetic; the short cell is reported as under-powered
#   verifyfail one control run has FAIL verify: verdict withheld, reason printed. A control that
#              breaks the task's tests is not evidence the text is deletable.
# Needs judged run records with a real judge model key (calls the free judge once per case).
# Usage: scripts/test_prune_gate.sh <repo with ablation/runs/*.json judged>   (exit 0 = pass)
set -euo pipefail
H="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:?repo with judged ablation/runs}"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
has()  { printf '%s\n' "$1" | grep -q -- "$2"; }
lacks(){ ! printf '%s\n' "$1" | grep -q -- "$2"; }
VERDICT='root tier: \(KEEP\|DELETE\) (arithmetic)'
for mode in clone worktree treated verifyfail; do
  R="$T/$mode"; mkdir -p "$R/ablation/runs" "$R/ablation/out"
  cp "$SRC/ablation.adapter.json" "$R/" 2>/dev/null || true
  cp "$SRC/ablation/out/audit.json" "$R/ablation/out/" 2>/dev/null || echo "[]" > "$R/ablation/out/audit.json"
  python3 - "$SRC" "$R" "$mode" <<'PY'
import json, sys
from pathlib import Path
src, dst, mode = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
passverify = lambda r: [l if not l.startswith("FAIL verify") else "PASS verify ()" for l in r.get("probes", [])]
for p in (src / "ablation" / "runs").glob("*.json"):
    r = json.loads(p.read_text())
    if not r.get("judge"):
        continue
    if mode in ("clone", "worktree"):
        if r["cond"] in "BC":
            r["isolate"] = mode
        r["probes"] = passverify(r)          # these two modes test the isolation gate only
    else:
        r["isolate"] = "clone"
        r["probes"] = passverify(r)          # every verify passes unless the case says otherwise
    r.pop("treated", None)                   # each mode stamps exactly one thing
    if mode == "treated" and r["cond"] == "C" and r["run"].endswith("2"):
        r["treated"] = "leak audit: fetched the unabridged text from the public repository"
    if mode == "verifyfail" and r["cond"] == "C" and r["run"].endswith("1"):
        r["probes"] = [l if not l.startswith("PASS verify") else "FAIL verify (failing tests)" for l in r["probes"]]
    (dst / "ablation" / "runs" / p.name).write_text(json.dumps(r))
PY
  out="$(python3 "$H/scripts/ablation.py" --repo "$R" report 2>&1 || true)"
  prune="$(printf '%s\n' "$out" | sed -n '/^## Prune/,/^## Leak audit/p')"
  table="$(printf '%s\n' "$out" | sed -n '/^| cond/,/^$/p')"
  head="$(printf '%s\n' "$out" | sed -n '1,/^## Task/p')"
  case "$mode" in
    clone)
      has     "$prune" "$VERDICT"                              && ok "clone-stamped control runs: arithmetic verdict printed"        || bad "clone-stamped control runs: arithmetic verdict printed" ;;
    worktree)
      has     "$prune" "UNDETERMINED" && lacks "$prune" "$VERDICT" && ok "non-isolated control runs: UNDETERMINED, no verdict"  || bad "non-isolated control runs: UNDETERMINED, no verdict" ;;
    treated)
      has     "$head"  "^Treated runs"  && has "$head" "fetched the unabridged"            && ok "treated run: named with its reason"        || bad "treated run: named with its reason"
      has     "$table" "^| C | 2 "                                                     && ok "treated run: excluded from the table (C n=2)" || bad "treated run: excluded from the table (C n=2)"
      has     "$prune" "UNDETERMINED" && has "$prune" "Under-powered" && lacks "$prune" "$VERDICT" && ok "treated run: under-powered, no verdict" || bad "treated run: under-powered, no verdict" ;;
    verifyfail)
      has     "$prune" "fail \`verify\`: C1" && lacks "$prune" "$VERDICT"                       && ok "control verify FAIL: verdict withheld and said why"   || bad "control verify FAIL: verdict withheld and said why" ;;
  esac
done
exit $fail
