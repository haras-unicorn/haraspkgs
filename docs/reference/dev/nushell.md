# Nushell module

The `nushell` module is exported through `flake.devModules.nushell` and included
in the default dev module group. It adds Nushell to the shell and exports the
directories of the repository's Nushell libraries as `NU_LIB_DIRS`.

## Options

<!-- markdownlint-disable MD013 -->

| Field               | Type            | Default        | Description                                           |
| ------------------- | --------------- | -------------- | ----------------------------------------------------- |
| `nushell.enable`    | bool            | `false`        | Add Nushell to the shell.                             |
| `nushell.package`   | package         | `pkgs.nushell` | Nushell package added to the shell.                   |
| `nushell.libraries` | list of strings | `[]`           | Library directories, relative to the repository root. |

<!-- markdownlint-enable MD013 -->

A library is a string of letters, digits, `.`, `_`, `-` and `/`. A relative one
is resolved against the repository root, which the shell finds with `flake-root`
when it starts. An absolute one is used as it is.

## Behavior

When `enable` is set, the module adds `nushell.package` and `flake-root` to
`packages`. When `libraries` is not empty, it also adds a hook that exports
`NU_LIB_DIRS` as the resolved directories joined with `:`, so `nu`, its language
server and `nu-check` find the modules there with `use`.

Nothing is exported when `libraries` is empty, and the module does nothing when
`enable` is not set.

## Outputs

- `packages` contains `nushell.package` and `flake-root`.
- `shellHook` exports `NU_LIB_DIRS`.
- The module does not configure the language server; declare it with the
  [language registry](languages.md).

## Related

- [Add Nushell to the shell](../../tutorials/dev/nushell.md)
- [Configure Nushell libraries](../../guides/dev/nushell.md)
- [Why the libraries are repository paths](../../explanation/dev/nushell.md)
- [Nushell helper](../overlays.md#nushell-helper)
- [devModule](../dev-module.md)
