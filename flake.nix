{
  description = "Open City Builder — native Linux build of a 2003 city-building game decompilation (needs your own game data)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      llvm = pkgs.llvmPackages;
      inherit (pkgs) lib;

      src = pkgs.fetchFromGitHub {
        owner = "codingncaffeine";
        repo = "Open-City-Builder";
        rev = "527af93126e590b3923f2de2123ca10f74be9c1c";
        hash = "sha256-t8XWNJ+vvSKb0vCwAprWiIcUMtsg8badfRaBPQogB3w=";
      };

      # The game binary. The project has no CMake/Make build: it compiles with
      # scripts/build_linux_game.sh, which shells out to clang++, pkg-config,
      # glslangValidator and xxd, and builds the bundled Lua 5.0.2 as a static lib.
      game = pkgs.stdenv.mkDerivation {
        pname = "open-city-builder";
        version = "unstable-2026-12-14";
        inherit src;

        nativeBuildInputs = [
          llvm.libcxxClang
          llvm.bintools
          pkgs.pkg-config
          pkgs.glslang
          pkgs.xxd
        ];

        buildInputs = [
          pkgs.sdl3
          pkgs.libepoxy
          pkgs.freetype
          pkgs.libpng
          pkgs.libjpeg_turbo
          pkgs.libmpg123
          pkgs.zlib
          pkgs.vulkan-headers
          pkgs.ffmpeg
          llvm.libcxx
        ];

        buildPhase = ''
          runHook preBuild
          cd native
          JOBS="''${NIX_BUILD_CORES:-2}" \
          OCB_VERSION="dev" \
          OCB_BUILD_ID="nix" \
          bash scripts/build_linux_game.sh fast
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall
          install -Dm755 build/sc4_game_linux "$out/libexec/open-city-builder/sc4_game_linux"
          install -Dm644 ../LICENSE "$out/share/licenses/open-city-builder/LICENSE"
          runHook postInstall
        '';

        meta = with lib; {
          description = "Native Linux rebuild of a classic 2003 city-building game";
          homepage = "https://github.com/codingncaffeine/Open-City-Builder";
          license = licenses.gpl3Plus;
          platforms = [ "x86_64-linux" ];
          mainProgram = "open-city-builder";
        };
      };

      # The GUI launcher (Avalonia, .NET 10), built from source with a locked NuGet set.
      launcher = pkgs.buildDotnetModule {
        pname = "open-city-builder-launcher";
        version = "0.1.2";
        inherit src;
        projectFile = "launcher/OpenCityBuilder.Launcher.csproj";
        nugetDeps = ./nuget-deps.json;
        dotnet-sdk = pkgs.dotnetCorePackages.sdk_10_0;
        runtimeDeps = with pkgs; [
          libX11 libXext libXrandr libXi libXcursor libXxf86vm libICE libSM
          fontconfig freetype libGL wayland libxkbcommon vulkan-loader
        ];
        meta = with lib; {
          description = "Open City Builder launcher (Avalonia)";
          homepage = "https://github.com/codingncaffeine/Open-City-Builder";
          license = licenses.gpl3Plus;
          platforms = [ "x86_64-linux" ];
          mainProgram = "open-city-builder";
        };
      };
    in {
      packages.${system} = {
        inherit game launcher;

        default = pkgs.stdenvNoCC.mkDerivation {
          pname = "open-city-builder";
          version = "0.1.2";
          dontUnpack = true;

          nativeBuildInputs = [ pkgs.makeWrapper ];

          installPhase = ''
            runHook preInstall
            mkdir -p $out/bin $out/libexec/open-city-builder \
              $out/share/applications $out/share/icons/hicolor/256x256/apps \
              $out/share/licenses/open-city-builder

            install -Dm755 ${game}/libexec/open-city-builder/sc4_game_linux \
              $out/libexec/open-city-builder/sc4_game_linux
            install -Dm644 ${game}/share/licenses/open-city-builder/LICENSE \
              $out/share/licenses/open-city-builder/LICENSE

            # GUI launcher; it starts the game binary named by OCB_GAME_BINARY.
            makeWrapper ${launcher}/bin/open-city-builder $out/bin/open-city-builder \
              --set OCB_GAME_BINARY $out/libexec/open-city-builder/sc4_game_linux \
              --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ pkgs.libGL pkgs.vulkan-loader ]}"

            # Launcherless entry point: open-city-builder-game /path/to/game/folder [args]
            cat > $out/bin/open-city-builder-game <<EOF
            #!/bin/sh
            # The folder is your own installed copy of the game (version 1.1.641):
            # SimCity_*.dat, Fonts/, Regions/ ...
            export LD_LIBRARY_PATH="${lib.makeLibraryPath [ pkgs.libGL pkgs.vulkan-loader ]}\''${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
            if [ \$# -eq 0 ]; then
              echo "usage: open-city-builder-game /path/to/game/folder [game arguments...]" >&2
              exit 2
            fi
            if [ -d "\$1" ]; then
              SC4_GAME_DIR="\$(cd "\$1" && pwd)"
              export SC4_GAME_DIR
              shift
            fi
            exec $out/libexec/open-city-builder/sc4_game_linux "\$@"
            EOF
            chmod +x $out/bin/open-city-builder-game

            install -Dm644 ${src}/packaging/open-city-builder.desktop \
              $out/share/applications/io.github.codingncaffeine.OpenCityBuilder.desktop
            install -Dm644 ${src}/art/logo-256.png \
              $out/share/icons/hicolor/256x256/apps/io.github.codingncaffeine.OpenCityBuilder.png
            runHook postInstall
          '';

          meta = game.meta // {
            description = "Native Linux rebuild of a classic 2003 city-building game (with GUI launcher)";
            mainProgram = "open-city-builder";
          };
        };
      };

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/open-city-builder";
      };
    };
}
