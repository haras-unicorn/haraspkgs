{
  self.devTests.contributing = {
    flake = true;
    value = {
      modules = [
        {
          contributing = {
            enable = true;
            path = "CONTRIBUTING.example.md";
          };
        }
      ];
      commands = [
        "test -f CONTRIBUTING.example.md"
        "grep -q '^# Contributing' CONTRIBUTING.example.md"
        "grep -q 'nix develop' CONTRIBUTING.example.md"
        "grep -q 'dev --help' CONTRIBUTING.example.md"
      ];
    };
  };

  self.devTests.contributing-text = {
    flake = true;
    value = {
      modules = [
        {
          contributing = {
            enable = true;
            path = "CONTRIBUTING.example.md";
            text = "Custom contributing text.\n";
          };
        }
      ];
      commands = [
        "grep -q 'Custom contributing text' CONTRIBUTING.example.md"
        "! grep -q 'nix develop' CONTRIBUTING.example.md"
      ];
    };
  };

  self.devTests.contributing-disabled = {
    flake = true;
    value = {
      modules = [ { contributing.path = "CONTRIBUTING.example.md"; } ];
      commands = [ "test ! -e CONTRIBUTING.example.md" ];
    };
  };
}
