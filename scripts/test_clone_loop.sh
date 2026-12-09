#!/usr/bin/env bash
# Regression test for the T3 clone-mode loop defects, on a throwaway repo with a scripted worker:
#  1. every clone must be made from the upstream base, not from the previous run's condition commit
#     (T3: B1 was cloned from A1's condition commit; run C1 then died fetching B1's after its clone
#     was deleted);
#  2. the result push must land even when refs/ablation/results/<run> already exists at another
#     commit (rerun, or a control that used the same run name): a non-forced push is rejected and
#     the old code ignored that, then deleted the only copy of the worker's commit (T3 B1 lost).
# Usage: scripts/test_clone_loop.sh   (exit 0 = pass)
set -euo pipefail
H="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
R="$T/repo"; mkdir -p "$R"; git -C "$R" init -q -b master
printf '# AGENTS\n\nrule text that only the ablated file carries, 5b91.\n' > "$R/AGENTS.md"
printf 'readme\n' > "$R/README.md"
git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@t commit -q -m "base"
mkdir -p "$R/ablation/tasks"; printf '# protocol\n' > "$R/ablation/protocol.md"; printf 'prompt: do the thing\n' > "$R/ablation/tasks/T1.md"
cat > "$R/ablation.adapter.json" <<EOS
{"setup_cmd": "", "verify_cmd": "true", "teardown_cmd": "", "transcript_source": "none", "isolate": "clone",
 "root_text": ["AGENTS.md"], "overlay_text": [], "skill_text": [], "opt_in_text": [], "agent_cli": "$T/agent.sh",
 "agent_prompt_suffix": "", "env": {}, "judge_model": "x", "prune_delta": 2, "replicates": 3, "base": "HEAD",
 "wt_root": "$T/wt"}
EOS
cat > "$T/agent.sh" <<'EOS'
#!/usr/bin/env bash
printf 'work %s\n' "$(basename "$PWD")" >> README.md && git add README.md && git -c user.name=w -c user.email=w@w commit -q -m "worker result"
git rev-parse HEAD
EOS
chmod +x "$T/agent.sh"
python3 "$H/scripts/ablation.py" --repo "$R" conditions >/dev/null
# Pre-seed the result refs with unrelated commits: what a rerun or a same-named control leaves behind.
git -C "$R" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "stale result ref"
STALE=$(git -C "$R" rev-parse HEAD)
for r in A1 B1 C1; do git -C "$R" update-ref "refs/ablation/results/$r" "$STALE"; done
BASE=$(cat "$R/ablation/conditions/base.txt")
python3 "$H/scripts/ablation.py" --repo "$R" run --task T1 --replicates 1 >/dev/null
fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
for r in A1 B1 C1; do
  chk "$r record exists and is complete"             "python3 -c \"import json;d=json.load(open('$R/ablation/runs/$r.json'));assert d['result_ref']=='refs/ablation/results/$r', d.get('result_ref_error')\""
  chk "$r cloned from the upstream base"             "python3 -c \"import json;assert json.load(open('$R/ablation/runs/$r.json'))['base_upstream']=='$BASE'\""
  chk "$r result ref moved off the stale commit"     "[ \"\$(git -C '$R' rev-parse refs/ablation/results/$r)\" != '$STALE' ]"
  chk "$r result ref == worker's HEAD"               "[ \"\$(git -C '$R' rev-parse refs/ablation/results/$r)\" = \"\$(git -C '$R' log -1 --format=%H refs/ablation/results/$r)\" ] && git -C '$R' log -1 --format=%s refs/ablation/results/$r | grep -q 'worker result'"
  chk "$r clone removed after the run"               "[ ! -e '$T/wt/$r' ]"
done
chk "the three result commits are distinct"          "[ \"\$(git -C '$R' for-each-ref --format='%(objectname)' refs/ablation/results | sort -u | wc -l)\" = 3 ]"
chk "A has the rule text, B and C the stub"          "git -C '$R' show refs/ablation/results/A1:AGENTS.md | grep -q 5b91 && ! git -C '$R' show refs/ablation/results/B1:AGENTS.md | grep -q 5b91 && ! git -C '$R' show refs/ablation/results/C1:AGENTS.md | grep -q 5b91"
exit $fail
