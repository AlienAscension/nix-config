{ pkgs, lib, ... }:

{
  # p10k prompt config — regenerate with `p10k configure` and copy the
  # result here (the wizard writes to a temp dir when ~/.p10k.zsh is
  # HM-managed). Shared across all users/devices.
  home.file.".p10k.zsh".source = ./p10k.zsh;

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "helm"
        "kubectl"
        "fluxcd"
      ];
      custom = "${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k";
      theme = "powerlevel10k";
    };

    shellAliases = {
      # Git
      gad = "git add .";
      gcm = "git commit -m";
      gp = "git push";
      gs = "git status";
      gsw = "git switch";
      gswc = "git switch -c";
      glg = "git log --graph --abbrev-commit --decorate --format=format:'%C(#c4a7e7)%h%C(reset) - %C(#9ccfd8)%aD%C(reset) %C(#908caa)(%ar)%C(reset)%C(#f6c177)%d%C(reset)%n'\\'' %C(#e0def4)%s%C(reset) %C(#6e6a86)- %an%C(reset)' --all";

      # Kubernetes
      k = "kubectl";
      ctx = "kubie ctx";
      kk = "kubectl klock";

      # Flux
      frs = "flux reconcile source git flux-system";
      fgk = "flux get kustomizations -A";
      fgh = "flux get hr -A";

      # Directory navigation
      cdk8 = "cd ~/git/k8s-homelab/";
      cdocs = "cd ~/git/docs-homelab/";
      cdnc = "cd ~/git/nix-config/";

      # lsd
      l = "lsd -1";
      la = "lsd -1a";
      ls = "lsd";

      # Editor
      v = "nvim";
      zshrc = "nvim ~/.zshrc";
    };

    initContent = lib.mkMerge [
      (lib.mkBefore ''
        # Invalidate zcompdumps when the set of zsh completion files changes.
        # compinit reuses its dump whenever only the *number* of completion
        # files matches, so a 1-for-1 package swap (passage -> pass) silently
        # keeps the stale dump and the new package's completions never load.
        _zcomp_stamp="$HOME/.cache/zsh/.completions-fingerprint"
        mkdir -p "$_zcomp_stamp:h"
        _zcomp_fp="$({ for p in ''${(z)NIX_PROFILES}; do ls -1 "$p/share/zsh/site-functions" 2>/dev/null; done; } | sort | cksum | cut -d' ' -f1,2)"
        if [[ ! -f "$_zcomp_stamp" || "$(<$_zcomp_stamp)" != "$_zcomp_fp" ]]; then
          rm -f "$HOME"/.zcompdump*(N) "$HOME"/.cache/oh-my-zsh/completions/.zcompdump*(N)
        fi
        print -r -- "$_zcomp_fp" >| "$_zcomp_stamp"
        unset _zcomp_stamp _zcomp_fp

        # Load the p10k config early (needed for instant prompt). The
        # oh-my-zsh theme alone does not source it, which otherwise makes
        # p10k fall back to defaults and launch the configure wizard in
        # subshells (e.g. kubie ctx).
        [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
      '')

      ''
        # pass
        export PASSWORD_STORE_DIR="$HOME/git/personal/pass"

        # kubecolor: wrap kubectl with colored output
        alias kubectl=kubecolor
        compdef kubecolor=kubectl

        # krew
        export PATH="''${KREW_ROOT:-$HOME/.krew}/bin:$PATH"

        # Go
        export PATH="$HOME/.local/go/bin:$HOME/go/bin:$PATH"
      ''
    ];
  };

  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.git = {
    enable = true;
    includes = [
      { path = "~/.config/git/config.local"; }
    ];
  };

  programs.tealdeer.enable = true;

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
  };

  programs.tmux = {
    enable = true;
    shortcut = "a";
    mouse = true;
    terminal = "xterm-256color";
    baseIndex = 1;
    plugins = [
      {
        plugin = pkgs.tmuxPlugins.catppuccin;
        extraConfig = ''
          set -g @catppuccin_flavor "mocha"
          set -g @catppuccin_window_text " #W"
          set -g @catppuccin_window_current_text " #W"
        '';
      }
    ];
    extraConfig = ''
      set -ag terminal-overrides ",xterm-256color:RGB"
      set -g pane-base-index 1
      # Manual window naming: don't rename to the current command, and ignore
      # rename requests from applications.
      setw -g automatic-rename off
      set -g allow-rename off
    '';
  };

  programs.gpg.enable = true;

  services.gpg-agent = {
    enable = true;
    enableZshIntegration = true;
    extraConfig = ''
      default-cache-ttl 3600
      max-cache-ttl 86400
    '';
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    # Lima writes one ssh.config per instance, defining the host lima-<name>.
    includes = [
      "~/.lima/*/ssh.config"
      "~/.ssh/config.local"
    ];

    settings = {
      "*" = {
        IdentitiesOnly = true;
      };

      "github.com" = {
        User = "git";
        IdentityFile = "/run/agenix/ssh-personal-git";
      };

      "codeberg.org" = {
        User = "AlienAscension";
        IdentityFile = "/run/agenix/ssh-personal-git";
      };

      "git.lindabre.de" = {
        User = "git";
        Port = 2222;
        IdentityFile = "/run/agenix/ssh-personal-git";
      };

      "cloud.lindabre.de" = {
        User = "root";
        IdentityFile = "/run/agenix/ssh-personal-homelab";
      };

      "raspi" = {
        HostName = "192.168.0.36";
        User = "admin";
        IdentityFile = "/run/agenix/ssh-personal-homelab";
      };

      "netcup" = {
        HostName = "202.61.255.210";
        User = "root";
        IdentityFile = "/run/agenix/ssh-personal-homelab";
      };

      "nas" = {
        HostName = "192.168.0.34";
        User = "admin";
        IdentityFile = "/run/agenix/ssh-personal-homelab";
      };
    };
  };

  home.packages = with pkgs; [
    ripgrep
    fd
    fzf
    bat
    bottom
    git-filter-repo
    gh
    pangolin-cli
    pass
    tree
    duf
    pv
    rsync
    unzip
    p7zip
    lsd
    yazi
  ];

  home.sessionVariables = {
    VISUAL = "nvim";
  };
}
