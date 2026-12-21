# network-renderer-openconfig

OpenConfig peer renderer: maps explicit canonical interface identity to OpenConfig JSON_IETF with field provenance and pinned YANG validation; reports platform limitations instead of inventing semantics.

## Contract

The authoritative requirements and ownership matrix are in the canonical FS:
`network-codex-agent/GAMP/FS/README.md`. This repository's FS coverage:
FS-110 FS-150 FS-160 FS-161 FS-162 FS-168 FS-169 FS-310 FS-321 FS-780

Every renderer/model layer consumes only its declared upstream contract (one
validated canonical realization bundle plus optional validated platform binding
for renderers); raw intent/inventory/CPM authority is never a renderer input.
Invalid, partial or ambiguous input fails visibly at the owning layer. Outputs
are deterministic and fail closed.

## API / usage

`nix run .#render-openconfig -- <validated-canonical-bundle.json>`, `nix run .#validate-oc-instance -- ...`, `libBySystem.<system>.renderer.canonical.validateInput`.

## Tests

```bash
./run-all-tests.sh
```

The suite is FS-driven and lives in `tests/`:
`tests/test_openconfig_render_contract.sh`.
