# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for THIRA-LINUX's disk layout (TP Art X210Ai,
# Core Ultra 9 285H). Not wired into
# `imports`; run manually on blank disks before install with:
#   nix run .#THIRA-LINUX-disko -- format,mount
# It refuses to touch any disk that already has partitions or data.
#
# Replace the `REPLACE_ME_*` by-id paths below with the real
# `/dev/disk/by-id/...` identifiers (`ls -l /dev/disk/by-id/`) before running.
#
# The M.2 2280 NVMe slot holds the OS. `zdata` is striped across the M.2 2242
# slot and the 2.5" SATA bay, so losing either of those loses the whole pool.
#
# `default.nix` only unlocks DATA; add DATA_2242 when this layout is applied.
let
  layout = import ../../disko;
in {
  disko.devices = {
    disk = {
      # M.2 2280 NVMe.
      os_nvme = layout.blankDisk "/dev/disk/by-id/REPLACE_ME_NVME_2280" {
        esp = layout.esp "2G" "ESP";
        luks = layout.luksPool "100%" "OS_CRYPTO" "ztank";
      };

      # 1TB M.2 2242.
      data_2242 = layout.blankDisk "/dev/disk/by-id/REPLACE_ME_2242_1TB" {
        luks = layout.luksPool "100%" "DATA_2242" "zdata";
      };

      # 2TB 2.5" SATA SSD.
      data_sata = layout.dataDisk "/dev/disk/by-id/REPLACE_ME_SATA_SSD_2TB";
    };

    zpool = {
      ztank = layout.ztank "crypt/nixos" {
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
