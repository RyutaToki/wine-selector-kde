#!/usr/bin/env bash
# Quita wine-selector-kde y deja Wine como venía del sistema.
set -euo pipefail

DESTINO="${DESTINO:-$HOME/.local/opt/wine-portal}"
ENLACES="${ENLACES:-$HOME/.local/bin}"
PROGRAMAS=(wine wineserver wineboot winecfg winepath msiexec regedit notepad winefile)

for p in "${PROGRAMAS[@]}"; do
    # Solo borra enlaces que apunten a nuestra copia.
    if [ -L "$ENLACES/$p" ] && [ "$(readlink "$ENLACES/$p")" = "$DESTINO/bin/$p" ]; then
        rm "$ENLACES/$p"
    fi
done
rm -f "$HOME/.config/environment.d/wine-selector-kde.conf"
systemctl --user unset-environment WINE_FORCE_PORTAL 2>/dev/null || true
rm -rf "$DESTINO"

echo "Quitado. El código y la compilación siguen en ~/.local/src/wine-portal* por si quieres reinstalar; bórralos si no."
