# Contributing module

The `contributing` module is exported through `flake.devModules.contributing`
and included in the default dev module group. It writes a `CONTRIBUTING.md` file
through the `file` module.

## Options

<!-- markdownlint-disable MD013 -->

| Field                 | Type   | Default             | Description                             |
| --------------------- | ------ | ------------------- | --------------------------------------- |
| `contributing.enable` | bool   | `false`             | Enable the generated contributing file. |
| `contributing.path`   | string | `"CONTRIBUTING.md"` | Path of the generated file.             |
| `contributing.text`   | lines  | short default text  | Text of the generated file.             |

<!-- markdownlint-enable MD013 -->

## Behavior

The default text says to enter the dev shell with `nix develop` or
`direnv allow`, and to run `dev --help` to find the commands that format and
check the repository. Set `text` to replace it, for example with the layout of
the repository and the exact commands to run.

## Outputs

- `file.<path>.text` contains the contributing text.
- The self shell sets its own `text` and commits `CONTRIBUTING.md`.
- The file is written when the shell starts by the `file` module and formatted
  at shell entry when the `format` module is active.
- The module does not add packages or CLI commands.

## Related

- [Add a contributing file](../../tutorials/dev/contributing.md)
- [Configure a contributing file](../../guides/dev/contributing.md)
- [Why the module is a small file generator](../../explanation/dev/contributing.md)
- [File module](file.md)
- [devModule](../dev-module.md)
