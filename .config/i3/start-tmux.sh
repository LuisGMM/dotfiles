#!/bin/sh
# Restores the saved tmux sessions; on a new machine there are none, so it stays in a shell.
exec tmux new-session -A -s my_session \
  '~/.tmux/plugins/tmux-resurrect/scripts/restore.sh; [ "$(tmux list-sessions | wc -l)" -gt 1 ] || exec "$SHELL"'
