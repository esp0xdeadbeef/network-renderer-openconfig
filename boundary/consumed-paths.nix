# THE CONSUMED-PATH DECLARATION FOR network-renderer-openconfig.
#
# FS-172: "every canonical JSON pointer a repository reads
# is declared, and every declared pointer is actually read". The audit is
# `tests/FS-172.sh`.
#
# AUTHOR IT FROM THE FS ROWS THIS REPOSITORY IMPLEMENTS, NOT FROM WHAT THE CODE
# READS. A declaration copied out of the source describes the current
# implementation, which is what the audit exists to constrain; adding a path to
# silence the audit is a lie about the boundary
# (FS-172 §Module Responsibilities).
#
# FS-310 names the canonical collections a renderer may
# map. This renderer maps the interface collection and the site collection; the
# plain control-plane model the bundle wraps (`network.data`) is upstream
# authority and is not a renderer input.
#
# Entries are EXACT dotted pointers with the FS row that grants each one.
# A wildcard, a bracket, a prefix or a bare section name is not a declaration and
# fails as BOUNDARY_CONTRACT_WIDENED.
[
  {
    pointer = "canonical.canonicalInterfaces";
    fs = "FS-310";
    why = "the canonical interface collection this renderer maps; every emitted interface field records the canonical path it came from and no interface is inferred from the wrapped plain model";
  }
  {
    pointer = "canonical.canonicalSites";
    fs = "FS-310";
    why = "the canonical site collection the FS-540 DNS posture projection maps through lib/boundary/canonical-sites.nix";
  }
]
