{ config, pkgs, ... }:

{
  virtualisation.docker.enable = true;

  virtualisation.oci-containers = {
    backend = "docker";
    containers = {
      "seating-backend" = {
        image = "ghcr.io/dvprokofiev/seating-generator-engine:2.0.0";
        ports = [ "127.0.0.1:8091:5000" ];
        environment = {
          ALLOWED_ORIGIN = "https://seating-generator.ru";
        };
      };

      "seating-frontend" = {
        image = "ghcr.io/dvprokofiev/seating-generator-frontend:0.2.0";
        ports = [ "127.0.0.1:8092:80" ];
        environment = {
          BACKEND_PORT = "8091";
          ANALYTICS_SCRIPT_URL = "https://stat.dvprokofiev.ru/script.js";
          ANALYTICS_WEBSITE_ID = "7ca73f40-2417-46ec-902a-9244726b7474";
        };
        dependsOn = [ "seating-backend" ];
      };
    };
  };

  services.caddy.virtualHosts."seating-generator.ru" = {
    extraConfig = ''
      handle_path /api/* {
          @blocked path /metrics
          respond @blocked 404
          reverse_proxy 127.0.0.1:8091
      }

      handle {
          reverse_proxy 127.0.0.1:8092
      }
    '';
  };
}
