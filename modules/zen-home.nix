{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    inputs.zen-browser.homeModules.beta
  ];

  home.sessionVariables.MOZ_LEGACY_PROFILES = "1";

  programs.zen-browser = {
    enable = true;
    setAsDefaultBrowser = true;

    # Enterprise policies (managed declaratively without overwriting your migrated profile)
    policies = {
      DisableAppUpdate = true;
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DontCheckDefaultBrowser = true;
      # Optional: force-install extensions declaratively by Mozilla Add-on ID
      # ExtensionSettings = {
      #   "uBlock0@raymondhill.net" = {
      #     install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
      #     installation_mode = "force_installed";
      #   };
      # };
    };

    # Leave `profiles` commented out during initial migration so your copied Arch
    # profiles.ini, cookies, logins, extensions, spaces, and mods load untouched.
    # Later, you can declare `profiles.<name> = { path = "<your-profile-folder>"; settings = { ... }; };`
  };
}
