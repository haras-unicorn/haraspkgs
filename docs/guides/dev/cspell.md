# Scope cspell words

The `cspell` module is exported as `flake.devModules.cspell` and included in the
default group. It owns the cspell config and checks the spelling.

## Enable the check

```nix
{
  self.devShells.default.value = {
    cspell.enable = true;
    cspell.settings = {
      useGitignore = true;
      language = "en";
    };
  };
}
```

The module adds `cspell` and `dev-cspell` to the shell. With the check module
present it adds a `cspell` check that runs `dev-cspell`.

Do not commit a `cspell.yaml` of your own. The module generates it from
`cspell.settings`.

## Read the report

`dev-cspell` prints up to three parts:

- **Spelling:** words that cspell does not know and that are listed nowhere. Fix
  the typo, or add the word and run the check again.
- **Comments to add or change:** a file, a line and the ignore comment. Write it
  with the comment marker of that language. The line is where the word is first
  used, and the comment can go anywhere in the file.
- **`cspell.settings`:** all your settings with every word in its place. Replace
  yours with them.

The proposed comments and settings only hold words you listed before, so pasting
them never accepts a new word.

## Give a folder its own words

Add an override:

```nix
{
  cspell.settings.overrides = [
    {
      filename = "docs/**";
      words = [ ];
    }
  ];
}
```

The check now asks you to move words that several files use, all of them under
`docs/`, into that override. It only does this for an override that has a
`words` or `ignoreWords` key, so start with an empty list.

## Keep the word list quiet

A word list written in a Nix file looks like a use of every word in it. Turn
cspell off around the settings:

```nix
{
  # cspell:disable
  cspell.settings.words = [ "zorblat" ];
  # cspell:enable
}
```

The proposed settings already include these two comments.

## Check hidden files too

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
