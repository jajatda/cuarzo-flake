self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.cuarzo;
in
{
  options.programs.cuarzo = {
    enable = lib.mkEnableOption "Cuarzo Desktop Environment (Crystals compositor, shell, and apps)";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.cuarzo;
      defaultText = lib.literalExpression "inputs.cuarzo.packages.\${pkgs.stdenv.hostPlatform.system}.cuarzo";
      description = "The Cuarzo package to install.";
    };

    installFonts = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install recommended fonts for Cuarzo (Inter and Noto Color Emoji).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    environment.pathsToLink = [
      "/lib/qt-6/plugins"
      "/share/wayland-sessions"
      "/share/xdg-desktop-portal"
      "/share/icons"
      "/share/sounds"
    ];

    # Register Cuarzo Wayland session for display managers (GDM, SDDM, greetd, etc.)
    services.displayManager.sessionPackages = [ cfg.package ];

    # Expose Cuarzo systemd user units (cz-firmament, cz-shelf, cz-desk, cz-gazette,
    # cz-launchpad, cz-asset-broker, cz-taskd, xdg-desktop-portal-cz, cuarzo-session.target)
    systemd.packages = [ cfg.package ];

    # Prebuilt Arch binaries contain hardcoded /usr/share and /usr/lib asset/plugin paths
    systemd.tmpfiles.rules = [
      "L+ /usr/share/fonts/cuarzo - - - - ${cfg.package}/share/fonts/cuarzo"
      "L+ /usr/share/Kay/Assets - - - - ${cfg.package}/share/Kay/Assets"
      "L+ /usr/share/Firmament/Assets - - - - ${cfg.package}/share/Firmament/Assets"
      "L+ /usr/lib/cz-asset-broker/icon-plugins - - - - ${cfg.package}/lib/cz-asset-broker/icon-plugins"
      "L+ /usr/lib/cz-taskd/tasks - - - - ${cfg.package}/lib/cz-taskd/tasks"
      "L+ /usr/lib/clap - - - - ${cfg.package}/lib/clap"
    ];

    # PAM service for cz-doorman-lock
    security.pam.services.cz-doorman = { };

    # Portal integration (screen casting, file chooser)
    xdg.portal = {
      enable = lib.mkDefault true;
      extraPortals = [ cfg.package ];
      configPackages = [ cfg.package ];
    };

    # Recommended system services for Wayland, GPU, audio, and privilege handling
    hardware.graphics.enable = lib.mkDefault true;
    security.polkit.enable = lib.mkDefault true;
    services.pipewire.enable = lib.mkDefault true;

    fonts.packages = lib.mkIf cfg.installFonts [
      pkgs.inter
      pkgs.noto-fonts-color-emoji
    ];
  };
}
