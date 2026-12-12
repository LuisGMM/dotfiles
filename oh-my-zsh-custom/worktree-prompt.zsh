# Worktree indicator for prompt
# Shows branch name on the left when in a worktree

_worktree_info() {
    local wt_path=$(git rev-parse --git-dir 2>/dev/null)
    if [[ "$wt_path" == *"/worktrees/"* ]]; then
        local branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
        echo "%{$fg[yellow]%}[wt:$branch]%{$reset_color%} "
    fi
}

# Store original PROMPT from theme (runs once after theme loads)
_WT_ORIGINAL_PROMPT=""

precmd_worktree() {
    # Save original PROMPT on first run
    if [[ -z "$_WT_ORIGINAL_PROMPT" ]]; then
        _WT_ORIGINAL_PROMPT="$PROMPT"
    fi

    local wt=$(_worktree_info)
    if [[ -n "$wt" ]]; then
        PROMPT="$wt$_WT_ORIGINAL_PROMPT"
    else
        PROMPT="$_WT_ORIGINAL_PROMPT"
    fi
    RPROMPT=""
}

# Add to precmd hooks
autoload -Uz add-zsh-hook
add-zsh-hook precmd precmd_worktree
