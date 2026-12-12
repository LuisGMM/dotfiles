#!/usr/bin/env bash
set -euo pipefail

# Resolución a la que se enciende el panel interno. Su modo nativo es
# 2560x1600, pero se usa a 1680x1050 (ver script_xrandr.sh).
INTERNAL_MODE="1680x1050"

# Lado en que se coloca el monitor externo respecto al portátil: left | right
EXTERNAL_SIDE="left"

notify() {
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low "Displays" "$1"
  else
    echo "[Displays] $1"
  fi
}

# El servidor X arrastra un sondeo obsoleto de los conectores de la NVIDIA:
# un monitor recién enchufado en el DisplayPort sigue apareciendo como
# "disconnected". La primera consulta dispara el re-sondeo pero devuelve el
# estado viejo, así que hay que consultar otra vez después.
reprobe() {
  xrandr --query >/dev/null 2>&1 || true
  sleep 0.5
}

list_externals() {
  xrandr --query | awk '!/^eDP/ && / connected/{print $1}'
}

# Imprime "<resolución preferida> <refresco más alto de esa resolución>".
# Sustituye a la cascada fija 144→120: aquella además nunca llegaba a
# disparar, porque gawk degrada el \s de un -v a una 's' literal.
best_mode() {
  xrandr --query | awk -v o="$1" '
    $0 ~ "^"o" " {f=1; next}
    f && /^[^ \t]/ {exit}
    f && NF>=2 {
      pref=0; best=0
      for (i=2;i<=NF;i++) {
        r=$i
        if (r ~ /\+/) pref=1
        gsub(/[*+]/,"",r)
        if (r+0 > best+0) best=r+0
      }
      if (pref) { printf "%s %.2f\n", $1, best; exit }
    }'
}

has_mode() {
  xrandr --query | awk -v o="$1" -v want="$2" '
    $0 ~ "^"o" " {f=1; next}
    f && /^[^ \t]/ {exit}
    f && $1==want {found=1; exit}
    END {exit !found}'
}

mode_args() {
  local m
  m="$(best_mode "$1")"
  if [ -n "$m" ]; then
    printf -- "--mode %s --rate %s" "${m% *}" "${m#* }"
  else
    printf -- "--auto"
  fi
}

# En este equipo xrandr suelta un BadValue en RRSetScreenSize (PRIME NVIDIA+AMD)
# y sale con código 1 aunque haya aplicado el cambio. Con set -e eso abortaba el
# script. Se tolera el fallo y se verifica el resultado leyendo el estado real.
apply() {
  "$@" 2>/dev/null || true
}

active_geom() {
  xrandr --listactivemonitors | awk -v o="$1" '$NF==o {print $3}'
}

reprobe
INTERNAL="$(xrandr --query | awk '/^eDP.* connected/{print $1; exit}')"
EXTERNALS=($(list_externals))

# Si no se ve ningún externo, insistir una vez: el re-sondeo puede tardar
# más que el sleep de arriba.
if [ "${#EXTERNALS[@]}" -eq 0 ]; then
  reprobe
  EXTERNALS=($(list_externals))
fi

PREFERRED_EXTERNAL=""
if [ "${#EXTERNALS[@]}" -gt 0 ]; then
  PREFERRED_EXTERNAL="${EXTERNALS[0]}"
fi

ACTIVE=($(xrandr --listactivemonitors | awk 'NR>1 {print $NF}'))

is_active() {
  printf '%s\n' "${ACTIVE[@]}" | grep -qx "$1"
}

if [ -z "${INTERNAL:-}" ]; then
  notify "No se detecta pantalla interna (eDP)."
  exit 1
fi

INT_ARGS="--auto"
if has_mode "$INTERNAL" "$INTERNAL_MODE"; then
  INT_ARGS="--mode $INTERNAL_MODE"
fi

INT_ACTIVE=false
EXT_ACTIVE=false
if is_active "$INTERNAL"; then INT_ACTIVE=true; fi
if [ -n "${PREFERRED_EXTERNAL}" ] && is_active "$PREFERRED_EXTERNAL"; then EXT_ACTIVE=true; fi

# Cada output se aplica en su propia invocación: un xrandr que toca los dos a
# la vez falla entero con el BadValue de RRSetScreenSize y no cambia nada.
if $INT_ACTIVE && ! $EXT_ACTIVE; then
  # Solo interna → encender la externa a su derecha.
  if [ -z "${PREFERRED_EXTERNAL}" ]; then
    notify "Solo interna activa y no hay monitor externo conectado."
    exit 0
  fi
  EXT_ARGS="$(mode_args "$PREFERRED_EXTERNAL")"
  # Posiciones explícitas en vez de --right-of: así ninguna invocación pide
  # redimensionar el framebuffer, que en esta sesión de X no se puede.
  EXT_RES="$(best_mode "$PREFERRED_EXTERNAL")"; EXT_RES="${EXT_RES% *}"
  if [ "$EXTERNAL_SIDE" = "left" ]; then
    apply xrandr --output "$PREFERRED_EXTERNAL" --transform none $EXT_ARGS --pos 0x0 --primary
    apply xrandr --output "$INTERNAL" --transform none $INT_ARGS --pos "${EXT_RES%x*}x0"
  else
    apply xrandr --output "$INTERNAL" --transform none $INT_ARGS --pos 0x0 --primary
    apply xrandr --output "$PREFERRED_EXTERNAL" --transform none $EXT_ARGS --pos "${INTERNAL_MODE%x*}x0"
  fi
  notify "Ambas: ${PREFERRED_EXTERNAL} $(best_mode "$PREFERRED_EXTERNAL") Hz a la $EXTERNAL_SIDE."

elif $INT_ACTIVE && $EXT_ACTIVE; then
  # Ambas → dejar solo la externa.
  EXT_ARGS="$(mode_args "$PREFERRED_EXTERNAL")"
  apply xrandr --output "$PREFERRED_EXTERNAL" --transform none $EXT_ARGS --pos 0x0 --primary
  apply xrandr --output "$INTERNAL" --off
  notify "Solo ${PREFERRED_EXTERNAL} $(best_mode "$PREFERRED_EXTERNAL") Hz. Interna off."

elif ! $INT_ACTIVE && $EXT_ACTIVE; then
  # Solo externa → volver al portátil.
  apply xrandr --output "$INTERNAL" --transform none $INT_ARGS --pos 0x0 --primary
  apply xrandr --output "$PREFERRED_EXTERNAL" --off
  notify "Activada interna ($INTERNAL_MODE); externo apagado."

else
  apply xrandr --output "$INTERNAL" --transform none $INT_ARGS --pos 0x0 --primary
  if [ -n "${PREFERRED_EXTERNAL}" ]; then
    apply xrandr --output "$PREFERRED_EXTERNAL" --off
  fi
  notify "Estado indeterminado: forzada solo interna."
fi
