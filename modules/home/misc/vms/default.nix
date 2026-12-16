{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  inherit (lib) mkIf mkOption types mkEnableOption;
  inherit (inputs) nixvirt;
  nlib = nixvirt.lib;

  cfg = config.modules.home.misc.vms;
  home-persist = "/persist/system/home/${config.home.username}/persist";

  vmRdp = pkgs.writeShellApplication {
    name = "vm-rdp";
    runtimeInputs = with pkgs; [
      libvirt
      freerdp
      gawk
      iproute2
      coreutils
    ];
    text = builtins.readFile ./vm-rdp.sh;
  };

  w11Rdp = pkgs.writeShellScriptBin "w11-rdp" ''
    exec ${vmRdp}/bin/vm-rdp -n w11 --user upidapi "$@"
  '';
in {
  imports = [
    inputs.nixvirt.homeModules.default
  ];

  options.modules.home.misc.vms = {
    enable = mkEnableOption "vms (through libvirt using nixvirt)";
    w11 = {
      enable = mkEnableOption ''
        Adds a windows 11 vm to virt-manager.
        Note you need to place an iso in the right place.
      '';
      isoName = mkOption {
        description = "the name of the iso in ~/persist/vms/isos";
        type = types.str;
        default = "Win11_24h2_EnglishInternational_x64.iso";
      };
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      # pkgs.freerdp
      vmRdp
      w11Rdp
    ];

    xdg.desktopEntries.w11 = {
      name = "Windows 11";
      genericName = "Remote Desktop";
      comment = "Connect to Windows 11 VM via FreeRDP";
      icon = "distributor-logo-windows";
      exec = "vm-rdp -n w11 --user upidapi -s";
      terminal = false;
      categories = ["Network" "RemoteAccess"];
      actions = {
        "QuickSession" = {
          name = "Quick Session (Shutdown on exit)";
          exec = "vm-rdp -n w11 --user upidapi -q";
        };
      };
    };

    dconf.settings."org/virt-manager/virt-manager/connections" = {
      autoconnect = [
        "qemu:///session"
        "qemu:///system"
      ];
      uris = [
        "qemu:///session"
        "qemu:///system"
      ];
    };

    # REF: https://github.com/Svenum/holynix/blob/295a24e8e2f97298f21e8b2d0112ed8cb919b657/systems/x86_64-linux/Yon/kvm.nix#L134

    # if this doesn't exist then libvirt chrashes and since its
    # a part of the home-manager activation script it too chrashes

    home.activation.createVmDirs = lib.hm.dag.entryBefore ["NixVirt"] ''
      mkdir -p ${home-persist}/vms/storage
      mkdir -p ${home-persist}/vms/isos
      mkdir -p ${home-persist}/vms/nvram
      mkdir -p ${home-persist}/vms/shared/w11
    '';

    virtualisation.libvirt = {
      enable = true;
      swtpm.enable = true;

      connections."qemu:///session" = {
        domains = [
          (mkIf cfg.w11.enable (let
            name = "w11";
            base = nlib.domain.templates.windows {
              inherit name;
              uuid = "def734bb-e2ca-44ee-80f5-0ea0f2593aab";
              memory = {
                count = 10;
                unit = "GiB";
              };
              storage_vol = {
                pool = "home";
                volume = "${name}.qcow2";
              };
              install_vol = "${home-persist}/vms/isos/${cfg.w11.isoName}";
              nvram_path = "${home-persist}/vms/nvram/${name}.fd";
              bridge_name = "virbr0";
              virtio_net = true;
              virtio_drive = true;
              install_virtio = true;
              # Note: on recent NixVirt, you can also set `virtio_video = null;`
              # to disable 3D accel without the override block below.
            };
          in {
            # Don't kill or restart a running Windows session on home-manager rebuilds
            active = null;
            restart = false;

            definition = nlib.domain.writeXML (
              lib.recursiveUpdate base {
                # without this it fails with
                # "conversion of the nvram template to another target format is
                # not supported"
                os.nvram.templateFormat = "raw";

                memoryBacking = {
                  source.type = "memfd";
                  access.mode = "shared";
                };

                vcpu = {
                  placement = "static";
                  count = 8;
                };

                devices = {
                  # i get a black screen with default (virtio)
                  # https://wiki.archlinux.org/title/Virt-manager#3D_acceleration
                  video.model.acceleration.accel3d = false;
                  graphics.gl.enable = false;

                  # Enable QEMU Guest Agent (clean shutdown + IP reporting)
                  channel =
                    (base.devices.channel or [])
                    ++ [
                      {
                        type = "unix";
                        target = {
                          type = "virtio";
                          name = "org.qemu.guest_agent.0";
                        };
                      }
                    ];

                  filesystem = [
                    {
                      type = "mount";
                      accessmode = "passthrough";
                      driver.type = "virtiofs";
                      source.dir = "${home-persist}/vms/shared/${name}";
                      target.dir = "host_share";
                    }
                  ];

                  interface = [
                    {
                      type = "bridge";
                      source.bridge = "virbr0";
                      model.type = "virtio";
                      # Use the NixOS setuid wrapper
                      backend = {
                        type = "binary";
                        path = "/run/wrappers/bin/qemu-bridge-helper";
                      };
                    }
                  ];
                };
              }
            );
          }))
        ];

        pools = [
          {
            active = true;
            definition = nlib.pool.writeXML {
              name = "home";
              uuid = "ac82824e-567a-43f2-8915-644f4809f54b";
              type = "dir";
              target.path = "${home-persist}/vms/storage/";
            };
            volumes = [
              (mkIf cfg.w11.enable {
                present = true;
                definition = nlib.volume.writeXML {
                  name = "w11.qcow2";
                  capacity = {
                    count = 100;
                    unit = "GiB";
                  };
                  target.format.type = "qcow2";
                };
              })
            ];
          }
        ];
      };
    };
  };
}
