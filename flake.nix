{
  description = "Nixos config flake";

  outputs = inputs @ {flake-parts, ...}:
    flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [
        ./parts # parts of the flake
        ./hosts # entry point for all machines / users
      ];

      # required for nixd
      debug = true;

      systems = [
        # systems for which you want to build the `perSystem` attributes
        "x86_64-linux"
        # ...
      ];
    };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # nixpkgs.url = "github:nixos/nixpkgs/08f22084e6085d19bcfb4be30d1ca76ecb96fe54";
    # works
    # nixpkgs.url = "github:nixos/nixpkgs/ee930f9755f58096ac6e8ca94a1887e0534e2d81";

    # nixpkgs-26-11.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-25-05.url = "github:nixos/nixpkgs/nixos-25.05";

    nixpkgs-necesse.url = "github:nixos/nixpkgs/6484f0bbd03376d57804bfef5db9cf8da2f1c45c";

    flake-parts.url = "github:hercules-ci/flake-parts";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    declarative-flatpak = {
      url = "github:in-a-dil-emma/declarative-flatpak/latest";
    };

    # nixpkgs-23-05.url = "github:NixOS/nixpkgs/release-23.05";
    # tuxedo-nixos = {
    #   url = "github:sylvesterroos/tuxedo-nixos";
    #
    #   inputs.nixpkgs.follows = "nixpkgs-23-05";
    # };

    vpn-confinement = {
      url = "github:Maroka-chan/VPN-Confinement";
    };

    declarative-jellyfin = {
      url = "github:upidapi/declarative-jellyfin";
      # https://github.com/provokateurin/declarative-jellyfin/tree/support-12.x
      # url = "github:Sveske-Juice/declarative-jellyfin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # for shlink
    camasca = {
      url = "github:uku3lig/camasca";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # declarative-arr = {
    #   url = "github:upidapi/declarative-arr";
    #   # url = "/persist/system/home/upidapi/persist/declarative-arr";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    declarr = {
      # url = "/home/upidapi/persist/prog/projects/declarr";
      url = "github:upidapi/declarr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    upi-paste = {
      # url = "/home/upidapi/persist/prog/projects/upi-paste";
      url = "github:upidapi/upi-paste";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jellarr = {
      url = "github:venkyr77/jellarr";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-jellyfin = {
      url = "github:upidapi/nixos-jellyfin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # got merged into nixpkgs
    # qbit = {
    #   url = "github:undefined-landmark/nixpkgs/default-serverConfig";
    #   # inputs.nixpkgs.follows = "nixpkgs";
    # };

    nix-index-db = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      # url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noshell = {
      url = "git+https://codeberg.org/viperML/noshell.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # hyprland = {
    #   url = "github:hyprwm/Hyprland";
    #   # We use the cachix cache provided by hyprland instead
    #   # inputs.nixpkgs.follows = "nixpkgs";
    # };

    # FIXME: broken at nixpkgs HEAD
    open-bamboo-networking = {
      url = "git+https://codeberg.org/TomSievers/open-bamboo-networking-nixos.git?ref=develop";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nixvirt = {
    #   url = "https://flakehub.com/f/AshleyYakeley/NixVirt/*.tar.gz";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
    nixvirt = {
      url = "github:upidapi/NixVirt";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      # IMPORTANT: we're using "libgbm" and is only available in unstable so ensure
      # to have it up-to-date or simply don't specify the nixpkgs input
      inputs.nixpkgs.follows = "nixpkgs";
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mnw.url = "github:Gerg-L/mnw";

    # neovim plugins
    plugin-img-clip = {
      url = "github:HakonHarnes/img-clip.nvim";
      flake = false;
    };
    perfanno-nvim = {
      url = "github:t-troebst/perfanno.nvim";
      flake = false;
    };

    pwndbg = {
      url = "github:pwndbg/pwndbg";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # plugin-neorg-interim-ls = {
    #   url = "github:benlubas/neorg-interim-ls";
    #   flake = false;
    # };

    alejandra = {
      url = "github:kamadorueda/alejandra"; # readme recommends /4.0.0
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ags = {
      url = "github:aylur/ags/v2.2.1";
      inputs.nixpkgs.follows = "nixpkgs-25-05";
    };
  };
}
