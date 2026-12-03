# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
{
  config,
  lib,
  ...
}: let
  cfg = config.nixfigs.corebootPayload;
in
  with lib; {
    options.nixfigs.corebootPayload = {
      payload = mkOption {
        type = types.enum ["edk2" "u-boot" "libreboot-legacy"];
        default = "edk2";
        description = ''
          Which coreboot payload is currently flashed to this host's SPI
          flash chip, so Limine is installed for the boot mode that
          payload actually provides. Keep this in sync with whatever was
          last flashed with flashrom/coreboot-utils.

          - edk2: coreboot + EDK II (TianoCore) payload. Full UEFI
            firmware.
          - u-boot: coreboot + U-Boot payload. Provides a UEFI
            environment (U-Boot's EFI_LOADER) sufficient to chainload
            Limine in EFI mode.
          - libreboot-legacy: classic Libreboot build using
            GRUB-as-payload. Legacy BIOS boot only, no UEFI services.

          None of these payloads support Secure Boot, so it is disabled
          unconditionally regardless of which one is selected.
        '';
      };
    };

    config = mkMerge [
      {
        boot.loader.limine.secureBoot.enable = false;
      }

      (mkIf (cfg.payload == "edk2" || cfg.payload == "u-boot") {
        boot.loader.limine.efiSupport = true;
        boot.loader.limine.biosSupport = false;
      })

      (mkIf (cfg.payload == "libreboot-legacy") {
        boot.loader.limine.efiSupport = false;
        boot.loader.limine.biosSupport = true;
        # Replace with the real `/dev/disk/by-id/...` path before relying
        # on this mode -- "nodev" is a safe no-op default that skips the
        # actual BIOS boot sector install.
        boot.loader.limine.biosDevice = "nodev";
      })
    ];
  }
