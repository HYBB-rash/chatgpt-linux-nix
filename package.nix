{
  lib,
  stdenv,
  fetchurl,
  asar,
  dpkg,
  makeWrapper,
  patchelf,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  coreutils,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  git,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  libdrm,
  libgbm,
  libglvnd,
  libnotify,
  libusb1,
  libX11,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libXrandr,
  libxcb,
  libxkbcommon,
  mesa,
  nspr,
  nss,
  pango,
  pipewire,
  qt5,
  qt6,
  systemd,
  trash-cli,
  xdg-utils,
  zlib,
}:

let
  runtimeLibraries = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libglvnd
    libnotify
    libusb1
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libxcb
    libxkbcommon
    mesa
    nspr
    nss
    pango
    pipewire
    qt5.qtbase
    qt6.qtbase
    stdenv.cc.cc.lib
    stdenv.cc.libc
    systemd
    zlib
  ];

  gsettingsSchemaDataDirs =
    lib.concatMapStringsSep ":"
      (package: lib.removeSuffix "/glib-2.0/schemas" (glib.getSchemaPath package))
      [
        gsettings-desktop-schemas
        gtk3
      ];
in
stdenv.mkDerivation {
  pname = "chatgpt";
  version = "26.803.81509";

  # OpenAI currently exposes a rolling `latest` URL. The fixed hash pins the
  # exact preview build even after that URL starts serving a newer release.
  src = fetchurl {
    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb";
    hash = "sha256-qb+Ro2j598Tuo4CCqfuPtGuNAFtxmm13FdLloZgsOOs=";
  };

  nativeBuildInputs = [
    asar
    dpkg
    makeWrapper
    patchelf
  ];

  unpackPhase = "dpkg-deb -x $src .";

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin"
    cp -a usr/lib usr/share "$out/"

    # The preview's Git watcher aborts Electron while initializing repositories
    # from existing desktop state. Force its built-in recovery path until the
    # upstream Linux build handles watcher failures without terminating the app.
    asar extract "$out/lib/chatgpt/resources/app.asar" app-asar
    substituteInPlace app-asar/.vite/build/worker.js \
      --replace-fail \
        'async start(){if(this.logger.info(`Starting git repo watcher`),this.watchTargets.length>0){' \
        'async start(){if(this.logger.info(`Git repo watcher using recovery mode`),this.options.onRequiresRecoveryChanged(!0),!0)return;if(this.watchTargets.length>0){'
    asar pack --unpack-dir node_modules app-asar patched-app.asar
    install -m 0644 patched-app.asar "$out/lib/chatgpt/resources/app.asar"
    cp -a patched-app.asar.unpacked/. "$out/lib/chatgpt/resources/app.asar.unpacked/"

    patchShebangs "$out/lib/chatgpt/codex-launcher"

    dynamicLinker="$(cat ${stdenv.cc}/nix-support/dynamic-linker)"
    for executable in \
      "$out/lib/chatgpt/ChatGPT" \
      "$out/lib/chatgpt/browser_crashpad_handler" \
      "$out/lib/chatgpt/resources/cua_node/bin/node" \
      "$out/lib/chatgpt/resources/cua_node/lib/node_modules/@oai/sky/bin/linux/sky_linux_x64" \
      "$out/lib/chatgpt/resources/plugins/openai-bundled/plugins/browser/extension-host/linux/x64/extension-host" \
      "$out/lib/chatgpt/resources/plugins/openai-bundled/plugins/chrome/extension-host/linux/x64/extension-host"; do
      if [ -f "$executable" ]; then
        patchelf --set-interpreter "$dynamicLinker" "$executable"
      fi
    done

    makeWrapper "$out/lib/chatgpt/codex-launcher" "$out/bin/chatgpt" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibraries} \
      --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          git
          trash-cli
          xdg-utils
        ]
      } \
      --set-default ALSA_PLUGIN_DIR ${pipewire}/lib/alsa-lib \
      --prefix XDG_DATA_DIRS : ${gsettingsSchemaDataDirs}

    substituteInPlace "$out/share/applications/chatgpt.desktop" \
      --replace-fail "Exec=chatgpt %U" "Exec=$out/bin/chatgpt %U"

    runHook postInstall
  '';

  meta = {
    description = "Personal-use Nix package for the OpenAI ChatGPT and Codex desktop preview";
    homepage = "https://openai.com/index/introducing-the-codex-app/";
    license = lib.licenses.unfree;
    mainProgram = "chatgpt";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
