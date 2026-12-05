#!/usr/bin/env bash
# =============================================================================
# rehearse-offline.sh - the Day 0 rehearsal on the PC, with no sign-in
# -----------------------------------------------------------------------------
#   bash lab/setup/rehearse-offline.sh            (in WSL, from the repo root)
# Runs every part of the bootstrap that works offline, and the lab's offline
# tests, then prints one PASS / FAIL line each and a summary. It signs in to
# nothing, writes no tenant, and needs no handback.env (it uses a copy of the
# .example in a temp folder when there is none).
#   1. the tools are at their pinned versions (install-wsl-tools.sh --check)
#   2. after-signup.sh --help and its dry run (steps A to F print, nothing runs)
#   3. terraform fmt, init -backend=false, validate and the mocked tests of the
#      roots Day 0 uses: envs/bootstrap, envs/dev, envs/operator, okta, aws
#   4. the script tests lab-tests.yml runs that need no container or tenant
#   5. chapter 19's change, in a throwaway worktree (demo/walkdown/ch19/rehearse.sh)
# =============================================================================
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; cd "$ROOT"
TF="${TERRAFORM_BIN:-$HOME/.local/bin/terraform-1.16.5}"
LOG="$(mktemp -d)"; n=0; bad=0
step() {   # step "label" command...
  n=$((n + 1)); local f="$LOG/$n.log"
  if "${@:2}" >"$f" 2>&1; then printf 'PASS  %s\n' "$1"; else bad=$((bad + 1)); printf 'FAIL  %s  (log: %s)\n' "$1" "$f"; fi
}

step "tools at their pinned versions" bash lab/setup/install-wsl-tools.sh --check
step "after-signup.sh --help" bash lab/setup/after-signup.sh --help

made_env=0
if [ ! -f lab/setup/handback.env ]; then cp lab/setup/handback.env.example lab/setup/handback.env; made_env=1; fi
dry() { out="$(TERRAFORM_BIN="$TF" bash lab/setup/after-signup.sh 2>&1)" || return 1
        for s in A B C D E F; do grep -q "== $s\." <<<"$out" || return 1; done
        ! grep -q '^   \$ ' <<<"$out"; }   # a "$ " line would be a real command run
step "after-signup.sh dry run prints steps A to F and runs nothing" dry
[ "$made_env" = 0 ] || rm -f lab/setup/handback.env

step "terraform fmt -check (lab/terraform)" "$TF" fmt -check -recursive lab/terraform
for d in envs/bootstrap envs/dev envs/operator okta aws; do
  dir="lab/terraform/$d"
  step "terraform init -backend=false: $d" "$TF" -chdir="$dir" init -backend=false -input=false -lockfile=readonly -no-color
  step "terraform validate: $d" "$TF" -chdir="$dir" validate -no-color
  if compgen -G "$dir/tests/*.tftest.hcl" >/dev/null; then
    vf=(); [ "$d" = envs/dev ] && vf=(-var-file=lab.tfvars)
    step "terraform test (mocked): $d" "$TF" -chdir="$dir" test -no-color "${vf[@]}"
  fi
done

step "merge_tfvars tests" python3 -I -m unittest discover -s lab/setup/tests -p 'test_merge_tfvars.py'
step "Keychain shim tests" python3 -I -m unittest discover -s lab/scripts/demo/signin/tests -p 'test_keychain_shim.py'
step "Keychain port tests" python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_keychain_port.py'
step "kc (bash) tests" bash lab/scripts/demo/tests/keychain-sh.test.sh
step "store.mjs readSecret tests" node --test lab/scripts/demo/signin/tests/store.test.mjs
step "DC rotation tests" bash -c "python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_rotate_build_admin.py' && python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_rotate_tier_admin.py'"
step "Cloud Sync config tests" bash -c "python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_configure_sync.py' && python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_configure_sync_leavedate.py'"
step "break-glass rotation test" bash lab/scripts/break-glass/tests/rotate-password.test.sh
step "pipeline config test (fake az)" bash .github/scripts/tests/pipeline-config.test.sh
step "plain-English plan summary tests" python3 -I -m unittest discover -s .github/scripts/tests
step "scanner self-test tests" bash lab/pipelines/scanner-selftest/tests/selftest.test.sh
step "sign-in, Okta, HR connector, ServiceNow Node tests" node --test lab/scripts/demo/signin/tests/lib.test.mjs lab/scripts/demo/signin/tests/enroll.test.mjs lab/scripts/demo/signin/tests/identity.test.mjs lab/terraform/okta/tests/trust-claims.test.mjs lab/okta-migration/tests/lib.test.mjs lab/hris/connector/tests/connector.test.mjs lab/servicenow/tests/entra-access.test.mjs
step "ServiceNow tests" python3 -I -m unittest discover -s lab/servicenow/tests
step "KQL harness decoder tests" python3 -I -m unittest discover -s lab/monitoring/kusto-harness/tests -p 'test_*.py'
step "Pester + PSScriptAnalyzer (lab suite)" pwsh -NoProfile -NoLogo -File lab/scripts/powershell/tests/Invoke-LabTests.ps1 -CI
step "chapter 19: the prepared and the camera change pass the PR checks" bash demo/walkdown/ch19/rehearse.sh

echo; echo "$((n - bad)) of $n passed. Logs: $LOG"
[ "$bad" = 0 ]
