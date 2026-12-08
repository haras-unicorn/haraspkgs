{
  self.devModules.contributing = {
    self = false;
    flake = true;
    value =
      { config, lib, ... }:
      let
        contributing = config.contributing;

        defaultText = ''
          # Contributing

          Everything you need is in the dev shell. Enter it:

          ```sh
          nix develop
          # or, with direnv
          direnv allow
          ```

          The shell brings every tool the repository needs and writes the files it
          generates. Run `dev --help` to see the available commands, and run the
          ones that format and check the repository before you open a pull
          request.
        '';
      in
      {
        options.contributing = {
          enable = lib.mkEnableOption "CONTRIBUTING.md file";

          path = lib.mkOption {
            type = lib.types.str;
            default = "CONTRIBUTING.md";
            description = "Path of the generated contributing file.";
          };

          text = lib.mkOption {
            type = lib.types.lines;
            default = defaultText;
            description = "Text of the contributing file.";
          };
        };

        config = lib.mkIf contributing.enable {
          file.${contributing.path}.text = contributing.text;
        };
      };
  };
}
