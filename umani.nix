{ config, pkgs, ... }:

{
  sops.secrets."umani_secret" = {
    owner = "umani";
    group = "umani";
    mode = "0400";
    restartUnits = [ "umani.service" ];
  };

  services.umani = {
    enable = true;
    settings.APP_SECRET_FILE = config.sops.secrets.umani_secret.path;
  };

  services.caddy = {
    enable = true;
    virtualHosts."stat.dvprokofiev.ru".extraConfig = ''
      reverse_proxy localhost:3000
    '';
  };
}
