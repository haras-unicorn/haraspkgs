{
  perSystem =
    { pkgs, lib, ... }:
    let
      makeBubblewrapWrapper = pkgs.harasPackages.makeBubblewrapWrapper;

      local = makeBubblewrapWrapper {
        name = "run-local";
        package = pkgs.bash;
        files = {
          "provided.txt".text = "provided\n";
          "~/.cache/probe".mode = "rw";
        };
      };

      network = makeBubblewrapWrapper {
        name = "run-network";
        package = pkgs.bash;
        network = true;
      };

      overridden = makeBubblewrapWrapper {
        name = "run-overridden";
        package = pkgs.bash;
        nixpakModule =
          { sloth, ... }:
          {
            bubblewrap.bind.rw = [ (sloth.concat' sloth.homeDir "/shared") ];
          };
      };

      # Wrappers skip the sandbox inside a Nix build, so this hides that it is
      # one.
      sandboxCheck =
        name: inputs: commands:
        pkgs.runCommand "haraspkgs-${name}-check" { nativeBuildInputs = inputs; } ''
          unset NIX_BUILD_TOP
          fail() {
            echo "$1" >&2
            exit 1
          }
          ${commands}
          touch "$out"
        '';
    in
    {
      checks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        sandbox =
          sandboxCheck "sandbox"
            [
              local
              network
              overridden
            ]
            ''

              export HOME="$PWD/home"
              mkdir -p "$HOME/shared" project
              echo secret > "$HOME/secret"
              touch /tmp/outside
              cd project
              touch flake.nix

              run-local -c 'echo written > written'
              grep -qx written written || fail "the project is not writable"

              run-local -c 'grep -qx secret "$HOME/secret"' || fail "home is not readable"
              if run-local -c 'echo changed > "$HOME/secret"'; then
                fail "home is writable"
              fi

              run-local -c 'echo cached > "$HOME/.cache/probe/file"'
              grep -qx cached "$HOME/.cache/probe/file" || fail "rw home file"

              run-local -c 'grep -qx provided provided.txt' || fail "no provided file"
              test ! -e provided.txt || fail "the provided file stayed behind"

              run-local -c 'test ! -e /tmp/outside' || fail "/tmp is shared"

              outside="$(readlink /proc/self/ns/net)"
              test "$(run-local -c 'readlink /proc/self/ns/net')" != "$outside" \
                || fail "the local sandbox has the network"
              test "$(run-network -c 'readlink /proc/self/ns/net')" = "$outside" \
                || fail "the network sandbox has no network"

              run-overridden -c 'echo yes > "$HOME/shared/file"' \
                || fail "the module does not win over the wrapper mounts"
              grep -qx yes "$HOME/shared/file" || fail "the override is not shared"

              test "$(echo piped | run-local -c 'cat')" = piped || fail "stdin is lost"

              status=0
              run-local -c 'exit 3' || status=$?
              test "$status" -eq 3 || fail "the exit status is lost"
            '';

        sandbox-mcp = sandboxCheck "sandbox-mcp" [ pkgs.harasPackages.mcp-server-filesystem-bwrap ] ''
          FS_BASE_DIR="$PWD/served" mcp-server-filesystem-bwrap </dev/null \
            || fail "the filesystem server did not start"
        '';
      };
    };
}
