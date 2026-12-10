self: {
  config,
  lib,
  pkgs,
  ...
}: let
  funkeyone = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
in {
  options.programs.funkeyone.enable =
    lib.mkEnableOption "U.B. Funkeys (FunkeyOne) under Wine, with access to the USB portal";

  config = lib.mkIf config.programs.funkeyone.enable {
    environment.systemPackages = [funkeyone];
    services.udev.packages = [funkeyone];
  };
}
