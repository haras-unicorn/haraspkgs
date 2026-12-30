{
  self.devTests.assertions = {
    flake = true;
    value = {
      modules = [
        {
          assertions = [
            {
              assertion = true;
              message = "holds";
            }
          ];
          env.ASSERTED = "yes";
        }
      ];
      commands = [ ''test "$ASSERTED" = yes'' ];
    };
  };
}
