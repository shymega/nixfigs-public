# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for MJOLNIR-LINUX's disk layout (desktop). Not wired
# into `imports`; run manually on blank disks before install with:
#   nix run .#MJOLNIR-LINUX-disko -- format,mount
# It refuses to touch any disk that already has partitions or data.
let
  layout = import ../../disko;
in {
  disko.devices = {
    disk = {
      # 2TB NVMe.
      os_nvme = layout.blankDisk "/dev/disk/by-id/nvme-KINGSTON_OM8TAP42048K1-A00_50026B73842AC54D" {
        esp = layout.esp "4G" "ESP";
        boot = {
          size = "4G";
          priority = 2;
          label = "BOOT";
          content = {
            type = "filesystem";
            format = "ext4";
            extraArgs = ["-L" "BOOT"];
            mountpoint = "/boot";
          };
        };
        # Reserved for Bazzite, left unformatted.
        bazzite = {
          size = "400G";
          priority = 3;
          label = "BZTE";
        };
        luks = layout.luksPool "650G" "OS_CRYPTO" "ztank";
      };

      # 4TB NVMe.
      data_nvme = layout.dataDisk "/dev/disk/by-id/nvme-CT4000P310SSD8_253652DDFE76";
    };

    zpool = {
      ztank = layout.ztank "crypt/nixos" {};
      zdata = layout.zdata {
        "crypt/shared/nixos-config" = layout.dataset "/etc/nixos";
        "crypt/shared/homes/atuin" = layout.parent;
        "crypt/shared/homes/atuin/nixos" = layout.parent;
        "crypt/shared/homes/atuin/nixos/linux" = layout.atuinVolume;
      };
    };
  };
}
