# Scope cspell words

The `cspell` module is exported as `flake.devModules.cspell` and included in the
default group. It checks where words are listed. It does not check spelling, so
keep your own `cspell lint` check next to it.

## Enable the check

```nix
{
  self.devShells.default.value = {
    cspell.enable = true;
  };
}
```

With the check module present it adds a `cspell-scope` check. The
`dev-cspell-scope` command runs the same thing. Run it at the root of the
repository.

## Give a folder its own words

Keep one cspell config and add an override to it:

```yaml
version: "0.2"
words: []
overrides:
  - filename: "docs/**"
    words: []
```

The check now asks you to move words that several files use, all of them under
`docs/`, into that override. It only does this for an override that has a
`words` or `ignoreWords` key, so start with an empty list.

## Keep a word list in Nix

A word list written in a Nix file looks like a use of every word in it. Turn
cspell off around the list:

```nix
{
  # cspell:disable
  words = [ "zorblat" ];
  # cspell:enable
}
```

## Read the same files as your spelling check

Give the options that your `cspell lint` command uses as flags:

```nix
{
  cspell.lintOptions.dot = true;
}
```

## Mark files without comments

Words from these files go into a list, even when only one file uses them:

```nix
{
  cspell.filesWithoutComments = [
    "*.json"
    "*.lock"
    "LICENSE.md"
  ];
}
```

The list replaces the default, so keep the entries you still want. Use it for
generated files too, because they lose comments you add by hand.

## Related

- [cspell module reference](../../reference/dev/cspell.md)
- [Configure checks](check.md)
