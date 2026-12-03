# SPDX-FileCopyrightText: 2023-2026 Dom 'shymega' Rodriguez <shymega@shymega.org.uk>
#
# SPDX-License-Identifier: Apache-2.0
#
# Re-install/repair variant of ./disko.nix that touches ONLY the mSATA
# OS drive -- `home_ssd` (the 2TB SATA SSD holding /home) is stripped out
# entirely before disko ever sees it, so there's no `device` path for it to
# destroy/format/mount, however it's invoked.
#
# Use this instead of disko.nix whenever the 2TB SSD must survive a
# reinstall of the OS drive. Replace REPLACE_ME_MSATA in disko.nix (this
# file imports it, so edit it there) before running:
#   nix run github:nix-community/disko -- --mode disko ./disko-msata-only.nix
let
  full = import ./disko.nix;
in
  full
  // {
    disko.devices =
      full.disko.devices
      // {
        disk = builtins.removeAttrs full.disko.devices.disk ["home_ssd"];
      };
  }
