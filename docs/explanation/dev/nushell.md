# The Nushell module

A Nushell script that says `use common.nu *` needs to know where `common.nu` is.
Nushell looks in `NU_LIB_DIRS`, so the module's job is to set that variable in
the dev shell, for the editor and for the commands a contributor runs.

## Why the libraries are repository paths

The shell hook runs in the checkout, and the checkout can be anywhere. A path
written in Nix would point into the store, where editing a library changes
nothing until the next build. So `libraries` are relative to the repository
root, which the hook finds with `flake-root` when the shell starts, and an
editor always sees the files that are being edited.

Built scripts are the opposite. They must not depend on a checkout, so
`writeNushellApplication` takes `libraries` as paths in the flake and writes
their store copies into the script. The two options name the same directories
from two sides.

## Small on purpose

The module adds the package and exports one variable. It does not declare the
language server or a formatter, because the [language registry](languages.md)
already owns that, and a repository with no Nushell code should not pay for it.
That is why `enable` is off by default.

## Related

- [Nushell module reference](../../reference/dev/nushell.md)
- [Configure Nushell libraries](../../guides/dev/nushell.md)
- [The language registry](languages.md)
