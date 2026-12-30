# File module

The `file` module is exported through `flake.devModules.file` and included in
the default group. It provides `file.<path>` options for repository files.

## Options

<!-- markdownlint-disable MD013 -->

| Field        | Type          | Default                       | Description                                                                                                          |
| ------------ | ------------- | ----------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `enable`     | bool          | set when the file has content | Generate the file.                                                                                                   |
| `text`       | lines or null | `null`                        | Keep the file at this content on shell entry.                                                                        |
| `ensure`     | lines or null | `null`                        | Write this content only when the file is absent.                                                                     |
| `source`     | path or null  | `null`                        | Link a generated copy of this source file.                                                                           |
| `copy`       | path or null  | `null`                        | Keep the file at the content of this source file.                                                                    |
| `partial`    | tag or null   | `null`                        | Merge `text`, `source` or `copy` into the existing file instead of owning it. One of `text`, `json`, `toml`, `yaml`. |
| `format`     | bool          | `true`                        | Format the text before writing; `dev format` skips it when `false`. No effect on a linked file.                      |
| `executable` | bool          | `false`                       | Make the generated or linked file executable.                                                                        |
| `ignore`     | bool          | `true` for linked files       | Add the path to the generated `.gitignore`.                                                                          |

<!-- markdownlint-enable MD013 -->

The content of a file is one of `text`, `ensure`, `source`, `copy` and `bwrap`.
Setting more than one for the same path fails an [assertion](assertions.md).

None of `text`, `ensure`, `source` and `copy` is read during evaluation. The
shell hook and the check get store paths, so `source` and `copy` can be build
outputs or downloads without import from derivation, and the files stay alive as
long as the shell does. Prefer `copy` over `text = builtins.readFile path`.

## Wrapper files

A `bwrap` file is not written by the shell. It is bound at its path in every
[`makeBubblewrapWrapper`](../overlays.md) command of the shell, so it exists
only while such a command runs. Its path may start with `~/` for a file in
`$HOME`, which no other kind of file can.

`file.<path>.bwrap` is a submodule with `mode` (`"ro"`, the default, or `"rw"`)
and an optional `source` or `text`. `source` and `text` are mutually exclusive,
and `mode = "rw"` cannot use them. `partial`, `format`, `executable` and
`ignore` have no effect on a wrapper file.

The module adds an overlay that wraps `harasPackages.makeBubblewrapWrapper` so
every wrapper receives these files. It is lazy and only reads them when a
wrapper is called. A wrapper that should not receive them passes
`globalFiles = false`; its own `files` still apply.

## Behavior

Text and ensured files are written from the bash shell hook before other hook
commands. When the `format` module is present and has enabled formatters, the
text is first formatted in memory with `treefmt --stdin`. A `text` file is
written only when the result differs from the file on disk, and an `ensure` file
only when it is missing. The hook prints `write <path>` for each file it
changes. Set `format = false` to keep the exact text; the file module then adds
the path to `format.excludes`, so `dev format` leaves it alone. Source files are
copied into the store and symlinked into the repository when the link is missing
or points elsewhere; `executable` applies to that store file.

Paths are relative to the flake root, found with `flake-root`, and not to the
directory the shell was entered from. The hook changes directory only for its
own work, so the shell stays where you started it.

Generated ignore patterns are prepended to `file.".gitignore".text`; an explicit
`.gitignore` text definition is appended after them. The generated `.gitignore`
is excluded from its own pattern source to avoid a module-option cycle.

## Partial files

Set `partial.<format> = true;` to merge `text`, `source` or `copy` into a file
that is also edited by hand, such as `Cargo.toml`. The tag picks the format and
its value is not used. `partial` needs one of those three, and it cannot be
combined with `ensure`. A partial `source` is merged and not linked, so it is
not added to `.gitignore`.

- `text`: on shell entry, append the text when the file does not contain it. The
  check fails when the file does not contain it.
- `json`, `toml` and `yaml`: on shell entry, merge the declared values into the
  file with `yq`. The check fails when the file differs from its merge.

A missing file is written from the declared text. The structured formats are
merged by [yq](https://github.com/mikefarah/yq) (`yq-go`) with
`yq eval-all '. as $item ireduce ({}; . * $item)'`: objects merge recursively,
the declared value wins on a conflict, and everything else follows the behavior
of that operator, including what happens to comments, key order and arrays. Read
the yq documentation for the exact rules. The merged text is then formatted like
any other generated text.

Run the shell, or `dev format`, to bring a partial file back in line with its
merge.

## Check

When the `check` module is present, a `file` check verifies the generated files.
It runs under `dev check` and `nix flake check`:

- A `text` or `copy` file must equal its formatted text, and its executable bit
  must match `executable`.
- An `ensure` file must exist. Its content is not compared, because it is meant
  to be edited.
- A `partial` file must equal the merge of its current content and the declared
  text, formatted. The executable bit must match too.

Files with `ignore = true`, which includes linked `source` files, are skipped.
They are not tracked by git, so the repository source a check runs on does not
contain them. The check reports every failing file before it fails.

## Related

- [Generate files](../../guides/dev/file.md)
- [The file module](../../explanation/dev/file.md)
- [devModule](../dev-module.md)
