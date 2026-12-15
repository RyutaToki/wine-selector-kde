# wine-selector-kde

Hace que los programas de Windows que abres con **Wine** usen el **selector de archivos de tu escritorio**
(el de KDE/Dolphin en Plasma, o el de GNOME…) en lugar de la ventana gris al estilo Windows 98 de Wine.

| Antes | Después |
|---|---|
| Selector propio de Wine: «Mi PC», «Escritorio», unidades `Z:`… | El selector de KDE, con tus Lugares, recientes, vista previa y búsqueda |

Funciona con cualquier diálogo «Abrir» o «Guardar como» de un programa de Windows (también con los programas Qt/PySide,
como CoachDex Randomizer, y con el Bloc de notas de Wine).

## Cómo funciona

Wine no sabe usar el selector del escritorio. Existe un parche de Alexander Wilms
([wine!10060](https://gitlab.winehq.org/wine/wine/-/merge_requests/10060)) que lo consigue a través de
**xdg-desktop-portal**, pero se cerró sin incluirlo en Wine. Este repositorio:

1. Descarga el código de **tu misma versión** de Wine y le aplica el parche (`parche/`).
2. Compila solo las dos piezas que cambian: `comdlg32` (los diálogos de archivos) y `shell32` (elegir carpeta).
3. Crea una copia de tu Wine en `~/.local/opt/wine-portal` con esas dos piezas sustituidas y pone enlaces
   (`wine`, `wineserver`, `winecfg`…) en `~/.local/bin`, que va antes que `/usr/bin` en el PATH.
4. Añade `WINE_FORCE_PORTAL=1` en `~/.config/environment.d/` para usar siempre el selector del escritorio.

**No toca ningún archivo del sistema** y no necesita `sudo`. Tu Wine del sistema sigue intacto.

> ¿Por qué una copia y no `WINEDLLPATH`? Porque Wine siempre carga antes las DLL de su propia carpeta,
> así que las de `WINEDLLPATH` nunca llegan a usarse.

## Instalar

Necesitas Wine de 64 bits (WoW64), `xdg-desktop-portal` con el backend de tu escritorio
(`xdg-desktop-portal-kde` en Plasma) y herramientas de compilación. En Arch / CachyOS:

```sh
sudo pacman -S --needed base-devel git clang lld bison flex
git clone https://github.com/RyutaToki/wine-selector-kde
cd wine-selector-kde
./instalar.sh
```

Tarda unos minutos (configura Wine y compila dos DLL). Al terminar, **cierra sesión y vuelve a entrar** para que
también lo usen los programas que abres desde el menú.

## Después de actualizar Wine

La copia se queda en la versión con la que la compilaste y sigue funcionando sola. Para ponerla al día, vuelve a
ejecutar `./instalar.sh`: detecta la versión nueva y recompila. El parche está adaptado a **Wine 11.22**; si en una
versión futura no entra, el script lo dice y no cambia nada.

## Desinstalar

```sh
./desinstalar.sh
```

Borra la copia, los enlaces y la variable de entorno. Wine vuelve a ser el del sistema.

## Limitaciones

- Con `WINE_FORCE_PORTAL=1`, los diálogos que añaden controles propios (por ejemplo, la lista «Codificación» del Bloc
  de notas) los pierden: eliges el archivo igual, pero sin esos extras. Si prefieres el modo automático (el parche
  solo usa el selector del escritorio cuando el diálogo es sencillo), borra `~/.config/environment.d/wine-selector-kde.conf`.
  En ese modo, Qt y muchos programas seguirán mostrando el diálogo de Wine.
- Es un parche no oficial: si algo falla, el parche vuelve al diálogo de Wine en lugar de romper el programa.

## Licencia

El parche es código de Wine y, como Wine, está bajo **LGPL 2.1 o posterior**. Los scripts de este repositorio se
publican con la misma licencia. El parche original, con su autoría, está en `parche/original/`.
