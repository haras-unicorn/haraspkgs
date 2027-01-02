# cspell:ignore orjson rapidfuzz scipy
{
  inputs,
  ...
}:

{
  self.overlays.overlays.nougat = {
    flake = true;
    deps = [
      "models"
      "nushell"
    ];
    value =
      final: _prev:
      let
        lib = final.lib;

        cudaSupport = final.config.cudaSupport or false;

        uv2nix = inputs.uv2nix;
        pyproject-nix = inputs.pyproject-nix;
        pyproject-build-systems = inputs.pyproject-build-systems;

        python = final.python312;

        # NOTE: the project in pyproject.toml is a virtual lock-only root; this
        # is the package that gets pulled into the environment with everything
        # it depends on.
        dependencies = {
          nougat-ocr = [ ];
        };

        # NOTE: the wheels of these packages link against the C++ runtime and
        # zlib, which `autoPatchelfHook` finds only when they are build inputs.
        nativePackages = [
          "numpy"
          "opencv-python-headless"
          "orjson"
          "pillow"
          "pypdfium2"
          "rapidfuzz"
          "scipy"
          "sentencepiece"
          "torch"
          "torchvision"
        ];

        # NOTE: the CUDA wheels are the ones the lock names `nvidia-*` and
        # `cuda-*`, plus the packages that link against them. Reading them from
        # the lock keeps the list right when the lock is updated.
        cudaWheelNames =
          uvLock:
          [
            "torch"
            "torchvision"
            "triton"
          ]
          ++ builtins.filter (
            name: lib.hasPrefix "nvidia-" name || lib.hasPrefix "cuda-" name
          ) (builtins.map (package: package.name) uvLock.package);

        # NOTE: the CUDA wheels link against libraries that are either shipped
        # inside a sibling wheel, provided by the NVIDIA driver at runtime, or
        # merely optional (the RDMA back end of `libcufile`). Missing ones are
        # ignored so `autoPatchelfHook` does not reject the whole environment,
        # and /run/opengl-driver/lib is baked into the runtime search path of
        # the shared objects, exactly like nixpkgs' `torch-bin`, so the driver
        # libraries are found without a global LD_LIBRARY_PATH.
        cudaOverrides =
          uvLock: _pythonFinal: prev:
          lib.mergeAttrsList (
            builtins.map (
              name:
              lib.optionalAttrs (prev ? ${name}) {
                ${name} = prev.${name}.overrideAttrs (old: {
                  autoPatchelfIgnoreMissingDeps = true;
                  autoPatchelfFlags = [ "--preserve-origin" ];
                  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
                    final.autoAddDriverRunpath
                  ];
                });
              }
            ) (cudaWheelNames uvLock)
          );

        nativeOverrides =
          _pythonFinal: prev:
          lib.mergeAttrsList (
            builtins.map (
              name:
              lib.optionalAttrs (prev ? ${name}) {
                ${name} = prev.${name}.overrideAttrs (old: {
                  buildInputs = (old.buildInputs or [ ]) ++ [
                    final.stdenv.cc.cc.lib
                    final.zlib
                  ];
                });
              }
            ) nativePackages
          );

        # NOTE: the torch wheel keeps its libraries in site-packages/torch/lib,
        # where `autoPatchelfHook` does not look, so they are linked into lib
        # for the wheels that link against them
        torchOverrides = pythonFinal: prev: {
          torch = prev.torch.overrideAttrs (old: {
            postFixup = (old.postFixup or "") + ''
              mkdir -p $out/lib
              for library in $out/${python.sitePackages}/torch/lib/*.so; do
                ln -sf "$library" $out/lib/
              done
            '';
          });

          torchvision = prev.torchvision.overrideAttrs (old: {
            buildInputs = (old.buildInputs or [ ]) ++ [ pythonFinal.torch ];
          });
        };

        makeNougat =
          { root, cuda }:
          let
            uvLock = lib.importTOML (root + "/default.nix.lock");
            pyproject = lib.importTOML (root + "/pyproject.toml");

            workspace = uv2nix.lib.workspace.loadWorkspace {
              workspaceRoot = root;
              inherit uvLock pyproject;
            };

            pythonSet =
              (final.callPackage pyproject-nix.build.packages { inherit python; })
              .overrideScope
                (
                  lib.composeManyExtensions (
                    [
                      pyproject-build-systems.overlays.default
                      (workspace.mkPyprojectOverlay {
                        sourcePreference = "wheel";
                        inherit dependencies;
                      })
                      nativeOverrides
                      torchOverrides
                    ]
                    ++ lib.optional cuda (cudaOverrides uvLock)
                  )
                );

            venv = pythonSet.mkVirtualEnv "nougat-env" dependencies;
          in
          # NOTE: ship just the `nougat` entry point instead of the whole
          # virtualenv. The weights are not part of the package: Nougat
          # downloads them on the first run, and they are licensed CC-BY-NC.
          ((final.callPackages pyproject-nix.build.util { }).mkApplication {
            inherit venv;
            package = pythonSet.nougat-ocr;
          }).overrideAttrs
            (old: {
              meta = (old.meta or { }) // {
                description = "Nougat: Neural Optical Understanding for Academic Documents";
                homepage = "https://github.com/facebookresearch/nougat";
                license = lib.licenses.mit;
                mainProgram = "nougat";
                platforms = [ "x86_64-linux" ];
              };
            });

        # NOTE: the values reach the script through the environment and not
        # through a mustache template, because `renderMustacheText` reads its
        # result back into Nix and loses the references to the store paths,
        # and the wrapper has to keep both of them in its closure. The
        # checkpoint is a default, so `NOUGAT_CHECKPOINT` of the caller wins,
        # and the arguments of the caller come after `--checkpoint`, so they
        # win over both.
        makeWrapper =
          { package, checkpoint }:
          final.harasPackages.writeNushellApplication {
            name = "nougat";
            environment.NOUGAT_EXECUTABLE = lib.getExe package;
            defaultEnvironment = {
              NOUGAT_CHECKPOINT = checkpoint;
              NO_ALBUMENTATIONS_UPDATE = "1";
            };
            text = builtins.readFile ./wrapper.nu;
          };

        nougat-cpu = makeNougat {
          root = ./cpu;
          cuda = false;
        };

        nougat-cuda = makeNougat {
          root = ./cuda;
          cuda = true;
        };
      in
      {
        inherit nougat-cpu nougat-cuda;

        nougat = makeWrapper {
          package = if cudaSupport then nougat-cuda else nougat-cpu;
          checkpoint = final.harasPackages.nougat-small;
        };
      };
  };
}
