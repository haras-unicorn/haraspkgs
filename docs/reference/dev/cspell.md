# cspell module

The `cspell` module is exported through `flake.devModules.cspell` and included
in the default dev module group. It generates the cspell config, checks the
spelling and reports words that are listed in the wrong place.

## Options

<!-- markdownlint-disable MD013 -->

| Field                         | Type         | Default                 | Description                                |
| ----------------------------- | ------------ | ----------------------- | ------------------------------------------ |
| `cspell.enable`               | bool         | `false`                 | Enable spell checking.                     |
| `cspell.settings`             | JSON attrs   | `{ version = "0.2"; }`  | The cspell config.                         |
| `cspell.package`              | package      | `pkgs.cspell`           | cspell whose libraries the check uses.     |
| `cspell.nodePackage`          | package      | `pkgs.nodejs`           | Node.js that runs the check.               |
| `cspell.nixPackage`           | package      | `pkgs.nix`              | Nix that writes the proposed settings.     |
| `cspell.nixfmtPackage`        | package      | `pkgs.nixfmt`           | Formatter of the proposed settings.        |
| `cspell.lintOptions`          | JSON attrs   | `{}`                    | Options for cspell's `lint` function.      |
| `cspell.sharedFiles`          | positive int | `2`                     | Files that use a word before it is listed. |
| `cspell.filesWithoutComments` | list of str  | `[ "*.json" "*.lock" ]` | Globs of file names that hold no comments. |

<!-- markdownlint-enable MD013 -->

## Where a word belongs

The first row that fits wins.

<!-- markdownlint-disable MD013 -->

| Where the word is used                         | Where it belongs                           |
| ---------------------------------------------- | ------------------------------------------ |
| nowhere, or a dictionary already has it        | nowhere                                    |
| fewer than `sharedFiles` files that take them  | a comment in each of them                  |
| only files that an override with words matches | the override that matches the fewest files |
| anything else                                  | the words of the config                    |

<!-- markdownlint-enable MD013 -->

The check changes no files.

## Report

The check fails when it has something to print:

- `Spelling`: unknown words that are listed nowhere.
- `Comments to add or change`: the file, the line of the first use and the
  ignore comment, without a comment marker.
- `cspell.settings`: the whole config as Nix, when a word has to move into or
  out of it.

## Behavior

- `cspell.settings` is delivered as `cspell.yaml` to every bwrap wrapper of the
  shell, through the file module. It is not written to the checkout.
- The config itself is not spell checked.
- `dev-cspell` runs at the root of the repository, wherever it is called from.
- The repository has one cspell config. Every other config that cspell would use
  for a checked file is reported, and nothing else is checked until it is gone.
- An override takes words only when it has a `words` or `ignoreWords` key.
- Words in `words`, `ignoreWords` and ignore comments are reviewed.
- Words in imported files and in custom dictionary files are not reviewed.
- Patterns and forbidden words, like `*word` or `!word`, are left alone.
- cspell does not check words shorter than its minimum length, so listing one is
  reported as not needed.

## Outputs

- `cspell` and `dev-cspell` in `packages`.
- `file."cspell.yaml".bwrap` when the file module is present.
- `check.checks.cspell` when the check module is present.

## Related

- [Scope cspell words](../../guides/dev/cspell.md)
- [The cspell module](../../explanation/dev/cspell.md)
- [Check module](check.md)
