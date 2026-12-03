{ config, lib, pkgs, ... }:

{
  fileSystems."/mnt/arch" = {
    device = "/dev/disk/by-uuid/8b93aa0a-7243-4630-a8c1-29d1c3cff067";
    fsType = "ext4";
    options = [
      "rw"
      "noatime"
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=5s"
    ];
  };
}
