# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
{pkgs, ...}: {
  # Minisforum MS-S1 MAX: AMD Ryzen AI Max+ 395 "Strix Halo", Radeon 8060S
  # iGPU (gfx1151). BIOS UMA carve-out reserves 48GB of unified RAM as VRAM.
  networking.hostName = "rvmhyp-02";

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      rocmPackages.clr
      rocmPackages.clr.icd
    ];
  };

  hardware.amdgpu.initrd.enable = true;

  networking.firewall = {
    allowedTCPPorts = [11434];
    # Only Ollama daemons elsewhere use this, for model pulls.
    interfaces.tailscale0.allowedTCPPorts = [8888];
  };

  services.tinyproxy = {
    enable = true;
    settings = {
      Listen = "0.0.0.0";
      Port = 8888;
      Allow = ["127.0.0.1" "100.64.0.0/10"];
    };
  };

  services.ollama = {
    enable = true;
    package = pkgs.unstable.ollama-rocm;
    # gfx1151 has no official ROCm gfx target yet; override to the nearest
    # supported RDNA3.5 ISA so the runtime doesn't refuse to load the GPU.
    rocmOverrideGfx = "11.5.1";
    host = "0.0.0.0";
    port = 11434;
    environmentVariables = {
      OLLAMA_CONTEXT_LENGTH = "32768";
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
      # Leave the rest of the 48GB carve-out to Frigate and transcoding.
      OLLAMA_MAX_LOADED_MODELS = "1";
    };
    syncModels = true;
    loadModels = [
      "deepseek-r1:32b"
      "devstral:24b"
      "gemma4:e4b"
      "gpt-oss:20b"
      "nomic-embed-text"
      "qwen2.5-coder:14b"
      "qwen2.5-coder:7b"
      "qwen3-coder:30b"
      "qwen3:30b"
      "rafw007/gemma4-e4b-claude-coder:latest"
      "tev1:0.8b"
      "tev1:4b"
    ];
  };
}
