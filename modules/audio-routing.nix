{ ... }:

let
  # Realtek ALC4080 rear 7.1 Pro Audio node (AUX0/AUX1 = Rear Green Stereo Line-Out)
  alc4080Target = "alsa_output.usb-Generic_USB_Audio-00.pro-output-0";
  alc4080Card = "alsa_card.usb-Generic_USB_Audio-00";
in
{
  # 1. Virtual stereo sink for desktop apps -> ALC4080 rear stereo (AUX0/AUX1)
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
            # Higher than ALSA sinks (600-1000) so WirePlumber prefers it,
            # but <= 1500 so its monitor port never hijacks your default mic.
            "priority.session" = 1500;
          };
          "playback.props" = {
            "node.name" = "playback.desktop_apps_sink";
            "audio.position" = [ "AUX0" "AUX1" ];
            "target.object" = alc4080Target;
            "stream.dont-remix" = true;
            "node.passive" = true;
            "node.dont-fallback" = true;
          };
        };
      }
    ];
  };

  # 2. Keep the ALC4080 pinned to Pro Audio across reboots
  services.pipewire.wireplumber.extraConfig."51-alc4080-pro-audio" = {
    "monitor.alsa.rules" = [
      {
        matches = [
          { "device.name" = alc4080Card; }
        ];
        actions = {
          update-props = {
            "device.profile" = "pro-audio";
          };
        };
      }
    ];
  };
}
