# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Building blocks shared by the per-host `disko.nix` layouts.
let
  pool = datasets: {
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
      # Inherited by every dataset. `services.zfs.autoSnapshot` on each host
      # takes the 15-minute/hourly/daily/weekly/monthly snapshots and prunes
      # them (keeping 4/24/7/4/12 respectively).
      "com.sun:auto-snapshot" = "true";
    };
    inherit datasets;
  };
in rec {
  # A disk that disko only ever partitions when it is completely blank.
  #
  # `destroy = false` alone isn't enough: when a partition number is already
  # taken, disko's format step renames and retypes that partition, and then
  # runs luksFormat on it unless it already holds LUKS.
  blankDisk = device: partitions: {
    type = "disk";
    inherit device;
    destroy = false;
    preCreateHook = ''
      if ! [ -b "${device}" ]; then
        echo "${device} does not exist, refusing to continue" >&2
        exit 1
      fi
      # `blkid -p` exits 2 only when it finds no partition table or filesystem.
      blkid_status=0
      blkid -p "${device}" >&2 || blkid_status=$?
      if [ "$blkid_status" -ne 2 ]; then
        echo "${device} is not blank, refusing to touch it" >&2
        exit 1
      fi
      # disko finds partitions by label, so a clash could hit another disk.
      for label in ${toString (map (p: p.label) (builtins.attrValues partitions))}; do
        if [ -e "/dev/disk/by-partlabel/$label" ]; then
          echo "a partition labelled $label already exists, refusing to continue" >&2
          exit 1
        fi
      done
    '';
    content = {
      type = "gpt";
      inherit partitions;
    };
  };

  esp = size: fsLabel: {
    inherit size;
    priority = 1;
    type = "EF00";
    label = "ESP";
    content = {
      type = "filesystem";
      format = "vfat";
      extraArgs = ["-n" fsLabel];
      mountpoint = "/boot/efi";
      mountOptions = [
        "fmask=0022"
        "dmask=0022"
      ];
    };
  };

  # LUKS container for a ZFS pool.
  luksPool = size: label: pool: {
    inherit size label;
    type = "8309";
    content = {
      type = "luks";
      name = label;
      settings.allowDiscards = true;
      extraFormatArgs = ["--label ${label}"];
      content = {
        type = "zfs";
        inherit pool;
      };
    };
  };

  games = size: mountpoint: {
    inherit size;
    type = "8300";
    label = "GAMES";
    content = {
      type = "btrfs";
      extraArgs = ["-L" "GAMES"];
      inherit mountpoint;
      mountOptions = [
        "compress=zstd"
        "noatime"
      ];
    };
  };

  # Data SSD (2TB or 4TB): 1.2TB (1118GiB) for games, the rest for `zdata`.
  dataDisk = device:
    blankDisk device {
      games = games "1118G" "/data/Games";
      luks = luksPool "100%" "DATA" "zdata";
    };

  parent = {
    type = "zfs_fs";
    options.canmount = "off";
  };

  dataset = mountpoint: {
    type = "zfs_fs";
    inherit mountpoint;
    options = {
      canmount = "on";
      mountpoint = "legacy";
    };
  };

  # For data that can be regenerated, where snapshots would only pin space.
  scratch = mountpoint: {
    type = "zfs_fs";
    inherit mountpoint;
    options = {
      canmount = "on";
      mountpoint = "legacy";
      "com.sun:auto-snapshot" = "false";
    };
  };

  atuinVolume = {
    type = "zfs_volume";
    size = "4G";
    content = {
      type = "filesystem";
      format = "ext4";
    };
  };

  # OS pool. `nixos` is the dataset that holds `local` and `safe`.
  ztank = nixos: extraDatasets:
    pool ({
        "crypt" = parent;
        "crypt/nixos" = parent;
        "${nixos}/local" = parent;
        "${nixos}/local/root" = scratch "/";
        "${nixos}/local/nix-store" = scratch "/nix";
        "${nixos}/local/guix-store" = scratch "/gnu";
        "${nixos}/safe" = parent;
        "${nixos}/safe/persist" = dataset "/persist";
        "${nixos}/safe/var-store" = scratch "/var";
      }
      // {${nixos} = parent;}
      // extraDatasets);

  # Data pool.
  zdata = extraDatasets:
    pool ({
        "crypt" = parent;
        "crypt/shared" = parent;
        "crypt/shared/ai" = dataset "/data/AI";
        "crypt/shared/dev" = dataset "/data/Development";
        "crypt/shared/documents" = dataset "/data/Documents";
        "crypt/shared/email" = dataset "/data/Email";
        "crypt/shared/media" = dataset "/data/Media";
        "crypt/shared/virtual" = dataset "/data/VMs";
        "crypt/shared/homes" = parent;
        "crypt/shared/homes/nixos" = dataset "/home";
        "crypt/shared/build" = parent;
        "crypt/shared/build/buildbox" = scratch "/data/Build/BuildBox";
        "crypt/shared/build/buildroot" = scratch "/data/Build/Buildroot";
        "crypt/shared/build/buildstream" = scratch "/data/Build/BuildStream";
        "crypt/shared/build/nix" = scratch "/data/Build/Nix";
        "crypt/shared/build/yocto" = scratch "/data/Build/Yocto";
      }
      // extraDatasets);
}
