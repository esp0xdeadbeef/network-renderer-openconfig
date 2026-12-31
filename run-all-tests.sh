#!/usr/bin/env bash
# Delegation shim installed as each network-* repo's run-all-tests.sh
# (FS-166/FS-981). The implementation lives only in
# nixos/library/network/run-all-tests.sh; this file just execs it.
set -euo pipefail
repo_root="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
workspace_root="$(cd "${repo_root}/.." && pwd)"
shared="${workspace_root}/nixos/library/network/run-all-tests.sh"
if [ ! -x "$shared" ]; then
  echo "run-all-tests.sh: shared runner not found at ${shared}" >&2
  exit 1
fi
exec "$shared" --repo-dir "$repo_root"
