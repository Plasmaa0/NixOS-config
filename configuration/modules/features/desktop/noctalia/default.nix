{...}: {
  # System-side bits for the Noctalia shell (zep only). The shell itself is a
  # user service started by niri; this only wires up shared system facilities.
  flake.nixosModules.host-enable-noctalia-support = {lib, ...}: {
    # Prebuilt noctalia binaries; nixConfig in flake.nix may be ignored as
    # untrusted, so set the substituter at the system level too.
    nix.settings = {
      extra-substituters = ["https://noctalia.cachix.org"];
      extra-trusted-public-keys = [
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      ];
    };

    # Noctalia's bluetooth widget replaces blueman entirely. `bluetooth.nix`
    # enables blueman globally; force it off on hosts that run Noctalia.
    services.blueman.enable = lib.mkForce false;

    # ddcutil (external-monitor brightness) needs the i2c device nodes.
    hardware.i2c.enable = true;
  };

  flake.homeModules.desktop-shell-wayland-noctalia = {
    config,
    inputs,
    lib,
    pkgs,
    ...
  }: let
    noctaliaPalette = let
      base16 = config.stylix.base16Scheme;
      slug =
        if lib.isAttrs base16
        then base16.slug or ""
        else "";
    in {
      generated = lib.hasPrefix "noctalia-" slug;
      scheme = lib.removePrefix "noctalia-" slug;
    };

    tomlFormat = pkgs.formats.toml {};
    jsonFormat = pkgs.formats.json {};
    stylixConfig = config.stylix;
    base16Colors = config.lib.stylix.colors.withHashtag;

    # Stylix-owned theme settings. The static config.toml has no [theme],
    # font_family, dynamic wallpaper paths, or dock opacity; it includes this
    # generated fragment via [include] files = ["colors.toml"].
    generatedSettings = {
      theme =
        (
          if noctaliaPalette.generated
          then {
            source = "wallpaper";
            wallpaper_scheme = noctaliaPalette.scheme;
          }
          else {
            source = "custom";
            custom_palette = "stylix";
            wallpaper_scheme = "m3-content";
          }
        )
        // {
          builtin = "Noctalia";
          community_palette = "Oxocarbon";
          mode =
            if stylixConfig.polarity == "dark"
            then "dark"
            else "light";
        }
        // lib.optionalAttrs noctaliaPalette.generated {
          terminal_colors = "standard";
        };
      shell.font_family = stylixConfig.fonts.sansSerif.name;
      wallpaper = {
        default.path = stylixConfig.image;
        last.path = stylixConfig.image;
        monitors."DP-2".path = stylixConfig.image;
        monitors."HDMI-A-1".path = stylixConfig.image;
        monitors."eDP-1".path = stylixConfig.image;
      };
      dock.background_opacity = stylixConfig.opacity.desktop;
    };

    colorsToml = tomlFormat.generate "noctalia-colors.toml" generatedSettings;

    # Fixed base16 themes use Noctalia's legacy custom palette JSON (same
    # mapping as Stylix's noctalia target, which is disabled below).
    stylixPalette = jsonFormat.generate "stylix-palette.json" {
      dark = {
        mPrimary = base16Colors.base0D;
        mOnPrimary = base16Colors.base00;
        mSecondary = base16Colors.base0E;
        mOnSecondary = base16Colors.base00;
        mTertiary = base16Colors.base0C;
        mOnTertiary = base16Colors.base00;
        mError = base16Colors.base08;
        mOnError = base16Colors.base00;
        mSurface = base16Colors.base00;
        mOnSurface = base16Colors.base05;
        mHover = base16Colors.base0C;
        mOnHover = base16Colors.base00;
        mSurfaceVariant = base16Colors.base01;
        mOnSurfaceVariant = base16Colors.base04;
        mOutline = base16Colors.base03;
        mShadow = base16Colors.base00;
        terminal = {
          foreground = base16Colors.base05;
          background = base16Colors.base00;
          cursor = base16Colors.base05;
          cursorText = base16Colors.base00;
          selectionFg = base16Colors.base05;
          selectionBg = base16Colors.base02;
          normal = {
            black = base16Colors.base00;
            red = base16Colors.base08;
            green = base16Colors.base0B;
            yellow = base16Colors.base0A;
            blue = base16Colors.base0D;
            magenta = base16Colors.base0E;
            cyan = base16Colors.base0C;
            white = base16Colors.base05;
          };
          bright = {
            black = base16Colors.base03;
            red = base16Colors.base08;
            green = base16Colors.base0B;
            yellow = base16Colors.base0A;
            blue = base16Colors.base0D;
            magenta = base16Colors.base0E;
            cyan = base16Colors.base0C;
            white = base16Colors.base07;
          };
        };
      };
    };

    chargeLimit = pkgs.writeShellApplication {
      name = "charge-limit";
      runtimeInputs = [pkgs.asusctl pkgs.libnotify];
      text = ''
        limits=(40 60 80 100)

        case ''${1:-up} in
          up | down) ;;
          *)
            echo "usage: charge-limit [up|down]" >&2
            exit 2
            ;;
        esac

        current=$(asusctl battery info | grep -oE '[0-9]+' | head -1)
        current=''${current:-0}

        # up: nearest limit above the current one (40 when wrapping past 100);
        # down: nearest limit below it (100 when wrapping past 40). Values the
        # firmware stored that are not in the list (e.g. 70) round the right way.
        next=""
        for limit in "''${limits[@]}"; do
          if [ "$1" = up ] && [ "$limit" -gt "$current" ]; then
            next=$limit
            break
          elif [ "$1" = down ] && [ "$limit" -lt "$current" ]; then
            next=$limit
          fi
        done
        if [ -z "$next" ]; then
          if [ "$1" = up ]; then
            next=40
          else
            next=100
          fi
        fi

        asusctl battery limit "$next" >/dev/null
        # Report what the firmware actually kept, not what was requested.
        effective=$(asusctl battery info | grep -oE '[0-9]+' | head -1)
        notify-send -a battery -i battery "Charge limit: ''${effective}%" \
          "Stops charging at ''${effective}%" || true
      '';
    };
  in {
    imports = [inputs.noctalia.homeModules.default];

    programs.noctalia.enable = true;

    # Main config is plain TOML in this module directory; generated theme
    # values live in colors.toml and are included by config.toml.
    xdg.configFile =
      {
        "noctalia/config.toml".source = ./config.toml;
        "noctalia/colors.toml".source = colorsToml;
      }
      // lib.optionalAttrs (!noctaliaPalette.generated) {
        "noctalia/palettes/stylix.json".source = stylixPalette;
      };

    # Replaced by the generated colors.toml fragment above; leaving the target
    # enabled would write programs.noctalia.settings and a second palette file.
    stylix.targets.noctalia.enable = lib.mkForce false;

    # Keep ~/.config/noctalia/config.toml authoritative after a rebuild: the
    # app-managed state overlay (settings.toml) persists across switches in
    # /persist and would otherwise shadow the Nix config. Deleting it lets
    # Noctalia's state-dir inotify watcher reload .config (calling the IPC
    # config-reload here would race, because forceReload() reuses the cached
    # overrides table instead of re-reading settings.toml from disk).
    home.activation.noctaliaDropStateSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
      run rm -f ${lib.escapeShellArg (config.home.homeDirectory + "/.local/state/noctalia/settings.toml")}
    '';

    # Noctalia shells out to `ddcutil` for external-monitor brightness; the
    # rest are runtime dependencies of the enabled plugins.
    home.packages = [
      pkgs.ddcutil
      pkgs.udiskie # aristides/udiskie: `udiskie` + `udiskie-info`
      pkgs.sshfs # icefish/phone-operate: SFTP browse
      pkgs.glib.bin # icefish/phone-operate: `gdbus`
      chargeLimit # battery widget scroll gestures
    ];

    # icefish/phone-operate: kdeconnectd + kdeconnect-cli.
    services.kdeconnect.enable = true;

    # Zep-scoped disables: these modules are still imported by the shared
    # plasmaa0 profile, so force them off only where Noctalia takes over.
    programs.waybar.enable = lib.mkForce false;
    services.swaync.enable = lib.mkForce false;
    services.cliphist.enable = lib.mkForce false;
    services.flameshot.enable = lib.mkForce false;

    # Noctalia persists UI changes to its state dir; keep them across the
    # impermanent /home.
    home.persistence."/persist".directories = [
      ".local/state/noctalia"
      ".local/share/noctalia"
    ];
  };
}
