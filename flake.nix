{
  description = "moi Linux x64 desktop development";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      devShells.${system}.default = pkgs.mkShell {
        nativeBuildInputs = with pkgs; [
          bash coreutils curl git gnutar gzip unzip gnumake cmake ninja
          pkg-config shaderc wayland-scanner
        ];
        buildInputs = with pkgs; [
          openssl zlib lz4 pango fontconfig glib at-spi2-core gtk3
          libx11 libxext libxrandr libxcursor libxfixes libxi libxscrnsaver libxtst
          wayland wayland-protocols libxkbcommon libdecor libdrm mesa
          libglvnd vulkan-loader alsa-lib libpulseaudio
        ];
        # A dev shell also works on hosts without a system font directory.
        FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
      };
    };
}
