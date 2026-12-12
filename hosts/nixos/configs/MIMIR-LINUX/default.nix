# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
{
  inputs,
  pkgs,
  lib,
  config,
  ...
}: {
  imports = with inputs; [
    ./hardware-configuration.nix
    ../../../../modules/nixos/alarm-clock.nix
    ../../../../modules/nixos/brightness-reset.nix
    ../../../../modules/nixos/coreboot-payload.nix
    nur-xddxdd.nixosModules.nix-cache-attic
    nur-xddxdd.nixosModules.qemu-user-static-binfmt
    nur-xddxdd.nixosModules.setupOverlay
  ];

  nixfigs.brightness-reset.enable = true;

  nixfigs.alarm-clock = {
    enable = true;
    # Wakes on schedule, but stays silent: no alarm should go off here.
    wakeOnly = true;
    bedtime.enable = true;
  };

  lantian.qemu-user-static-binfmt.enable = true;

  # Currently flashed coreboot payload on the X220T's SPI chip. Switch
  # this (and reflash with flashrom/coreboot-utils below) to change how
  # Limine is installed -- see modules/nixos/coreboot-payload.nix.
  nixfigs.corebootPayload.payload = "edk2";

  # /home lives on the 2TB 2.5" SSD, LUKS-encrypted, unlocked here rather
  # than in initrd -- the keyfile lives under /persist, which isn't mounted
  # yet at that point. Mirrors the decommissioned NEO-LINUX's `homecrypt`.
  environment.etc."crypttab".text = ''
    homecrypt /dev/disk/by-label/HOMECRYPT /persist/etc/.homecrypt.bin
  '';

  networking = {
    hostName = "MIMIR-LINUX";
    hostId = "9c59cc48";
    usePredictableInterfaceNames = false;
    # The rtw88_8821cu USB dongle drops auth/handshake frames from weaker
    # APs while in power save ("failed to get tx report from firmware",
    # association timeouts), so keep it awake.
    networkmanager.wifi.powersave = lib.mkForce false;
  };
  zramSwap.enable = true;
  zramSwap.algorithm = "zstd";
  boot = {
    # USB display adapters, autoloaded by USB ID: MacroSilicon MS9133
    # and MCT Trigger 6 (e.g. 0711:5601 "T6 USB Station" dual HDMI).
    extraModulePackages = [
      (pkgs.ms9133.override {inherit (config.boot.kernelPackages) kernel kernelModuleMakeFlags;})
      (pkgs.mct-t6.override {inherit (config.boot.kernelPackages) kernel kernelModuleMakeFlags;})
    ];
    binfmt = {
      # Linux targets are covered by lantian.qemu-user-static-binfmt;
      # only the wasm runners need registering here.
      emulatedSystems = [
        "wasm32-wasip1"
        "wasm64-wasip1"
      ];
    };
    # Keep the internal mini-PCIe Atheros AR9285 Wi-Fi card switched off.
    # ath9k only drives PCI(e) Atheros cards; USB dongles use ath9k_htc.
    blacklistedKernelModules = ["ath9k"];
    # Deep LPS on the rtw88 USB dongle loses firmware TX reports.
    extraModprobeConfig = ''
      options rtw88_core disable_lps_deep=y
    '';
    supportedFilesystems = [
      "ntfs"
      "zfs"
    ];
    initrd = {
      supportedFilesystems = [
        "ntfs"
        "zfs"
      ];
      luks.devices = {
        OS_CRYPTO = {
          device = "/dev/disk/by-partlabel/OS_CRYPTO";
          allowDiscards = true;
        };
      };
      systemd.services = {
        rollback = {
          description = "Rollback ZFS datasets to a pristine state";
          wantedBy = ["initrd.target"];
          after = ["zfs-import-ztank.service"];
          before = ["sysroot.mount"];
          path = [config.boot.zfs.package];
          serviceConfig.Type = "oneshot";
          script = ''
            zfs rollback -r ztank/crypt/nixos/linux/local/root@blank || true
          '';
        };
      };
    };
    zfs = {
      extraPools = ["ztank"];
      package = config.boot.kernelPackages.zfs_cachyos or pkgs.zfs;
    };

    kernelParams = let
      # 16 GiB RAM; the HD 3000 has 32 MiB stolen memory (gfx_uma_size), so it's
      # negligible here. Cap ARC at 4 GiB to leave room for the desktop and
      # binfmt builds, with a floor so it doesn't collapse under pressure.
      zfs_arc_max = 4 * 1024 * 1024 * 1024;
      zfs_arc_min = 1 * 1024 * 1024 * 1024;
    in [
      "nohibernate"
      "zfs.zfs_arc_max=${toString zfs_arc_max}"
      "zfs.zfs_arc_min=${toString zfs_arc_min}"
      # The Synaptics touchpad drops PS/2 packets ("lost sync"); by default
      # psmouse resets it after 5 bad packets, which freezes the touchpad
      # and TrackPoint passthrough and makes the cursor jump on reconnect.
      "psmouse.resetafter=0"
      # Drive the touchpad as a plain IntelliMouse: no Synaptics absolute
      # mode, so no lost sync, at the cost of two-finger scroll and tap
      # gestures. The TrackPoint's movement arrives mixed into the same
      # device ("ImPS/2 Generic Wheel Mouse").
      "psmouse.proto=imps"
      # kvm_intel's TDX host-module probe hangs at boot on this
      # hardware/kernel build; this CPU can't support TDX anyway.
      "kvm_intel.tdx=0"
    ];
    kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest;
    kernel.sysctl = {
      "fs.inotify.max_user_watches" = "819200";
      "kernel.printk" = "3 3 3 3";
      # Swap is zram-only; favour it over dropping page cache.
      "vm.swappiness" = lib.mkForce 180;
      # The NMI watchdog keeps a perf counter ticking on every CPU; drop it
      # to let the cores idle deeper.
      "kernel.nmi_watchdog" = 0;
    };

    plymouth = {
      enable = true;
      theme = "Win2K";
      themePackages = with inputs;
      with pkgs; [win2k-plymouth.packages.${pkgs.stdenv.hostPlatform.system}.default];
    };

    loader = {
      limine = {
        enable = true;
        maxGenerations = 3;
        additionalFiles = {
          "efi/shell/shell.efi" = "${pkgs.edk2-uefi-shell}/shell.efi";
          "efi/memtest86/memtest86.efi" = "${pkgs.memtest86-efi}/BOOTX64.efi";
        };
        extraEntries = ''
          /+Utilities
                 //UEFI Shell
                 protocol: efi
                 comment: Access the UEFI shell for troubleshooting and development
                 image_path: boot():/limine/efi/shell/shell.efi
                 //Memtest86
                 protocol: efi
                 comment: Diagnose system memory issues and stress-test RAM modules
                 image_path: boot():/limine/efi/memtest86/memtest86.efi
        '';
      };
      efi = {
        canTouchEfiVariables = true;
        efiSysMountPoint = "/boot/efi";
      };
      generationsDir.copyKernels = true;
      timeout = 6;
    };
  };

  systemd.shutdownRamfs = {
    storePaths = ["${config.boot.zfs.package}/bin/zfs"];
    contents."/etc/systemd/system-shutdown/zfs-rollback" = {
      source = pkgs.writeShellScript "zfs-rollback-shutdown" ''
        #!/bin/sh
        ${config.boot.zfs.package}/bin/zfs rollback -r ztank/crypt/nixos/linux/local/root@blank || true
      '';
    };
  };

  powerManagement.enable = true;

  # Tooling for reflashing/updating Libreboot on the X220T's SPI flash chip.
  environment.systemPackages = with pkgs; [
    flashrom
    coreboot-utils # cbfstool, ifdtool, nvramtool, intelmetool, cbmem, etc.
    me_cleaner
    # FHS shell for building coreboot (and its edk2 payload) for the X220T:
    # run `coreboot-env`, then `make menuconfig && make` in a coreboot tree.
    # The crossgcc toolchain comes prebuilt from nixpkgs, with Ada for
    # libgfxinit; dev outputs give the host utilities their headers.
    (buildFHSEnv {
      name = "coreboot-env";
      targetPkgs = p:
        with p; [
          coreboot-toolchain.i386
          gcc
          gnumake
          bison
          flex
          m4
          git
          curl
          pkg-config
          ncurses
          zlib
          openssl
          python3
          # edk2 payload
          nasm
          acpica-tools
          libuuid
        ];
      extraOutputsToInstall = ["dev"];
      runScript = "bash";
    })
  ];

  hardware = {
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        intel-vaapi-driver
      ];
    };
    i2c.enable = false;
    sensor.iio.enable = false;
  };

  services = {
    fwupd.enable = true;
    tlp.enable = lib.mkForce false;
    zfs = {
      trim = {
        enable = true;
        interval = "Sun *-*-* 03:00:00";
      };
      autoScrub = {
        enable = true;
        interval = "Sun *-*-* 02:00:00";
      };
      autoSnapshot.enable = true;
    };
    xserver = {
      videoDrivers = ["modesetting" "displaylink"];
    };
    fstrim.enable = false;
    smartd = {
      enable = true;
      autodetect = true;
    };
    power-profiles-daemon.enable = true;
    udev.extraRules = let
      setProfile = profile: "${lib.getExe' pkgs.systemd "busctl"} set-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile s ${profile}";
    in ''
      # PPD doesn't follow the charger itself: drop to power-saver when
      # unplugged and back to balanced on AC. Plug events only, so boot
      # keeps whatever profile PPD restored.
      ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="AC", ATTR{online}=="0", RUN+="${setProfile "power-saver"}"
      ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="AC", ATTR{online}=="1", RUN+="${setProfile "balanced"}"

      # Let idle PCI devices (Wi-Fi, Ethernet, HDA, card reader, USB
      # controllers) runtime-suspend; the kernel leaves them powered on.
      ACTION=="add", SUBSYSTEM=="pci", ATTR{power/control}="auto"
    '';
    thermald.enable = true;
    # Pulled in by nixos-hardware's X220 profile to protect spinning disks;
    # this host is SSD-only.
    hdapsd.enable = false;
    logind = {
      settings.Login = {
        HandleLidSwitchDocked = "ignore";
        HandleLidSwitchExternalPower = "ignore";
        LidSwitchDocked = "ignore";
        LidSwitchExternalPower = "ignore";
        LidSwitchIgnoreInhibited = "no";
      };
    };
  };

  system.stateVersion = "26.11";
}
