# THE NAMED READER FOR THE CANONICAL SITE COLLECTION.
#
# FS-172-HDS-020-SDS-010-SMS-010: the declaration in boundary/consumed-paths.nix
# names `canonical.canonicalSites`; this is the production read the audit
# compares it against. The FS-540-HDS-010-SDS-010-SMS-050 DNS posture projection
# maps the site facts from here, never from the plain model the bundle wraps.
{ }:
{
  sites =
    validated:
    let
      canonical = validated.canonical or { };
      sites = canonical.canonicalSites or { };
    in
    sites;
}
