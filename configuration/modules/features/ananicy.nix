{...}: {
  flake.nixosModules.ananicy = {
    pkgs,
    lib,
    ...
  }: {
    services.ananicy = {
      enable = true;
      package = pkgs.ananicy-cpp;
      rulesProvider = pkgs.ananicy-cpp;
      settings = {
        loglevel = lib.mkForce "info";
        log_applied_rule = true;
      };
    };
  };
}
