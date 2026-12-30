# Overlays

Overlays are defined under `self.overlays.overlays`. Each entry participates in
a dependency graph and can feed `self`, the flake outputs, or both.

## Shape

```nix
{
  self.overlays.overlays.hello = {
    flake = true;
    value = final: _prev: {
      hello = final.writeShellApplication {
        name = "hello";
        text = "echo hello";
      };
    };
  };
}
```

The overlay function writes un-namespaced attributes. `haraspkgs` applies the
configured namespace after composition, so the package becomes
`pkgs.selfPackages.hello` and `packages.<system>.hello`.

## Options

<!-- markdownlint-disable MD013 -->

| Option                  | Type     | Default          | Description                                    |
| ----------------------- | -------- | ---------------- | ---------------------------------------------- |
| `namespace`             | string   | `"selfPackages"` | Namespace assigned to overlay results.         |
| `overlays.<name>.name`  | string   | attribute name   | Overlay name used by dependency matching.      |
| `overlays.<name>.deps`  | strings  | `[]`             | Exact names or `/regex/` dependencies.         |
| `overlays.<name>.self`  | bool     | `true`           | Include the overlay in the `self` package set. |
| `overlays.<name>.flake` | bool     | `false`          | Export the overlay through `flake.overlays`.   |
| `overlays.<name>.value` | function | required         | Overlay function, `final: prev: attrs`.        |

<!-- markdownlint-enable MD013 -->

The base module defines these options, so `name` and `deps` keep their defaults
during the `makeFlake` bootstrap pass.

The default namespace is overridden to `harasPackages` by this flake.

## Dependencies

Dependencies are exact names or slash-delimited regexes matched against the
whole overlay name:

```nix
{
  deps = [
    "base"
    "/runtime-.*/"
  ];
}
```

The graph is expanded transitively, topologically sorted, and composed with
`lib.composeManyExtensions`. Cycles and undefined dependencies fail with an
assertion error.

## Outputs

- `flake.overlays.<name>` is the composed overlay for each `flake = true` entry.
- `flake.overlays.default` composes every `flake = true` entry.
- `packages.<system>.<name>` and `apps.<system>.<name>` come from the composed
  flake overlays under the namespace. Only names that these overlays define are
  listed, including those of their `deps`. A `flake = false` overlay that no
  exported overlay depends on stays out.
- `legacyPackages.<system>` holds everything those same overlays define, helpers
  that are not packages included, without the namespace. For example,
  `legacyPackages.<system>.writeNushellApplication` in this flake.
- `self.lib.<system>.overlays` contains the composed `packages` and `other`
  values of the `self = true` overlays.
- `self.lib.pkgs.overlays` receives the namespace overlay built from
  `self = true` entries, so the same packages are available in `perSystem` and
  dev shells.

## Shell wrapper helper

The `shell` overlay adds one function under the namespace:

```nix
pkgs.harasPackages.makeBubblewrapWrapper {
  package = pkgs.hello;
  name = "example-wrapper";
  arguments = [ "--flag" ];
  env.EXAMPLE = "1";
  stdin = null;
  files = {
    ".editorconfig" = {
      mode = "ro";
      text = "root = true\n";
    };
  };
  runtimeInputs = [ ];
  network = false;
  tui = false;
  nixpakModule = { };
}
```

<!-- markdownlint-disable MD013 -->

| Argument        | Type               | Default             | Description                                                                 |
| --------------- | ------------------ | ------------------- | --------------------------------------------------------------------------- |
| `package`       | package            | required            | Tool executed by the wrapper.                                               |
| `name`          | string             | `<package>-wrapped` | Wrapper derivation name.                                                    |
| `arguments`     | list of string     | `[]`                | Fixed arguments inserted before the caller's `"$@"`.                        |
| `env`           | attrs of string    | `{}`                | Environment variables exported by the wrapper.                              |
| `stdin`         | path or null       | `null`              | File redirected to the wrapped command's standard input.                    |
| `files`         | attrs of submodule | `{}`                | Files staged in an overlay or bound, relative to the project root or `~/`.  |
| `runtimeInputs` | list of package    | `[]`                | Extra commands available to the wrapper.                                    |
| `network`       | bool               | `false`             | Use the `network` profile instead of the `local` one.                       |
| `tui`           | bool               | `false`             | Share the process group of the caller, for programs that read the terminal. |
| `nixpakModule`  | nixpak module      | `{}`                | Merged with the profile; takes any [nixpak] option.                         |

