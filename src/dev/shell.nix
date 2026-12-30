{ selfLib, ... }:

{
  self.devModules.shell = {
    self = false;
    flake = true;
    value =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      {
        options = {
          name = lib.mkOption {
            type = lib.types.str;
            default = "haraspkgs-dev-shell";
            description = "Derivation name used for the shell.";
          };

          packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "Packages added to the shell.";
          };

          bashInteractive.enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              Add `bashInteractive` to the shell packages. The bash that
              `nix develop` uses is built without readline, so it cannot load
              user configuration such as completion and key bindings.
            '';
          };

          buildInputs = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "Build inputs added to the shell.";
          };

          nativeBuildInputs = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "Native build inputs added to the shell.";
          };

          inputsFrom = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "Derivations whose build inputs are inherited.";
          };

          shellHook = lib.mkOption {
            type = selfLib.dev.commands;
            default = [ ];
            description = "Commands run when the shell starts.";
          };

          env = lib.mkOption {
            type = lib.types.attrsOf lib.types.envVar;
            default = { };
            description = "Environment variables exported by the shell.";
          };

          passthru = lib.mkOption {
            type = lib.types.mkOptionType {
              name = "attrs";
              description = "nested attribute set";
              descriptionClass = "noun";
              check = value: lib.isAttrs value;
              merge =
                loc: defs:
                lib.foldl' lib.recursiveUpdate { } (builtins.map (def: def.value) defs);
            };
            default = { };
            description = "Derivation passthru attrs.";
          };
        };

        config = {
          packages = lib.optional config.bashInteractive.enable pkgs.bashInteractive;
        };
      };
  };
}
