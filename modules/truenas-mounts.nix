{ config, lib, pkgs, ... }:

let
  userGroup = config.users.users.zeptic.group;
  truenasSmbOpts = [
    "credentials=/etc/samba/credentials/truenas"
    "uid=zeptic"
    "gid=${userGroup}"
    "iocharset=utf8"
    "rw"
    "noauto"
    "nofail"
    "_netdev"
    "x-systemd.automount"
    "x-systemd.mount-timeout=5s"
    "x-systemd.idle-timeout=300"
  ];
in
{
  # CIFS mount helper & WebDAV (davfs2) support
  environment.systemPackages = with pkgs; [ cifs-utils ];
  services.davfs2.enable = true;

  # Allow manual user mounts in addition to systemd automount
  users.users.zeptic.extraGroups = [ "davfs2" ];

  # TrueNAS SMB Shares (On-demand automount, boot-safe)
  fileSystems."/mnt/TRUENAS/media" = {
    device = "//192.168.0.54/media";
    fsType = "cifs";
    options = truenasSmbOpts;
  };

  fileSystems."/mnt/TRUENAS/main" = {
    device = "//192.168.0.54/ZEPTD2";
    fsType = "cifs";
    options = truenasSmbOpts;
  };

  # TrueNAS Nextcloud WebDAV Vault (On-demand automount, boot-safe)
  fileSystems."/home/zeptic/vault" = {
    device = "http://192.168.0.54:30027/remote.php/dav/files/zeptic/vault";
    fsType = "davfs";
    options = [
      "rw"
      "user"
      "noauto"
      "nofail"
      "_netdev"
      "x-systemd.automount"
      "x-systemd.mount-timeout=5s"
      "x-systemd.idle-timeout=300"
      "uid=zeptic"
      "gid=${userGroup}"
    ];
  };
}
