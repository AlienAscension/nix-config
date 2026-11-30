{ pkgs, inputs, ... }:

{
  # Platform-specific darwin system settings.
  # Start minimal; Dock/keyboard/trackpad/Mission Control defaults can grow here
  # in follow-up iterations.

  nixpkgs.config.allowUnfree = true;

  # opencode is a Bun-compiled binary (bin/.opencode-wrapped) whose linker
  # signature is invalid on aarch64-darwin under macOS 27. The kernel validates
  # code-signature page hashes on first touch and SIGKILLs the process ("Code
  # Signature Invalid", cs_invalid_page) at the __LINKEDIT page.
  #
  # We cannot fix this with `overrideAttrs { postFixup = codesign ...; }`: that
  # forces a source rebuild, and the upstream build runs a smoke test on the
  # freshly built (still-invalid) binary, so the build fails before postFixup.
  # Instead, repack the substitutable build output: copy the real binary out of
  # it, re-sign the copy, and regenerate the wrapper so it points at the copy.
  # Ad-hoc signing is sufficient; no entitlements/hardened runtime are needed.
  nixpkgs.overlays = [
    (final: prev: {
      opencode = prev.runCommand "opencode-${prev.opencode.version}-signed" {
        nativeBuildInputs = [ prev.makeBinaryWrapper ];
        passthru = prev.opencode.passthru or { };
        meta = prev.opencode.meta or { };
      } ''
        mkdir -p $out/bin
        cp -R ${prev.opencode}/share $out/share

        cp ${prev.opencode}/bin/.opencode-wrapped $out/bin/.opencode-wrapped
        chmod u+w $out/bin/.opencode-wrapped
        /usr/bin/codesign --force --sign - $out/bin/.opencode-wrapped

        makeWrapper $out/bin/.opencode-wrapped $out/bin/opencode \
          --inherit-argv0 \
          --prefix PATH : ${prev.lib.makeBinPath (
            [ prev.ripgrep ]
            ++ prev.lib.optionals prev.stdenv.hostPlatform.isDarwin [ prev.sysctl ]
          )}
      '';

      # Claude Code — cherry-picked from nixpkgs-unstable instead of the pinned
      # nixos-26.05 channel. Anthropic ships new CLI versions frequently (new
      # model support, bugfixes), and the stable channel lags too far behind to
      # be usable day-to-day. See flake.nix for why nixpkgs-unstable exists.
      #
      # Re-imported (not `.legacyPackages`) because that attribute is a
      # separate nixpkgs instantiation with its own default config — the
      # `nixpkgs.config.allowUnfree = true;` set below only applies to the
      # main `pkgs`, so claude-code's unfree license would otherwise still be
      # rejected.
      claude-code = (import inputs.nixpkgs-unstable {
        system = prev.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      }).claude-code;
    })
  ];

  # Keep the native menu bar visible.
  system.defaults.NSGlobalDomain._HIHideMenuBar = false;

  system.defaults.WindowManager = {
    EnableTilingByEdgeDrag = false;
    EnableTopTilingByEdgeDrag = false;
    EnableTilingOptionAccelerator = false;
  };
  system.defaults.spaces.spans-displays = true;
  system.defaults.dock.expose-group-apps = true;
  system.defaults.dock.mru-spaces = false;
  system.defaults.NSGlobalDomain.NSAutomaticWindowAnimationsEnabled = false;

  # Keyboard
  # Caps Lock is handled by Karabiner instead (tap = Escape, hold = AeroSpace
  # Hyper); the system-level HID remap would fight it, so leave it off.
  system.keyboard.enableKeyMapping = true;
  system.keyboard.remapCapsLockToEscape = false;

  # Base system packages that modules/system/default.nix installs but the
  # darwin build never imports: lib/mkdarwin.nix assembles the system from
  # machines/<name>/configuration.nix plus the agenix/home-manager/nix-homebrew
  # darwin modules, so anything added to the NixOS system module is silently
  # NixOS-only. Keep this list in sync when adding base packages there. It is
  # not copied wholesale: btrfs-progs has no darwin package at all, and
  # smartmontools/usbutils/pciutils are not duplicated here.
  #
  # sofka is deliberately absent: the flake input compiles from source on darwin
  # (upstream's Cachix cache holds no darwin build), so the macbook takes
  # upstream's prebuilt binary from the Homebrew tap instead — see the homebrew
  # block in machines/macbook/configuration.nix. The Linux machines still use
  # inputs.sofka.
  #
  # witr is likewise deliberately absent: it IS in the pinned nixpkgs, but the
  # nixos-26.05 channel publishes no aarch64-darwin build for it (no Hydra job
  # in the release jobset), so Nix would compile it from source on the Mac. It
  # is in homebrew-core, so the macbook takes it from Homebrew instead — see the
  # homebrew block in machines/macbook/configuration.nix. The Linux machines
  # take it from nixpkgs — see modules/system/default.nix.
  environment.systemPackages = [
    pkgs.nh

    # Claude Code — Anthropic's agentic coding CLI (unfree; allowUnfree is set
    # above). The pinned nixpkgs publishes an aarch64-darwin build, so no
    # Homebrew cask is needed.
    pkgs.claude-code

    # GitLab CLI (glab).
    pkgs.glab

    # nono — sandboxes agents like Claude Code/opencode with least-privilege
    # fs/network/credential policies. Taken from the flake input's `prebuilt`
    # output (upstream release binary) rather than `default`, which compiles
    # the Rust crate from source. See flake.nix.
    inputs.nono.packages.${pkgs.stdenv.hostPlatform.system}.prebuilt
  ];
}
