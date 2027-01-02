# cspell module

The `cspell` module is exported through `flake.devModules.cspell` and included
in the default dev module group. It reports words that are listed in the wrong
place.

## Options

<!-- markdownlint-disable MD013 -->

| Field                         | Type         | Default                 | Description                                |
| ----------------------------- | ------------ | ----------------------- | ------------------------------------------ |
| `cspell.enable`               | bool         | `false`                 | Enable the check.                          |
| `cspell.package`              | package      | `pkgs.cspell`           | cspell whose libraries the check uses.     |
| `cspell.nodePackage`          | package      | `pkgs.nodejs`           | Node.js that runs the check.               |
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

The check reports each word whose places differ from this. It changes no files.

## Behavior

- The repository has one cspell config. Every other config that cspell would use
  for a checked file is reported, and nothing else is checked until it is gone.
- An override takes words only when it has a `words` or `ignoreWords` key.
- Words in `words`, `ignoreWords` and ignore comments are reviewed.
- Words in imported files and in custom dictionary files are not reviewed.
- Patterns and forbidden words, like `*word` or `!word`, are left alone.
- cspell does not check words shorter than its minimum length, so listing one is
  reported as not needed.

## Outputs

- `dev-cspell-scope` in `packages`.
- `check.checks.cspell-scope` when the check module is present.

## Related

- [Scope cspell words](../../guides/dev/cspell.md)
- [The cspell module](../../explanation/dev/cspell.md)
- [Check module](check.md)
