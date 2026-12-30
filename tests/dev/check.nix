{
  self.devTests.check = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, ... }: {
          check.checks.example = {
            packages = [ pkgs.hello ];
            commands = "hello --greeting check-ok > check.txt";
          };
        })
      ];
      commands = [
        "dev check"
        "grep -qx 'check-ok' check.txt"
      ];
    };
  };

  # a build cannot run `nix`, so a stand-in records what it was asked to do
  self.devTests.check-ifd = {
    flake = true;
    value = {
      modules = [ { check.checks.example.commands = "true"; } ];
      commands = [
        ''
          mkdir bin
          printf '#!/bin/sh\necho "$@" >> nix-arguments\n' > bin/nix
          chmod +x bin/nix
          PATH="$PWD/bin:$PATH" dev check-ifd
          PATH="$PWD/bin:$PATH" dev check-ifd other
          grep -q 'allow-import-from-derivation false .#default$' nix-arguments
          grep -q 'allow-import-from-derivation false .#other$' nix-arguments
        ''
      ];
    };
  };

  self.devTests.check-podman = {
    flake = true;
    value = {
      podman.enable = true;
      modules = [
        ({ pkgs, ... }: {
          check.checks.example = {
            podman = {
              enable = true;
              images = [
                (pkgs.dockerTools.buildImage {
                  name = "container-probe";
                  tag = "latest";
                  copyToRoot = [ pkgs.busybox ];
                  config.Cmd = [
                    "/bin/echo"
                    "hello from the container"
                  ];
                })
              ];
            };
            commands = ''
              image=localhost/container-probe:latest
              podman --remote run --rm "$image" > check.txt
            '';
          };
        })
      ];
      commands = [
        "dev check"
        "grep -qx 'hello from the container' check.txt"
      ];
    };
  };
}
