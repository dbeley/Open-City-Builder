# Nix flake

This flake packages Open City Builder for NixOS / `x86_64-linux`: the C++ game
binary and the Avalonia (.NET 10) GUI launcher, built from source.

Open City Builder ships **no game data**. You must point it at your own legally
purchased copy (PC release 1.1.641 — GOG, Steam or disc), which it only reads.

## Outputs

- `packages.x86_64-linux.default` — combined package: GUI launcher
  (`bin/open-city-builder`), game binary (`bin/open-city-builder-game`), desktop
  entry and icon.
- `packages.x86_64-linux.game` — the C++ game binary build only.
- `packages.x86_64-linux.launcher` — the Avalonia launcher only.
- `apps.x86_64-linux.default` — `nix run`.

## Usage

```bash
nix build github:dbeley/Open-City-Builder   # or: nix build .   in this checkout
./result/bin/open-city-builder              # GUI launcher

# Without the GUI launcher:
./result/bin/open-city-builder-game "/path/to/SimCity 4/folder" [game args...]
```

In a NixOS configuration:

```nix
environment.systemPackages = [
  inputs.open-city-builder.packages.${pkgs.system}.default
];
```

The launcher finds Steam installs automatically (native, Flatpak and Snap Steam
libraries, extra libraries from `libraryfolders.vdf`, plus Wine/Lutris/Heroic
prefixes and Heroic GOG installs). A folder counts when it has `SimCity_1.dat`
and `Apps/SimCity 4.exe`. You can also pick the folder manually.

The game reads plugins from `<game folder>/Plugins` and from the Linux user
folder `$XDG_DATA_HOME/open-city-builder/SimCity 4/Plugins` (default
`~/.local/share/open-city-builder/SimCity 4/Plugins`, or the chosen save folder).
SC4PAC profiles pointing at a Wine prefix's `Documents/SimCity 4/Plugins` are not
picked up automatically — point SC4PAC at `<game folder>/Plugins` or link the
folder into the XDG path. Windows DLL code plugins only work where Open City
Builder reimplements them natively (NAM 50, CAM's `SC4SIM.dll`, and a few memo
DLLs); database `.dat` plugins load like the PC release.

## How it is built

- **Game** (`packages.game`): upstream has no CMake/Makefile build; the flake
  drives `native/scripts/build_linux_game.sh` with clang + libc++ from nixpkgs,
  pkg-config libraries (SDL3, libepoxy, FreeType, libpng, libjpeg-turbo,
  libmpg123, optional FFmpeg), glslang for the Vulkan SPIR-V shaders, and xxd for
  generated includes. The bundled Lua 5.0.2 is compiled statically by the script.
  The source is pinned to upstream commit
  `527af93126e590b3923f2de2123ca10f74be9c1c` in `flake.nix`.
- **Launcher** (`packages.launcher`): built with `buildDotnetModule` and the
  NuGet lockfile in `nuget-deps.json` (Avalonia 12.1.4, .NET 10). Regenerate the
  lockfile after updating the pinned rev:

  ```bash
  nix build .#launcher.fetch-deps -o fetch-deps
  ./fetch-deps "$PWD/nuget-deps.json"
  ```

Build time for the game is roughly 1 h 20 min on a 2-core machine (1020 C++
translation units at `-O1 -g`).
