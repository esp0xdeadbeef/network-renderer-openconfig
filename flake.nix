{
  description = "CPM to OpenConfig semantic projection";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    openconfig = {
      url = "github:openconfig/public";
      flake = false;
    };

    network-control-plane-model.url = "github:esp0xdeadbeef/network-control-plane-model";
    network-control-plane-model.inputs.nixpkgs.follows = "nixpkgs";

    network-realization-model.url = "github:esp0xdeadbeef/network-realization-model";
    network-realization-model.inputs.nixpkgs.follows = "nixpkgs";
    network-realization-schema.url = "github:esp0xdeadbeef/network-realization-schema";
    network-realization-schema.inputs.nixpkgs.follows = "nixpkgs";
    # ONE NODE PER REPOSITORY.
    #
    # Both the model and the schema declare network-labs as an input, and
    # network-labs declares them, so an unfollowed edge makes Nix fork a
    # duplicate snapshot rather than reuse this lock's nodes. This lock carries
    # no root `network-labs` (it is `flake = false` below), so the fork was the
    # only network-labs in the graph -- and it dragged in stale revisions:
    #
    #   network-compiler@5a8682f, network-realization-schema@730ca4f
    #
    # measured in the network-labs renderer matrix, where every test that
    # evaluated this flake tried to download them and died with "Could not
    # resolve host: github.com" in the closed store. Following the two edges
    # collapses the lock from 96 nodes to 45.
    network-realization-schema.inputs.network-control-plane-model.follows = "network-control-plane-model";
    network-realization-schema.inputs.network-labs.follows = "network-labs";
    network-realization-model.inputs.network-control-plane-model.follows = "network-control-plane-model";
    network-realization-model.inputs.network-labs.follows = "network-labs";
    network-realization-model.inputs.network-realization-schema.follows = "network-realization-schema";

    network-labs = {
      url = "github:esp0xdeadbeef/network-labs";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      openconfig,
      network-control-plane-model,
      network-realization-model,
      network-realization-schema,
      network-labs,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      flakeLock = builtins.fromJSON (builtins.readFile ./flake.lock);
      openconfigRevision =
        flakeLock.nodes.openconfig.locked.rev or (throw "flake.lock lacks nodes.openconfig.locked.rev");
      cpmNodeName = flakeLock.nodes.root.inputs.network-control-plane-model;
      cpmNode = flakeLock.nodes.${cpmNodeName};
      cpmRevision = cpmNode.locked.rev or (throw "flake.lock lacks the CPM revision");
      forwardingNodeName = cpmNode.inputs.network-forwarding-model;
      compilerNodeName = flakeLock.nodes.${forwardingNodeName}.inputs.network-compiler;
      compilerRevision =
        flakeLock.nodes.${compilerNodeName}.locked.rev or (throw "flake.lock lacks the compiler revision");
      networkLabsNodeName = flakeLock.nodes.root.inputs.network-labs;
      networkLabsRevision =
        flakeLock.nodes.${networkLabsNodeName}.locked.rev
          or (throw "flake.lock lacks the network-labs revision");
      fs230TraceId = "FS-230";
      mkSystemLib =
        _system:
        let
          dnsPosture = import ./dns-posture.nix {
            inherit network-realization-model;
            lib = nixpkgs.lib;
          };
          canonicalInput = import ./lib/boundary/canonical-input.nix { };
          canonicalSites = import ./lib/boundary/canonical-sites.nix { };
        in
        {
          renderer.canonical = {
            validateInput =
              {
                bundle,
                platformBinding ? null,
              }:
              let
                validated = network-realization-model.lib.validateRendererInput {
                  inherit bundle platformBinding;
                  expectedTarget = "openconfig";
                };
              in
              # FS-172: this controlled construction API
              # reads the declared canonical paths in production. A bundle with no
              # canonical interface collection cannot render an OpenConfig
              # instance, so the read fails closed before any mapping runs.
              builtins.seq (canonicalInput.interfaces validated)
                (builtins.seq (canonicalSites.sites validated) validated);
            inherit (dnsPosture) project validateProjection;
          };
        };
    in
    {

      # THE ENVIRONMENT THE TESTS NEED, DECLARED IN THE REPO-ROOT FLAKE.
      #
      # Every suite here shells out to nix, jq and git, and some use rg, ssh and
      # python3. Until this existed those came from the runner image plus ad-hoc
      # `curl`s in the workflow, so the environment was implicit: no derivation
      # described it, nothing could cache it coherently, and each job re-fetched the
      # same bytes.
      #
      # `nix develop` and `nix build .#devShells.<sys>.default` are the two consumers.
      # CI reads the PATH that `nix print-dev-env` reports and exports it, so the tools
      # a test runs are the ones declared here and nothing is installed outside it.
      #
      # Deliberately no `pkgs.nix`: CI installs its own Nix, and two versions evaluate
      # the same flake to different derivations -- which silently breaks every cache.
      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            name = "network-tests";
            packages = [
              pkgs.git
              pkgs.jq
              pkgs.openssh
              pkgs.python3
              pkgs.ripgrep
              pkgs.zstd
            ];
          };
        }
      );

      libBySystem = forAllSystems mkSystemLib;
      lib = mkSystemLib "x86_64-linux";

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          render-openconfig = pkgs.writeShellApplication {
            name = "render-openconfig";
            runtimeInputs = [ pkgs.python3 ];
            text = ''
              exec python3 ${./render-openconfig.py} \
                --mapping-rules ${./openconfig-interface-mapping-v1.json} \
                --validator ${self.packages.${system}.validate-oc-instance}/bin/validate-oc-instance \
                "$@"
            '';
          };

          validate-oc-instance = pkgs.writeShellApplication {
            name = "validate-oc-instance";
            runtimeInputs = [
              pkgs.libyang
              pkgs.python3
            ];
            text = ''
              exec python3 ${./validate-openconfig.py} \
                --model-root ${openconfig} \
                --flake-lock ${./flake.lock} \
                --expected-model-rev ${openconfigRevision} \
                "$@"
            '';
          };

          default = self.packages.${system}.render-openconfig;
        }
      );

      apps = forAllSystems (system: {
        yanglint = {
          type = "app";
          program = "${nixpkgs.legacyPackages.${system}.libyang}/bin/yanglint";
        };

        render-openconfig = {
          type = "app";
          program = "${self.packages.${system}.render-openconfig}/bin/render-openconfig";
        };

        validate-oc-instance = {
          type = "app";
          program = "${self.packages.${system}.validate-oc-instance}/bin/validate-oc-instance";
        };

        default = self.apps.${system}.render-openconfig;
      });

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
