{ config, lib, pkgs, ... }:

let
  waitForMsiRgb = pkgs.writeShellApplication {
    name = "openrgb-wait-msi-hid";
    runtimeInputs = with pkgs; [ coreutils gnugrep ];
    text = ''
      # Wait up to 15s for MSI MPG B650 EDGE WIFI Mystic Light (1462:7E10) hidraw to enumerate
      for ((i = 0; i < 60; i++)); do
        for uevent in /sys/class/hidraw/hidraw*/device/uevent; do
          [ -r "$uevent" ] || continue
          if grep -qi 'HID_ID=0003:00001462:00007E10' "$uevent"; then
            sleep 0.5
            exit 0
          fi
        done
        sleep 0.25
      done
      echo "openrgb-wait-msi-hid: 1462:7E10 not found after 15s; starting OpenRGB anyway" >&2
      exit 0
    '';
  };
in
{
  services.hardware.openrgb = {
    enable = true;
    motherboard = "amd";
    package = pkgs.openrgb-with-all-plugins or pkgs.openrgb;
  };

  systemd.services.openrgb = {
    serviceConfig.ExecStartPre = [
      "${waitForMsiRgb}/bin/openrgb-wait-msi-hid"
    ];
  };

  # MSI's USB HID MCU can reset on S3/S0ix sleep; re-init the SDK server on wake
  systemd.services.openrgb-resume = {
    description = "Restart OpenRGB SDK Server after suspend/resume";
    after = [ "post-resume.target" ];
    wantedBy = [ "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.systemd}/bin/systemctl try-restart openrgb.service";
    };
  };

  environment.systemPackages = with pkgs; [
    i2c-tools
    usbutils
  ];
}
