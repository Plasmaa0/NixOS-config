{...}: {
  flake.homeModules.dev-python = {pkgs, ...}: {
    home.packages = with pkgs; [
      ((python3.override {
          enableOptimizations = true;
          reproducibleBuild = false;
        })
        .withPackages (ppkgs:
          with ppkgs; [
            numpy
            matplotlib
            tabulate
            sympy
            scipy
            seaborn
            pandas
            # Noctalia wallpaper_depth plugin: on NixOS it imports numpy,
            # onnxruntime and PIL from the system python3 instead of making a
            # venv (onnxruntime wheels are not FHS-venv compatible).
            onnxruntime
            pillow
          ]))
    ];
  };
}
