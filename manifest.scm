;; Run guix shell -m manifest.scm at the checkout root.
(use-modules (guix profiles) (gnu packages))

(specifications->manifest
 '("bash" "coreutils" "findutils" "grep" "sed" "gawk" "diffutils"
   "curl" "nss-certs" "git" "tar" "gzip" "unzip"
   "gcc-toolchain" "make" "cmake" "ninja" "pkg-config" "shaderc"
   "openssl" "zlib" "lz4" "pango" "fontconfig" "font-dejavu"
   "glib" "at-spi2-core" "gtk+@3"
   "libx11" "libxext" "libxrandr" "libxcursor" "libxfixes" "libxi"
   "libxscrnsaver" "libxtst" "wayland" "wayland-protocols" "libxkbcommon"
   "libdecor" "libdrm" "mesa" "libglvnd" "vulkan-loader" "alsa-lib" "pulseaudio"))
