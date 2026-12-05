# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Declarative reference for MIMIR-LINUX's disk layout. Not wired into
# `imports`; run manually before install with:
#   nix run github:nix-community/disko -- --mode disko ./disko.nix
# or, from the flake root:
#   nix run .#MIMIR-LINUX-disko -- disko
#
# mSATA only -- the 2TB 2.5" SATA SSD that used to hold /home here is
# earmarked for another machine, so this never provisions it. /home needs
# a new home before this is applied for real (see disks.nix).
#
# This host (a Lenovo ThinkPad X220T) runs a coreboot+EDK II (TianoCore)
# payload, giving it a UEFI environment -- unlike the original Libreboot
# revision of this config, it now boots the same way every other host in
# this repo does: Limine in EFI mode against a standard ESP (see
# modules/nixos/coreboot-payload.nix).
{
  disko.devices = {
    disk = {
      # 500GB mSATA -- OS pool `ztank`, same dataset layout as
      # HEIMDALL-LINUX's `ztank`.
      msata = {
        type = "disk";
        device = "/dev/disk/by-id/ata-KINGSTON_SUV500MS480G_50026B77831DB095";
        content = {
          type = "gpt";
          partitions = {
            esp = {
              size = "2G";
              type = "EF00";
              label = "ESP";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot/efi";
                mountOptions = [
                  "fmask=0022"
                  "dmask=0022"
                ];
              };
            };

            # LUKS container for ZFS (NixOS root/nix/gnu/persist/var)
            luks = {
              size = "100%";
              type = "8309";
              label = "OS_CRYPTO";
              content = {
                type = "luks";
                name = "OS_CRYPTO";
                settings.allowDiscards = true;
                content = {
                  type = "zfs";
                  pool = "ztank";
                };
              };
            };
          };
        };
      };
    };

    zpool = {
      # Single-disk OS pool. Dataset layout mirrors HEIMDALL-LINUX's `ztank`
      # exactly.
      ztank = {
        type = "zpool";
        rootFsOptions = {
          acltype = "posixacl";
          canmount = "off";
          compression = "lz4";
          dnodesize = "auto";
          normalization = "formD";
          relatime = "on";
          xattr = "sa";
          mountpoint = "legacy";
          "com.sun:auto-snapshot" = "true";
        };
        datasets = {
          "crypt" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/nixos" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/nixos/linux" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/nixos/linux/local" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/nixos/linux/local/root" = {
            type = "zfs_fs";
            mountpoint = "/";
            options = {
              canmount = "on";
              mountpoint = "legacy";
              "com.sun:auto-snapshot" = "false";
            };
          };
          "crypt/nixos/linux/local/nix-store" = {
            type = "zfs_fs";
            mountpoint = "/nix";
            options = {
              canmount = "on";
              mountpoint = "legacy";
              "com.sun:auto-snapshot" = "false";
            };
          };
          "crypt/nixos/linux/local/guix-store" = {
            type = "zfs_fs";
            mountpoint = "/gnu";
            options = {
              canmount = "on";
              mountpoint = "legacy";
              "com.sun:auto-snapshot" = "false";
            };
          };
          "crypt/nixos/linux/safe" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/nixos/linux/safe/persist" = {
            type = "zfs_fs";
            mountpoint = "/persist";
            options = {
              canmount = "on";
              mountpoint = "legacy";
            };
          };
          "crypt/nixos/linux/safe/var-store" = {
            type = "zfs_fs";
            mountpoint = "/var";
            options = {
              canmount = "on";
              mountpoint = "legacy";
              "com.sun:auto-snapshot" = "false";
            };
          };
          "crypt/shared" = {
            type = "zfs_fs";
            options.canmount = "off";
          };
          "crypt/shared/nixos-config" = {
            type = "zfs_fs";
            mountpoint = "/etc/nixos";
            options = {
              canmount = "on";
              mountpoint = "legacy";
            };
          };
        };
      };
    };
  };
}
