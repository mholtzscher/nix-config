{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmono-nerd";
  version = "1.001";

  # Hash is the release asset's GitHub digest; scripts/updates/update-openmono-nerd.sh refreshes it.
  src = fetchurl {
    url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMonoNerd-${finalAttrs.version}.zip";
    hash = "sha256-HOQfwJ7BgCROzBwV0B2it1X+SRKMR5ZLiiPnYx3A5mc=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "OpenMonoNerd-${finalAttrs.version}";

  installPhase = ''
    runHook preInstall
    install -Dm644 -t "$out/share/fonts/truetype" ttf/*.ttf
    install -Dm644 -t "$out/share/licenses/openmono-nerd" OFL.txt licenses/*.txt
    runHook postInstall
  '';

  meta = {
    description = "OpenMono with Nerd Font icons (family \"OpenMono Nerd\")";
    homepage = "https://openmono.com";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
