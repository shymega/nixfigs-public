# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Wraps the local Ollama daemon behind nginx on 127.0.0.1:11434 (Ollama's
# default endpoint). Requests go to the local daemon first; if it's down, or
# answers 404 because it doesn't have the model, nginx retries them against
# the remote hosts round-robin. Optionally sends only the daemon's own
# (registry) traffic through an HTTPS proxy.
{
  config,
  lib,
  ...
}: let
  cfg = config.services.ollama-fallback;
  ollama = config.services.ollama;
  local = "${ollama.host}:${toString ollama.port}";
in {
  options.services.ollama-fallback = {
    enable = lib.mkEnableOption "local-first Ollama endpoint with remote fallback";
    remotes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["mjolnir-linux.laperm-anoles.ts.net:11434"];
      description = "Remote Ollama `host:port`s, tried round-robin after the local daemon.";
    };
    httpsProxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://rvmhyp-02.laperm-anoles.ts.net:8888";
      description = "HTTPS proxy for the Ollama daemon's model pulls only.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = local != "127.0.0.1:11434";
        message = "services.ollama-fallback owns 127.0.0.1:11434; move services.ollama to another port or address.";
      }
    ];

    services.ollama.environmentVariables = lib.mkIf (cfg.httpsProxy != null) {
      HTTPS_PROXY = cfg.httpsProxy;
    };

    services.nginx = {
      enable = true;
      upstreams.ollama = {
        servers =
          {${local} = {};}
          // lib.genAttrs cfg.remotes (_: {
            backup = true;
            # Re-resolve via MagicDNS so nginx starts even if a remote is unknown.
            resolve = true;
          });
        extraConfig = ''
          zone ollama 64k;
          resolver 100.100.100.100 valid=60s;
        '';
      };
      virtualHosts.ollama-fallback = {
        listen = [
          {
            addr = "127.0.0.1";
            port = 11434;
          }
        ];
        locations."/" = {
          proxyPass = "http://ollama";
          extraConfig = ''
            proxy_next_upstream error timeout http_404 http_502 http_503 non_idempotent;
            proxy_connect_timeout 3s;
            proxy_read_timeout 900s;
            proxy_buffering off;
            proxy_http_version 1.1;
            # Ollama rejects non-loopback Host headers when bound to loopback.
            proxy_set_header Host $host;
          '';
        };
      };
    };
  };
}
