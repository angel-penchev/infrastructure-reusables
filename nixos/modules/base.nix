# The baseline every servacho VM shares, whatever it goes on to run: SSH for
# the deployment tooling on the management plane, the QEMU guest agent that
# Proxmox and its backup jobs rely on, and a Nix setup that can be rebuilt in
# place without filling the disk.
{ lib, pkgs, ... }:
{
  imports = [
    ./firewall.nix
    ./network.nix
  ];

  services.qemuGuest.enable = true;

  # Keys only. The installer, cloud-init or the deployment tool puts the
  # management plane's key in root's authorized_keys, and no other key is set
  # here. servacho.ssh.sources (firewall.nix) sets which addresses may connect.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # nftables so modules can express source-restricted rules through
  # networking.firewall.extraInputRules. k3s detects the nft backend and puts
  # its own kube-proxy and flannel rules beside these.
  networking.firewall.enable = true;
  networking.nftables.enable = true;
  # 26.11's default is "loose", which accepts a packet from an address that the
  # host reaches through another interface.
  networking.firewall.checkReversePath = lib.mkDefault "strict";

  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

  environment.systemPackages = with pkgs; [
    vim
    git
    curl
    jq
    htop
  ];

  # Headless VMs: no manuals or HTML docs in the image.
  documentation.enable = false;
  documentation.nixos.enable = false;

  boot.tmp.cleanOnBoot = true;
  # 26.05 has no settings, and 26.11 no longer has extraConfig. 26.05 writes
  # Storage=persistent itself.
  services.journald =
    if lib.versionAtLeast lib.trivial.release "26.11" then
      {
        settings.Journal = {
          Storage = "persistent";
          SystemMaxUse = "1G";
        };
      }
    else
      { extraConfig = "SystemMaxUse=1G"; };
}
