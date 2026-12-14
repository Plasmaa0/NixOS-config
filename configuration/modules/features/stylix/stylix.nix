{...}: let
  theme = import ./../../../themes/dark/shultse-winter.nix;
  paletteGenerated = !(theme ? scheme);
  noctaliaScheme = theme.noctaliaScheme or "m3-tonal-spot";
in {
  flake.nixosModules.stylix = {
    inputs,
    pkgs,
    lib,
    config,
    self,
    ...
  }: let
    recolor = false;
    gowall-recolored-wallpaper = pkgs.callPackage ./_gowall-recolor-wallpaper.nix {
      colorsList = config.lib.stylix.colors.withHashtag.toList;
      inputImage = ./../../../wallpapers/${theme.wallpaper};
    };
    wallpaper-path =
      if recolor
      then "${gowall-recolored-wallpaper}/default"
      else ./../../../wallpapers/${theme.wallpaper};
    noctaliaPkg = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
    noctaliaBase16 =
      pkgs.runCommand "noctalia-base16-${theme.polarity}-${config.theming.noctaliaPalette.mapping}-${noctaliaScheme}.json" {
        nativeBuildInputs = [pkgs.python3 noctaliaPkg];
      } ''
        export HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR/xdg-config XDG_STATE_HOME=$TMPDIR/xdg-state XDG_CACHE_HOME=$TMPDIR/xdg-cache
        ${lib.getExe noctaliaPkg} theme ${lib.escapeShellArg "${wallpaper-path}"} \
          --scheme ${lib.escapeShellArg noctaliaScheme} --${theme.polarity} \
          --terminal-colors standard -o $TMPDIR/tokens.json
        python3 ${./_noctalia_base16.py} $TMPDIR/tokens.json $out \
          ${config.theming.noctaliaPalette.mapping} ${lib.escapeShellArg noctaliaScheme} ${theme.polarity}
      '';
  in {
    imports = [inputs.stylix.nixosModules.stylix];

    options.theming.noctaliaPalette.mapping = lib.mkOption {
      type = lib.types.enum ["semantic" "m3"];
      default = "semantic";
      description = "Noctalia token -> base16 role mapping for themes without `scheme`";
    };

    config = {
      stylix = {
        enable = true;
        autoEnable = true;
        image = wallpaper-path;
        targets = {
          plymouth.enable = false;
        };
        imageScalingMode = "fill";
        inherit (theme) polarity;
        base16Scheme =
          if paletteGenerated
          then lib.importJSON noctaliaBase16
          else "${pkgs.base16-schemes}/share/themes/${theme.scheme}.yaml";
        fonts = {
          serif = {
            package = pkgs.nerd-fonts.iosevka-term-slab;
            name = "IosevkaTermSlab Nerd Font";
          };
          sansSerif = {
            package = pkgs.nerd-fonts.iosevka;
            name = "Iosevka Nerd Font";
          };
          monospace = {
            package = pkgs.nerd-fonts.iosevka-term;
            name = "IosevkaTerm Nerd Font";
          };
          emoji = {
            package = pkgs.noto-fonts-color-emoji;
            name = "Noto Color Emoji";
          };
          sizes.popups = builtins.ceil (config.stylix.fonts.sizes.desktop * 1.5);
        };
        cursor = {
          package = pkgs.bibata-cursors;
          name = let
            suffix =
              if theme.polarity == "dark"
              then "Ice"
              else "Classic";
          in "Bibata-Modern-${suffix}";
          size = 24;
        };
        icons = {
          enable = true;
          package = pkgs.papirus-icon-theme;
          dark = "Papirus-Dark";
          light = "Papirus-Light";
        };
      };

      home-manager.sharedModules = [
        self.homeModules.stylix
      ];
    };
  };
  flake.homeModules.stylix = {dpi, ...}: {
    imports = [./_generate-theme-preview.nix];
    home.pointerCursor.enable = true;
    stylix.targets = {
      i3.enable = false;
      helix.enable = false;
    };
    xresources.properties."Xft.dpi" = dpi;
  };
}
