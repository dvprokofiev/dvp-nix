{ config, pkgs, ... }:

{
  sops.secrets."umami_secret" = {
    owner = "root";
    group = "root";
    mode = "0400";
    restartUnits = [ "umami.service" ];
  };

  services.umami = {
    enable = true;
    settings.APP_SECRET_FILE = "/run/credentials/umami.service/umami_secret";
  };

  systemd.services.umami.serviceConfig = {
    LoadCredential = "umami_secret:${config.sops.secrets."umami_secret".path}";
  };

  services.caddy = {
    enable = true;
    virtualHosts."stat.dvprokofiev.ru".extraConfig = ''
      reverse_proxy localhost:3000
    '';
  };
}
