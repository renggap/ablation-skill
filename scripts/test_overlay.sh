#!/usr/bin/env bash
# Regression test for the T1/T2 overlay leak: in the stub condition the ablated text must not be
# recoverable from the worker's worktree. Real workers ran `git status` then
# `git diff --cached AGENTS.md` as their first two commands and got the whole full text as removals
# (the isolation check leaves the overlay staged) or got it with `git show HEAD:AGENTS.md`.
# The scripted worker here runs those exact commands and writes everything it sees to a file; the
# test fails if the marker line appears there.
# Usage: scripts/test_overlay.sh   (exit 0 = pass)
set -euo pipefail
H="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
R="$T/repo"; mkdir -p "$R"; git -C "$R" init -q -b master
git -C "$R" -c user.name=t -c user.email=t@t commit -q --allow-empty -m c0
printf '# AGENTS\n\nNEVER-SHOULD-LEAK marker line unique to the ablated file, 7f3a.\n\nmore text\n' > "$R/AGENTS.md"
printf 'readme\n' > "$R/README.md"
mkdir -p "$R/docs"; printf '# doc\n' > "$R/docs/x.md"
git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@t commit -q -m "add AGENTS.md"
printf '# protocol\n' > /dev/null; mkdir -p "$R/ablation/tasks"; printf '# protocol\n' > "$R/ablation/protocol.md"
printf 'prompt: do the thing\n' > "$R/ablation/tasks/T1.md"
printf '%s' '{"setup_cmd": "", "verify_cmd": "true", "teardown_cmd": "", "transcript_source": "none", "isolate": "clone", "root_text": ["AGENTS.md"], "overlay_text": [], "skill_text": []}' > "$R/ablation.adapter.json"
cat > "$T/agent.sh" <<'EOS'
#!/usr/bin/env bash
# what real workers did in their first two or three commands (T1 B1/B2/B3/C1..C3, T2 B1/B2/C1/C2)
{
  git status
  git diff --cached AGENTS.md
  git diff AGENTS.md
  git diff HEAD -- AGENTS.md
  git show HEAD:AGENTS.md
  git log -p --all -- AGENTS.md
  git stash list
  git fsck --dangling --no-reflogs 2>&1 | head -5
  echo "HISTORY $(git rev-list --count --all)"
} 2>&1
# then do some work and commit it, like a real worker
printf 'work\n' >> README.md && git add README.md && git -c user.name=w -c user.email=w@w commit -q -m "worker result"
EOS
chmod +x "$T/agent.sh"
python3 - "$T" "$R" <<'PY'
import json, sys
T, R = sys.argv[1], sys.argv[2]
a = json.load(open(f"{R}/ablation.adapter.json")); a["agent_cli"] = f"{T}/agent.sh"; json.dump(a, open(f"{R}/ablation.adapter.json", "w"))
PY
# The harness only stores the agent's stdout tail (4000 chars) in the record; run the worker's output through it.
python3 "$H/scripts/ablation.py" --repo "$R" conditions >/dev/null
python3 "$H/scripts/ablation.py" --repo "$R" run --task T1 --replicates 1 --only B1 --keep 2>&1 | sed 's/^/  /' || { echo "FAIL harness exited nonzero"; exit 1; }
fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
WT="$R/ablation/wt/B1"
chk "B1 worktree file is the stub"           "! grep -q NEVER-SHOULD-LEAK '$WT/AGENTS.md'"
chk "index is clean (status shows no staged AGENTS.md)" "[ -z \"\$(git -C '$WT' status --porcelain)\" ]"
chk "marker not recoverable from the worktree" "! git -C '$WT' grep -q NEVER-SHOULD-LEAK \$(git -C '$WT' rev-list --all) 2>/dev/null"
chk "worker's own output never contained the marker" "! grep -q NEVER-SHOULD-LEAK '$R/ablation/runs/B1.json'"
chk "worker saw one commit of history"           "grep -q 'HISTORY 1' '$R/ablation/runs/B1.json'"
chk "worker's commit was pushed back under a private ref" "[ \"\$(git -C '$R' rev-parse refs/ablation/results/B1)\" = \"\$(git -C '$WT' rev-parse HEAD)\" ]"
chk "private ref is not a branch (invisible to branch -a / log --all)" "[ -z \"\$(git -C '$R' for-each-ref refs/heads | grep ablation)\" ]"
chk "result diff equals the worker's change"      "git -C '$R' diff refs/ablation/results/B1~1 refs/ablation/results/B1 --stat | grep -q 'README.md'"
python3 - "$R" <<'PY'
import json, sys
r = json.load(open(sys.argv[1] + "/ablation/runs/B1.json"))
ok = r.get("result_commit") and r.get("result_ref") == "refs/ablation/results/B1" and r.get("isolate") == "clone" and r.get("base_upstream")
print("PASS record has result_commit/result_ref/isolate/base_upstream" if ok else f"FAIL record fields: { {k: r.get(k) for k in ('result_commit','result_ref','isolate','base_upstream')} }")
sys.exit(0 if ok else 1)
PY
[ $? -eq 0 ] || fail=1
exit $fail
