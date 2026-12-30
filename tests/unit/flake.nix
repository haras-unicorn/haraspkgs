{
  config,
  inputs,
  lib,
  selfLib,
  ...
}:

let
  fixture = builtins.toFile "haraspkgs-flake-fixture.nix" ''
    { self, config, lib, ... }:
    {
      self.lib.exported = {
        flake = true;
        value = "exported";
      };

      self.lib.internal = {
        self = true;
        value = "internal";
      };

      self.lib.both = {
        self = true;
        flake = true;
        value = "both";
      };

      self.flakeModules.extra = {
        value = {
          self.lib.fromFlakeModule = {
            flake = true;
            value = true;
          };
        };
      };

      self.overlays.overlays.dependency = {
        value = final: _prev: {
          dependency = final.hello;
        };
      };

      self.overlays.overlays.private = {
        value = final: _prev: {
          private = final.hello;
        };
      };

      self.overlays.overlays.hello = {
        flake = true;
        deps = [ "dependency" ];
        value = final: _prev: {
          greet = name: "hello ''${name}";
          seesHaraspkgs = final ? harasPackages.writeNushellApplication;
          hello = final.runCommand "hello" {
            meta = {
              description = "hello";
              mainProgram = "hello";
            };
          } '''
            mkdir -p $out/bin
            printf '#!/bin/sh\necho hello\n' > $out/bin/hello
            chmod +x $out/bin/hello
          ''';
        };
      };

      self.devModules.example = {
        self = false;
        flake = false;
        value =
          { pkgs, ... }:
          {
            name = "example-dev-shell";
            packages =
              [ pkgs.hello ]
              ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux (
                pkgs.harasPackages.makeBubblewrapWrapper {
                  name = "hello-wrapped";
                  package = pkgs.hello;
                }
              );
            shellHook = [
              "echo example"
              {
                text = "echo nested";
                depth = 2;
              }
            ];
            file = {
              ".generated.txt".text = "generated";
              ".ensured.txt".ensure = "ensured";
              ".ignored.txt" = {
                text = "ignored";
                ignore = true;
              };
              ".linked.txt".source = builtins.toFile "example-linked.txt" "linked\n";
            };
            git = {
              enable = true;
              ignore.patterns = "*.log";
              attributes = "*.nix text";
              hooks = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
                pre-commit.commands = "echo hook";
              };
            };
            passthru.checks.ok = pkgs.runCommand "example-ok" { } "touch $out";
          };
      };

      self.devModules.downstream = {
        value = { };
      };

      self.devShells.example = {
        value = {
          imports = [ config.self.devModules.example.value ];
        };
      };

      self.devTests.example = {
        flake = true;
        value = {
          modules = [
            config.self.devModules.example.value
            {
              shellHook = "echo dev-test-hook";
            }
          ];
          commands = [ "test -f .generated.txt" ];
        };
      };

      self.nixosTests.example = {
        flake = true;
        value =
          _:
          {
            containers.agent = { };
            testScript = "start_all()";
          };
      };

      self.containers.example = {
        value =
          _:
          {
            system.stateVersion = "26.05";
          };
      };

      self.benchmarks.example = {
        machine = "agent";
        service = "example.service";
        marker = "BENCHMARK";
        value =
          _:
          {
            containers.agent = { };
          };
      };

      self.nixpkgs.config = {
        allowUnfree = true;
      };

      self.nixpkgs.overlays = [
        (final: _prev: {
          from-user-overlay = final.hello;
        })
      ];

      self.lib.pkgsChecks = {
        flake = true;
        value = lib.genAttrs config.systems (system: {
          allowUnfree = config.self.lib.pkgs.''${system}.config.allowUnfree or false;
          fromUserOverlay = config.self.lib.pkgs.''${system} ? from-user-overlay;
        });
      };

      self.nixosConfigurations = lib.genAttrs config.systems (system: {
        flake = true;
        value =
          { ... }:
          {
            nixpkgs.system = system;
            networking.hostName = "machine";
            system.stateVersion = "26.05";

            home-manager.users.test = {
              home.username = "test";
              home.homeDirectory = "/home/test";
            };
          };
      });

      self.homeConfigurations.home = {
        flake = true;
        value =
          { ... }:
          {
            home.username = "test";
            home.homeDirectory = "/home/test";
            home.stateVersion = "26.05";
          };
      };

      self.homeModules.shared = {
        value =
          { ... }:
          {
            home.sessionVariables.HARASPKGS_SHARED = "shared";
          };
      };

    }
  '';

  outputs = selfLib.lib.makeFlake {
    inherit inputs;
    modules = [
      ../../src
      fixture
    ];
  };

  downstreamOutputs = selfLib.lib.makeFlake {
    inherit inputs;
    modules = [ fixture ];
  };

  optedOutOutputs = selfLib.lib.makeFlake {
    inherit inputs;
    modules = [ fixture ];
    haraspkgsOverlay = false;
  };

  minimalOutputs = selfLib.lib.makeFlake {
    inputs = {
      inherit (inputs) nixpkgs nix-unit;
    };
    modules = [ ];
  };
