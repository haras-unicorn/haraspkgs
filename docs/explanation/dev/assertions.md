# The assertions module

Option types can reject a bad value, but not two good values that do not go
together. The module gives dev shells the same `assertions` list NixOS has, so a
module reports such a problem in words and not as a failure deep in a build.

## Where assertions are checked

The dev shell evaluator checks them when it evaluates the shell hook, not when
it evaluates the shell as a whole. The flake reads each shell's `passthru` to
make its own checks and packages, and an assertion can depend on those, so
checking any earlier would make the evaluation recurse.

This also means a check taken from a shell can build while the shell's
assertions fail. `nix flake check` evaluates the shells too, so it still fails.

## Related

- [Assertions reference](../../reference/dev/assertions.md)
- [How dev shells are assembled](../dev-shells.md)
