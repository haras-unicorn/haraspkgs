# The cspell module

A word list only grows. Each unknown word is quickest to add to the main list,
and nothing ever says that it can leave again. The `cspell` module says so.

## One config

cspell gives a file the words of the root config and of the nearest config, and
skips the ones in between. Overrides do not have that surprise: every override
that matches a file adds its words. So the module allows one config and scopes
words with overrides.

## Comments first

A word that one file uses is about that file, so it lives there. A word that
several files use would need a comment in each, so it moves into a list. Files
without comments, like JSON, go straight to a list.

The check asks you to use the overrides you made and never to make one. A single
main list stays a valid choice.

## One check

The module writes the config, so it can check spelling and word placement in one
run against the same settings.

## It proposes and does not edit

The config comes from Nix, and a comment looks different in every file type. So
the check prints the settings and the comments, and you paste them. The settings
go through `nix eval`, which takes care of the quoting.

The proposal is built from words you already listed. A new unknown word is only
reported, because accepting it for you could accept a typo.

## The libraries of cspell

The check imports `cspell` and `cspell-lib` from the `cspell` package. It finds
files, reads configs and reads comments the way the `cspell` command does.

The words of comments are the one part that cspell does not offer publicly. A
change there would not fail. It would give wrong advice. So the check first runs
on a made up file, and stops if the answer is not the expected one.

## A surprise in prose

cspell reads an ignore comment wherever its text appears, also in the middle of
a sentence in a Markdown file. The words after it count as listed, and the check
reports them. Describe such a comment in words, or show it in a code block with
a word that the same file uses.

## Related

- [Scope cspell words](../../guides/dev/cspell.md)
- [cspell module reference](../../reference/dev/cspell.md)