<!-- markdownlint-enable MD013 -->

Each `files.<path>` value is a submodule:

- `mode` is `"ro"` (default) or `"rw"`.
- `source` is a store path or derivation.
- `text` is literal text written to the store.

Paths are relative to the project root, except paths starting with `~/`, which
are relative to `$HOME`. `source` and `text` are mutually exclusive.
`mode = "rw"` cannot use either; it only binds the target path to itself. With
neither set, the target path is bound to itself.

The wrapper runs the command through [nixpak], which builds the `bwrap` call
from modules. The base module is `self.lib.nixpak.modules.local` by default, or
`self.lib.nixpak.modules.network` when `network = true`. The local profile
unshares all namespaces and binds the store and system paths read-only,
including `/etc/passwd` and `/etc/group`, without network configuration. The
network profile keeps the network of the host and adds `/etc/hosts`,
`/etc/nsswitch.conf`, `/etc/resolv.conf`, and `/etc/ssl`. On top of the profile,
the wrapper mounts a private `/tmp`, binds `/nix`, the current home directory,
and `/run` read-only, binds the project root read-write, and changes to the
caller's current directory. The project root is found with `flake-root` at
runtime.

[nixpak]: https://github.com/nixpak/nixpak

`nixpakModule` changes the sandbox of one wrapper:

```nix
{
  nixpakModule =
    { sloth, ... }:
    {
      bubblewrap.bind.rw = [ (sloth.concat' sloth.homeDir "/.cargo") ];
    };
}
```

What the module mounts is applied after the wrapper's own mounts, so it wins
over them. The values of the profiles are defaults, so a module sets them
plainly, and its lists add to theirs.

The sandbox runs in its own process group. A program that reads the terminal,
such as an editor or a pager, stops there, so set `tui = true` for it.

Files with `source` or `text` are symlinked into a temporary staging directory
under `$XDG_CACHE_HOME/haraspkgs` (default `~/.cache/haraspkgs`) and exposed as
a read-only overlay lower layer, so `bwrap` sees them without writing into the
checkout. The project root is the overlay upper layer, so edits persist
normally. The wrapper runs the command as a child so an `EXIT` trap can remove
the staging and work directories, and it never deletes the project root or its
parent directories. In a Nix build sandbox (`NIX_BUILD_TOP` is set), when
`HARASPKGS_MATERIALIZE` is set to a non-empty value, and on non-Linux systems it
falls back to writing the files into the project root and running the command
directly; cleanup still happens. This is what lets dev tests exercise wrappers
in CI, and `HARASPKGS_MATERIALIZE` does the same for any environment where
nested `bwrap` is unavailable.

In a dev shell the [file module](dev/file.md) merges its `bwrap` files into
every wrapper; explicit `files` entries win for the same key. `stdin`,
`network`, `tui`, and `nixpakModule` are static.

Home entries are bound separately from the repository overlay. A bound `~/` path
is created with `mkdir -p` if missing and then bound with its configured mode. A
provided `~/` path is bound read-only, with a temporary mount point created when
the destination does not exist. The Helix wrapper uses `~/.cache/helix` so `hx`
can write `helix.log` without making the rest of `$HOME` writable.

The overlay is exported through `flake.overlays.shell`. Because it is
`self = true`, it is also part of the flake's own package set.
`src/overlays/dev.nix` extends the evaluated shell `pkgs` with it as well.

## Dev shell helpers

The `dev` overlay depends on the `podman` overlay and adds
`evaluateDevShellAttrs`, `makeDevTest`, `makeCheck` and `makeCheckCommands`
under the namespace.

- `evaluateDevShellAttrs` turns dev shell modules into `mkShell` derivations.
- `makeDevTest` wraps that evaluator into a test derivation; it is used by the
  declarative [`self.devTests`](dev-tests.md) API. With `podman.enable` set in
  the test it adds the `uid-range` system feature.
- `makeCheck` builds the derivation of one [check](dev/check.md) from its name,
  source, packages and options. With `podman.enable` set it wraps the derivation
  with [`withPodman`](podman.md) and passes `podman.images` as `podmanImages`.
- `makeCheckCommands` turns the checks of a shell into the commands of
  `dev check`. If any check enables `podman`, it runs them through
  [`makePodmanScript`](podman.md) with the images of every check.

## Mustache helpers

