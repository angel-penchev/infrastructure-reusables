# A static address on the VM's one NIC, through systemd-networkd. base imports
# it, and management-plane and docker-host set it from their own network
# options.
{
  config,
  lib,
  ...
}:
let
  cfg = config.servacho.network;
  inherit (lib) mkOption types;
in
{
  options.servacho.network = mkOption {
    type = types.nullOr (
      types.submodule {
        options = {
          address = mkOption {
            type = types.str;
            example = "192.168.10.31";
          };
          prefixLength = mkOption {
            type = types.ints.between 0 32;
            example = 23;
          };
          gateway = mkOption {
            type = types.str;
            example = "192.168.10.1";
          };
          nameservers = mkOption {
            type = types.listOf types.str;
            default = [
              "1.1.1.1"
              "1.0.0.1"
            ];
          };
          match = mkOption {
            type = types.attrsOf types.str;
            # By name: a container's or a pod's veth is Type=ether too, and a
            # match on it gives every veth the host's address and a default
            # route.
            default = {
              Name = "en*";
            };
            example = {
              Type = "ether";
            };
            description = "The [Match] section of the .network file.";
          };
        };
      }
    );
    default = null;
    description = ''
      A static address for the VM's NIC, as systemd-networkd's network
      "10-lan", with DHCP off. null leaves networking to the host
      configuration.
    '';
  };

  config = lib.mkIf (cfg != null) {
    systemd.network = {
      enable = true;
      networks."10-lan" = {
        matchConfig = cfg.match;
        address = [ "${cfg.address}/${toString cfg.prefixLength}" ];
        gateway = [ cfg.gateway ];
        dns = cfg.nameservers;
      };
    };
    networking.useDHCP = false;
  };
}
