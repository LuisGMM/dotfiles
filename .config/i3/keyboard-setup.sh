#!/bin/bash
# Keymap del teclado ZMK (Kinesis) + AltGr en la tecla Super derecha.
#
# El layout es us(intl), cuyo nivel 3 ya trae n~, vocales acentuadas, ?inv, !inv y EUR.
# Pero este teclado no emite RALT (keycode 108): la tecla en esa posicion manda
# Super_R (134). Sin esto, mod5 solo contenia <LVL3> (keycode 92), que el teclado
# no tiene -> ninguna tecla podia activar el nivel 3 y AltGr no funcionaba.
# i3 usa Mod1 (Alt izquierdo), asi que Super_R esta libre para esto.
#
# Los dos 'xmodmap -e' van SEPARADOS del fichero y DESPUES de el a proposito:
# xmodmap agrupa las operaciones de modificadores de un mismo fichero en un unico
# X_SetModifierMapping, que es invalido mientras el keycode 134 esta en mod4 y
# entrando en mod5 a la vez (BadValue, exit 1). Al abortar, se perderian tambien
# las correcciones ZMK de ~/.Xmodmap (brackets, flechas). Como comandos sueltos
# cada uno es su propia peticion X y el orden queda garantizado.

set -u

xmodmap ~/.Xmodmap
xmodmap -e "remove mod4 = ISO_Level3_Shift"
xmodmap -e "add mod5 = ISO_Level3_Shift"

# Chrome (y Electron) guardan su propia copia del keymap via xkbcommon y no se
# enteran de los cambios de xmodmap hasta reiniciarse o hasta un
# XkbNewKeyboardNotify (p. ej. al reenchufar el teclado). Releer el keymap
# actual y volver a subirlo tal cual dispara ese evento sin cambiar nada.
km=$(mktemp --suffix=.xkb)
xkbcomp -w0 "$DISPLAY" "$km" && xkbcomp -w0 "$km" "$DISPLAY"
rm -f "$km"
