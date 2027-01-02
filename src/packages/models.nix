# cspell:ignore Accio facebookresearch ISTA mmproj occamy
{
  self.overlays.overlays.models = {
    flake = true;
    deps = [
      "github"
      "huggingface"
    ];
    value = final: prev: {
      nougat-small = final.harasPackages.fetchgithubrelease {
        name = "nougat-small";
        repo = "facebookresearch/nougat";
        tag = "0.1.0-small";
        files = [
          "config.json"
          "pytorch_model.bin"
          "special_tokens_map.json"
          "tokenizer.json"
          "tokenizer_config.json"
        ];
        hash = "sha256-DeeAsdiJA+jlwZ94C/juu39OTtGyESGIrCjrnOCxbxs=";
        passthru.license = "CC-BY-NC-4.0";
      };

      qwen-3-5-800M = final.harasPackages.fetchhf {
        name = "qwen-3-5-800M";
        repo = "Qwen/Qwen3.5-0.8B";
        hash = "sha256-9cGbWrK6hwlGSqtSlObzxwGiAJnGb+GcG0BEgb2XHeo=";
      };

      occamy = final.harasPackages.fetchhf {
        name = "occamy";
        repo = "Accio-Lab/occamy-1.0-FP8";
        hash = "sha256-+ddifnpcs3+NS2xk/csxZHMJG3wk6AZMcdVH6qYCttc=";
      };

      gemma-4-e4b = final.harasPackages.fetchhf {
        name = "gemma-4-e4b";
        repo = "google/gemma-4-E4B-it";
        hash = "sha256-f1c1UZH6wlzzixI/GpYp55Pi2ag4uxV2SgvhzGQugSg=";
      };

      qwen-3-embedding = final.harasPackages.fetchhf {
        name = "qwen-3-embedding";
        repo = "Qwen/Qwen3-Embedding-0.6B";
        hash = "sha256-6kml2X+Ha0Qg3jUP/AHiflfOtNxd1Q2ca3LzdNghvpA=";
      };

      qwen-3-8-flash-next-iq2-xs = final.harasPackages.fetchgguf {
        name = "qwen-3-8-flash-next-iq2-xs";
        repo = "ISTA-DASLab/Qwen3.8-Flash-Next-GSQ-RCO-GGUF";
        rev = "ed59f92082b1e93c0e96d60a8b11aab089b52f09";
        include = [
          "IQ2_XS/*"
          "mmproj-Qwen3.8-Flash-Next-BF16.gguf"
        ];
        hash = "sha256-9P2TykkSZy6ByF+ZbfsS57xo+DNcua1ftgAG20j3zYM=";
        passthru = {
          quant = "IQ2_XS";
          shard1 = "IQ2_XS/Qwen3.8-Flash-Next-GSQ-RCO-IQ2_XS-00001-of-00002.gguf";
          pleShard = "IQ2_XS/Qwen3.8-Flash-Next-GSQ-RCO-IQ2_XS-00002-of-00002.gguf";
          mmproj = "mmproj-Qwen3.8-Flash-Next-BF16.gguf";
          modelName = "qwen3.8-flash-next";
        };
      };

      qwen-4-35b-a3b-compact =
        let
          fetch =
            file: sha256:
            final.fetchurl {
              url = "https://huggingface.co/strata-engine/Qwen4-35B-A3B-Strata/resolve/main/${file}";
              inherit sha256;
            };

          weights = "Qwen4-35B-A3B-Compact.strata";
          ple = "Qwen4-35B-A3B-PLE-Q4.gguf";
          mtp = "Qwen4-35B-A3B-MTP.strata";
          vision = "Qwen4-35B-A3B-Vision.strata";

          files = {
            ${weights} =
              fetch weights "57bd0ebba1813cbbc0677803fe63ea35a09bb6131273da765a8a2dde979a4829";
            ${ple} =
              fetch ple "2d98fe1c307fa80497dfc5e10ac47afddee0154a210f420431fe51831cda2c60";
            ${mtp} =
              fetch mtp "33251c4b0d37c7f1daae070c85d27636310a097a7353f5595f6e9114a4632248";
            ${vision} =
              fetch vision "950cf1924f70cc7022d77a8608e2530441c877c4668095571392ded39f2005b0";

            "tokenizer/tokenizer.json" =
              fetch "tokenizer/tokenizer.json" "acfb8b5f1aefe5b6705cb33f4bd82e0525efcd6c26658f26a15397696983262e";
            "tokenizer/tokenizer_config.json" =
              fetch "tokenizer/tokenizer_config.json" "316eca8075beddb07a7b31357de252d0a208b9e550d44ec723459e46c8dafda9";
            "tokenizer/chat_template.jinja" =
              fetch "tokenizer/chat_template.jinja" "33d8fe1cbc49b3320af4afe54b00b9cb14dbf26745e2284fa601bbf46eb958e0";
            "tokenizer/generation_config.json" =
              fetch "tokenizer/generation_config.json" "fd7aeda4b1c5c23c80381ab32a06bde66a1da9a0266a3ae75eff7395c83a09fc";
          };
        in
        (final.linkFarm "qwen-4-35b-a3b-compact" files).overrideAttrs (previous: {
          passthru = (previous.passthru or { }) // {
            inherit
              weights
              ple
              mtp
              vision
              ;
            modelName = "qwen4-35b-a3b-compact";
          };
        });
    };
  };
}
