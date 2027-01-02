{ selfLib, ... }:

{
  self.devModules.cspell = {
    self = false;
    flake = true;
    value =
      {
        config,
        lib,
        options,
        pkgs,
        ...
      }:
      let
        namespace = selfLib.overlays.namespace;

        format = pkgs.formats.json { };

        cspell = pkgs.${namespace}.makeBubblewrapWrapper {
          name = "cspell";
          package = config.cspell.package;
        };

        sandboxed = pkgs.${namespace}.makeBubblewrapWrapper {
          name = "dev-cspell-sandboxed";
          package = config.cspell.nodePackage;
          arguments = [
            "${./check.mjs}"
            (builtins.toJSON {
              # the libraries that the `cspell` command itself uses
              cspell = "${config.cspell.package}/lib/node_modules/cspell/packages";
              # what writes the proposed settings as Nix
              tools = {
                nix = lib.getExe config.cspell.nixPackage;
                nixfmt = lib.getExe config.cspell.nixfmtPackage;
              };
              inherit (config.cspell)
                lintOptions
                sharedFiles
                filesWithoutComments
                ;
            })
          ];
        };

        # cspell finds its config and files from where it runs
        package = pkgs.writeShellApplication {
          name = "dev-cspell";
          runtimeInputs = [ pkgs.${namespace}.flake-root ];
          text = ''
            cd "$(flake-root)"
            exec ${lib.getExe sandboxed} "$@"
          '';
        };

        # The file module is looked up in `options`, because `config` would
        # depend on what this adds to it.
        integrations =
          lib.optionalAttrs (options ? file) {
            file."cspell.yaml".bwrap.source =
              format.generate "cspell.yaml" config.cspell.settings;
          }
          // lib.optionalAttrs (options ? check) {
            check.checks.cspell = {
              packages = [ package ];
              commands = "dev-cspell";
            };
          };
      in
      {
        options.cspell = {
          enable = lib.mkEnableOption "spell checking with cspell";

          package = lib.mkPackageOption pkgs "cspell" { };

          nodePackage = lib.mkPackageOption pkgs "nodejs" { };

          nixPackage = lib.mkPackageOption pkgs "nix" { };

          nixfmtPackage = lib.mkPackageOption pkgs "nixfmt" { };

          settings = lib.mkOption {
            type = format.type;
            default = { };
            example = {
              language = "en";
              words = [ "haraspkgs" ];
            };
            description = "The cspell config, which becomes `cspell.yaml`.";
          };

          lintOptions = lib.mkOption {
            type = format.type;
            default = { };
            example = {
              dot = true;
            };
            description = ''
              Options for the `lint` function of cspell, which are its command
              line flags in camel case.
            '';
          };

          sharedFiles = lib.mkOption {
            type = lib.types.ints.positive;
            default = 2;
            description = ''
              How many files have to use a word before it belongs in a word list
              and not in a comment in each file.
            '';
          };

          filesWithoutComments = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "*.json"
              "*.lock"
            ];
            description = ''
              Names of files that cannot hold a comment, as globs. Their words
              belong in a word list.
            '';
          };
        };

        config = lib.mkIf config.cspell.enable (
          {
            cspell.settings.version = lib.mkDefault "0.2";

            packages = [
              cspell
              package
            ];
          }
          // integrations
        );
      };
  };
}
