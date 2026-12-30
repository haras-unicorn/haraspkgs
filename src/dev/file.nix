{ selfLib, ... }:

{
  self.devModules.file = {
    self = false;
    flake = true;
    value =
      {
        lib,
        config,
        options,
        pkgs,
        ...
      }:
      let
        files = builtins.map ({ name, value }: value // { path = name; }) (
          lib.attrsToList config.file
        );

        # NOTE: `bwrap` is filtered on before `enable`, which forces the content
        # of a file. A wrapper asks for these files, and the text of another file
        # can mention that wrapper, so reading every content first would recurse.
        bwrapFiles = builtins.mapAttrs (_: file: file.content.bwrap) (
          lib.filterAttrs (_: file: file.bwrap != null && file.enable) config.file
        );

        bwrapOverlay = _final: prev: {
          ${selfLib.overlays.namespace} = (prev.${selfLib.overlays.namespace} or { }) // {
            makeBubblewrapWrapper =
              args:
              let
                makeBubblewrapWrapper =
                  (prev.${selfLib.overlays.namespace} or { }).makeBubblewrapWrapper
                    or (throw "makeBubblewrapWrapper is missing; make sure self.overlays.shell is in nixpkgs.overlays");

                globalFiles = if args.globalFiles or true then bwrapFiles else { };
              in
              makeBubblewrapWrapper (
                builtins.removeAttrs args [ "globalFiles" ]
                // {
                  files = globalFiles // (args.files or { });
                }
              );
          };
        };

        bwrapType = lib.types.submodule {
          options = {
            mode = lib.mkOption {
              type = lib.types.enum [
                "ro"
                "rw"
              ];
              default = "ro";
              description = "Bind mode.";
            };

            source = lib.mkOption {
              type = lib.types.nullOr (lib.types.either lib.types.path lib.types.package);
              default = null;
              description = "Store path or derivation bound at the destination.";
            };

            text = lib.mkOption {
              type = lib.types.nullOr lib.types.lines;
              default = null;
              description = "Text written to the store and bound at the destination.";
            };
          };
        };

        # What a file can be made of. A file has at most one of these, which
        # its `content` option enforces.
        contentKinds = name: {
          text = {
            type = lib.types.lines;
            description = "File text that will be written to `${name}`.";
          };

          ensure = {
            type = lib.types.lines;
            description = "File text that is written only if `${name}` does not exist.";
          };

          source = {
            type = lib.types.path;
            description = "Source file that will be linked to `${name}`, or merged into it when `partial` is set.";
          };

          copy = {
            type = lib.types.path;
            description = "Source file whose text will be written to `${name}`. Unlike reading it into `text`, this does not need the file during evaluation.";
          };

          bwrap = {
            type = bwrapType;
            description = "File bound at `${name}` in every bwrap wrapper of the shell, instead of being written by the shell. `${name}` may start with `~/`.";
          };
        };

        partialKinds = [
          "text"
          "json"
          "toml"
          "yaml"
        ];

        partialKind = file: builtins.head (builtins.attrNames file.partial);

        validatePartial =
          file:
          lib.assertMsg (
            file.partial == null
            || file.content ? text
            || file.content ? source
            || file.content ? copy
          ) ''file."${file.path}".partial needs one of text, source and copy'';

        validatePath =
          file:
          lib.assertMsg (
            !(lib.hasPrefix "~/" file.path) || file.content ? bwrap
          ) ''file."${file.path}": only a bwrap file can be in the home directory'';

        enabledFiles = builtins.map (
          file:
          assert validatePartial file;
          assert validatePath file;
          file
        ) (builtins.filter (file: file.enable) files);

        textFiles = builtins.filter (
          file:
          file.content ? text
          || file.content ? ensure
          || file.content ? copy
          || file.partial != null
        ) enabledFiles;

        sourceFiles = builtins.filter (
          file: file.content ? source && file.partial == null
        ) enabledFiles;

        partialFiles = builtins.filter (file: file.partial != null) enabledFiles;

        needsYq = builtins.any (file: partialKind file != "text") partialFiles;

        fileText = text: (lib.trim text) + "\n";

        # `fileText` for a file that only exists in the store. It runs as a build
        # step, because reading the file here would be import from derivation,
        # and nothing would keep the file from being garbage collected.
        trimCommand =
          source: destination:
          "sed -z 's/^[[:space:]]*//; s/[[:space:]]*$/\\n/' ${lib.escapeShellArg "${source}"} > ${destination}";

        contentFile =
          file:
          if file.content ? text then
            pkgs.writeText "file-content" (fileText file.content.text)
          else if file.content ? ensure then
            pkgs.writeText "file-content" (fileText file.content.ensure)
          else
            pkgs.runCommand "file-content" { } (
              trimCommand (file.content.copy or file.content.source) "\"$out\""
            );

        formatCommand = lib.attrByPath [ "format" "command" ] null config;

        formatBinary = lib.optionalString (
          formatCommand != null
        ) "${formatCommand}/bin/format";

        formatterFor = file: if file.format then formatBinary else "";

        unformattedPaths = builtins.map (file: file.path) (
          builtins.filter (file: !file.format) textFiles
        );

        mergeFunction = ''
          __haraspkgs_merge_partial() {
            local path="$1" content="$2" kind="$3" current needle

            if [ ! -f "$path" ]; then
              __haraspkgs_merged="$content"
              return 0
            fi

            if [ "$kind" = text ]; then
              current="$(cat -- "$path" && printf x)"
              current="''${current%x}"
              needle="''${content%$'\n'}"
              case "$current" in
                "" | *$'\n') ;;
                *) current="$current"$'\n' ;;
              esac
              if [[ "$current" == *"$needle"* ]]; then
                __haraspkgs_merged="$current"
              else
                __haraspkgs_merged="$current$content"
              fi
              return 0
            fi

            # shellcheck disable=SC2016 # $item is a yq variable, not a shell one
            __haraspkgs_merged="$(
              yq eval-all -p "$kind" -o "$kind" \
                '. as $item ireduce ({}; . * $item)' \
                "$path" <(printf '%s' "$content") && printf x
            )" || return 1
            __haraspkgs_merged="''${__haraspkgs_merged%x}"
          }
        '';

        # treefmt hands wrapped formatters a temporary copy of the text. The
        # bubblewrap profiles give them a private /tmp, so the copy goes in a
        # directory the wrapper is told to bind into the sandbox.
        formatFunction = ''
          __haraspkgs_format_content() {
            local path="$1" content="$2" formatter="$3" base scratch

            __haraspkgs_formatted="$content"
            if [ -z "$formatter" ]; then
              return 0
            fi

            base="''${TMPDIR:-/tmp}/haraspkgs"
            mkdir -p -- "$base" || return 1
            scratch="$(mktemp -d "$base/format.XXXXXX")" || return 1
            __haraspkgs_formatted="$(
              printf '%s' "$content" |
                ${selfLib.nixpak.scratchVariable}="$scratch" TMPDIR="$scratch" \
                  "$formatter" --quiet --stdin "$path" &&
                printf x
            )"
            rm -rf -- "$scratch"

            if [ "''${__haraspkgs_formatted: -1}" != x ]; then
              printf "format failed %s\n" "$path" >&2
              return 1
            fi
            __haraspkgs_formatted="''${__haraspkgs_formatted%x}"
          }
        '';

        readFunction = ''
          __haraspkgs_read_content() {
            __haraspkgs_content="$(cat -- "$1" && printf x)" || return 1
            __haraspkgs_content="''${__haraspkgs_content%x}"
          }
        '';

        writeFunctions = ''
          ${readFunction}

          ${formatFunction}

          __haraspkgs_write_file() {
            local path="$1" content="$2" executable="$3" formatter="$4"
            local desired

            __haraspkgs_format_content "$path" "$content" "$formatter" || return 1
            desired="$__haraspkgs_formatted"

            mkdir -p "$(dirname -- "$path")"
            if [ -L "$path" ]; then
              rm -f -- "$path"
            fi
            if ! printf '%s' "$desired" | cmp -s - "$path"; then
              printf '%s' "$desired" > "$path"
              printf "write %s\n" "$path" >&2
            fi

            if [ -n "$executable" ]; then
              if [ ! -x "$path" ]; then chmod +x "$path"; fi
            elif [ -x "$path" ]; then
              chmod -x "$path"
            fi
          }

          __haraspkgs_write_text() {
            local path="$1" source="$2" executable="$3" formatter="$4"

            __haraspkgs_read_content "$source" || return 1
            __haraspkgs_write_file "$path" "$__haraspkgs_content" "$executable" "$formatter"
          }

          __haraspkgs_write_ensure() {
            if [ ! -f "$1" ]; then
              __haraspkgs_write_text "$@"
            fi
          }

          ${mergeFunction}

          __haraspkgs_write_partial() {
            local path="$1" source="$2" executable="$3" formatter="$4" kind="$5"

            __haraspkgs_read_content "$source" || return 1
            __haraspkgs_merge_partial "$path" "$__haraspkgs_content" "$kind" || return 1
            __haraspkgs_write_file "$path" "$__haraspkgs_merged" "$executable" "$formatter"
          }
        '';

        # Calls `__haraspkgs_write_*` or `__haraspkgs_check_*`, which take the
        # same arguments. The content is passed as a store path, so the scripts
        # do not have to contain, and shellcheck, every file's text.
        fileCall =
          action: file:
          let
            kind =
              if file.partial != null then
                "partial"
              else if file.content ? ensure then
                "ensure"
              else
                "text";
          in
          builtins.concatStringsSep " " (
            [ "__haraspkgs_${action}_${kind}" ]
            ++ builtins.map lib.escapeShellArg (
              [
                file.path
                (builtins.toString (contentFile file))
                (lib.optionalString file.executable "1")
                (formatterFor file)
              ]
              ++ lib.optional (file.partial != null) (partialKind file)
            )
          );

        writeCalls = builtins.concatStringsSep "\n" (
          builtins.map (fileCall "write") textFiles
        );

        # Ignored files are not in the repository source a check runs on.
        checkedFiles = builtins.filter (file: !file.ignore) textFiles;

        checkFunction = ''
          ${readFunction}

          ${formatFunction}

          ${mergeFunction}

          __haraspkgs_check_content() {
            local path="$1" content="$2" executable="$3" formatter="$4"

            __haraspkgs_format_content "$path" "$content" "$formatter" || return 1
            if ! printf '%s' "$__haraspkgs_formatted" | cmp -s - "$path"; then
              printf "file differs from its generated text %s\n" "$path" >&2
              return 1
            fi

            if [ -n "$executable" ] && [ ! -x "$path" ]; then
              printf "file is not executable %s\n" "$path" >&2
              return 1
            elif [ -z "$executable" ] && [ -x "$path" ]; then
              printf "file is executable %s\n" "$path" >&2
              return 1
            fi
          }

          __haraspkgs_check_ensure() {
            if [ ! -f "$1" ]; then
              printf "file is missing %s\n" "$1" >&2
              return 1
            fi
          }

          __haraspkgs_check_text() {
            local path="$1" source="$2" executable="$3" formatter="$4"

            __haraspkgs_read_content "$source" || return 1
            __haraspkgs_check_content "$path" "$__haraspkgs_content" "$executable" "$formatter"
          }

          __haraspkgs_check_partial() {
            local path="$1" source="$2" executable="$3" formatter="$4" kind="$5"

            __haraspkgs_read_content "$source" || return 1
            __haraspkgs_merge_partial "$path" "$__haraspkgs_content" "$kind" || return 1
            __haraspkgs_check_content "$path" "$__haraspkgs_merged" "$executable" "$formatter"
          }
        '';

        checkCalls = builtins.concatStringsSep "\n" (
          builtins.map (file: "${fileCall "check" file} || status=1") checkedFiles
        );

        linkFunction = ''
          __haraspkgs_link_file() {
            local path="$1" target="$2"

            mkdir -p "$(dirname -- "$path")"
            if [ "$(readlink -- "$path" || true)" != "$target" ]; then
              ln -sfn -- "$target" "$path"
              printf "link %s\n" "$path" >&2
            fi
          }
        '';

        linkFiles = builtins.map (
          file:
          let
            name = builtins.unsafeDiscardStringContext (
              builtins.baseNameOf (toString file.content.source)
            );
            destination = "\"$out\"/lib/${lib.escapeShellArg name}";
            package = pkgs.runCommand name { } ''
              mkdir -p "$out"/lib
              ${trimCommand file.content.source destination}
              ${lib.optionalString file.executable "chmod +x ${destination}"}
            '';
          in
          file
          // {
            inherit package;
            target = "${package}/lib/${name}";
          }
        ) sourceFiles;

        linkCalls = builtins.concatStringsSep "\n" (
          builtins.map (
            file:
            builtins.concatStringsSep " " [
              "__haraspkgs_link_file"
              (lib.escapeShellArg file.path)
              (lib.escapeShellArg file.target)
            ]
          ) linkFiles
        );

        # NOTE: file paths are relative to the flake root, and the shell can
        # be entered anywhere inside it. The parentheses run the text in a
        # child shell, which keeps the directory of the caller and keeps the
        # helper functions out of its environment.
        inFlakeRoot = text: ''
          (
            cd "$(flake-root)" || exit 1
            ${text}
          )
        '';

        ignoreText = builtins.concatStringsSep "\n" (
          lib.sortOn lib.id (
            builtins.map (file: "/${file.path}") (
              builtins.filter (
                file: file.path != ".gitignore" && file.enable && file.ignore
              ) files
            )
          )
        );
      in
      {
        options.file = lib.mkOption {
          default = { };
          description = "Files to generate in the repository when entering the shell.";
          type = lib.types.attrsOf (
            lib.types.submodule (
              { config, name, ... }:
              let
                kinds = contentKinds name;

                declared = builtins.filter (kind: config.${kind} != null) (
                  builtins.attrNames kinds
                );
              in
              {
                options =
                  builtins.mapAttrs (
                    _:
                    { type, description }:
                    lib.mkOption {
                      type = lib.types.nullOr type;
                      default = null;
                      inherit description;
                    }
                  ) kinds
                  // {
                    content = lib.mkOption {
                      type = lib.types.nullOr (
                        lib.types.attrTag (
                          builtins.mapAttrs (
                            _: { type, description }: lib.mkOption { inherit type description; }
                          ) kinds
                        )
                      );
                      readOnly = true;
                      internal = true;
                      description = "What `${name}` is made of.";
                    };

                    enable = lib.mkOption {
                      type = lib.types.bool;
                      default = config.content != null;
                      defaultText = lib.literalMD "`true` when one of `text`, `ensure`, `source`, `copy` and `bwrap` is set";
                      description = "Whether to generate the file at `${name}`.";
                    };

                    partial = lib.mkOption {
                      type = lib.types.nullOr (
                        lib.types.attrTag (
                          lib.genAttrs partialKinds (
                            kind:
                            lib.mkOption {
                              type = lib.types.bool;
                              description = "Treat the file at `${name}` as ${kind} and merge `text`, `source` or `copy` into it.";
                            }
                          )
                        )
                      );
                      default = null;
                      description = ''
                        Merge `text`, `source` or `copy` into the existing file at `${name}`
                        instead of owning it. The tag picks the format: `text` appends the text
                        when it is missing, and `json`, `toml` and `yaml` merge recursively with
                        the declared values winning and lists replaced.
                      '';
                    };

                    format = lib.mkOption {
                      type = lib.types.bool;
                      default = true;
                      description = "Format the generated text before writing it. When false, the exact text is written and `dev format` leaves the file alone.";
                    };

                    executable = lib.mkOption {
                      type = lib.types.bool;
                      default = false;
                      description = "Whether to make the generated or linked file executable.";
                    };

                    ignore = lib.mkOption {
                      type = lib.types.bool;
                      default = config.content ? source && config.partial == null;
                      defaultText = lib.literalMD "`true` for a linked `source` file";
                      description = "Whether to add the file to the generated .gitignore.";
                    };
                  };

                config.content =
                  if declared == [ ] then
                    null
                  else if builtins.length declared > 1 then
                    throw ''file."${name}" sets ${lib.concatStringsSep " and " declared}, but a file takes only one of them''
                  else
                    lib.genAttrs declared (kind: config.${kind});
              }
            )
          );
        };

        config = lib.mkMerge [
          {
            nixpkgs.overlays = lib.mkAfter [ bwrapOverlay ];

            file.".gitignore".text = lib.mkIf (ignoreText != "") (lib.mkBefore ignoreText);

            packages =
              builtins.map ({ package, ... }: package) linkFiles
              ++ lib.optional needsYq pkgs.yq-go
              ++ [ pkgs.harasPackages.flake-root ];

            shellHook = lib.mkBefore (
              lib.optional (linkCalls != "") {
                header = "linking";
                text = inFlakeRoot ''
                  ${linkFunction}
                  ${linkCalls}
                '';
              }
              ++ lib.optional (writeCalls != "") {
                header = "writing";
                text = inFlakeRoot ''
                  ${writeFunctions}
                  ${writeCalls}
                '';
              }
            );
          }
          (lib.optionalAttrs (options ? format) {
            format.excludes = unformattedPaths;
          })
          # The condition must not read `enable`: its default forces the text,
          # which can be an IFD that must not be realized while listing checks.
          (lib.mkIf (files != [ ]) (
            lib.optionalAttrs (options ? check) {
              check.checks.file = {
                packages = lib.optional needsYq pkgs.yq-go;
                commands = [
                  {
                    header = "generated files";
                    text = ''
                      ${checkFunction}
                      status=0
                      ${checkCalls}
                      test "$status" -eq 0
                    '';
                  }
                ];
              };
            }
          ))
        ];
      };
  };
}
