{
  lib,
  stdenv,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  pkg-config,
  shellcheck,
  libusb1,
  wineWow64Packages,
  winetricks,
  curl,
  unzip,
  python3,
  procps,
  xdg-user-dirs,
  binutils-unwrapped,
  coreutils,
  findutils,
  gnugrep,
  shims,
  version,
}:
stdenv.mkDerivation {
  pname = "funkeyone";
  inherit version;

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../70-funkeys-hub.rules
      ../packaging/files/extract-payload.py
      ../packaging/files/funkeyone.sh
      ../packaging/winebridge/bridge_unix.c
      ../packaging/winebridge/funkeyusbd.c
      ../packaging/winebridge/portalcheck.c
      ./funkeyone.sh
    ];
  };

  nativeBuildInputs = [makeWrapper copyDesktopItems pkg-config shellcheck];
  buildInputs = [libusb1];

  buildPhase = ''
    runHook preBuild
    usbFlags=$(pkg-config --cflags --libs libusb-1.0)
    $CC -O2 -o funkeyusbd packaging/winebridge/funkeyusbd.c packaging/winebridge/bridge_unix.c $usbFlags
    $CC -O2 -o funkeyone-portalcheck packaging/winebridge/portalcheck.c $usbFlags
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    shellcheck nix/funkeyone.sh
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    libexec=$out/libexec/funkeyone
    install -Dm755 -t $libexec funkeyusbd packaging/files/funkeyone.sh
    install -Dm644 -t $libexec packaging/files/extract-payload.py ${shims}/lib/*.dll
    install -Dm755 -t $out/bin funkeyone-portalcheck
    install -Dm755 nix/funkeyone.sh $out/bin/funkeyone
    install -Dm644 -t $out/lib/udev/rules.d 70-funkeys-hub.rules
    substituteInPlace $out/bin/funkeyone --subst-var-by libexec $libexec
    wrapProgram $out/bin/funkeyone --prefix PATH : ${
      lib.makeBinPath [
        wineWow64Packages.stable
        winetricks
        curl
        unzip
        python3
        procps
        xdg-user-dirs
        binutils-unwrapped
        coreutils
        findutils
        gnugrep
      ]
    }
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "funkeyone";
      desktopName = "U.B. Funkeys";
      comment = "Play U.B. Funkeys (FunkeyOne) under Wine";
      exec = "funkeyone";
      icon = "applications-games";
      categories = ["Game"];
      startupWMClass = "funkeyone.exe";
    })
  ];

  meta = {
    description = "U.B. Funkeys (FunkeyOne) under Wine, with USB portal support";
    homepage = "https://github.com/UberM1/funkey-one_linux";
    mainProgram = "funkeyone";
    platforms = ["x86_64-linux"];
  };
}
