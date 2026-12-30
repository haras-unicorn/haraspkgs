{
  lib,
  selfLib,
  ...
}:

{
  self.unitTests.workflows = {
    test-render-base = {
      expr =
        let
          yaml = selfLib.workflows.render "docs" {
            installable = ".#docs";
            on.push.branches = [ "main" ];
            cachix = {
              name = "haras";
              extraPullNames = "haras-releases";
              authToken = "token";
            };
          };
        in
        lib.hasInfix "actions/checkout@v4" yaml
        && lib.hasInfix "cachix/install-nix-action@v31" yaml
        && lib.hasInfix "cachix/cachix-action@v15" yaml
        && lib.hasInfix "nix build --show-trace .#docs" yaml
        && lib.hasInfix ''"main"'' yaml;
      expected = true;
    };

    test-render-matrix = {
      expr =
        let
          yaml = selfLib.workflows.render "check" {
            installable = null;
            matrix.os = [
              "ubuntu-latest"
              "macos-latest"
            ];
          };
        in
        lib.hasInfix "\${{ matrix.os }}" yaml
        && lib.hasInfix "strategy" yaml
        && lib.hasInfix ''"macos-latest"'' yaml;
      expected = true;
    };

    test-render-permissions = {
      expr =
        let
          yaml = selfLib.workflows.render "docs" {
            installable = null;
            permissions.pages = "write";
          };
        in
        lib.hasInfix ''"contents":"read"'' yaml
        && lib.hasInfix ''"pages":"write"'' yaml;
      expected = true;
    };

    test-render-extra-steps = {
      expr =
        let
          yaml = selfLib.workflows.render "check" {
            installable = null;
            steps = [ { run = "echo extra-step"; } ];
          };
        in
        lib.hasInfix "echo extra-step" yaml;
      expected = true;
    };

    test-render-null-installable = {
      expr =
        let
          yaml = selfLib.workflows.render "check" { installable = null; };
        in
        !(lib.hasInfix "nix build" yaml);
      expected = true;
    };

    test-render-without-nix = {
      expr =
        let
          yaml = selfLib.workflows.render "release" {
            installable = null;
            installNix = false;
            cachix = null;
          };
        in
        !(lib.hasInfix "install-nix-action" yaml)
        && !(lib.hasInfix "cachix-action" yaml);
      expected = true;
    };

    test-render-runner-steps = {
      expr =
        let
          yaml = selfLib.workflows.render "check" {
            installable = ".#check";
            cachix.name = "haras";
          };
          position = needle: builtins.head (lib.splitString needle yaml);
          before =
            first: second:
            builtins.stringLength (position first)
            < builtins.stringLength (position second);
        in
        lib.hasInfix "apparmor_restrict_unprivileged_userns=0" yaml
        && lib.hasInfix "runner.os == 'Linux'" yaml
        && before "cachix-action" "apparmor_restrict_unprivileged_userns=0"
        && before "apparmor_restrict_unprivileged_userns=0" "nix build";
      expected = true;
    };

    test-render-without-nix-has-no-runner-steps = {
      expr =
        let
          yaml = selfLib.workflows.render "release" {
            installable = null;
            installNix = false;
            cachix = null;
          };
        in
        !(lib.hasInfix "apparmor" yaml);
      expected = true;
    };

    test-render-max-jobs = {
      expr = lib.hasInfix ''max-jobs = 1\nsandbox = true'' (
        selfLib.workflows.render "check" {
          installable = null;
          maxJobs = 1;
          installNixExtraConfig = "sandbox = true";
        }
      );
      expected = true;
    };

    test-render-without-max-jobs = {
      expr = lib.hasInfix "max-jobs" (
        selfLib.workflows.render "check" { installable = null; }
      );
      expected = false;
    };

    test-render-dev-shell = {
      expr = lib.hasInfix "allow-import-from-derivation false .#default" (
        selfLib.workflows.render "check" {
          installable = null;
          devShell = "default";
        }
      );
      expected = true;
    };

    test-render-without-dev-shell = {
      expr = lib.hasInfix "print-dev-env" (
        selfLib.workflows.render "check" { installable = null; }
      );
      expected = false;
    };

    test-render-extra-jobs = {
      expr =
        let
          yaml = selfLib.workflows.render "release" {
            installable = null;
            jobs.extra = {
              "runs-on" = "ubuntu-latest";
              steps = [ ];
            };
          };
        in
        lib.hasInfix ''"extra"'' yaml;
      expected = true;
    };
  };
}
