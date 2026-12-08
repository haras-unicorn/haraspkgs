# The contributing module

In a repository built on haraspkgs, a contributor does everything in the dev
shell: it carries the tools, writes the generated files and provides the `dev`
command. A contributing file therefore has little to say, and most of it is the
same in every repository. The module owns that common text and the placement of
the file, and nothing else.

## A default that is short on purpose

The default text says how to enter the shell and where to find the commands. It
does not list the commands, because the repository decides which ones exist, and
a copied list goes stale. `dev --help` is always right.

## Text is the escape hatch

A repository that wants more, such as its layout or the order of the commands,
sets `text`. That keeps the module from growing options for every sentence a
repository might want, the same way the code of conduct module hands the policy
text to `source`.

## Opt in

The module is off by default, like the code of conduct module. A repository
chooses to publish a contributing file, and the module does not write one into a
repository that has its own.

## Related

- [Contributing reference](../../reference/dev/contributing.md)
- [Configure a contributing file](../../guides/dev/contributing.md)
- [The file module](file.md)
- [The code of conduct module](code-of-conduct.md)
