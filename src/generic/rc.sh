# generic rc
# executed every time an interactive shell is started
# read by zsh (darwin) and bash (linux): no array indexing, quote every variable, shared features only;
# hop also sends it to hosts without unixenv (src/bin/hop): no tool may be assumed there,
# and nothing may be written outside ~/.cache/unixenv-hop
# define functions as `function name {`: with `name() {`, an alias of the same name defined earlier breaks the file

# --- off by default; uncomment to use ---

# export QT_SCALE_FACTOR=2.0
# goenv /opt 1.25.0
# go telemetry off

# --- editor ---

# edit (src/bin/edit: micro, else nano, else vi) only where installed: otherwise git commit,
# crontab -e and the like would fail, and keep the host's editor. It is on PATH before this file
# runs: ~/.local/bin from the login profile (setup), ~/.cache/unixenv-hop/bin from hop's session.
if command -v edit > /dev/null 2>&1; then
    export EDITOR=edit
    export VISUAL=edit
fi

# setup creates nano's backupdir; recreate it if it was deleted, since nano will not start without it.
# Only where setup ran (~/.unixenv): elsewhere no nanorc points there.
if [ -f "$HOME/.unixenv" ] && [ ! -d "$HOME/.local/state/nano/backups" ]; then
    mkdir -p "$HOME/.local/state/nano/backups"
fi

# --- environment ---

GPG_TTY=$(tty)
export GPG_TTY

# "The cure for boredom is curiosity. There is no cure for curiosity."
export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_ENV_HINTS=1

# Build and test at most 6 Go packages at once, leaving cores for interactive work.
export GOFLAGS=-p=6

# --- tool settings ---

# bat reads its theme from here everywhere: the alias, fzf previews, man pages and mc
export BAT_THEME="OneHalfDark"

# man pages with bat's colors; plain less where bat (or col, which strips man's bold codes) is missing.
# man runs this through the shell each time, so the check sees the complete PATH, like the git pager.
# MANROFFOPT=-c is bat's fix for Linux systems whose groff writes codes col cannot strip (garbled
# pages); macOS and Ubuntu 24.04 render the same without it, and plain less shows either.
export MANPAGER="sh -c 'if command -v bat >/dev/null 2>&1 && command -v col >/dev/null 2>&1; then col -bx | bat -l man -p; else less; fi'"
export MANROFFOPT="-c"

export EZA_CONFIG_DIR="$HOME/.config/eza"
export RIPGREP_CONFIG_PATH="$HOME/.config/ripgrep/config"

# fd and bat where installed, find and cat elsewhere (a setup that stopped early, a host reached with
# hop); fzf runs these through the shell each time, so the check sees the complete PATH, like the git pager
export FZF_DEFAULT_OPTS="--preview 'if command -v bat >/dev/null 2>&1; then bat --color=always --style=numbers {}; else cat {}; fi'"
# fzf key bindings (zshrc/bashrc): Ctrl-T picks files, Alt-C folders, Ctrl-R history; bat cannot preview the last two
export FZF_ALT_C_OPTS="--preview 'ls {}'"
export FZF_CTRL_R_OPTS="--no-preview"
# file pickers list dotfiles too; .gitignore rules still apply (with fd), and .git itself stays out
export FZF_DEFAULT_COMMAND="if command -v fd >/dev/null 2>&1; then fd --type f --hidden --exclude .git; else find . -type f -not -path '*/.git/*'; fi"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND="if command -v fd >/dev/null 2>&1; then fd --type d --hidden --exclude .git; else find . -mindepth 1 -type d -not -path '*/.git' -not -path '*/.git/*'; fi"

# --- navigation ---

# created by `broot --install`, which setup does not run
if [ -f "$HOME/.config/broot/launcher/bash/br" ]; then
    source "$HOME/.config/broot/launcher/bash/br"
fi

# zoxide is initialized with --no-cmd, so these replace its z and zi
function z {
    if [ "$#" -eq 0 ]; then
        cd "$(zoxide query -l | fzf --height 40% --reverse --preview 'ls {}')" || return
    else
        __zoxide_z "$@"
    fi
}

function zi {
    __zoxide_zi "$@"
}
