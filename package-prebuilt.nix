{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  glib,
  makeWrapper,
  patchelf,
  zstd,
  gnutar,
  boost,
  libglvnd,
  mesa,
  libgbm ? mesa,
  libdrm,
  vulkan-loader,
  wayland,
  libinput,
  seatd,
  systemdLibs,
  libxkbcommon,
  xorg,
  libdisplay-info,
  harfbuzz,
  icu,
  fontconfig,
  freetype,
  zlib,
  libpng,
  libwebp,
  libjpeg,
  libjpeg8,
  libepoxy,
  spirv-tools,
  expat,
  pipewire,
  qt6,
  linux-pam,
  poppler,
  cairo,
  curl,
  libxml2,
  ffmpeg,
  withQtCuarzo ? true,
  withPortal ? true,
  withDoorman ? true,
  withLevelsPro ? true,
  withAudioBox ? true,
  withRetina ? true,
  withCalendar ? true,
  withContacts ? true,
  withReminders ? true,
  withMail ? true,
  withIconTheme ? true,
}:

let
  manifest = builtins.fromJSON (builtins.readFile ./prebuilt-arch.json);

  excludedPackages =
    lib.optional (!withQtCuarzo) "cz-qtcuarzo"
    ++ lib.optional (!withPortal) "xdg-desktop-portal-cz"
    ++ lib.optional (!withDoorman) "cz-doorman"
    ++ lib.optional (!withLevelsPro) "cz-levels-pro"
    ++ lib.optional (!withAudioBox) "cz-audiobox"
    ++ lib.optional (!withRetina) "cz-retina"
    ++ lib.optional (!withCalendar) "cz-calendar"
    ++ lib.optional (!withContacts) "cz-contacts"
    ++ lib.optional (!withReminders) "cz-reminders"
    ++ lib.optional (!withMail) "cz-mail"
    ++ lib.optional (!withIconTheme) "cz-icon-theme";

  selectedPackages = lib.filterAttrs (
    name: _: name != "cuarzo-desktop" && !(builtins.elem name excludedPackages)
  ) manifest.packages;

  fetchedTarballs = lib.mapAttrsToList (
    name: info:
    fetchurl {
      url = "${manifest.baseUrl}/${info.filename}";
      inherit (info) sha256;
    }
  ) selectedPackages;
in
stdenv.mkDerivation {
  pname = "cuarzo-prebuilt";
  version = "0.1.0";

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontWrapQtApps = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    patchelf
    zstd
    gnutar
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    boost
    libglvnd
    mesa
    libgbm
    libdrm
    vulkan-loader
    wayland
    libinput
    seatd
    systemdLibs
    libxkbcommon
    xorg.libXcursor
    libdisplay-info
    harfbuzz
    icu
    fontconfig
    freetype
    zlib
    libpng
    libwebp
    libjpeg
    libjpeg8
    libepoxy
    spirv-tools
    expat
    curl
    libxml2
    ffmpeg
  ]
  ++ lib.optionals withQtCuarzo [ qt6.qtbase ]
  ++ lib.optionals (withPortal || withLevelsPro) [ pipewire ]
  ++ lib.optionals withDoorman [ linux-pam ]
  ++ lib.optionals withRetina [ poppler cairo ];

  # NVENC / NVIDIA libs are loaded optionally or provided by hardware.graphics drivers
  autoPatchelfIgnoreMissingDeps = [
    "libcuda.so.1"
    "libnvidia-encode.so.1"
    "libnvcuvid.so.1"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out" tmp_extract
    for pkg in ${lib.escapeShellArgs fetchedTarballs}; do
      echo "Extracting $(basename "$pkg")..."
      tar --zstd -xf "$pkg" -C tmp_extract \
        --exclude='.BUILDINFO' \
        --exclude='.MTREE' \
        --exclude='.PKGINFO' \
        --exclude='.INSTALL'
    done

    if [ -d tmp_extract/usr ]; then
      cp -a tmp_extract/usr/. "$out/"
    fi
    if [ -d tmp_extract/etc ]; then
      mkdir -p "$out/etc"
      cp -a tmp_extract/etc/. "$out/etc/"
    fi
    rm -rf tmp_extract

    # NixOS Qt6 looks for plugins under lib/qt-6/plugins
    if [ -d "$out/lib/qt6" ] && [ ! -e "$out/lib/qt-6" ]; then
      mv "$out/lib/qt6" "$out/lib/qt-6"
    fi

    # Rewrite hardcoded /usr paths in systemd units, D-Bus services, desktop files, and pkg-config
    for f in \
      "$out"/lib/systemd/user/*.service \
      "$out"/share/dbus-1/services/*.service \
      "$out"/share/wayland-sessions/*.desktop \
      "$out"/lib/pkgconfig/*.pc
    do
      if [ -f "$f" ]; then
        substituteInPlace "$f" \
          --replace-quiet "/usr/lib/" "$out/lib/" \
          --replace-quiet "/usr/bin/" "$out/bin/" \
          --replace-quiet "/usr/share/" "$out/share/" \
          --replace-quiet "prefix=/usr" "prefix=$out"
      fi
    done

    # Also fix cuarzo-session script if it references /usr/lib or /usr/bin
    if [ -f "$out/bin/cuarzo-session" ]; then
      substituteInPlace "$out/bin/cuarzo-session" \
        --replace-quiet "/usr/lib/" "$out/lib/" \
        --replace-quiet "/usr/bin/" "$out/bin/"
    fi

    # Arch's spirv-tools provides libSPIRV-Tools.so, whereas nixpkgs provides libSPIRV-Tools-shared.so
    if [ -e "$out/lib/libcz-skia.so.0" ]; then
      patchelf --replace-needed libSPIRV-Tools.so libSPIRV-Tools-shared.so "$out/lib/libcz-skia.so.0"
    fi

    # Ensure compositor and session launcher can always find shell binaries and gsettings
    for bin in cz-crystals cuarzo-session; do
      if [ -f "$out/bin/$bin" ]; then
        wrapProgram "$out/bin/$bin" \
          --prefix PATH : "$out/bin:${lib.makeBinPath [ glib ]}"
      fi
    done

    runHook postInstall
  '';

  passthru.providedSessions = [ "cuarzo" ];

  meta = with lib; {
    description = "The Cuarzo Framework and Desktop Environment (prebuilt OBS Arch packages)";
    homepage = "https://github.com/CuarzoSoftware/Cuarzo";
    license = licenses.lgpl21Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "cuarzo-session";
  };
}
