{...}: {
  flake.homeModules.application-media-digikam = {pkgs, ...}: {
    home.packages = [pkgs.digikam];
    home.persistence."/persist" = {
      files = [".config/digikamrc"];
      directories = [".local/share/digikam" ".cache/digikam"];
    };
  };
}
