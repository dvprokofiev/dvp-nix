{ config, ... }:

{
  sops.secrets."grafana_admin_password" = {
    owner = "grafana";
    mode = "0400";
    restartUnits = [ "grafana.service" ];
  };

  sops.secrets."grafana_secret_key" = {
    owner = "grafana";
    mode = "0400";
    restartUnits = [ "grafana.service" ];
  };

  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 9090;
    retentionTime = "30d";

    exporters.node = {
      enable = true;
      listenAddress = "127.0.0.1";
      port = 9100;
      enabledCollectors = [ "systemd" ];
    };

    scrapeConfigs = [
      {
        job_name = "seating-engine";
        scrape_interval = "15s";
        static_configs = [
          {
            targets = [ "127.0.0.1:8091" ];
          }
        ];
      }
      {
        job_name = "node";
        scrape_interval = "15s";
        static_configs = [
          {
            targets = [ "127.0.0.1:9100" ];
          }
        ];
      }
    ];
  };

  services.grafana = {
    enable = true;
    settings = {
      server = {
        # port 3030 is not in `allowedTCPPorts` so it is reachable only via `tailscale0`
        http_addr = "0.0.0.0";
        http_port = 3030;
      };
      security = {
        admin_user = "admin";
        admin_password = "$__file{${config.sops.secrets."grafana_admin_password".path}}";
        secret_key = "$__file{${config.sops.secrets."grafana_secret_key".path}}";
      };
      users.allow_sign_up = false;
    };

    provision.datasources.settings.datasources = [
      {
        name = "Prometheus";
        type = "prometheus";
        access = "proxy";
        url = "http://127.0.0.1:9090";
        isDefault = true;
      }
    ];
  };
}
