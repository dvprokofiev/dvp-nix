{
  description = "dvprokofiev.ru server's config";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    simple-nixos-mailserver.url = "https://gitlab.com/simple-nixos-mailserver/nixos-mailserver/-/archive/main/nixos-mailserver-main.tar.gz";
    simple-nixos-mailserver.inputs.nixpkgs.follows = "nixpkgs";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    colmena.url = "github:nix-community/colmena";
    colmena.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      sops-nix,
      simple-nixos-mailserver,
      colmena,
      ...
    }:
    let
      clusterModules = [
        sops-nix.nixosModules.sops
        simple-nixos-mailserver.nixosModules.default
        ./mailserver.nix
        ./hugo.nix
        ./firewall.nix
        ./syncthing.nix
        ./freshrss.nix
        ./vaultwarden.nix
        ./seating-generator.nix
        ./deployer.nix
        ./umami.nix
        ./monitoring.nix
        disko.nixosModules.disko
        (
          {
            config,
            pkgs,
            lib,
            ...
          }:
          {
            disko.devices.disk.main = {
              type = "disk";
              device = lib.mkDefault "/dev/vda";
              content = {
                type = "gpt";
                partitions = {
                  boot = {
                    size = "1M";
                    type = "EF02";
                  };
                  ESP = {
                    size = "512M";
                    type = "EF00";
                    content = {
                      type = "filesystem";
                      format = "vfat";
                      mountpoint = "/boot";
                    };
                  };
                  root = {
                    name = "root";
                    size = "100%";
                    content = {
                      type = "filesystem";
                      format = "ext4";
                      mountpoint = "/";
                    };
                  };
                };
              };
            };

            boot.loader = {
              grub = {
                enable = true;
                efiSupport = false;
              };
            };

            services.openssh = {
              enable = true;
              openFirewall = false;
              settings.PermitRootLogin = "prohibit-password";
            };

            boot.initrd.availableKernelModules = [
              "virtio_pci"
              "virtio_blk"
              "virtio_scsi"
              "ahci"
              "sd_mod"
            ];
            networking.hostName = "cluster";

            users.users.root.openssh.authorizedKeys.keys = [
              "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJt5ThLdEaED7jotHitHMwFFrAZdex09+/9c9l2+B+/c"
            ];

            nix.settings.experimental-features = [
              "nix-command"
              "flakes"
            ];

            services.tailscale = {
              enable = true;
              openFirewall = true;
            };

            # do not restart Tailscale during deploy
            systemd.services.tailscaled = {
              restartIfChanged = false;
              stopIfChanged = false;
            };

            # check kernel and reboot if needed
            systemd.services.kernel-update-reboot = {
              description = "Reboot server if kernel or initrd was updated";
              serviceConfig = {
                Type = "oneshot";
              };
              path = [
                pkgs.systemd
                pkgs.coreutils
              ];
              script = ''
                bootedKernel="$(readlink -f /run/booted-system/kernel 2>/dev/null || true)"
                currentKernel="$(readlink -f /run/current-system/kernel 2>/dev/null || true)"
                bootedInitrd="$(readlink -f /run/booted-system/initrd 2>/dev/null || true)"
                currentInitrd="$(readlink -f /run/current-system/initrd 2>/dev/null || true)"
                if [ -n "$bootedKernel" ] && [ -n "$currentKernel" ] && { [ "$bootedKernel" != "$currentKernel" ] || [ "$bootedInitrd" != "$currentInitrd" ]; }; then
                  echo "New kernel detected (booted: $bootedKernel, current: $currentKernel). Rebooting..."
                  systemctl reboot
                else
                  echo "Kernel did not change, reboot is not required."
                fi
              '';
            };
            # timer: check kernel at 04:00 at night and reboot if needed
            systemd.timers.kernel-update-reboot = {
              description = "Daily check for kernel updates at 04:00 MSK";
              wantedBy = [ "timers.target" ];
              timerConfig = {
                OnCalendar = "*-*-* 04:00:00 Europe/Moscow";
                Persistent = true;
                RandomizedDelaySec = "20m";
              };
            };

            nix.settings.auto-optimise-store = true;
            nix.gc = {
              automatic = true;
              dates = "daily";
              options = "--delete-older-than 2d";
            };

            # add mirrors to official cache.nixos.org mirror -- because it is being blocked in Russia unintentionally
            nix.settings = {
              substituters = [
                "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
                "https://mirrors.ustc.edu.cn/nix-channels/store"
                "https://cache.nixos.org"
              ];

              trusted-public-keys = [
                "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
              ];
            };

            sops = {
              defaultSopsFile = ./secrets/secrets.yaml;
              age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
            };
            system.stateVersion = "25.05";
          }
        )
      ];
    in
    {
      nixosConfigurations.cluster = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = clusterModules;
      };

      colmenaHive = colmena.lib.makeHive self.outputs.colmena;

      colmena = {
        meta = {
          nixpkgs = import nixpkgs {
            system = "x86_64-linux";
          };
        };

        cluster = {
          deployment = {
            targetHost = "cluster";
            targetUser = "deployer";
            privilegeEscalationCommand = [
              "sudo"
              "-H"
              "--"
            ];
          };

          imports = clusterModules;
        };
      };
    };
}
