{
  self.devModules.assertions = {
    self = false;
    flake = true;
    value =
      { lib, ... }:
      {
        options.assertions = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                assertion = lib.mkOption {
                  type = lib.types.bool;
                  description = "What to assert.";
                };

                message = lib.mkOption {
                  type = lib.types.str;
                  description = "Error message shown when the assertion fails.";
                };
              };
            }
          );
          default = [ ];
          description = "Assertions checked when the dev shell is evaluated.";
        };
      };
  };
}
