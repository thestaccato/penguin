{
  description = "Penguin file manager - C++20 / Qt6 / QML development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            # Build toolchain
            gcc14
            cmake
            ninja
            pkg-config
            ccache

            # Qt 6 - core
            qt6.qtbase
            # Qt 6 - QML / Quick (Qt Quick Controls 2 is bundled in qtdeclarative)
            qt6.qtdeclarative
            qt6.qtsvg
            qt6.qt5compat
            qt6.qtimageformats
            qt6.qttools

            # Lua scripting
            lua5_4
            luajit

            # Dev / debugging / profiling
            gdb
            lldb
            valgrind
            strace

            # System integration for a file manager
            xdg-utils
            libnotify
            dbus

            # QML development tooling
            (writeShellScriptBin "qml-lint" ''
              exec ${qt6.qtdeclarative}/bin/qmllint "$@"
            '')
          ];

          env = {
            # Make QML modules discoverable from the nix store
            QML2_IMPORT_PATH =
              let
                qmlPaths = builtins.map (p: "${p}/${pkgs.qt6.qtbase.qtQmlPrefix}") [
                  pkgs.qt6.qtdeclarative
                  pkgs.qt6.qtsvg
                  pkgs.qt6.qt5compat
                ];
              in
              builtins.concatStringsSep ":" qmlPaths;
            QT_PLUGIN_PATH = "${pkgs.qt6.qtbase}/${pkgs.qt6.qtbase.qtPluginPrefix}";
            QT_QPA_PLATFORM_PLUGIN_PATH = "${pkgs.qt6.qtbase}/${pkgs.qt6.qtbase.qtPluginPrefix}/platforms";
            LD_LIBRARY_PATH =
              let
                libPaths = builtins.map (p: "${p}/lib") [
                  pkgs.qt6.qtbase
                  pkgs.qt6.qtdeclarative
                  pkgs.qt6.qtsvg
                  pkgs.qt6.qt5compat
                  pkgs.lua5_4
                ];
              in
              builtins.concatStringsSep ":" libPaths;
            NIXPKGS_ALLOW_UNFREE = "1";
            # Qt >= 6.11 suppresses qWarning/qDebug when stderr is not a TTY.
            # Force it so QML warnings always show during development.
            QT_FORCE_STDERR_LOGGING = "1";
          };

          shellHook = ''
            echo ""
            echo "== Penguin file manager dev environment =="
            echo "  gcc:  $(gcc --version | head -n1)"
            echo "  cmake: $(cmake --version | head -n1)"
            echo "  Qt6:  ${pkgs.qt6.qtbase.version}"
            echo ""
            echo "Build:"
            echo "  cmake --preset default"
            echo "  cmake --build build -j$(nproc)"
            echo ""
          '';
        };
      });
}
