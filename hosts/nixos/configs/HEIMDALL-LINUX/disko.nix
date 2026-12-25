# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for HEIMDALL-LINUX's disk layout (GPD Duo). Not wired
# into `imports`; run manually on blank disks before install with:
#   nix run .#HEIMDALL-LINUX-disko -- format,mount
# It refuses to touch any disk that already has partitions or data.
#
# Replace the `REPLACE_ME_*` by-id paths below with the real
# `/dev/disk/by-id/...` identifiers (`ls -l /dev/disk/by-id/`) before running.
let
  layout = import ../../disko;
in {
  disko.devices = {
    disk = {
      os = layout.blankDisk "/dev/disk/by-id/REPLACE_ME_OS_SSD" {
        esp = layout.esp "2G" "ESP";
        luks = layout.luksPool "100%" "OS_CRYPTO" "ztank";
      };
      data = layout.dataDisk "/dev/disk/by-id/REPLACE_ME_DATA_SSD";
    };

    zpool = {
      ztank = layout.ztank "crypt/nixos/linux" {
        "crypt/shared" = layout.parent;
        "crypt/shared/nixos-config" = layout.dataset "/etc/nixos";
      };
      zdata = layout.zdata {
        "crypt/shared/homes/atuin" = layout.parent;
        "crypt/shared/homes/atuin/nixos" = layout.parent;
        "crypt/shared/homes/atuin/nixos/linux" = layout.atuinVolume;
      };
    };
  };
}
