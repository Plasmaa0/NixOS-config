{...}: {
  flake.homeModules.cli-editor-mitos = {
    inputs,
    config,
    lib,
    pkgs,
    ...
  }: let
    helix = config.programs.helix;
    tomlFormat = pkgs.formats.toml {};
    mitosPkg = inputs.mitos.packages.${pkgs.stdenv.hostPlatform.system}.default;
    extraPackages = helix.extraPackages ++ [pkgs.lldb];
    mitosWrapped = pkgs.symlinkJoin {
      name = "mitos-wrapped";
      paths = [mitosPkg];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/ms \
          --suffix PATH : ${lib.makeBinPath extraPackages}
      '';
    };

    settings = {
      theme = "stylix";
      editor = {
        restore-session = true;
        line-number = "relative";
        mouse.enable = true;
        cursor.highlight-line = true;
        cursor.shape = {
          insert = "bar";
          normal = "block";
          select = "underline";
        };
        statusline = {
          mode.color = true;
          mode.normal = "N 󰅨";
          mode.insert = "I 󰏪";
          mode.select = "S 󰒉";
          separator = "  ";
          left = [
            "spinner"
            "mode"
            "file-modification-indicator"
            "read-only-indicator"
            "diagnostics"
            "separator"
            "workspace-diagnostics"
            "separator"
            "file-name"
            "separator"
            "branch"
          ];
          right = [
            "selections"
            "spacer"
            "position"
            "separator"
            "position-percentage"
            "spacer"
            "file-encoding"
            "file-line-ending"
            "file-type"
          ];
        };
        rulers.columns = [100];
        scroll = {
          padding = 15;
          wheel-lines = 2;
        };
        auto-info = true;
        bufferline.show = "multiple";
        gutters.layout = ["diagnostics" "spacer" "line-numbers" "spacer" "diff"];
        diagnostics = {
          end-of-line.severity = "hint";
          inline = {
            cursor-line = "info";
            other-lines = "error";
            max-wrap = 50;
          };
        };
        rainbow-brackets.enable = true;
        lsp = {
          messages.enable = true;
          progress.enable = true;
          inlay-hints.enable = true;
          references.include-declaration = false;
          color-swatches.enable = true;
          signature-help.auto-trigger = false;
        };
        idle-timeout = 50;
        completion = {
          trigger-delay = 10;
          trigger-length = 1;
        };
        jump-label-alphabet = "jfkdls;aurieowpqnvmcxz";
        file-picker.hidden = false;
        indent-guides = {
          render = true;
          character = "";
          skip-levels = 1;
        };
        soft-wrap = {
          enable = true;
          max-wrap = 25;
          max-indent-retain = 40;
          wrap-at-text-width = false;
        };
        files = {
          history = true;
          persistent-undo = true;
          recover-unsaved = true;
          save.trim-trailing-whitespace = true;
        };
        inline-blame.show = "cursor-line";
        spelling.languages = ["en_US" "ru_RU"];
        whitespace = {
          render = "none";
          characters = {
            space = "·";
            nbsp = "⍽";
            nnbsp = "␣";
            tab = "→";
            newline = "⏎";
            tabpad = "·";
          };
        };
      };
      keys =
        helix.settings.keys
        // {
          normal = helix.settings.keys.normal // {"C-o" = ":config-open";};
        };
    };

    # Тема из stylix (Mitos не читает системную/DE-тему); алиасы — для цветов,
    # которые Mitos требует объявлять в [palette].
    theme = let
      c = config.lib.stylix.colors.withHashtag;
      base = helix.themes.stylix;
    in
      base
      // {
        palette =
          base.palette
          // {
            base4 = c.base04;
            base6 = c.base06;
            base8 = c.base08;
            orange = c.base09;
            red = c.base08;
          };
      };

    snippets = ''
      # Пользовательские сниппеты Mitos (управляется home-manager).

      [[snippet]]
      name = "main guard"
      prefix = ["ifmain"]
      scope = "python"
      description = "Python __main__ guard"
      body = ["if __name__ == \"__main__\":", "    $0"]

      [[snippet]]
      name = "document"
      prefix = ["doc"]
      scope = "typst"
      description = "Typst document skeleton"
      body = ["#set page(numbering: \"1\")", "", "= $1", "", "$0"]
    '';

    ruDict = ext:
      pkgs.runCommand "mitos-ru_RU.${ext}" {} ''
        cp ${pkgs.hunspellDicts.ru_RU}/share/hunspell/ru_RU.${ext} $out
      '';

    reload = "${pkgs.procps}/bin/pkill -USR1 -x ms || true";
  in {
    assertions = [
      {
        assertion = helix.enable;
        message = "cli-editor-mitos переиспользует languages/extraPackages/keys programs.helix; включите cli-editor-helix";
      }
    ];

    home.packages = [mitosWrapped];

    home.persistence."/persist".directories = [
      ".cache/mitos"
      ".config/mitos/spelling"
      ".local/share/mitos"
      ".local/state/mitos"
    ];

    home.activation.mitos_reload = lib.hm.dag.entryAfter ["linkGeneration"] ''
      run ${reload}
    '';

    xdg.configFile = {
      "mitos/config.toml" = {
        onChange = reload;
        source = tomlFormat.generate "mitos-config.toml" settings;
      };
      "mitos/languages.toml" = {
        onChange = reload;
        source = tomlFormat.generate "mitos-languages.toml" helix.languages;
      };
      "mitos/themes/stylix.toml" = {
        onChange = reload;
        source = tomlFormat.generate "mitos-theme-stylix" theme;
      };
      "mitos/ignore" = {
        text = lib.concatStringsSep "\n" helix.ignores + "\n";
      };
      "mitos/snippets.toml" = {
        onChange = reload;
        text = snippets;
      };
      "mitos/runtime/dictionaries/ru_RU/ru_RU.aff".source = ruDict "aff";
      "mitos/runtime/dictionaries/ru_RU/ru_RU.dic".source = ruDict "dic";
    };
  };
}