in
{
  self.lib.test = {
    flake = false;
    value = {
      devModules = outputs.devModules;
      devShells = lib.genAttrs config.systems (
        system: outputs.lib.${system}.devShells
      );
    };
  };

  self.unitTests.flake = {
    test-output-contract = {
      expr = {
        hasLib = outputs ? lib;
        hasFlakeModules = outputs ? flakeModules;
        hasDevShells = outputs ? devShells;
        hasDevTests = builtins.all (
          system: outputs.lib.${system} ? devTests
        ) config.systems;
        hasPackages = outputs ? packages;
        hasChecks = outputs ? checks;
        hasNixosConfigurations = outputs ? nixosConfigurations;
        hasHomeConfigurations = outputs ? homeConfigurations;
      };
      expected = {
        hasLib = true;
        hasFlakeModules = true;
        hasDevShells = true;
        hasDevTests = true;
        hasPackages = true;
        hasChecks = true;
        hasNixosConfigurations = true;
        hasHomeConfigurations = true;
      };
    };

    test-downstream-only-output-contract = {
      expr = {
        hasLib = downstreamOutputs ? lib;
        hasDevShells = downstreamOutputs ? devShells;
        hasPackages = downstreamOutputs ? packages;
        hasChecks = downstreamOutputs ? checks;
        hasOverlays = downstreamOutputs ? overlays;
        hasNixosConfigurations = downstreamOutputs ? nixosConfigurations;
      };
      expected = {
        hasLib = true;
        hasDevShells = true;
        hasPackages = true;
        hasChecks = true;
        hasOverlays = true;
        hasNixosConfigurations = true;
      };
    };

    test-downstream-only-self-modules = {
      expr = builtins.length downstreamOutputs.lib.selfModules;
      expected = 1;
    };

    test-downstream-inputs-fallback = {
      expr = {
        hasLib = minimalOutputs ? lib;
        hasFlakeModules = minimalOutputs ? flakeModules;
        hasDevShells = minimalOutputs ? devShells;
        hasPackages = minimalOutputs ? packages;
        hasChecks = minimalOutputs ? checks;
        hasOverlays = minimalOutputs ? overlays;
        hasNixosConfigurations = minimalOutputs ? nixosConfigurations;
      };
      expected = {
        hasLib = true;
        hasFlakeModules = true;
        hasDevShells = true;
        hasPackages = true;
        hasChecks = true;
        hasOverlays = true;
        hasNixosConfigurations = true;
      };
    };

    test-self-flake-flags = {
      expr = {
        hasExported = outputs.lib ? exported;
        hasBoth = outputs.lib ? both;
        hasInternal = outputs.lib ? internal;
      };
      expected = {
        hasExported = true;
        hasBoth = true;
        hasInternal = false;
      };
    };

    test-all-core-flake-modules-exported = {
      expr = builtins.all (name: outputs.flakeModules ? ${name}) [
        "assertions"
        "base"
        "benchmarks"
        "containers"
        "dev"
        "dev-tests"
        "machines"
        "nixos-tests"
        "nixpkgs"
        "systems"
        "unit-tests"
      ];
      expected = true;
    };

    test-flake-modules-default-group = {
      expr =
        builtins.isList outputs.flakeModules.default.imports
        && builtins.length outputs.flakeModules.default.imports == 11;
      expected = true;
    };

    test-all-core-dev-modules-exported = {
      expr = builtins.all (name: outputs.devModules ? ${name}) [
        "assertions"
        "check"
        "cli"
        "code-of-conduct"
        "contributing"
        "editorconfig"
        "file"
        "git"
        "gitleaks"
        "languages"
        "license"
        "nushell"
        "shell"
        "workflows"
      ];
      expected = true;
    };

    test-core-modules-not-in-self = {
      expr = builtins.length outputs.lib.selfModules == 1;
      expected = true;
    };

    test-downstream-dev-module-stays-in-self = {
      expr = {
        inSelf = outputs.lib.devModules ? downstream;
        inFlake = outputs.devModules ? downstream;
      };
      expected = {
        inSelf = true;
        inFlake = false;
      };
    };

    test-downstream-flake-module-imported = {
      expr = {
        imported = outputs.lib ? fromFlakeModule;
        inSelf = outputs.flakeModules ? extra;
      };
      expected = {
        imported = true;
        inSelf = false;
      };
    };

    test-flake-lib-values = {
      expr = {
        exported = outputs.lib.exported.value;
        both = outputs.lib.both.value;
      };
      expected = {
        exported = "exported";
        both = "both";
      };
    };

    test-internal-not-exported = {
      expr = outputs.lib ? internal;
      expected = false;
    };

    test-overlay-flake-output = {
      expr = outputs.overlays ? hello;
      expected = true;
    };

    test-home-configuration = {
      expr = outputs.homeConfigurations ? home;
      expected = true;
    };
  };

  perSystem =
    { system, pkgs, ... }:
    let
      evaluateShell =
        module:
        (
          (pkgs.extend selfLib.overlays.overlays.dev)
          .${selfLib.overlays.namespace}.evaluateDevShellAttrs
            { }
            [
              outputs.devModules.assertions
              outputs.devModules.file
              outputs.devModules.shell
            ]
            { test = module; }
        ).test.drvPath;
    in
    {
      self.unitTests.dev-assertions = {
        test-failed-assertion = {
          expr = evaluateShell {
            assertions = [
              {
                assertion = false;
                message = "failed on purpose";
              }
            ];
          };
          expectedError = {
            type = "ThrownError";
            msg = "failed on purpose";
          };
        };

        test-file-with-two-contents = {
          expr = evaluateShell {
            file."example.txt" = {
              text = "text";
              ensure = "ensure";
            };
          };
          expectedError = {
            type = "ThrownError";
            msg = "takes only one of them";
          };
        };
      };

      self.unitTests.flake-system = {
        test-downstream-only-overlay-package = {
          expr = downstreamOutputs.packages.${system} ? hello;
          expected = true;
        };

        test-downstream-only-overlay-app = {
          expr = downstreamOutputs.apps.${system} ? hello;
          expected = true;
        };

        test-overlay-dependency-listed = {
          expr = {
            package = downstreamOutputs.packages.${system} ? dependency;
            app = downstreamOutputs.apps.${system} ? dependency;
          };
          expected = {
            package = true;
            app = true;
          };
        };

        test-private-overlay-not-listed = {
          expr = {
            package = downstreamOutputs.packages.${system} ? private;
            app = downstreamOutputs.apps.${system} ? private;
          };
          expected = {
            package = false;
            app = false;
          };
        };

        test-legacy-packages = {
          expr = {
            package = downstreamOutputs.legacyPackages.${system} ? hello;
            helper = downstreamOutputs.legacyPackages.${system}.greet "you";
            private = downstreamOutputs.legacyPackages.${system} ? private;
          };
          expected = {
            package = true;
            helper = "hello you";
            private = false;
          };
        };

        test-haraspkgs-overlay-default = {
          expr = downstreamOutputs.legacyPackages.${system}.seesHaraspkgs;
          expected = true;
        };

        test-haraspkgs-overlay-opt-out = {
          expr = optedOutOutputs.legacyPackages.${system}.seesHaraspkgs;
          expected = false;
        };

        test-downstream-only-dev-shell = {
          expr = downstreamOutputs.lib.${system}.devShells ? example;
          expected = true;
        };

        test-nixpkgs-config = {
          expr = outputs.lib.pkgsChecks.value.${system}.allowUnfree;
          expected = true;
        };

        test-nixpkgs-overlay = {
          expr = outputs.lib.pkgsChecks.value.${system}.fromUserOverlay;
          expected = true;
        };

        test-nixos-configuration = {
          expr = outputs.nixosConfigurations.${system}.config.networking.hostName;
          expected = "machine";
        };

        test-nixos-shared-home-modules-is-list = {
          expr =
            builtins.isList
              outputs.nixosConfigurations.${system}.config.home-manager.sharedModules;
          expected = true;
        };

        test-nixos-shared-home-module-applied = {
          expr =
            outputs.nixosConfigurations.${system}.config.home-manager.users.test.home.sessionVariables.HARASPKGS_SHARED;
          expected = "shared";
        };

        test-home-shared-module-applied = {
          expr =
            outputs.homeConfigurations.home.config.home.sessionVariables.HARASPKGS_SHARED;
          expected = "shared";
        };

        test-home-nix-module-applied = {
          expr = {
            hasFlakes = builtins.elem "flakes" outputs.homeConfigurations.home.config.nix.settings.experimental-features;
            hasPackage = outputs.homeConfigurations.home.config.nix.package != null;
          };
          expected = {
            hasFlakes = true;
            hasPackage = true;
          };
        };
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        test-nixos-test-check = {
          expr = outputs.checks.${system} ? nixos-test-example;
          expected = true;
        };

        test-container-is-function = {
          expr = builtins.isFunction outputs.lib.containers.${system}.example;
          expected = true;
        };

        test-container-realized = {
          expr = (outputs.lib.containers.${system}.example { }) ? nspawn;
          expected = true;
        };

        test-benchmark-is-function = {
          expr = builtins.isFunction outputs.lib.benchmarks.${system}.example;
          expected = true;
        };

        test-benchmark-realized = {
          expr = (outputs.lib.benchmarks.${system}.example { }).drvPath != "";
          expected = true;
        };
      };

      self.unitTests.devTests = {
        test-dev-test-lib = {
          expr = outputs.lib.${system}.devTests ? example;
          expected = true;
        };

        test-dev-test-check = {
          expr = outputs.checks.${system} ? dev-test-example;
          expected = true;
        };

        test-dev-test-name = {
          expr = outputs.lib.${system}.devTests.example.name;
          expected = "dev-test-example";
        };
      };
    };
}
