#!/usr/bin/env bash
# Links these dotfiles into $HOME; --server leaves out what only makes sense on the laptop.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
cd "$repo"

shared=(
  .zshrc .tmux.conf .config/zsh/ssh-tmux.zsh .config/dunst/dunstrc
  .config/i3/{config,start-tmux.sh} .config/i3blocks/config
  .config/i3blocks/scripts/{cpu,disk,ethernet,memory,volume,writeback}
)
laptop=(
  .Xmodmap .config/zsh/laptop.zsh .config/gtk-3.0/settings.ini .config/i3status/config
  .config/i3/{laptop.conf,laptop-link,whisper-dictation} .config/systemd/user/laptop-link.service
  .config/i3/{choose_session,keyboard-setup,script_xrandr,toggle-keyboard,toggle-monitors}.sh
  .config/i3blocks/scripts/{battery,dictation,fan,gpu,gpu-daemon,ssd,tapa,wifi}
)

server=(.config/i3/{server.conf,laptop-link})

link() { # <path in the repo> [path in $HOME]
  local src="$repo/$1" rel="${2:-$1}"
  local dst="$HOME/$rel"
  [ "$(readlink -f "$dst")" != "$src" ] || return 0
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$(dirname "$backup/$rel")"
    mv "$dst" "$backup/$rel"
    echo "backed up ~/$rel in $backup"
  fi
  mkdir -p "$(dirname "$dst")"
  ln -s "$src" "$dst"
  echo "linked ~/$rel"
}

clone() { # <GitHub repo> <path in $HOME>
  [ ! -d "$HOME/$2" ] || return 0
  git clone -q --depth 1 "https://github.com/$1" "$HOME/$2"
  echo "installed $1"
}

case "${1:-}" in
  --server) files=("${shared[@]}" "${server[@]}") ;;
  --laptop) files=("${shared[@]}" "${laptop[@]}") ;;
  *) echo "Usage: ./install.sh --server | --laptop" >&2; exit 2 ;;
esac

clone ohmyzsh/ohmyzsh .oh-my-zsh
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  clone "zsh-users/$plugin" ".oh-my-zsh/custom/plugins/$plugin"
done
# Cloned by hand because tpm's own installer talks to the running tmux server.
for plugin in tpm tmux-resurrect; do
  clone "tmux-plugins/$plugin" ".tmux/plugins/$plugin"
done

link oh-my-zsh-custom/worktree-prompt.zsh .oh-my-zsh/custom/worktree-prompt.zsh
# One link per file, so what programs write beside them stays out of the repo.
while read -r file; do files+=("$file"); done < <(find .config/nvim -type f ! -name packer_compiled.lua | sort)
for file in "${files[@]}"; do link "$file"; done
if [ "$1" = --server ]; then # these three blocks show what the laptop sends
  for block in battery wifi dictation; do link .config/i3/laptop-link ".config/i3blocks/scripts/$block"; done
else
  systemctl --user enable --now laptop-link.service
fi

# --noplugin: after/plugin needs the plugins this first start installs.
if command -v nvim >/dev/null && [ ! -d "$HOME/.local/share/nvim/site/pack/packer" ]; then
  echo "installing the nvim plugins, about a minute"
  timeout 600 nvim --headless --noplugin -c 'autocmd User PackerComplete quitall' >/dev/null 2>&1 ||
    echo "nvim plugins failed: run :PackerSync inside nvim" >&2
fi

# Last, so a program that does not install never leaves the links half done.
[ "$1" != --server ] || ./server.sh
