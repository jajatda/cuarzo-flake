{
  lib,
  stdenv,
  src,
  meson,
  ninja,
  pkg-config,
  cmake,
  shaderc,
  wayland-scanner,
  boost,
  libglvnd,
  mesa,
  libgbm ? mesa,
  libdrm,
  vulkan-loader,
  vulkan-headers,
  wayland,
  wayland-protocols,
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
  nv-codec-headers-12 ? null,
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
  boolFlag = name: val: "-D${name}=${if val then "true" else "false"}";
in
stdenv.mkDerivation {
  pname = "cuarzo";
  version = "0.1.0";

  inherit src;

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    cmake
    shaderc
    wayland-scanner
  ] ++ lib.optionals withQtCuarzo [
    qt6.wrapQtAppsHook
  ];

  # We only build a Qt platform theme plugin (shared_module), not Qt executables
  dontWrapQtApps = true;

  buildInputs = [
    boost
    libglvnd
    mesa
    libgbm
    libdrm
    vulkan-loader
    vulkan-headers
    wayland
    wayland-protocols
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
  ++ lib.optionals withRetina [ poppler cairo ]
  ++ lib.optionals (stdenv.hostPlatform.isx86_64 && nv-codec-headers-12 != null) [ nv-codec-headers-12 ];

  postPatch = ''
    # QtCuarzo queries qmake6 for QT_INSTALL_PLUGINS, which points to the read-only
    # qtbase store path on NixOS. Install into $out/lib/qt-6/plugins instead.
    if [ -f subprojects/cz-qtcuarzo/meson.build ]; then
      substituteInPlace subprojects/cz-qtcuarzo/meson.build \
        --replace-fail "plugins_dir = run_command(qmake, '-query', 'QT_INSTALL_PLUGINS', check : true).stdout().strip()" \
                       "plugins_dir = get_option('libdir') / 'qt-6' / 'plugins'" \
        --replace-fail "plugins_dir = get_option('libdir') / 'qt6' / 'plugins'" \
                       "plugins_dir = get_option('libdir') / 'qt-6' / 'plugins'"
    fi
  '';

  mesonFlags = [
    "--wrap-mode=forcefallback"
    "--sysconfdir=etc"
    "-Dcz-portal:portal_data_dir=${placeholder "out"}/share/xdg-desktop-portal"
    (boolFlag "with_qtcuarzo" withQtCuarzo)
    (boolFlag "with_portal" withPortal)
    (boolFlag "with_doorman" withDoorman)
    (boolFlag "with_levels_pro" withLevelsPro)
    (boolFlag "with_audiobox" withAudioBox)
    (boolFlag "with_retina" withRetina)
    (boolFlag "with_calendar" withCalendar)
    (boolFlag "with_contacts" withContacts)
    (boolFlag "with_reminders" withReminders)
    (boolFlag "with_mail" withMail)
    (boolFlag "with_icon_theme" withIconTheme)
  ];

  # CMake is only used by some subproject checks; disable meson's cmake phase
  dontUseCmakeConfigure = true;

  passthru.providedSessions = [ "cuarzo" ];

  meta = with lib; {
    description = "The Cuarzo Framework and Desktop Environment for Wayland";
    homepage = "https://github.com/CuarzoSoftware/Cuarzo";
    license = licenses.lgpl21Only;
    platforms = platforms.linux;
    mainProgram = "cuarzo-session";
  };
}