The `mustache` overlay renders a template with
[`mustache-go`](https://github.com/cbroglie/mustache), so a long script can sit
in its own file next to the module that uses it:

```nix
pkgs.harasPackages.renderMustache {
  name = "deploy.sh";
  text = builtins.readFile ./deploy.sh;
  vars = {
    host = "example.org";
    ports = [ 80 443 ];
  };
}
```

<!-- markdownlint-disable MD013 -->

| Argument | Type   | Default  | Description                                          |
| -------- | ------ | -------- | ---------------------------------------------------- |
| `name`   | string | required | Name of the rendered file in the store.              |
| `text`   | string | required | Mustache template.                                   |
| `vars`   | attrs  | `{}`     | Data for the template, passed to `mustache` as JSON. |

<!-- markdownlint-enable MD013 -->

- `renderMustache` returns a derivation: a store file with the rendered text.
  Use it as `source ${rendered}` or as an input to another derivation.
- `renderMustacheText` takes the same arguments and returns the rendered text as
  a string, by reading the result of `renderMustache` with `builtins.readFile`.
  This is import-from-derivation: evaluation waits for the render to build, so
  prefer `renderMustache` unless you need the text during evaluation.

A variable that the template uses but `vars` lacks fails the build.

### Render at runtime

`renderMustache` runs at build time, so its data cannot hold a secret. The
`mustacheRenderer` package renders a template when the program runs, from
variables that may be files, such as the files of a secrets manager:

```sh
mustache-renderer \
  --template /etc/app/config.mustache \
  --variables /etc/app/variables.toml \
  --out /run/app/config \
  --chown app:app \
  --chmod 600
```

<!-- markdownlint-disable MD013 -->

| Flag          | Description                                                                  |
| ------------- | ---------------------------------------------------------------------------- |
| `--template`  | Path of the template file, or the template itself.                           |
| `--variables` | Path of a TOML file, or the TOML itself.                                     |
| `--out`       | File to write. The result goes to standard output when the flag is left out. |
| `--chown`     | Owner of the output file, as `user:group`.                                   |
| `--chmod`     | Mode of the output file, like `600`.                                         |

<!-- markdownlint-enable MD013 -->

A variable whose value is a string that names an existing file is replaced by
the contents of that file. Other values, such as lists and tables, are passed to
the template as they are. The text is written to a new file next to the output,
which only the current user can read. That file gets its owner and mode and then
replaces the output, so a secret is never readable by anyone else and a mode
without write permission, like `400`, works. Without `--chmod` the output has
mode `600`. Like `renderMustache`, it fails when the template uses a variable
that is missing.

## Nushell helper

The `nushell` overlay adds `writeNushellApplication`, which builds a script that
the build checks with `nu-check`:

```nix
pkgs.harasPackages.writeNushellApplication {
  name = "example";
  runtimeInputs = [ pkgs.hello ];
  environment.EXAMPLE = "1";
  libraries = [ ./nu ];
  text = ''
    use common.nu *

    print (greeting)
  '';
}
```

<!-- markdownlint-disable MD013 -->

| Argument             | Type            | Default  | Description                                                          |
| -------------------- | --------------- | -------- | -------------------------------------------------------------------- |
| `name`               | string          | required | Name of the script and of its program.                               |
| `runtimeInputs`      | list of package | `[]`     | Packages whose `bin` directories join `PATH`.                        |
| `text`               | string          | `""`     | Body of the script.                                                  |
| `environment`        | attrs           | `{}`     | Environment variables set before the script runs.                    |
| `defaultEnvironment` | attrs           | `{}`     | Like `environment`, but only for variables that are not already set. |
| `libraries`          | list of path    | `[]`     | Directories the script's `use` statements search in.                 |

<!-- markdownlint-enable MD013 -->

Each library directory is written into the script as
`const NU_LIB_DIRS = [r#'<path>'#]`, so `use common.nu *` finds
`<path>/common.nu` when the script runs and when the build checks it. To make an
editor find the same files, use the [Nushell module](dev/nushell.md), which
exports `NU_LIB_DIRS` in the dev shell.

## Helpers

The pure graph helpers live under `self.lib.overlays`:

- `matching`
- `directDeps`
- `transitiveDeps`
- `composeOverlay`
- `composeOverlayAttrs`
- `makeUndefinedDepsAssertion`
- `namespaceOverlay`
- `overlayAttrs`
- `overlayList`
- `makeOverlayAttrs`
- `makeOverlayResult`

## Related

- [Add an overlay](../guides/overlays.md)
- [Why overlays are a graph](../explanation/overlays.md)
