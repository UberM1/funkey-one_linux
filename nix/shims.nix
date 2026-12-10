{
  lib,
  stdenv,
  version,
}:
stdenv.mkDerivation {
  pname = "funkeyone-shims";
  inherit version;

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../wineflash
      ../wineninput
      ../packaging/winebridge/libusb_pe.c
    ];
  };

  buildPhase = ''
    runHook preBuild
    $CC -shared -O2 -Wall -o flashshim.dll wineflash/flashshim.c wineflash/flashshim.def \
      -luuid -lole32 -Wl,--enable-stdcall-fixup -static-libgcc
    $CC -shared -O2 -Wall -o ninput.dll wineninput/ninputstub.c wineninput/ninput.def -static-libgcc
    $CC -shared -O2 -o libusb-1.0.dll packaging/winebridge/libusb_pe.c -lws2_32 -static-libgcc
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/lib flashshim.dll ninput.dll libusb-1.0.dll
    runHook postInstall
  '';

  meta = {
    description = "PE shims that let the FunkeyOne client run under Wine";
    homepage = "https://github.com/UberM1/funkey-one_linux";
    platforms = lib.platforms.windows;
  };
}
