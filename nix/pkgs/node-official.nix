# Официальная сборка Node.js с nodejs.org.
#
# Зачем: нативный аддон dsh (node-addon-require-builtin) ищет в машинном коде
# V8 конкретный байтовый шаблон геттера и узнаёт только официальные сборки.
# Node из nixpkgs собран с -fno-omit-frame-pointer / -mno-omit-leaf-frame-pointer,
# шаблон не совпадает — dsh падает с "Unsupported/no-getter" (обсуждение
# deepseek-harness#690). Поэтому для dsh берём официальный тарбол и правим
# ELF через autoPatchelf, чтобы он запускался на NixOS.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  zlib,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "node-official";
  version = "24.24.0";

  src = fetchurl {
    url = "https://nodejs.org/dist/v${finalAttrs.version}/node-v${finalAttrs.version}-linux-x64.tar.xz";
    hash = "sha256-4Y9iXFkJZ3OgjqvIieQam0SiZUeMo602RBtm+CFt3hc=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];

  # libstdc++/libgcc для node и zlib на случай динамической линковки
  buildInputs = [
    stdenv.cc.cc.lib
    zlib
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r . $out/
    runHook postInstall
  '';

  meta = {
    description = "Official Node.js build from nodejs.org (для dsh на NixOS)";
    homepage = "https://nodejs.org";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "node";
  };
})
