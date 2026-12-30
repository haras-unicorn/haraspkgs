{
  self.flakeModules.assertions = {
    self = false;
    flake = true;
    value = { lib, config, ... }: {
      options.self = {
        assertions = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                assertion = lib.mkOption {
                  type = lib.types.bool;
                  description = "What to assert.";
                };
                message = lib.mkOption {
                  type = lib.types.str;
                  description = "What error message to show";
                };
              };
            }
          );
        };
      };

      config.self.lib.asserted =
        let
          failed = builtins.filter (
            { assertion, ... }: !assertion
          ) config.self.assertions;
        in
        assert lib.assertMsg (failed == [ ]) ''
          Flake assertions failed:
          ${builtins.concatStringsSep "\n\n" (
            builtins.map ({ message, ... }: message) failed
          )}
        '';
        true;
    };
  };
}
