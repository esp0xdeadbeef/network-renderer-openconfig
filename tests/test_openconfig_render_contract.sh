#!/usr/bin/env bash
# FS IDs: FS-110 FS-150 FS-160 FS-161 FS-162 FS-168 FS-169 FS-310 FS-321 FS-780
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../network-labs/tests/lib/model-fixture.sh
source "${repo_root}/../network-labs/tests/lib/model-fixture.sh"
tmp="$(mktemp -d "${TMPDIR:-/var/tmp}/openconfig-contract.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

example="${network_labs_root}/examples/single-wan-uplink-static-egress"
build_example_bundle "${example}" "${tmp}/bundle.json" "lab-host"
# The OpenConfig package uses its pinned inputs; run it via the local flake path.
render() {
  local bundle="$1" out="$2"
  ( cd "$repo_root" && nix run --extra-experimental-features 'nix-command flakes' --no-write-lock-file \
    --override-input network-labs "path:${network_workspace_root}/network-labs" \
    --override-input network-realization-model "path:${network_workspace_root}/network-realization-model" \
    --override-input network-realization-schema "path:${network_workspace_root}/network-realization-schema" \
    --override-input network-control-plane-model "path:${network_workspace_root}/network-control-plane-model" \
    "path:${repo_root}#render-openconfig" -- "$bundle" ) >"$out" 2>"${tmp}/err"
}
render "${tmp}/bundle.json" "${tmp}/out1.json" || { cat "${tmp}/err" >&2; exit 1; }
render "${tmp}/bundle.json" "${tmp}/out2.json" || { cat "${tmp}/err" >&2; exit 1; }

python3 - "${tmp}/bundle.json" "${tmp}/out1.json" "${tmp}/out2.json" <<'PY'
import json, pathlib, sys
bundle = json.load(open(sys.argv[1])); a = json.load(open(sys.argv[2])); b = json.load(open(sys.argv[3]))
assert a["status"] == "OK" and a["code"] == "OC_INSTANCE_ACCEPTED"
assert a["bundleIdentity"] == bundle["bundleIdentity"]
assert a.get("mappingRuleSet") and a.get("instance") and isinstance(a["instance"], dict)
assert isinstance(a.get("fieldProvenance"), list) and a["fieldProvenance"] and all(isinstance(v, dict) and v.get("canonicalPath") and v.get("ruleIdentity") for v in a["fieldProvenance"])
assert a.get("yangValidation", {}).get("code") == "OC_YANG_VALIDATION_PASS"
assert a["yangValidation"]["bundleIdentity"] == bundle["bundleIdentity"]
assert a.get("networkAccess") is not True
def strip_timestamps(o):
    if isinstance(o, dict):
        return {k: strip_timestamps(v) for k, v in o.items() if k not in ("validatedAt", "instanceDocument")}
    if isinstance(o, list):
        return [strip_timestamps(v) for v in o]
    return o
assert strip_timestamps(a) == strip_timestamps(b), "OpenConfig render not deterministic"
interfaces = a["instance"].get("openconfig-interfaces:interfaces", {}).get("interface", [])
assert isinstance(interfaces, list) and interfaces, "no OpenConfig interfaces emitted"
PY

# A raw CPM payload is rejected before mapping.
OPENCONFIG_RAW_INTENT_PATH="${example}/intent.nix" \
OPENCONFIG_RAW_INVENTORY_PATH="${example}/inventory-nixos.nix" \
nix eval --extra-experimental-features 'nix-command flakes' --impure --json --no-write-lock-file \
  --override-input network-labs "path:${network_workspace_root}/network-labs" \
  --override-input network-forwarding-model "path:${network_workspace_root}/network-forwarding-model" \
  --override-input network-compiler "path:${network_workspace_root}/network-compiler" \
  "path:${network_workspace_root}/network-control-plane-model#lib.x86_64-linux" --apply '
    lib: lib.compileAndBuildFromPaths {
      inputPath = builtins.getEnv "OPENCONFIG_RAW_INTENT_PATH";
      inventoryPath = builtins.getEnv "OPENCONFIG_RAW_INVENTORY_PATH";
    }
  ' > "${tmp}/raw-cpm.json"
if ( cd "$repo_root" && nix run --extra-experimental-features 'nix-command flakes' --no-write-lock-file \
    --override-input network-labs "path:${network_workspace_root}/network-labs" \
    --override-input network-realization-model "path:${network_workspace_root}/network-realization-model" \
    --override-input network-realization-schema "path:${network_workspace_root}/network-realization-schema" \
    --override-input network-control-plane-model "path:${network_workspace_root}/network-control-plane-model" \
    "path:${repo_root}#render-openconfig" -- "${tmp}/raw-cpm.json" ) >"${tmp}/raw.out" 2>"${tmp}/raw.err"; then
  echo "FAIL openconfig contract: raw CPM was accepted" >&2; exit 1
fi
echo "PASS openconfig contract (canonical bundle render, provenance, pinned YANG validation, deterministic, raw-CPM reject)"
