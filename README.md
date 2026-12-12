
# Dotfiles

Config file and steps to install stuff in a debian/ubuntu based system.

## Link the config files

```bash
./install.sh --laptop   # everything
./install.sh --server   # a remote Ubuntu desktop: no lock, power keys, fans, battery, GPU, wifi, dictation or monitors
```

It links each file into `$HOME`, moves what was there to `~/.dotfiles-backup/<date>/`, and installs oh-my-zsh, the
zsh and tmux plugins and the nvim plugins if they are missing. It needs no sudo for that and can be run again at any time.
The nvim plugins need nvim 0.11 or newer; the 0.9.5 that Ubuntu 24.04 ships is too old.

`--server` also runs `server.sh`: dark theme and terminal profile (`server.dconf`), Fira Mono, the programs I use and the
Claude plugins, MCPs, skills and settings (`claude-settings.json`). The programs need a `sudo` that asks no password.

What belongs only to the laptop lives in `.config/i3/laptop.conf`, `.config/zsh/laptop.zsh` and the `i3blocks` scripts
that `--server` does not link. The shared files load them if they exist.

## Use Makefile to cook the meat

To be able to run make and its commands make sure to have installed these:

```bash
apt install sudo make git software-properties-common -y
```

Remember to add a sudo at the start if your user is not root.

### Nvim things

After that is installed, run `nvim` to install all default packages & theme.

When done, inside neovim, open Mason package manager with `:Mason` and install
the preferred packages. In this case, to develop Python, install in this order:

- lua-language-server
- pyright
- marksman
- markdownlint
- stylua
- selene
- cmake

Then you can run in the neovim's command line tool:
`:PackerSync`
`:TransparentEnable`

If these things will run in a docker, or you have a git error about
`safe-directory` when using neovim fugitive or telescope, try executing this command:

```bash
git config --global --add safe.directory '*'
```

Important links:
- [Git error](https://stackoverflow.com/questions/72978485/git-submodule-update-failed-with-fatal-detected-dubious-ownership-in-repositor)
- [Third party plugins](https://github.com/williamboman/nvim-lsp-installer/blob/main/lua/nvim-lsp-installer/servers/pylsp/README.md)

### i3 things

To use i3, you can install it with `make i3`, can log out and, at the time to
login, click on the settings wheel and select i3.
Also, to change the appearance to a black theme use `lxappearance`.

This also runs `./install.sh --laptop`, which links the `i3blocks` status bar (`.config/i3blocks`), whose blocks
show CPU/GPU temperatures, fan RPM and NVMe temperature. It adds you to the
`video` group, which the fan button below needs.

### Legion fan control

Only for the Lenovo Legion 5 Pro. Fans ship far too conservative — they sit
around 3500 RPM with the CPU at 80C, and top out near 6000.

```bash
make legion
```

Installs the `legion-laptop` kernel module **via DKMS** (without it a kernel
upgrade silently leaves you with no fan control at all), the `legiond` daemon
that reapplies the curve, an aggressive fan curve, and a udev rule so
left-clicking the `FAN` block in the bar forces maximum RPM.

See [legion/README.md](legion/README.md) for the details worth knowing —
including why the max-fan toggle needs custom power mode, and why the stock
`legiond` Makefile fails to link.

### Links


Important links
- [Zsh](https://github.com/ohmyzsh/ohmyzsh/wiki/Installing-ZSH)
- [Oh-my-zsh](https://github.com/ohmyzsh/ohmyzsh)
- [Install plugins](https://dev.to/kumareth/a-beginner-s-guide-for-setting-up-autocomplete-on-ohmyzsh-hyper-with-plugins-themes-47f2)
