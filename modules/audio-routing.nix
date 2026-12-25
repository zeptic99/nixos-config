{ pkgs, ... }:

let
  # Realtek ALC4080 on MSI MPG B650 EDGE WIFI
  alc4080UsbId = "0db0:422d";
  alc4080Card = "alsa_card.usb-Generic_USB_Audio-00";
  alc4080MainsTarget = "alsa_output.usb-Generic_USB_Audio-00.pro-output-0";
  alc4080SubTarget = "alsa_output.usb-Generic_USB_Audio-00.pro-output-1";

  # 2.1 Crossover parameters (4th-order Linkwitz-Riley = two cascaded Q=0.70710678 biquads)
  crossoverHz = 100.0;
  subsonicHz = 28.0;
  lr4StageQ = 0.70710678;
  # Sub level trim (0.5 = unity mono sum of L+R; adjust e.g. 0.7 for +3 dB or 0.35 for -3 dB)
  subChannelGain = 0.5;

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

  # 1. Virtual routing graph:
  #    Desktop Apps (Stereo) -> 2.1 Crossover Input
  #      -> Mains HPF (100 Hz LR4)       -> ALC4080 pro-output-0 (AUX0/AUX1)
  #      -> Sub Bandpass (28-100 Hz LR4) -> ALC4080 pro-output-1 (AUX0/AUX1)
  services.pipewire.extraConfig.pipewire."99-desktop-virtual-sink" = {
    "context.objects" = [
      {
        factory = "adapter";
        args = {
          "factory.name" = "support.null-audio-sink";
          "node.name" = "crossover_bus";
          "node.description" = "2.1 Crossover Input";
          "media.class" = "Audio/Sink";
          "audio.position" = [ "FL" "FR" ];
          "priority.session" = 100;
          "monitor.channel-volumes" = true;
          "monitor.passthrough" = true;
          "object.linger" = true;
        };
      }
    ];

    "context.modules" = [
      # Default virtual stereo sink for desktop apps (untouched for apps & wpctl volume)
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
            "audio.position" = [ "FL" "FR" ];
            "target.object" = "crossover_bus";
            "stream.dont-remix" = true;
            "node.passive" = true;
            "node.dont-fallback" = true;
            "node.linger" = true;
            "node.dont-reconnect" = false;
          };
        };
      }

      # Mains branch: Stereo 4th-order Linkwitz-Riley HPF @ 100 Hz -> USB Audio Pro AUX0/AUX1
      {
        name = "libpipewire-module-filter-chain";
        args = {
          "node.description" = "2.1 Crossover (Mains HPF 100Hz LR4)";
          "media.name" = "2.1 Crossover (Mains HPF 100Hz LR4)";
          "filter.graph" = {
            nodes = [
              {
                type = "builtin";
                name = "hp_l1";
                label = "bq_highpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "hp_l2";
                label = "bq_highpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "hp_r1";
                label = "bq_highpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "hp_r2";
                label = "bq_highpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
            ];
            links = [
              { output = "hp_l1:Out"; input = "hp_l2:In"; }
              { output = "hp_r1:Out"; input = "hp_r2:In"; }
            ];
            inputs = [ "hp_l1:In" "hp_r1:In" ];
            outputs = [ "hp_l2:Out" "hp_r2:Out" ];
          };
          "capture.props" = {
            "node.name" = "capture.crossover_mains_hpf";
            "audio.position" = [ "FL" "FR" ];
            "target.object" = "crossover_bus";
            "stream.capture.sink" = true;
            "stream.dont-remix" = true;
            "node.passive" = "follow";
            "node.dont-fallback" = true;
            "node.linger" = true;
            "node.dont-reconnect" = false;
          };
          "playback.props" = {
            "node.name" = "playback.crossover_mains_hpf";
            "audio.position" = [ "AUX0" "AUX1" ];
            "target.object" = alc4080MainsTarget;
            "stream.dont-remix" = true;
            "node.passive" = true;
            "node.dont-fallback" = true;
            "node.linger" = true;
            "node.dont-reconnect" = false;
          };
        };
      }

      # Sub branch: Mono sum -> 28 Hz LR4 Subsonic HPF -> 100 Hz LR4 LPF -> USB Audio Pro 1 AUX0/AUX1
      {
        name = "libpipewire-module-filter-chain";
        args = {
          "node.description" = "2.1 Crossover (Sub 28-100Hz LR4)";
          "media.name" = "2.1 Crossover (Sub 28-100Hz LR4)";
          "filter.graph" = {
            nodes = [
              {
                type = "builtin";
                name = "sub_sum";
                label = "mixer";
                control = { "Gain 1" = subChannelGain; "Gain 2" = subChannelGain; };
              }
              {
                type = "builtin";
                name = "sub_hp1";
                label = "bq_highpass";
                control = { "Freq" = subsonicHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "sub_hp2";
                label = "bq_highpass";
                control = { "Freq" = subsonicHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "sub_lp1";
                label = "bq_lowpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "sub_lp2";
                label = "bq_lowpass";
                control = { "Freq" = crossoverHz; "Q" = lr4StageQ; };
              }
              {
                type = "builtin";
                name = "sub_out_l";
                label = "copy";
              }
              {
                type = "builtin";
                name = "sub_out_r";
                label = "copy";
              }
            ];
            links = [
              { output = "sub_sum:Out"; input = "sub_hp1:In"; }
              { output = "sub_hp1:Out"; input = "sub_hp2:In"; }
              { output = "sub_hp2:Out"; input = "sub_lp1:In"; }
              { output = "sub_lp1:Out"; input = "sub_lp2:In"; }
              { output = "sub_lp2:Out"; input = "sub_out_l:In"; }
              { output = "sub_lp2:Out"; input = "sub_out_r:In"; }
            ];
            inputs = [ "sub_sum:In 1" "sub_sum:In 2" ];
            outputs = [ "sub_out_l:Out" "sub_out_r:Out" ];
          };
          "capture.props" = {
            "node.name" = "capture.crossover_sub_bandpass";
            "audio.position" = [ "FL" "FR" ];
            "target.object" = "crossover_bus";
            "stream.capture.sink" = true;
            "stream.dont-remix" = true;
            "node.passive" = "follow";
            "node.dont-fallback" = true;
            "node.linger" = true;
            "node.dont-reconnect" = false;
          };
          "playback.props" = {
            "node.name" = "playback.crossover_sub_bandpass";
            "audio.position" = [ "AUX0" "AUX1" ];
            "target.object" = alc4080SubTarget;
            "stream.dont-remix" = true;
            "node.passive" = true;
            "node.dont-fallback" = true;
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
