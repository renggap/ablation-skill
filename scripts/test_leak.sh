#!/usr/bin/env bash
# Regression test for the T2 leak: a worker that runs `git checkout -b` must not leave a branch
# readable by later runs. Builds a throwaway repo + adapter whose "agent" is a shell script.
# Usage: scripts/test_leak.sh   (exit 0 = pass)
set -euo pipefail
H="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
git -C "$T" init -q -b master "$T/repo" 2>/dev/null || { mkdir "$T/repo"; git -C "$T/repo" init -q -b master; }
R="$T/repo"
git -C "$R" -c user.name=t -c user.email=t@t commit -q --allow-empty -m base
mkdir -p "$R/ablation/tasks"
cp "$H/assets/protocol.md" "$R/ablation/protocol.md" 2>/dev/null || printf '# protocol\n' > "$R/ablation/protocol.md"
printf 'prompt: do the thing\n' > "$R/ablation/tasks/T1.md"
printf '%s' '{"setup_cmd": "", "verify_cmd": "true", "teardown_cmd": "", "transcript_source": "none"}' > "$R/ablation.adapter.json"
# "agent": A1 creates a branch and commits on it (the leak); A2 records whether it can see it.
cat > "$T/agent.sh" <<'EOS'
#!/usr/bin/env bash
set -e
if [ "$1" = A1 ]; then git checkout -q -b leak/from-A1; git -c user.name=t -c user.email=t@t commit -q --allow-empty -m "A1 secret"
else git for-each-ref --format='%(refname)' refs/heads > /tmp/ablation-leak-test-refs.txt; fi
EOS
chmod +x "$T/agent.sh"
python3 - "$T" "$R" <<'PY'
import json, sys
T, R = sys.argv[1], sys.argv[2]
a = json.load(open(f"{R}/ablation.adapter.json"))
a["agent_cli"] = f"{T}/agent.sh {{run}}"
json.dump(a, open(f"{R}/ablation.adapter.json", "w"))
PY
python3 "$H/scripts/ablation.py" --repo "$R" conditions >/dev/null
python3 "$H/scripts/ablation.py" --repo "$R" run --task T1 --replicates 2 --only A1,A2 2>&1 | sed 's/^/  /' || { echo "FAIL harness exited nonzero"; exit 1; }
fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
chk "both runs actually ran"                 "[ -f '$R/ablation/runs/A2.json' ] && [ -f /tmp/ablation-leak-test-refs.txt ]"
chk "A1 record carries leaked_refs"       "grep -q 'leak/from-A1' '$R/ablation/runs/A1.json'"
chk "A2 started with no leaked ref visible" "! grep -q 'leak/from-A1' /tmp/ablation-leak-test-refs.txt"
chk "no leaked ref survives the invocation" "[ -z \"\$(git -C '$R' for-each-ref --format='%(refname)' refs/heads | grep -v master)\" ]"
rm -f /tmp/ablation-leak-test-refs.txt
exit $fail
