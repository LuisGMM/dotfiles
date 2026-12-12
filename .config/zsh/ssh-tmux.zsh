# ─────────── enganchar tmux al entrar por SSH (Termius desde el móvil) ───────────
# Sin esto la sesión SSH abría un zsh suelto y el trabajo quedaba invisible: el
# servidor tmux corría igual, pero nadie lo attachaba.
#
# La sesión del móvil se crea AGRUPADA con la de trabajo (`new-session -t`):
# comparte la lista de ventanas pero conserva su PROPIA ventana actual, así
# moverte en el móvil no arrastra la vista del escritorio. Junto con
# `aggressive-resize on` (~/.tmux.conf) tampoco le encoge el tamaño.
#
# La sesión PERSISTE a propósito, y el nombre fijo `movil` es lo que evita que
# se acumulen: solo existe una y se reutiliza. Al caerse la cobertura vuelves a
# la ventana donde estabas. No cuesta nada — no tiene ventanas propias, son del
# grupo. (`destroy-unattached` estuvo aquí y se quitó: medido, no se aplicaba
# desde la cadena `\;` de new-session en un login real.)
#
# Escotilla: `NO_TMUX_AUTOATTACH=1` entra a un zsh pelado.

_ruit_ssh_tmux_autoattach() {
  [[ -o interactive ]]                    || return 0
  [[ -n $SSH_CONNECTION || -n $SSH_TTY ]] || return 0
  [[ -z $TMUX ]]                          || return 0   # nunca anidar
  [[ -t 0 && -t 1 ]]                      || return 0
  [[ -z $NO_TMUX_AUTOATTACH ]]            || return 0
  command -v tmux >/dev/null 2>&1         || return 0

  # Reconexión rápida: si la sesión del móvil sigue viva, se vuelve a ella.
  if tmux has-session -t=movil 2>/dev/null; then
    tmux attach-session -t movil
    return 0
  fi

  # Objetivo: la sesión de trabajo attachada más recientemente.
  local target
  target=$(tmux list-sessions -F '#{session_last_attached} #{session_name}' 2>/dev/null \
    | sort -rn | awk 'NR==1{print $2}')

  if [[ -n $target ]]; then
    tmux new-session -t "$target" -s movil
  else
    tmux new-session -s movil   # no hay servidor tmux todavía: arrancamos uno
  fi
}
_ruit_ssh_tmux_autoattach
