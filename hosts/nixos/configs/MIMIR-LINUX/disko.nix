# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for MIMIR-LINUX's disk layout. Not wired into
# `imports`; run manually on blank disks before install with:
#   nix run .#MIMIR-LINUX-disko -- format,mount
# It refuses to touch any disk that already has partitions or data.
#
# Replace the `REPLACE_ME_*` by-id path below with the real
# `/dev/disk/by-id/...` identifier (`ls -l /dev/disk/by-id/`) before running.
#
# `disks.nix` and `default.nix` still describe the old XFS /home on HOMECRYPT;
# switch them to `zdata` when this layout is applied.
#
# This host (a Lenovo ThinkPad X220T) runs a coreboot+EDK II (TianoCore)
# payload, giving it a UEFI environment -- unlike the original Libreboot
# revision of this config, it now boots the same way every other host in
# this repo does: Limine in EFI mode against a standard ESP (see
# modules/nixos/coreboot-payload.nix).
let
  layout = import ../../disko;
in {
  disko.devices = {
    disk = {
      # 500GB mSATA.
      msata = layout.blankDisk "/dev/disk/by-id/ata-KINGSTON_SUV500MS480G_50026B77831DB095" {
        esp = layout.esp "2G" "ESP";
        luks = layout.luksPool "100%" "OS_CRYPTO" "ztank";
      };

      # 2.5" SATA SSD.
      data_sata = layout.dataDisk "/dev/disk/by-id/REPLACE_ME_SATA_DATA_SSD";
    };

    zpool = {
      ztank = layout.ztank "crypt/nixos/linux" {
        "crypt/shared" = layout.parent;
        "crypt/shared/nixos-config" = layout.dataset "/etc/nixos";
      };
      zdata = layout.zdata {};
    };
  };
}
