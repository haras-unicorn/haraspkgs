# cspell:ignore archs DCMAKE DCUDA DSTRATA fopen ggml libcublas Niko psutil
# cspell:ignore pyyaml tqdm zstd
{
  self.overlays.overlays.strata = {
    flake = true;
    deps = [ "models" ];
    value =
      final: prev:
      let
        lib = final.lib;

        version = "0.2.29";

        strataSrc = final.fetchFromGitHub {
          owner = "Niko1221";
          repo = "Strata";
          rev = "v${version}";
          hash = "sha256-R6x4TS2vj+8aZYD5hf2Jh5QJ5G9BGKelgNyRwxhM6f0=";
        };

        # The GPU compute capabilities to compile for. The default is the common
        # consumer set; a caller can narrow it with `override`.
        defaultCudaArchitectures = [
          "75"
          "80"
          "86"
          "89"
          "120"
        ];

        cudaCmakeFlags = cuda: [
          "-DCMAKE_CUDA_COMPILER=${cuda.cuda_nvcc}/bin/nvcc"
          "-DCUDAToolkit_ROOT=${cuda.cudatoolkit}"
        ];

        # `fetchhf` and `fetchgguf` keep what describes a model only under
        # `passthru`, other packages also have it on the model itself.
        modelInfo = model: model // (model.passthru or { });

        strataMtpSrc = final.callPackage (
          {
            strataTools,

            lib,
            stdenvNoCC,
            python3,
            cacert,

            extraArgs ? [ ],
            sourceHash ? "sha256-WEXOkxd2WpwTpW4/gsxDZFJLfHt+kMZ47NV9CteykzI=",
          }:
          stdenvNoCC.mkDerivation {
            name = "qwen3.8-flash-next-mtp-src";

            outputHashAlgo = "sha256";
            outputHashMode = "recursive";
            outputHash = sourceHash;

            nativeBuildInputs = [
              (python3.withPackages (ps: [
                ps.numpy
                ps.pyyaml
                ps.regex
              ]))
              cacert
            ];

            buildCommand = ''
              export HOME="$TMPDIR"
              export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
              python3 ${strataTools}/share/strata/tools/mtp_fetch.py fetch \
                --out "$out" ${lib.escapeShellArgs extraArgs}
            '';

            meta = {
              description = "Qwen3.8-Flash-Next MTP tensors from the BF16 checkpoint";
              license = lib.licenses.mit;
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataTools; };

        # NOTE: CMake options that target the user's hardware are exposed as
        # arguments of a `callPackage` expression so a NixOS option can override
        # them. `march` pins the CPU level instead of ggml's `-march=native`.
        strataEngine = final.callPackage (
          {
            strataSrc,

            lib,
            cmake,
            ninja,
            autoAddDriverRunpath,
            cudaPackages_13_2,

            cudaArchitectures ? defaultCudaArchitectures,
            portable ? true,
            march ? "",
            vision ? true,
            visionCuda ? true,
            extraArgs ? [ ],
            extraVisionArgs ? [ ],
          }:
          let
            cuda = cudaPackages_13_2;

            archs = lib.concatStringsSep ";" cudaArchitectures;

            # NOTE: `STRATA_PORTABLE=ON` turns ggml's `-march=native` off and
            # enables a fixed AVX2/FMA/F16C/BMI2 baseline, which keeps the build
            # deterministic (substitutable) instead of host-dependent. `march`
            # extends that baseline with a declared CPU level.
            usePortable = portable || march != "";

            marchFlags = lib.optionals (march != "") [
              "-DCMAKE_C_FLAGS=-march=${march}"
              "-DCMAKE_CXX_FLAGS=-march=${march}"
            ];

            baseFlags = [
              "-DCMAKE_BUILD_TYPE=Release"
              "-DSTRATA_PORTABLE=${if usePortable then "ON" else "OFF"}"
            ]
            ++ marchFlags;

            cudaFlags = [
              "-DCMAKE_CUDA_ARCHITECTURES=${archs}"
            ]
            ++ cudaCmakeFlags cuda;

            engineFlags =
              baseFlags
              ++ cudaFlags
              ++ [
                "-DSTRATA_ENABLE_CUDA=ON"
                "-DSTRATA_BUILD_TESTS=OFF"
              ]
              ++ extraArgs;

            visionFlags =
              baseFlags
              ++ [
                "-DSTRATA_VISION_CUDA=${if visionCuda then "ON" else "OFF"}"
              ]
              ++ lib.optionals visionCuda cudaFlags
              ++ extraVisionArgs;

            engineFlagsShell = lib.escapeShellArgs engineFlags;

            visionFlagsShell = lib.escapeShellArgs visionFlags;
          in
          cuda.backendStdenv.mkDerivation {
            pname = "strata-engine";
            inherit version;

            src = strataSrc;

            nativeBuildInputs = [
              cmake
              ninja
              cuda.cuda_nvcc
              autoAddDriverRunpath
            ];

            buildInputs = [
              cuda.cudatoolkit
              cuda.cuda_cudart
              cuda.libcublas
              cuda.cccl
            ];

            dontConfigure = true;

            buildPhase = ''
              runHook preBuild

              cmake -G Ninja -S engine -B build ${engineFlagsShell}
              cmake --build build --target strata -j "''${NIX_BUILD_CORES:-1}"

              ${lib.optionalString vision ''
                cmake -G Ninja -S terminal/tools/vision -B build-vision ${visionFlagsShell}
                cmake --build build-vision --target strata-vision -j "''${NIX_BUILD_CORES:-1}"
              ''}

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              mkdir -p $out/bin
              install -Dm755 build/strata $out/bin/strata
              ${lib.optionalString vision "install -Dm755 build-vision/bin/strata-vision $out/bin/strata-vision"}

              echo '{ "source": "nix", "version": "${version}", "archs": ${builtins.toJSON cudaArchitectures} }' \
                > $out/bin/BUILD.json

              runHook postInstall
            '';

            meta = {
              description = "Strata: single-model local inference engine for Qwen3.8-Flash-Next";
              homepage = "https://github.com/Niko1221/Strata";
              license = lib.licenses.mit;
              mainProgram = "strata";
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataSrc; };

        # Qwen4's `.strata` builds run on their own program, which is a separate
        # CMake project.
        strataQ4LiteEngine = final.callPackage (
          {
            strataSrc,

            lib,
            cmake,
            ninja,
            autoAddDriverRunpath,
            cudaPackages_13_2,

            cudaArchitectures ? defaultCudaArchitectures,
            march ? "",
            extraArgs ? [ ],
          }:
          let
            cuda = cudaPackages_13_2;

            cxxFlags = [
              "-DSTRATA_GGUF_MAIN_DISABLED=1"
            ]
            ++ lib.optional (march != "") "-march=${march}";

            flags = [
              "-DCMAKE_BUILD_TYPE=Release"
              "-DQ4LITE_CUDA_ARCH=${lib.concatStringsSep ";" cudaArchitectures}"
              "-DQ4LITE_VENDORED_ZSTD=ON"
              "-DCMAKE_CXX_FLAGS=${lib.concatStringsSep " " cxxFlags}"
            ]
            ++ lib.optional (march != "") "-DCMAKE_C_FLAGS=-march=${march}"
            ++ cudaCmakeFlags cuda
            ++ extraArgs;
          in
          cuda.backendStdenv.mkDerivation {
            pname = "strata-q4-lite";
            inherit version;

            src = strataSrc;

            nativeBuildInputs = [
              cmake
              ninja
              cuda.cuda_nvcc
              autoAddDriverRunpath
            ];

            buildInputs = [
              cuda.cudatoolkit
              cuda.cuda_cudart
              cuda.libcublas
              cuda.cccl
            ];

            dontConfigure = true;

            buildPhase = ''
              runHook preBuild

              cmake -G Ninja -S engine/src/q4lite -B build ${lib.escapeShellArgs flags}
              cmake --build build --target strata-q4-lite -j "''${NIX_BUILD_CORES:-1}"

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              install -Dm755 build/strata-q4-lite $out/bin/strata-q4-lite

              runHook postInstall
            '';

            meta = {
              description = "Strata engine for the Qwen4-35B-A3B .strata builds";
              homepage = "https://github.com/Niko1221/Strata";
              license = lib.licenses.mit;
              mainProgram = "strata-q4-lite";
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataSrc; };

        # NOTE: the engine-independent half of the server: the Python program,
        # the pack tools, the `data/` files and the vendored llama.cpp `gguf-py`.
        # The pack, tokenizer and MTP derivations depend only on this, not on the
        # engine.
        strataTools = final.callPackage (
          {
            strataSrc,

            lib,
            stdenvNoCC,
          }:
          stdenvNoCC.mkDerivation {
            pname = "strata-tools";
            inherit version;

            src = strataSrc;

            dontConfigure = true;
            dontBuild = true;

            installPhase = ''
              runHook preInstall

              share=$out/share/strata
              mkdir -p $share/third_party

              cp -r terminal/{data,serve,strata_cli,strata_control,tools} $share/
              cp -r engine/third_party/strata-gguf-py $share/third_party/

              # The server only passes pictures to a `strata-q4-lite` that Strata's
              # own updater installed. Ours is built from the same release.
              substituteInPlace $share/strata_control/qwen4_family.py \
                --replace-fail '"mtp": True, "vision": False' '"mtp": True, "vision": True'

              runHook postInstall
            '';

            meta = {
              description = "Strata server, pack tools and data (engine-independent)";
              homepage = "https://github.com/Niko1221/Strata";
              license = lib.licenses.mit;
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataSrc; };

        # NOTE: `serve/server.py` resolves its root from `__file__`, so wrapping
        # it out of the read-only tools tree works from any cwd. The engine has
        # no data search of its own (it only `fopen`s `--expert-profile`), so the
        # wrapper re-exports the tools tree under `$out/share/strata` to be the
        # single distribution root the caller points at.
        strataServer = final.callPackage (
          {
            strataTools,
            strataEngine,

            lib,
            stdenvNoCC,
            makeWrapper,
            python3,

            extraArgs ? [ ],
          }:
          let
            python = python3.withPackages (
              ps: with ps; [
                numpy
                jinja2
                regex
                pyyaml
                tqdm
                requests
                pillow
                psutil
              ]
            );
          in
          stdenvNoCC.mkDerivation {
            pname = "strata";
            inherit version;

            src = strataSrc;

            nativeBuildInputs = [ makeWrapper ];

            dontConfigure = true;
            dontBuild = true;

            installPhase = ''
              runHook preInstall

              share=${strataTools}/share/strata
              mkdir -p $out/bin

              makeWrapper ${python}/bin/python3 $out/bin/strata-server \
                --add-flags "$share/serve/server.py" \
                --add-flags "--engine strata" \
                --prefix PATH : ${strataEngine}/bin \
                ${lib.optionalString (
                  extraArgs != [ ]
                ) "--add-flags ${lib.escapeShellArg (lib.escapeShellArgs extraArgs)}"}

              mkdir -p $out/share
              ln -s ${strataTools}/share/strata $out/share/strata

              runHook postInstall
            '';

            meta = {
              description = "Strata OpenAI/Anthropic-compatible server";
              homepage = "https://github.com/Niko1221/Strata";
              license = lib.licenses.mit;
              mainProgram = "strata-server";
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataTools strataEngine; };

        # NOTE: `iq_pack.py` turns the GGUF into the pack the engine loads. It is
        # offline (numpy + Strata's own GGUF reader) and reads the GGUF straight
        # from the model package, so this is an ordinary derivation.
        strataPack =
          model:
          final.callPackage (
            {
              strataTools,

              lib,
              stdenvNoCC,
              python3,
              model,

              ggufFile ? "${model}/${
                (modelInfo model).shard1
                  or (builtins.throw "strata-pack: the model has no `shard1`, so pass `ggufFile`")
              }",
              extraArgs ? [ ],
            }:
            stdenvNoCC.mkDerivation {
              name = "strata-pack-${model.name or "model"}";

              nativeBuildInputs = [
                (python3.withPackages (ps: [
                  ps.numpy
                  ps.pyyaml
                  ps.regex
                ]))
              ];

              buildCommand = ''
                mkdir -p "$out"
                python3 ${strataTools}/share/strata/tools/iq_pack.py \
                  --gguf ${ggufFile} \
                  --out "$out" ${lib.escapeShellArgs extraArgs}
              '';

              meta = {
                description = "Strata pack for ${model.name or "model"}";
                license = lib.licenses.mit;
                platforms = [ "x86_64-linux" ];
              };
            }
          ) { inherit model strataTools; };

        # The server reads its own tokenizer layout, not the Hugging Face files.
        strataTokenizer =
          model:
          final.callPackage (
            {
              strataTools,

              lib,
              stdenvNoCC,
              python3,
              model,

              tokenizerPre ? "qwen35",
            }:
            stdenvNoCC.mkDerivation {
              name = "strata-tokenizer-${model.name or "model"}";

              nativeBuildInputs = [
                (python3.withPackages (ps: [ ps.regex ]))
              ];

              buildCommand = ''
                mkdir -p "$out"
                python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import strata_tokenizer; strata_tokenizer.extract_hf(sys.argv[2], sys.argv[3], pre=sys.argv[4])' \
                  ${strataTools}/share/strata/tools \
                  ${model}/tokenizer \
                  "$out" \
                  ${lib.escapeShellArg tokenizerPre}
              '';

              meta = {
                description = "Strata tokenizer for ${model.name or "model"}";
                license = lib.licenses.mit;
                platforms = [ "x86_64-linux" ];
              };
            }
          ) { inherit model strataTools; };

        # A server with its run config filled in, for a Qwen4 `.strata` build.
        # A file the model does not name is left out of the config; each file can
        # also be replaced, or left out with `null`.
        strataQwen4 =
          model:
          final.callPackage
            (
              {
                strataServer,
                strataQ4LiteEngine,
                makeStrataTokenizer,

                lib,
                writeText,
                writeShellApplication,
                model,

                modelName ? (modelInfo model).modelName or model.name or "qwen4-35b-a3b",
                weightsFile ?
                  if modelInfo model ? weights then
                    "${model}/${(modelInfo model).weights}"
                  else
                    builtins.throw "strata: the model has no `weights`, so pass `weightsFile`",
                pleFile ?
                  if modelInfo model ? ple then "${model}/${(modelInfo model).ple}" else null,
                mtpFile ?
                  if modelInfo model ? mtp then "${model}/${(modelInfo model).mtp}" else null,
                visionFile ?
                  if modelInfo model ? vision then
                    "${model}/${(modelInfo model).vision}"
                  else
                    null,
                tokenizerDir ? "${makeStrataTokenizer model}/tokenizer",
                contextTokens ? 262144,
                extraArgs ? [ ],
                extraEngineArgs ? [ ],
                extraConfig ? { },
              }:
              let
                engineArgs = [
                  "--model"
                  weightsFile
                ]
                ++ lib.optionals (pleFile != null) [
                  "--ple-gguf"
                  pleFile
                ]
                ++ lib.optionals (visionFile != null) [
                  "--vision"
                  visionFile
                ]
                ++ lib.optionals (contextTokens != null) [
                  "--max-ctx"
                  (builtins.toString contextTokens)
                ]
                ++ extraEngineArgs;

                runConfig = lib.recursiveUpdate (
                  {
                    exe = lib.getExe strataQ4LiteEngine;
                    arch = "qwen4exp_q4_lite";
                    backend = "cuda";
                    model_name = modelName;
                    tokenizer = tokenizerDir;
                    args = engineArgs;
                  }
                  // lib.optionalAttrs (mtpFile != null) { qwen4_mtp = mtpFile; }
                ) extraConfig;

                configFile = writeText "strata-${modelName}.json" (builtins.toJSON runConfig);
              in
              writeShellApplication {
                name = "strata-${modelName}";
                text = ''
                  exec ${lib.getExe strataServer} --config ${configFile} \
                    ${lib.escapeShellArgs extraArgs} "$@"
                '';
                passthru = { inherit configFile runConfig; };
                meta = {
                  description = "Strata server for ${modelName}";
                  license = lib.licenses.mit;
                  mainProgram = "strata-${modelName}";
                  platforms = [ "x86_64-linux" ];
                };
              }
            )
            {
              inherit model strataServer strataQ4LiteEngine;
              makeStrataTokenizer = strataTokenizer;
            };

        strataMtp = final.callPackage (
          {
            strataTools,
            strataMtpSrc,

            lib,
            stdenvNoCC,
            python3,

            mtpExperts ? "q2_0",
            draftVocabFile ? "${strataTools}/share/strata/data/draft_vocab_en.bin",
            extraArgs ? [ ],
            extraRuntimeArgs ? [ ],
          }:
          stdenvNoCC.mkDerivation {
            name = "qwen3.8-flash-next-mtp";

            nativeBuildInputs = [
              (python3.withPackages (ps: [
                ps.numpy
                ps.pyyaml
                ps.regex
              ]))
            ];

            buildCommand = ''
              mkdir -p "$TMPDIR/mtp"
              cp -a ${strataMtpSrc}/. "$TMPDIR/mtp/"
              chmod -R u+w "$TMPDIR/mtp"

              python3 ${strataTools}/share/strata/tools/mtp_pack.py \
                --src "$TMPDIR/mtp" \
                --experts ${lib.escapeShellArg mtpExperts} \
                --out "$TMPDIR/mtp/experts.gguf" ${lib.escapeShellArgs extraArgs}

              python3 ${strataTools}/share/strata/tools/mtp_rt.py \
                --gguf "$TMPDIR/mtp/experts.gguf" \
                --out "$out" ${lib.escapeShellArgs extraRuntimeArgs}

              cp ${draftVocabFile} "$out/draft_vocab.bin"
            '';

            meta = {
              description = "Qwen3.8-Flash-Next MTP draft layer";
              license = lib.licenses.mit;
              platforms = [ "x86_64-linux" ];
            };
          }
        ) { inherit strataMtpSrc strataTools; };

        # The engines, tools and server build and run only on x86_64-linux. Keep
        # the package names flat.
        isSupported =
          (final.config.cudaSupport or false)
          && (final.stdenv.hostPlatform.system or "") == "x86_64-linux";
      in
      lib.optionalAttrs isSupported {
        strata-engine = strataEngine;
        strata-q4-lite = strataQ4LiteEngine;
        strata-tools = strataTools;
        strata-pack = strataPack final.harasPackages.qwen-3-8-flash-next-iq2-xs;
        strata-mtp-src = strataMtpSrc;
        strata-mtp = strataMtp;
        strata = strataServer;
        strata-qwen-4-35b-a3b-compact = strataQwen4 final.harasPackages.qwen-4-35b-a3b-compact;
      };
  };
}
