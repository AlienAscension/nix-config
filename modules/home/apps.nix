{ pkgs, lib, ... }:

{
  home.packages = with pkgs; [
    chiaki
    chatgpt
    firefox
    gnome-calculator
    signal-desktop
    keepassxc
    libreoffice
    flameshot
    kdePackages.okular
  ] ++ lib.optionals pkgs.stdenv.isx86_64 [
    # Spotify is not packaged for aarch64-linux in this nixpkgs pin.
    # Steam is enabled system-wide via `programs.steam.enable` on x86_64 hosts.
    spotify
  ];

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "application/pdf" = "org.kde.okular.desktop";
      "image/jpeg" = "firefox.desktop";
      "image/png" = "firefox.desktop";
    };
    associations.added = {
      "application/pdf" = [ "org.kde.okular.desktop" ];
      "image/jpeg" = [ "firefox.desktop" ];
      "image/png" = [ "firefox.desktop" ];
    };
  };

  xdg.configFile."flameshot/flameshot.ini".text = ''
    [General]
    useGrimAdapter=true
  '';

  # GeForce NOW is not in nixpkgs, only in NVIDIA's flatpak repo. Flathub is
  # required for the org.freedesktop.Platform 24.08 runtime it depends on.
  # Driven by a timer so the ~1 GB first download never blocks `nh os switch`
  # (sd-switch waits for units it starts); it retries at the next login.
  systemd.user.services.geforcenow = lib.mkIf pkgs.stdenv.isx86_64 {
    Unit.Description = "Install the GeForce NOW flatpak";
    Service = {
      Type = "oneshot";
      ExecStart = [
        "${pkgs.flatpak}/bin/flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo"
        "${pkgs.flatpak}/bin/flatpak remote-add --user --if-not-exists GeForceNOW https://international.download.nvidia.com/GFNLinux/flatpak/geforcenow.flatpakrepo"
        "${pkgs.flatpak}/bin/flatpak install --user --noninteractive --assumeyes GeForceNOW com.nvidia.geforcenow/x86_64/master"
      ];
    };
  };

  systemd.user.timers.geforcenow = lib.mkIf pkgs.stdenv.isx86_64 {
    Unit.Description = "Periodically ensure the GeForce NOW flatpak is installed";
    Timer.OnStartupSec = "1min";
    Install.WantedBy = [ "timers.target" ];
  };
}
