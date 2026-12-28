# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for KRATOS's disk layout: a Bazzite and Windows 11
# dual-boot, so there is no NixOS configuration alongside this file.
#
# Run manually on a blank disk with:
#   nix run .#KRATOS-BAZZITE-disko -- format
# It refuses to touch a disk that already has partitions or data. Then install
# Windows 11 to TOBEWIN, followed by Bazzite to BAZZITE_BOOT and BAZZITE using
# manual partitioning.
#
# Replace the `REPLACE_ME_*` by-id path below with the real
# `/dev/disk/by-id/...` identifier (`ls -l /dev/disk/by-id/`) before running.
let
  layout = import ../../disko;
in {
  disko.devices.disk.nvme = layout.blankDisk "/dev/disk/by-id/REPLACE_ME_NVME" {
    esp = layout.esp "2G" "ESP";
    # Microsoft Reserved, which Windows expects on GPT disks.
    msr = {
      size = "16M";
      priority = 2;
      type = "0C01";
      label = "MSR";
    };
    # The OS partitions are only reserved; each installer formats its own.
    windows = {
      size = "512G";
      priority = 3;
      type = "0700";
      label = "TOBEWIN";
    };
    bazzite_boot = {
      size = "2G";
      priority = 4;
      label = "BAZZITE_BOOT";
    };
    bazzite = {
      size = "256G";
      priority = 5;
      label = "BAZZITE";
    };
    games = layout.games "100%" "/var/mnt/Games";
  };
}
