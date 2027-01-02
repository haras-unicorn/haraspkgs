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

        package = pkgs.${namespace}.makeBubblewrapWrapper {
          name = "dev-cspell-scope";
          package = config.cspell.nodePackage;
          arguments = [
            "${./scope.mjs}"
            (builtins.toJSON {
              # the libraries that the `cspell` command itself uses
              cspell = "${config.cspell.package}/lib/node_modules/cspell/packages";
              inherit (config.cspell)
                lintOptions
                sharedFiles
                filesWithoutComments
                ;
            })
          ];
        };

        integrations = lib.optionalAttrs (options ? check) {
          check.checks.cspell-scope = {
            packages = [ package ];
            commands = "dev-cspell-scope";
          };
        };
      in
      {
        options.cspell = {
          enable = lib.mkEnableOption "the check of where cspell words are listed";

          package = lib.mkPackageOption pkgs "cspell" { };

          nodePackage = lib.mkPackageOption pkgs "nodejs" { };

          lintOptions = lib.mkOption {
            type = (pkgs.formats.json { }).type;
            default = { };
            example = {
              dot = true;
            };
            description = ''
              Options for the `lint` function of cspell, which are its command
              line flags in camel case. Give the ones your spelling check uses,
              so that both read the same files.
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
            packages = [ package ];
          }
          // integrations
        );
      };
  };
}
