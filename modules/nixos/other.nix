{
  config,
  mlib,
  lib,
  pkgs,
  self,
  inputs',
  ...
}: let
  inherit (mlib) mkEnableOpt enable;
  inherit (lib) mkIf;
  cfg = config.modules.nixos.other;
in {
  options.modules.nixos.other =
    mkEnableOpt "enables config that i've not found a place for";

  config = mkIf cfg.enable {
    # for bios updates
    services.fwupd = enable;

    # save the commit info in the gen
    # REF: https://www.reddit.com/r/NixOS/comments/w1jqd3/ive_made_some_changes_to_etcconfigurationnix/
    system.configurationRevision = lib.mkIf (self ? rev) self.rev;

    # TODO: remove, see https://github.com/NixOS/nixpkgs/issues/404663
    nixpkgs.config.permittedInsecurePackages = [
      "ventoy-1.1.18"
      "electron-39.8.10"
    ];

    # maybe make some gnome things work
    programs.dconf.enable = true;
    environment.systemPackages = [
      pkgs.adwaita-icon-theme
    ];

    nixpkgs.overlays = [
      (final: prev: {
        # FIXME: probably unnecessary
        # openldap = prev.openldap.overrideAttrs {
        #   doCheck = !prev.stdenv.hostPlatform.isi686;
        # };
        # FIXME: remove once merged https://github.com/NixOS/nixpkgs/pull/569719
        # inherit (inputs'.nixpkgs-stable.legacyPackages) contour;
        # FIXME: remove once fixed
        open-bamboo-networking = prev.open-bamboo-networking.overrideAttrs (oldAttrs: {
          buildInputs = (oldAttrs.buildInputs or []) ++ [final.cjson];
          cmakeFlags =
            (oldAttrs.cmakeFlags or [])
            ++ [
              "-DcJSON_DIR=${final.cjson}/lib/cmake/cJSON"
            ];
        });
      })
    ];

    # for eg proton vpn
    # FIXME: breaks bitwarden
    # services.gnome = {
    #   gnome-keyring.enable = true;
    #   gcr-ssh-agent.enable = false; # i use programs.ssh.startAgent
    # };

    # fixes
    # (arr-init)[42900]: Directory "/var/lib/private" already exists, but has mode 0755 that is too permissive (0700 was requested), refusing.
    # manual fix
    # chmod 700 -R /var/lib/private/; chown root:root -R /var/lib/private; scl restart prowlarr; scl restart jellyseerr
    # i think this comes from the persistence module creating subdirs with -p
    systemd.tmpfiles.settings = {
      "fix-var-lib-private-perms" = {
        "/var/lib/private".d = {
          group = "root";
          user = "root";
          mode = "700";
        };
        "/persist/system/var/lib/private".d = {
          group = "root";
          user = "root";
          mode = "700";
        };
      };
    };
  };
}
