#!/usr/bin/env bash
# What a remote Ubuntu desktop does not bring and I use every day: look, programs and Claude add-ons.
# `install.sh --server` runs it. Safe to repeat: it installs only what is missing.
set -uo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
failed=()
try() { # runs it quietly; what it said is kept only if it fails
  local said
  said=$("$@" 2>&1) || failed+=("$* -> $(tail -n 1 <<<"$said")")
}

packages=(
  zathura zathura-pdf-poppler mpv gimp apktool mitmproxy lm-sensors rename virtualenv yq sox
  papirus-icon-theme gnome-themes-extra dconf-cli jq
  libreoffice obs-studio flatpak
)
mapfile -t packages < <(for p in "${packages[@]}"; do dpkg -s "$p" >/dev/null 2>&1 || echo "$p"; done)
if ! sudo -n true 2>/dev/null; then
  echo "sudo asks for a password, so these are left out: ${packages[*]:-nothing} glow"
else
  [ ${#packages[@]} = 0 ] || { echo "installing ${packages[*]}"; try sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y "${packages[@]}"; }
  for app in glow slack discord telegram-desktop postman 'code --classic'; do
    [ -x "/snap/bin/${app%% *}" ] || try sudo snap install $app # unquoted: some bring an option
  done
  try sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  notion=com.notion.app.desktop.notion
  flatpak info "$notion" >/dev/null 2>&1 || try sudo flatpak install -y --noninteractive flathub "$notion"
fi

# The terminal profile asks for Fira Mono, which Ubuntu 24.04 does not package.
fonts="$HOME/.local/share/fonts"
while read -r sum file; do
  [ ! -f "$fonts/$file" ] || continue
  mkdir -p "$fonts"
  url="https://raw.githubusercontent.com/google/fonts/4c89430f86c811a3522161890da7b63894e1117c/ofl/firamono/$file"
  if curl -fsSL -o "$fonts/$file.new" "$url" && echo "$sum  $fonts/$file.new" | sha256sum -c --quiet -; then
    mv "$fonts/$file.new" "$fonts/$file"
  else
    rm -f "$fonts/$file.new"
    failed+=("font $file")
  fi
done <<'SUMS'
2e00b0cf3106a3d792f35711b7722740b76c02ee7300ea8c60f940584b7a8ac9 FiraMono-Regular.ttf
a5bc1a2db2f65946049de615ecc08603d788eb0c02b520f4ed95f05a5cc58532 FiraMono-Medium.ttf
61f0ca3ae72a83deb807040f314e1b8b4e40b08213df243db9fd430095cab305 FiraMono-Bold.ttf
SUMS

export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/$(id -u)/bus}"
try dconf load / <"$repo/server.dconf"

command -v uv >/dev/null && [ ! -x "$HOME/.local/bin/cswap" ] && try uv tool install claude-swap
# The thefuck of Ubuntu 24.04 does not start: it needs a module that Python 3.12 took out.
command -v uv >/dev/null && [ ! -x "$HOME/.local/bin/thefuck" ] && try uv tool install --python 3.11 thefuck
command -v npm >/dev/null && [ ! -x "$HOME/.local/bin/ccusage" ] && try npm install -g --prefix "$HOME/.local" ccusage

if command -v claude >/dev/null; then
  settings="$HOME/.claude/settings.json"
  mkdir -p "$HOME/.claude"
  [ -s "$settings" ] || echo '{}' >"$settings"
  # What is already set on this machine wins.
  jq -s '.[0] * .[1]' "$repo/claude-settings.json" "$settings" >"$settings.new" && mv "$settings.new" "$settings"

  plugins="$HOME/.claude/plugins"
  [ -d "$plugins/marketplaces/rea" ] || try claude plugin marketplace add morluto/rea
  [ -d "$plugins/marketplaces/claude-plugins-official" ] || try claude plugin marketplace add anthropics/claude-plugins-official
  [ -d "$plugins/cache/rea/rea" ] || try claude plugin install rea@rea
  [ -d "$plugins/cache/claude-plugins-official/mattpocock-skills" ] || try claude plugin install mattpocock-skills@claude-plugins-official

  mcps=$(jq -r '.mcpServers // {} | keys[]' "$HOME/.claude.json" 2>/dev/null)
  grep -qx figma <<<"$mcps" || try claude mcp add --scope user --transport http figma https://mcp.figma.com/mcp
  grep -qx mobbin <<<"$mcps" || try claude mcp add --scope user --transport http mobbin https://api.mobbin.com/mcp

  skills() { # <GitHub repo> <a skill of it> [only these...]
    [ -e "$HOME/.claude/skills/$2" ] || try npx --yes skills add "$1" --global --yes --agent claude-code --skill "${@:3}" </dev/null
  }
  skills anthropics/skills canvas-design brand-guidelines canvas-design frontend-design theme-factory
  skills ComposioHQ/awesome-claude-skills domain-name-brainstormer domain-name-brainstormer
  skills heygen-com/hyperframes hyperframes 'hyperframes*' media-use

  # The support counter of the i3 bar and tmux.
  chatwoot="$plugins/marketplaces/ruit/plugins/ruit-core/chatwoot-notify/install.sh"
  [ ! -x "$chatwoot" ] || [ -x "$HOME/.local/bin/chatwoot-notify" ] || try "$chatwoot"
fi

[ ${#failed[@]} = 0 ] || printf 'server.sh could not do: %s\n' "${failed[@]}" >&2
exit 0
