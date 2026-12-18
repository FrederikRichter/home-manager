{ config, lib, pkgs, ... }:

let
  codexWrapped = pkgs.symlinkJoin {
    name = "codex-${pkgs.codex.version}";
    inherit (pkgs.codex) version meta;
    paths = [ pkgs.codex ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/codex" \
        --run '
          if [ -z "''${MODEL_API_KEY:-}" ]; then
            if api_key="$(${pkgs.libsecret}/bin/secret-tool lookup Title "meta_api")" && [ -n "$api_key" ]; then
              export MODEL_API_KEY="$api_key"
            else
              echo "codex: warning: failed to look up meta_api via secret-tool" >&2
            fi
          fi
        '
    '';
  };

  codexModelsTemplate = pkgs.writeText "codex-models-template.json" (builtins.toJSON {
    models = [
      {
        slug = "muse-ember-1.1";
        display_name = "Muse Ember 1.1";
        description = "Meta's fast, low-cost 1M-context reasoning and execution model.";
        default_reasoning_level = "high";
        supported_reasoning_levels = [
          {
            effort = "minimal";
            description = "Fastest responses with minimal reasoning";
          }
          {
            effort = "low";
            description = "Fast responses with lighter reasoning";
          }
          {
            effort = "medium";
            description = "Balances speed and reasoning depth for everyday tasks";
          }
          {
            effort = "high";
            description = "Greater reasoning depth for complex problems";
          }
          {
            effort = "xhigh";
            description = "Extra high reasoning depth for complex problems";
          }
          {
            effort = "max";
            description = "Maximum reasoning depth for the hardest problems";
          }
        ];
        shell_type = "shell_command";
        visibility = "list";
        supported_in_api = true;
        priority = 0;
        prefer_websockets = false;
        support_verbosity = false;
        experimental_supported_tools = [ ];
        context_window = 1048576;
        max_context_window = 1048576;
        auto_compact_token_limit = 900000;
        supports_reasoning_summaries = true;
        supports_reasoning_effort_updates = true;
        default_reasoning_summary = "auto";
        supports_parallel_tool_calls = true;
        input_modalities = [ "text" "image" ];
        truncation_policy = {
          mode = "tokens";
          limit = 10000;
        };
      }
    ];
  });

  # Inject Codex's own default fallback prompt at build time (no IFD).
  codexModelsJson = pkgs.runCommand "codex-models.json" {
    nativeBuildInputs = [ pkgs.jq ];
  } ''
    jq --rawfile prompt ${pkgs.codex.src}/codex-rs/models-manager/prompt.md \
      '.models[0].base_instructions = $prompt' \
      ${codexModelsTemplate} > "$out"
  '';

  codexSettings = pkgs.writeText "codex-settings.json" (builtins.toJSON {
    model = "muse-ember-1.1";
    model_provider = "meta";
    model_catalog_json = "${codexModelsJson}";
    model_reasoning_effort = "high";
    model_reasoning_summary = "auto";
    model_context_window = 1048576;
    model_supports_reasoning_summaries = true;
    model_auto_compact_token_limit = 900000;

    model_providers.meta = {
      name = "Meta Model API";
      base_url = "https://api.meta.ai/v1";
      env_key = "MODEL_API_KEY";
      wire_api = "responses";
    };
  });

  python = pkgs.python3.withPackages (ps: [ ps.tomlkit ]);

  mergeCodexConfig = pkgs.writeShellScript "merge-codex-config" ''
    set -euo pipefail
    cfg="${config.home.homeDirectory}/.codex/config.toml"
    mkdir -p "$(dirname "$cfg")"

    # Replace any read-only Nix store symlink with a writable file.
    if [ -L "$cfg" ]; then
      rm -f "$cfg"
    fi

    ${python}/bin/python3 - "$cfg" "${codexSettings}" <<'PY'
    from collections.abc import MutableMapping
    import json
    import os
    import sys
    import tomlkit

    cfg_path, settings_path = sys.argv[1], sys.argv[2]

    if os.path.exists(cfg_path):
        with open(cfg_path, "r", encoding="utf-8") as f:
            doc = tomlkit.parse(f.read())
    else:
        doc = tomlkit.document()

    with open(settings_path, "r", encoding="utf-8") as f:
        desired = json.load(f)

    def deep_merge(dst, src):
        for k, v in src.items():
            if isinstance(v, dict) and isinstance(dst.get(k), MutableMapping):
                deep_merge(dst[k], v)
            else:
                dst[k] = v

    deep_merge(doc, desired)

    tmp_path = cfg_path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write(tomlkit.dumps(doc))
    os.chmod(tmp_path, 0o644)
    os.replace(tmp_path, cfg_path)
    PY
  '';
in
{
  programs.codex = {
    enable = true;
    package = codexWrapped;
  };

  # Codex writes runtime state (e.g. trusted projects) into ~/.codex/config.toml,
  # so merge our declarative settings into a writable file instead of symlinking it.
  home.activation.codexConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${mergeCodexConfig}
  '';
}
