#!/usr/bin/env bash
# Compila Wine con el parche del selector de archivos del escritorio (xdg-desktop-portal)
# y lo deja listo para el usuario actual, sin tocar los archivos del sistema.
#
# Uso: ./instalar.sh            (vuelve a ejecutarlo tras actualizar Wine)
set -euo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
PARCHE="$AQUI/parche/portal-xdg-wine-11.22.patch"
FUENTES="${FUENTES:-$HOME/.local/src/wine-portal}"
COMPILACION="${COMPILACION:-$HOME/.local/src/wine-portal-build}"
DESTINO="${DESTINO:-$HOME/.local/opt/wine-portal}"
ENLACES="${ENLACES:-$HOME/.local/bin}"
ENTORNO="$HOME/.config/environment.d/wine-selector-kde.conf"
WINE_SISTEMA="${WINE_SISTEMA:-/usr/bin/wine}"
LIB_SISTEMA="${LIB_SISTEMA:-/usr/lib/wine}"
SHARE_SISTEMA="${SHARE_SISTEMA:-/usr/share/wine}"
PROGRAMAS=(wine wineserver wineboot winecfg winepath msiexec regedit notepad winefile)

paso() { printf '\n\033[1;33m==>\033[0m %s\n' "$*"; }
falla() { printf '\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

# --- Comprobaciones -----------------------------------------------------------------
[ -x "$WINE_SISTEMA" ] || falla "no encuentro Wine en $WINE_SISTEMA"
[ -d "$LIB_SISTEMA/x86_64-unix" ] || falla "no encuentro $LIB_SISTEMA/x86_64-unix (¿Wine de 64 bits/WoW64?)"
for h in git make gcc clang lld-link bison flex pkg-config; do
    command -v "$h" >/dev/null || falla "falta «$h» (en Arch: sudo pacman -S --needed base-devel git clang lld bison flex)"
done
pkg-config --exists dbus-1 || falla "faltan las cabeceras de D-Bus (paquete dbus)"

VERSION="$("$WINE_SISTEMA" --version | sed 's/^wine-//; s/ .*//')"
[ -n "$VERSION" ] || falla "no pude leer la versión de Wine"
paso "Wine del sistema: $VERSION"

# --- Código fuente de la misma versión, con el parche ------------------------------
if [ -d "$FUENTES/.git" ] && [ "$(git -C "$FUENTES" describe --tags --abbrev=0 2>/dev/null)" != "wine-$VERSION" ]; then
    paso "El código guardado es de otra versión; lo descargo de nuevo"
    rm -rf "$FUENTES" "$COMPILACION"
fi
if [ ! -d "$FUENTES/.git" ]; then
    paso "Descargando el código de Wine $VERSION"
    mkdir -p "$(dirname "$FUENTES")"
    git clone -q --depth 1 --branch "wine-$VERSION" https://gitlab.winehq.org/wine/wine.git "$FUENTES"
fi
if [ -f "$FUENTES/dlls/comdlg32/portal_dbus.c" ]; then
    paso "El parche ya está aplicado"
else
    paso "Aplicando el parche"
    git -C "$FUENTES" apply --3way "$PARCHE" \
        || falla "el parche no entra limpio en Wine $VERSION (está hecho para 11.22); hay que adaptarlo"
fi

# --- Compilar solo comdlg32 y shell32 ------------------------------------------------
if [ ! -f "$COMPILACION/Makefile" ]; then
    paso "Configurando (tarda un par de minutos)"
    mkdir -p "$COMPILACION"
    (cd "$COMPILACION" && "$FUENTES/configure" -q --enable-archs=i386,x86_64 --disable-tests \
        --without-x --without-freetype --without-gstreamer --without-cups --without-sane \
        --without-gphoto --without-pcap --without-usb --without-v4l2 --without-pulse --without-alsa \
        --without-oss --without-vulkan --without-opencl --without-wayland --without-gnutls \
        --without-sdl --without-capi --without-ffmpeg >/dev/null)
fi
paso "Compilando comdlg32 y shell32"
make -C "$COMPILACION" -j"$(nproc)" dlls/comdlg32/all dlls/shell32/all > "$COMPILACION/compilacion.log" 2>&1 \
    || falla "falló la compilación; mira $COMPILACION/compilacion.log"

# --- Copia privada de Wine con las piezas nuevas -------------------------------------
# (WINEDLLPATH no sirve: Wine carga siempre antes las DLL de su propia carpeta.)
paso "Creando la copia de Wine en $DESTINO"
rm -rf "$DESTINO.nuevo"
mkdir -p "$DESTINO.nuevo/bin" "$DESTINO.nuevo/lib" "$DESTINO.nuevo/share"
cp -a "$LIB_SISTEMA" "$DESTINO.nuevo/lib/wine"
cp -a "$SHARE_SISTEMA" "$DESTINO.nuevo/share/wine"
for p in "${PROGRAMAS[@]}"; do
    [ -e "$(dirname "$WINE_SISTEMA")/$p" ] && cp -a "$(dirname "$WINE_SISTEMA")/$p" "$DESTINO.nuevo/bin/"
done
B="$COMPILACION/dlls"
L="$DESTINO.nuevo/lib/wine"
cp "$B/comdlg32/comdlg32.so" "$L/x86_64-unix/"
cp "$B/comdlg32/x86_64-windows/comdlg32.dll" "$B/shell32/x86_64-windows/shell32.dll" "$L/x86_64-windows/"
if [ -d "$L/i386-windows" ]; then
    cp "$B/comdlg32/i386-windows/comdlg32.dll" "$B/shell32/i386-windows/shell32.dll" "$L/i386-windows/"
fi
echo "$VERSION" > "$DESTINO.nuevo/VERSION"
rm -rf "$DESTINO"
mv "$DESTINO.nuevo" "$DESTINO"

# --- Activarlo ------------------------------------------------------------------------
paso "Enlazando los programas en $ENLACES"
mkdir -p "$ENLACES"
for p in "${PROGRAMAS[@]}"; do
    [ -e "$DESTINO/bin/$p" ] && ln -sfn "$DESTINO/bin/$p" "$ENLACES/$p"
done

mkdir -p "$(dirname "$ENTORNO")"
cat > "$ENTORNO" <<'EOF'
# wine-selector-kde: usar siempre el selector de archivos del escritorio en programas de Windows.
# Sin esto el parche solo lo usa en diálogos «sencillos» (Qt y muchos otros seguirían con el de Wine).
WINE_FORCE_PORTAL=1
EOF
systemctl --user set-environment WINE_FORCE_PORTAL=1 2>/dev/null || true

case ":$PATH:" in
    *":$ENLACES:"*) ;;
    *) echo "Aviso: $ENLACES no está en tu PATH; añádelo antes de /usr/bin." ;;
esac
if [ "$(command -v wine)" != "$ENLACES/wine" ]; then
    echo "Aviso: «wine» todavía apunta a $(command -v wine); revisa el orden de tu PATH."
fi

paso "Listo. Cierra sesión y vuelve a entrar para que lo usen también los programas del menú."
