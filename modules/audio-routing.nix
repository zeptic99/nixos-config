{ pkgs, ... }:

let
  # Realtek ALC4080 on MSI MPG B650 EDGE WIFI
  alc4080UsbId = "0db0:422d";
  alc4080Card = "alsa_card.usb-Generic_USB_Audio-00";
  alc4080Target = "alsa_output.usb-Generic_USB_Audio-00.pro-output-0";

  alc4080Unmute = pkgs.writeShellApplication {
    name = "alc4080-unmute";
    runtimeInputs = with pkgs; [ alsa-utils coreutils gnused ];
    text = ''
      # Allow WirePlumber / USB resume to finish initializing the card
      sleep 1

      card=""
      for d in /proc/asound/card*; do
        if [ -f "$d/usbid" ] && [ "$(tr '[:upper:]' '[:lower:]' < "$d/usbid")" = "${alc4080UsbId}" ]; then
          card="$(cat "$d/id")"
          break
        fi
      done
      [ -n "$card" ] || exit 0

      while IFS= read -r line; do
        numid="$(sed -n 's/^numid=\([0-9]\+\),.*/\1/p' <<< "$line")"
        [ -n "$numid" ] || continue
        case "$line" in
          *"Playback Switch"*)
            amixer -c "$card" -q cset "numid=$numid" on || true
            ;;
          *"Playback Volume"*)
            amixer -c "$card" -q cset "numid=$numid" 100% || true
            ;;
        esac
      done < <(amixer -c "$card" controls)
    '';
  };
in
{
  environment.systemPackages = with pkgs; [
    alsa-utils
    alc4080Unmute
  ];

  # 1. Virtual stereo sink for desktop apps -> ALC4080 rear stereo (AUX0/AUX1)
  #    Leaves AUX2-AUX7 untouched for future multichannel routing.
  services.pipewire.extraConfig.pipewire."99-desktop-virtual-sink" = {
    "context.modules" = [
      {
        name = "libpipewire-module-loopback";
        args = {
          "node.description" = "Desktop Apps (Stereo)";
          "capture.props" = {
            "node.name" = "desktop_apps_sink";
            "media.class" = "Audio/Sink";
            "audio.position" = [ "FL" "FR" ];
            "priority.session" = 1500;
            "state.restore-props" = true;
          };
          "playback.props" = {
            "node.name" = "playback.desktop_apps_sink";
            "audio.position" = [ "AUX0" "AUX1" ];
            "target.object" = alc4080Target;
            "stream.dont-remix" = true;
            "node.passive" = true;
            "node.dont-fallback" = true;
            # Keep loopback alive on cold boot / USB reset until pro-output-0 appears
            "node.linger" = true;
            "node.dont-reconnect" = false;
          };
        };
      }
    ];
  };

  # 2. Disable ALSA UCM on the ALC4080 (stops UCM DisableSequence from muting the DAC)
  #    and pin it permanently to Pro Audio.
  services.pipewire.wireplumber.extraConfig."51-alc4080-pro-audio" = {
    "monitor.alsa.rules" = [
      {
        matches = [
          { "device.name" = alc4080Card; }
        ];
        actions = {
          update-props = {
            "api.alsa.use-ucm" = false;
            "device.profile" = "pro-audio";
          };
        };
      }
    ];
  };

  # 3. Auto-unmute ALC4080 hardware ALSA mixers after WirePlumber starts and on sleep/resume
  systemd.user.services.alc4080-unmute = {
    description = "Unmute Realtek ALC4080 ALSA hardware mixers for Pro Audio";
    after = [ "pipewire.service" "wireplumber.service" ];
    wantedBy = [ "default.target" "wireplumber.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${alc4080Unmute}/bin/alc4080-unmute";
    };
  };

  systemd.services.alc4080-unmute-resume = {
    description = "Unmute Realtek ALC4080 ALSA hardware mixers after boot/resume";
    after = [ "sound.target" "post-resume.target" ];
    wantedBy = [ "multi-user.target" "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${alc4080Unmute}/bin/alc4080-unmute";
    };
  };
}
