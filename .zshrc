# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(
    git
    zsh-autosuggestions
    zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh

# Bind Tab key to accept autosuggestion
bindkey '^ ' autosuggest-accept


# User configuration

# Laptop settings; the file is missing on the server.
[[ -r ~/.config/zsh/laptop.zsh ]] && source ~/.config/zsh/laptop.zsh
export RUIT_ROOT="${RUIT_ROOT:-$HOME/RUIT}"

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"
#

# Alias for docker-compose
alias dc='COMPOSE_BAKE=true docker compose -f docker-compose.local.yaml'

# Alias to copy to clipboard
# usage:
alias c='xclip -sel c'

# --- Búsqueda difusa: sd / nsd / sf / nsf ---------------------------------
# fd alimenta a fzf en directo: fzf abre al instante y la lista entera llega
# en ~0,2 s, así que no hay caché que regenerar ni que se quede vieja. Antes la
# había y cada terminal nueva esperaba ~7 s a rehacerla, porque indexaba los
# ~600 worktrees (690k dirs, el 85 % del árbol). Ahora sd los recorre solo
# hasta la raíz de cada repo (worktrees/TID-xxxx/backend) y sf no los mira.

SEARCH_ROOTS=("$RUIT_ROOT")                   # sd busca aquí
SEARCH_FILE_ROOTS=("$RUIT_ROOT" "$HOME/Downloads")
SEARCH_WORKTREE_ROOTS=("$RUIT_ROOT/worktrees" "$RUIT_ROOT/safe-worktrees")
SEARCH_EXCLUDES=(node_modules __pycache__ .git venv .venv env dist build
                 .next .nuxt .cache .pytest_cache .mypy_cache coverage vendor
                 .dart_tool codelabs 'GitHub.parcial' '*.desconectado'
                 '/worktrees' '/safe-worktrees' '/*/orquestacion/tmp')

_SEARCH_FD=$(command -v fdfind || command -v fd)

_search_dirs() {                              # los worktrees, solo hasta TID-x/backend
    local wt=(${^SEARCH_WORKTREE_ROOTS}(N/))
    "$_SEARCH_FD" --type d "${SEARCH_EXCLUDES[@]/#/--exclude=}" . "${SEARCH_ROOTS[@]}" 2>/dev/null
    (( $#wt )) && "$_SEARCH_FD" --type d --max-depth 2 "${SEARCH_EXCLUDES[@]/#/--exclude=}" . "${wt[@]}" 2>/dev/null
}
_search_files() {
    "$_SEARCH_FD" --type f "${SEARCH_EXCLUDES[@]/#/--exclude=}" . "${SEARCH_FILE_ROOTS[@]}" 2>/dev/null
}

sd() {  # saltar a un directorio
    local d; d=$(_search_dirs | fzf -e) || return
    cd "$d"
}
nsd() { # abrir un directorio en nvim
    local d; d=$(_search_dirs | fzf -e) || return
    nvim "$d"
}
sf() {  # saltar al directorio de un fichero
    local f; f=$(_search_files | fzf) || return
    cd "$(dirname "$f")"
}
nsf() { # abrir un fichero en nvim
    local f; f=$(_search_files | fzf) || return
    nvim "$f"
}

export PYTHONPATH="${PYTHONPATH}:$RUIT_ROOT/ruit_backend/ruit_back"
# For flutter packages or something
export PATH="$PATH":"$HOME/.pub-cache/bin"

## [Completion]
## Completion scripts setup. Remove the following line to uninstall
[[ -f "$HOME/.dart-cli-completion/zsh-config.zsh" ]] && . "$HOME/.dart-cli-completion/zsh-config.zsh" || true
## [/Completion]

export PATH="$HOME/.shorebird/bin:$PATH"

export PATH=${PATH}:$HOME/Android/Sdk/platform-tools:$HOME/.local/bin


(( $+commands[thefuck] )) && eval $(thefuck --alias)

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion


export CLAUDE_CODE_MAX_OUTPUT_TOKENS=128000

# >>> ssh-tmux >>>
# Attach a tmux al entrar por SSH. Quitar borrando este bloque.
[[ -r ~/.config/zsh/ssh-tmux.zsh ]] && source ~/.config/zsh/ssh-tmux.zsh
# <<< ssh-tmux <<<
