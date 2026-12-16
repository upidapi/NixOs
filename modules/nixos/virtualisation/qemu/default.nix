{
  config,
  mlib,
  lib,
  pkgs,
  inputs,
  ...
}: let
  inherit (mlib) mkEnableOpt enable;
  inherit (lib) mkIf;
  cfg = config.modules.nixos.virtualisation.qemu;
  nlib = inputs.nixvirt.lib;
in {
  imports = [
    inputs.nixvirt.nixosModules.default
  ];

  options.modules.nixos.virtualisation.qemu =
    mkEnableOpt "enables the qemu for running vm(s)";

  config = mkIf cfg.enable {
    # (writeScriptBin "iommu-groups" ''
    # #!/usr/bin/env bash
    # shopt -s nullglob
    # for g in $(find /sys/kernel/iommu_groups/* -maxdepth 0 -type d | sort -V); do
    #     echo "IOMMU Group ''${g##*/}:"
    #     for d in $g/devices/*; do
    #         echo -e "\t$(lspci -nns ''${d##*/})"
    #     done;
    # done;
    # '')

    services.spice-vdagentd.enable = true;

    environment.systemPackages = with pkgs; [
      # various os(s) vm images that can be started with one command
      quickemu

      # frontend for libvirt
      virt-manager

      spice
      spice-gtk
      spice-protocol

      virtio-win
      win-spice

      # apparently sometimes needed
      adwaita-icon-theme

      # VGA PCI Pass-through without an attached physical monitor,
      # keyboard nor mouse.
      looking-glass-client

      virglrenderer # prob not needed
    ];

    users.extraUsers.qemu-libvirtd.extraGroups = ["render" "video"];

    # Prevents NixOS firewall from dropping DHCP/DNS/RDP traffic on virbr0
    networking.firewall.trustedInterfaces = ["virbr0"];

    # security.wrappers.qemu-bridge-helper = {
    #   setuid = true;
    #   owner = "root";
    #   group = "root";
    #   source = "${pkgs.qemu}/libexec/qemu-bridge-helper";
    # };

    # Allow the helper to attach to virbr0
    environment.etc."qemu/bridge.conf".text = ''
      allow virbr0
    '';

    security.sudo.extraRules = [
      {
        users = ["upidapi"];
        commands = [
          {
            command = "${pkgs.iproute2}/bin/ip link set tap* master virbr0";
            options = ["NOPASSWD"];
          }
        ];
      }
    ];

    # i dont think this does anything
    # prevent netowrk manager from removing tap interfaces to vm
    # networking.networkmanager.unmanaged = [
    #   "interface-name:virbr*"
    #   "interface-name:tap*"
    #   "interface-name:vnet*"
    # ];
    #
    # services.udev.extraRules = ''
    #   ACTION=="add", SUBSYSTEM=="net", KERNEL=="tap[0-9]*", RUN+="${pkgs.iproute2}/bin/ip link set %k master virbr0"
    #   ACTION=="add", SUBSYSTEM=="net", KERNEL=="tap[0-9]*", RUN+="${pkgs.iproute2}/bin/ip link set %k up"
    # '';

    # REF: https://github.com/Lillecarl/nixos/blob/ba287ceaf13ee9ceb940db6454838582959c5d3e/hosts/_shared/libvirt.nix#L25
    virtualisation = {
      # System-level NAT bridge started automatically at boot
      libvirt = {
        enable = true;
        swtpm.enable = true;

        connections."qemu:///system".networks = [
          {
            active = true;
            definition = nlib.network.writeXML (nlib.network.templates.bridge {
              name = "default";
              uuid = "c4acfd00-4597-41c7-a48e-e2302234fa89";
              bridge_name = "virbr0";
              subnet_byte = 74; # 192.168.74.0/24 with DHCP
            });
          }
        ];
      };

      libvirtd = {
        enable = true;

        # allow qemu:///session vms to attach to virbr0 via qemu-bridge-helper
        allowedBridges = ["virbr0"];

        qemu = {
          vhostUserPackages = [pkgs.virtiofsd];

          # does this do anything?
          package = pkgs.qemu_kvm;

          # should all be included by default now
          # passthrugh stuff
          # ovmf = {
          #   enable = true;
          #
          #   # Include OVMF_CODE.secboot.fd
          #   packages = [pkgs.OVMFFull.fd];
          # };

          # virtual tpm
          swtpm = enable;

          # maybe
          # vhostUserPackages = [
          #   pkgs.virtiofsd
          # ];
        };

        onBoot = "ignore";
        onShutdown = "shutdown";
        # hooks.qemu = {
        #   events = ./virtualisation_events.sh;
        # };
      };

      spiceUSBRedirection.enable = true;
    };

    programs.virt-manager.enable = true;

    # REF: https://wiki.archlinux.org/title/PCI_passthrough_via_OVMF
    # REF: https://github.com/nimueller/dotfiles/blob/main/nixos/hosts/desktop/virtualisation.nix

    systemd.tmpfiles.rules = [
      "f /dev/shm/looking-glass 0660 root kvm -"
    ];

    boot = {
      kernelModules = [
        "kvm"
        "kvm_amd"
      ];
    };
  };
}
/*
for windows 11

TIS 2.0
*/
