{
  description = "Kikite - Native Wayland & Vulkan music player for OpenSubsonic, Onzoku, and local folders";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      version = "0.0.92";

      sources = {
        x86_64-linux = {
          asset = "kikite-linux-x64.tar.gz";
          # Update with: nix-prefetch-url https://github.com/Pulsar-DT/kikite/releases/download/v<ver>/kikite-linux-x64.tar.gz
          hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
        };
        aarch64-linux = {
          asset = "kikite-linux-arm64.tar.gz";
          hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
        };
      };

      supportedSystems = builtins.attrNames sources;
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system: f system);

      mkKikite = pkgs: system:
        let
          srcInfo = sources.${system};
        in
        pkgs.stdenv.mkDerivation {
          pname = "kikite";
          inherit version;

          src = pkgs.fetchurl {
            url = "https://github.com/Pulsar-DT/kikite/releases/download/v${version}/${srcInfo.asset}";
            hash = srcInfo.hash;
          };

          sourceRoot = ".";

          nativeBuildInputs = [
            pkgs.autoPatchelfHook
            pkgs.makeWrapper
          ];

          buildInputs = [
            pkgs.fontconfig
            pkgs.libdrm
            pkgs.libxkbcommon
            pkgs.mpv-unwrapped
            pkgs.stdenv.cc.cc.lib
            pkgs.vulkan-loader
            pkgs.wayland
          ];

          runtimeDependencies = [
            pkgs.vulkan-loader
            pkgs.libglvnd
          ];

          # Never strip Dart AOT ELF snapshots (libapp.so).
          dontStrip = true;
          dontBuild = true;

          installPhase = ''
            runHook preInstall

            install -dm755 "$out/lib/kikite" "$out/bin"
            install -Dm755 kikite "$out/lib/kikite/kikite"
            cp -a lib data "$out/lib/kikite/"

            makeWrapper "$out/lib/kikite/kikite" "$out/bin/kikite" \
              --prefix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath [
                pkgs.vulkan-loader
                pkgs.mpv-unwrapped
                pkgs.wayland
                pkgs.libxkbcommon
                pkgs.libdrm
                pkgs.fontconfig
              ]}"

            install -Dm644 kikite.desktop \
              "$out/share/applications/com.pulsar.kikite.desktop"
            install -Dm644 ${./linux/packaging/com.pulsar.kikite.appdata.xml} \
              "$out/share/metainfo/com.pulsar.kikite.metainfo.xml"
            install -Dm644 kikite.png \
              "$out/share/icons/hicolor/256x256/apps/kikite.png"
            install -Dm644 kikite.svg \
              "$out/share/icons/hicolor/scalable/apps/kikite.svg"
            install -Dm644 ${./LICENSE} \
              "$out/share/licenses/kikite/LICENSE"

            runHook postInstall
          '';

          meta = with pkgs.lib; {
            description = "Native Wayland & Vulkan music player for OpenSubsonic, Onzoku, and local folders";
            homepage = "https://github.com/Pulsar-DT/kikite";
            license = licenses.gpl3Only;
            platforms = supportedSystems;
            mainProgram = "kikite";
          };
        };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          kikite = mkKikite pkgs system;
          default = mkKikite pkgs system;
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/kikite";
        };
      });

      overlays.default = final: prev: {
        kikite = mkKikite final final.stdenv.hostPlatform.system;
      };
    };
}
