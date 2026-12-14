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
    elio = inputs.elio.packages.${pkgs.stdenv.hostPlatform.system}.default;
    loginBoxSettings = {
      background_color = "surface_container";
      background_opacity = 0.88;
      background_radius = 12.0;
      center_password_text = false;
      input_opacity = 1.0;
      input_radius = 6.0;
      layout = "regular";
      show_caps_lock = true;
      show_keyboard_layout = true;
      show_login_button = true;
      show_media = true;
      show_media_controls = true;
      show_password_reveal = true;
      show_session_buttons = true;
      show_unlock_hint = true;
      show_weather = true;
    };
    loginBox = {
      output,
      cx,
      cy,
      placement_width,
      placement_height,
      settings ? {},
    }: {
      type = "login_box";
      inherit output cx cy placement_width placement_height;
      box_width = 810.0;
      box_height = 196.0;
      rotation = 0.0;
      settings = loginBoxSettings // settings;
    };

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

    programs.noctalia = {
      enable = true;

      # NOTE: with a fixed `scheme` theme, theme/palette/mode/font/wallpaper are
      # supplied by Stylix's automatic `noctalia` target. With a generated
      # Noctalia palette theme (no `scheme`), the target is disabled below and
      # the conditional block sets the wallpaper palette and its required
      # non-color settings explicitly.
      settings =
        {
          shell =
            {
              settings_show_advanced = true;
              niri_overview_type_to_launch_enabled = true;
              clipboard_enabled = true;
              password_style = "random";
              polkit_agent = true;
              screen_time_enabled = true;
              avatar_path = ../../users/plasmaa0.jpg;
              launcher = {
                pinned = [
                  "writer"
                  "steam"
                  "throne"
                  "network.cycles.wdisplays"
                  "org.pwmt.zathura"
                ];
                search_position = "top";
              };
              screen_corners.enabled = true;
              panel = {
                control_center_position = "top_right";
                open_near_click_control_center = true;
                open_near_click_session = true;
              };
              screenshot = {
                annotate = true;
                remember_last_region = true;
                save_to_file = false;
              };
            }
            // lib.optionalAttrs noctaliaPalette.generated {
              font_family = config.stylix.fonts.sansSerif.name;
            };

          bar.main = {
            position = "top";
            thickness = 34;
            background_opacity = 0.85;
            radius = 12;
            margin_ends = 120;
            margin_opposite_edge = 6;
            margin_edge = 0;
            padding = 14;
            widget_spacing = 6;
            shadow = true;
            reserve_space = true;

            start = ["control-center" "workspaces" "active_window"];
            center = ["privacy" "caffeine" "notifications" "clock" "media" "audio_visualizer"];
            end = [
              "tray"
              "udiskie"
              "network"
              "bluetooth"
              "group:quick"
              "volume"
              "brightness"
              "battery"
              "keyboard_layout"
              "session"
            ];

            # Collapsed to the icon-only niri-displays anchor, unfolding printers +
            # phone while hovered. `direction = "start"` renders the anchor at the
            # capsule's trailing edge: the `end` lane is right-justified, so that
            # edge is fixed and the anchor stays under the pointer while the other
            # members unfold to its left.
            capsule_group = [
              {
                id = "quick";
                members = ["niri-displays" "printers" "phone"];
                accordion = true;
                accordion_direction = "start";
              }
            ];
          };

          # Community plugins. Sources are seeded to the built-in `official` +
          # `community` git sources when `[[plugins.source]]` is absent.
          plugins.enabled = [
            "aristides/udiskie"
            "andrewdems/printers"
            "icefish/phone-operate"
            "raycursive/niri-displays"
          ];

          widget.clock = {
            format = "{:%d-%m-%Y %H:%M}";
            anchor = true;
          };
          widget."control-center" = {
            glyph = "snowflake";
            custom_image = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake.png";
            custom_image_colorize = false;
          };
          widget.media = {
            hide_when_no_media = true;
            show_progress = true;
            title_scroll = "always";
          };
          widget.keyboard_layout.display = "short";
          widget.network.show_label = false;
          widget.privacy.hide_inactive = true;
          widget.battery.display_mode = "graphic";
          widget.battery.actions = {
            right = "exec charge-limit up";
            middle = "exec charge-limit down";
          };

          # Plugin-provided bar widgets; the keys must match the names used in
          # the `bar.main` lists above.
          widget.udiskie = {
            type = "aristides/udiskie:status";
            hide_when_empty = true;
          };
          widget.printers.type = "andrewdems/printers:printer";
          # Phone-operate's bar presence: renders its no-device label until a
          # phone is connected; revealed by the `group:quick` accordion.
          widget.phone.type = "icefish/phone-operate:status";
          # Icon only: the port/name/resolution labels take too much bar space.
          widget.niri-displays = {
            type = "raycursive/niri-displays:bar";
            show_resolution = false;
          };

          # Plugin-level settings live at the top level, not under `plugins`.
          # Keeps the file manager the removed udiskie daemon used to open.
          plugin_settings."aristides/udiskie".file_manager_cmd = "${pkgs.kitty}/bin/kitty -e ${elio}/bin/elio";
          plugin_settings."andrewdems/printers".show_when_idle = true;

          audio.enable_sounds = true;
          battery.warning_threshold = 20;

          # Inert while Stylix pins `theme.source = "custom"`, but synced so
          # switching source later keeps these choices.
          theme =
            {
              builtin = "Noctalia";
              community_palette = "Oxocarbon";
              wallpaper_scheme = "m3-content";
            }
            // lib.optionalAttrs noctaliaPalette.generated {
              source = "wallpaper";
              wallpaper_scheme = noctaliaPalette.scheme;
              mode =
                if config.stylix.polarity == "dark"
                then "dark"
                else "light";
              terminal_colors = "standard";
            };

          notification = {
            enable_daemon = true;
            position = "top_right";
            layer = "overlay";
            # Stylix writes notification.background_opacity (= 1.0); GUI wins.
            background_opacity = lib.mkForce 0.75;
          };

          # Stylix writes osd.background_opacity (= 1.0); the GUI value wins.
          osd.background_opacity = lib.mkForce 0.75;

          lockscreen.enabled = true;

          # Overview: blurred Noctalia backdrop placed inside niri's overview
          # (see the matching layer-rule in niri.nix).
          backdrop = {
            enabled = true;
            blur_intensity = 0.5;
            tint_intensity = 0.3;
          };

          wallpaper =
            {
              enabled = true;
              fill_mode = "crop";
              directory = "${config.home.homeDirectory}/home-manager/configuration/wallpapers";
              last.path = config.stylix.image;
              monitors."DP-2".path = config.stylix.image;
              monitors."HDMI-A-1".path = config.stylix.image;
              monitors."eDP-1".path = config.stylix.image;
            }
            // lib.optionalAttrs noctaliaPalette.generated {
              default.path = config.stylix.image;
            };

          # zep has two backlights (nvidia_0 + amdgpu_bl1); pin the internal
          # panel to its real sysfs device, matching the old brightnessctl script.
          # DDC/CI is enabled for the external monitors.
          brightness = {
            enable_ddcutil = true;
            monitor."eDP-1" = {
              backend = "backlight";
              backlight_device = "amdgpu_bl1";
            };
          };

          location.auto_locate = true;

          calendar = {
            enabled = true;
            account.personal_google = {
              name = "my-google";
              type = "google";
            };
          };
          # Home-tab shortcut row. Declaring the list replaces the built-in
          # default set, so the defaults are repeated here; the control center
          # renders at most six of them, hence `caffeine` is dropped (the bar's
          # `caffeine` widget covers it) to keep the plugin tile visible.
          control_center = {
            calendar.show_week_numbers = true;
            shortcuts = [
              {type = "wifi";}
              {type = "bluetooth";}
              {type = "nightlight";}
              {type = "notification";}
              {type = "power_profile";}
              {type = "icefish/phone-operate:tile";}
            ];
          };

          # Desktop widgets synced from the live Noctalia config.
          desktop_widgets = {
            schema_version = 2;
            widget_order = [
              "desktop-widget-0000000000000001"
              "desktop-widget-0000000000000002"
              "desktop-widget-0000000000000003"
            ];
            grid = {
              cell_size = 24;
              major_interval = 4;
              visible = true;
            };
            widget = {
              "desktop-widget-0000000000000001" = {
                type = "calendar";
                output = "eDP-1";
                cx = 1493.5;
                cy = 805.5;
                box_width = 336.0;
                box_height = 384.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = true;
                  show_events = false;
                  show_week_numbers = false;
                };
              };
              "desktop-widget-0000000000000002" = {
                type = "clock";
                output = "eDP-1";
                cx = 853.5;
                cy = 405.5;
                box_width = 832.0;
                box_height = 256.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = false;
                  center_text = true;
                  format = "{:%H:%M:%S}";
                  shadow = true;
                };
              };
              "desktop-widget-0000000000000003" = {
                type = "audio_visualizer";
                output = "eDP-1";
                cx = 853.5;
                cy = 93.5;
                box_width = 1408.0;
                box_height = 128.0;
                flip_y = true;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = false;
                  bands = 128;
                  centered = false;
                  color_1 = "primary";
                  mirrored = true;
                  reversed = false;
                  show_when_idle = false;
                };
              };
            };
          };

          # Lock screen: login boxes plus a few widgets on the internal panel.
          lockscreen_widgets = {
            enabled = true;
            schema_version = 2;
            widget_order = [
              "lockscreen-widget-0000000000000003"
              "lockscreen-login-box@winit"
              "lockscreen-login-box@HDMI-A-1"
              "lockscreen-login-box@eDP-1"
              "lockscreen-login-box@DP-2"
              "lockscreen-widget-0000000000000001"
              "lockscreen-widget-0000000000000002"
              "lockscreen-widget-0000000000000004"
            ];
            grid = {
              cell_size = 16;
              major_interval = 4;
              visible = true;
            };
            widget = {
              "lockscreen-login-box@DP-2" = loginBox {
                output = "DP-2";
                cx = 960.0;
                cy = 1098.0;
                placement_width = 1920.0;
                placement_height = 1280.0;
              };
              "lockscreen-login-box@HDMI-A-1" = loginBox {
                output = "HDMI-A-1";
                cx = 1024.0;
                cy = 970.0;
                placement_width = 2048.0;
                placement_height = 1152.0;
              };
              "lockscreen-login-box@eDP-1" = loginBox {
                output = "eDP-1";
                cx = 853.5;
                cy = 885.5;
                placement_width = 1707.0;
                placement_height = 1067.0;
                settings.show_media = false;
              };
              "lockscreen-login-box@winit" = loginBox {
                output = "winit";
                cx = 619.0;
                cy = 1317.0;
                placement_width = 1238.0;
                placement_height = 1499.0;
              };

              # eDP-1 widgets: now playing, clock, date, audio visualizer.
              "lockscreen-widget-0000000000000001" = {
                type = "media_player";
                output = "eDP-1";
                cx = 853.5;
                cy = 533.5;
                box_width = 384.0;
                box_height = 176.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = true;
                  hide_when_no_media = true;
                  layout = "horizontal";
                };
              };
              "lockscreen-widget-0000000000000002" = {
                type = "clock";
                output = "eDP-1";
                cx = 853.5;
                cy = 229.5;
                box_width = 688.0;
                box_height = 320.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = false;
                  clock_style = "digital";
                  format = "{:%H:%M}";
                  shadow = true;
                };
              };
              "lockscreen-widget-0000000000000003" = {
                type = "audio_visualizer";
                output = "eDP-1";
                cx = 861.5;
                cy = 675.5;
                box_width = 800.0;
                box_height = 80.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = false;
                  bands = 64;
                  color_1 = "primary";
                  color_2 = "primary";
                  mirrored = true;
                  reversed = false;
                  show_when_idle = false;
                };
              };
              "lockscreen-widget-0000000000000004" = {
                type = "clock";
                output = "eDP-1";
                cx = 853.5;
                cy = 389.5;
                box_width = 0.0;
                box_height = 0.0;
                placement_width = 1707.0;
                placement_height = 1067.0;
                rotation = 0.0;
                settings = {
                  background = false;
                  format = "{:%d %B}";
                };
              };
            };
          };

          # screen-off 15m -> lock 30m -> lock-and-suspend 60m
          idle = {
            pre_action_fade_seconds = 10.0;
            behavior_order = ["screen-off" "lock" "suspend"];
            behavior = {
              "screen-off" = {
                timeout = 900;
                action = "screen_off";
                enabled = true;
              };
              lock = {
                timeout = 1800;
                action = "lock";
                enabled = true;
              };
              suspend = {
                timeout = 3600;
                action = "lock_and_suspend";
                enabled = true;
              };
            };
          };
        }
        // lib.optionalAttrs noctaliaPalette.generated {
          dock.background_opacity = config.stylix.opacity.desktop;
        };
    };

    stylix.targets.noctalia.enable =
      lib.mkIf noctaliaPalette.generated (lib.mkForce false);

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
