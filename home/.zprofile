# ~/.zprofile - login shell setup.
# Hyprland is started by greetd + tuigreet (the "start-hyprland" session),
# so there is intentionally NO tty1 autostart here anymore.

typeset -U path
path=("${HOME}/.local/bin" $path)
export EDITOR="nvim"
export VISUAL="nvim"
