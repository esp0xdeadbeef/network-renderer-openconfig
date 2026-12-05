# THE NAMED READER FOR THE CANONICAL INTERFACE COLLECTION.
#
# FS-172-HDS-020-SDS-010-SMS-010: the declaration in boundary/consumed-paths.nix
# names `canonical.canonicalInterfaces`, and this is the production read the
# audit compares it against. FS-310-HDS-040-SDS-010-SMS-100 forbids a renderer
# reading the plain control-plane model the bundle wraps (`network.data`), so
# this reader takes only the bundle's canonical section and fails closed with
# the renderer's named diagnostic when the collection is absent.
{ }:
{
  interfaces =
    validated:
    let
      canonical = validated.canonical or { };
      interfaces = canonical.canonicalInterfaces or null;
    in
    if !(builtins.isList interfaces) || interfaces == [ ] then
      throw "OC_REQUIRED_CANONICAL_FIELD_MISSING: canonical.canonicalInterfaces is absent from the validated canonical bundle (FS-310-HDS-040-SDS-010-SMS-100)"
    else
      interfaces;
}
