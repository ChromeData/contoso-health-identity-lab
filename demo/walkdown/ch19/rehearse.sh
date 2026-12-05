#!/usr/bin/env bash
# =============================================================================
# rehearse.sh - chapter 19 offline, before the camera (task B15 runs it)
# -----------------------------------------------------------------------------
#   bash demo/walkdown/ch19/rehearse.sh        (in WSL, from the repo root)
# In a throwaway git worktree of HEAD:
#   1. supporting.patch applies (the tests and docs, written first)
#   2. the entitlement test FAILS: the tests ask for a package that is not there
#   3. camera.patch applies (the two files typed on camera, and the module
#      README that module-docs.sh makes from them)
#   4. the checks of the pull request pass: terraform fmt, module READMEs,
#      the mocked tests of modules/entitlement and envs/dev, and the Pester
#      files that read the catalog and the rules
# Signs in to nothing. Removes the worktree at the end.
# =============================================================================
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"; cd "$ROOT"
TF="${TERRAFORM_BIN:-$HOME/.local/bin/terraform-1.16.5}"
HERE="$ROOT/demo/walkdown/ch19"
WT="$(mktemp -d)/ch19"; bad=0
git worktree add -q --detach "$WT" HEAD || exit 1
trap 'git -C "$ROOT" worktree remove --force "$WT" >/dev/null 2>&1' EXIT
cd "$WT"
ok()   { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; bad=1; }

git apply "$HERE/supporting.patch" && ok "supporting.patch applies" || { fail "supporting.patch applies"; exit 1; }
"$TF" -chdir=lab/terraform/modules/entitlement init -backend=false -input=false -no-color >/dev/null 2>&1
if "$TF" -chdir=lab/terraform/modules/entitlement test -no-color >/dev/null 2>&1; then
  fail "before the camera edit, the entitlement test fails (it asks for the new package)"
else
  ok "before the camera edit, the entitlement test fails (it asks for the new package)"
fi
git apply "$HERE/camera.patch" && ok "camera.patch applies" || { fail "camera.patch applies"; exit 1; }

"$TF" fmt -check -recursive lab/terraform >/dev/null && ok "terraform fmt -check" || fail "terraform fmt -check"
bash lab/terraform/tools/module-docs.sh --check >/dev/null 2>&1 && ok "module READMEs are current" || fail "module READMEs are current (needs terraform-docs: install-wsl-tools.sh)"
"$TF" -chdir=lab/terraform/modules/entitlement test -no-color >/dev/null 2>&1 && ok "terraform test (mocked): modules/entitlement" || fail "terraform test (mocked): modules/entitlement"
"$TF" -chdir=lab/terraform/envs/dev init -backend=false -input=false -lockfile=readonly -no-color >/dev/null 2>&1
"$TF" -chdir=lab/terraform/envs/dev test -no-color -var-file=lab.tfvars >/dev/null 2>&1 && ok "terraform test (mocked): envs/dev" || fail "terraform test (mocked): envs/dev"
pwsh -NoProfile -NoLogo -Command '
  $c = New-PesterConfiguration
  $c.Run.Path = @("lab/scripts/powershell/tests/Set-AutoAssignmentPolicies.Tests.ps1", "lab/scripts/powershell/tests/02-Joiner.Tests.ps1")
  $c.Output.Verbosity = "None"; $c.Run.PassThru = $true
  $r = Invoke-Pester -Configuration $c
  if ($r.FailedCount -gt 0 -or $r.PassedCount -eq 0) { exit 1 }' >/dev/null 2>&1 \
  && ok "Pester: Set-AutoAssignmentPolicies and 02-Joiner" || fail "Pester: Set-AutoAssignmentPolicies and 02-Joiner"

[ "$bad" = 0 ] && echo "chapter 19 rehearsal: all passed" || echo "chapter 19 rehearsal: FAILED"
exit "$bad"
