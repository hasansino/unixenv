# Shared steps of `setup` (Homebrew) and `setup.light` (mise, no sudo), sourced by both.
# Each entry script defines usage(), installs its tools, then runs the steps below; shell files last.

# the clone this file is in, wherever it was cloned; the curl bootstrap in the entry scripts uses ~/unixenv
CLONE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
RUN_UPDATE=true

# shellcheck source=src/setup/progress.sh
source "$CLONE_DIR/src/setup/progress.sh"

parse_args() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --no-update) RUN_UPDATE=false ;;
            -h | --help)
                usage
                exit 0
                ;;
            *)
                echo "Error: unknown option: $arg" >&2
                usage >&2
                exit 2
                ;;
        esac
    done
}

# check_prerequisites [command...]: a normal user, a supported OS, git, and the given commands
check_prerequisites() {
    if [ "$(id -u)" -eq 0 ]; then
        echo "Error: running from root is not allowed." >&2
        exit 1
    fi
    local tool
    for tool in git "$@"; do
        if ! command -v "$tool" > /dev/null 2>&1; then
            echo "Error: $tool is required, but not installed." >&2
            exit 1
        fi
    done
    case "$OSTYPE" in
        darwin*) echo "OS: darwin" ;;
        linux-gnu) echo "OS: linux" ;;
        *)
            echo "Error: unsupported OS: $OSTYPE" >&2
            exit 1
            ;;
    esac
}

# Fast-forward master; a clone on another branch or with local changes is left alone.
update_clone() {
    local branch
    branch="$(git -C "$CLONE_DIR" symbolic-ref --short -q HEAD || true)"
    if [ "$branch" != "master" ]; then
        echo "Skipping update: $CLONE_DIR is on ${branch:-a detached HEAD}, not master."
    elif [ -n "$(git -C "$CLONE_DIR" status --porcelain)" ]; then
        echo "Skipping update: $CLONE_DIR has uncommitted changes."
    else
        echo "Updating git repo..."
        git -C "$CLONE_DIR" pull --ff-only origin master
    fi
}

# self_update <script> "$@": update the clone, and start <script> again when that brought new commits,
# since this shell already holds the previous version of the script and of this file.
self_update() {
    local script="$1"
    shift
    if [ "$RUN_UPDATE" != true ]; then
        return 0
    fi
    local before after
    before=$(git -C "$CLONE_DIR" rev-parse HEAD 2> /dev/null || true)
    update_clone
    after=$(git -C "$CLONE_DIR" rev-parse HEAD 2> /dev/null || true)
    if [ -n "$before" ] && [ "$before" != "$after" ]; then
        echo "unixenv has been updated. Restarting..."
        exec "$script" "$@"
    fi
}

# work in a temporary directory, removed on exit, which also gives the terminal back from the progress panel
enter_tmp_dir() {
    TMP_DIR=$(mktemp -d)
    cd "$TMP_DIR" || exit 1
    trap 'progress_stop $?; rm -rf "$TMP_DIR"' EXIT
}

# --- files ---

# update_file <content> <target>: write content between the UNIXENV markers, keeping lines around them
update_file() {
    local header="#_____UNIXENV_CONFIG_START____"
    local footer="#_____UNIXENV_CONFIG_END______"
    local source="$1"
    local target="$2"

    local block_file
    block_file=$(mktemp)
    printf "%s\n%s\n%s\n" "$header" "$source" "$footer" > "$block_file"

    if [ -f "$target" ] && grep -qF "$header" "$target" && grep -qF "$footer" "$target"; then
        # replace block in place, so lines before/after it keep their position
        local tmp_file
        tmp_file=$(mktemp)
        awk -v header="$header" -v footer="$footer" '
            NR == FNR { block = block $0 "\n"; next }
            index($0, header) { if (!done) printf "%s", block; done = 1; skip = 1; next }
            skip { if (index($0, footer)) skip = 0; next }
            { print }
        ' "$block_file" "$target" > "$tmp_file"
        cat "$tmp_file" > "$target"
        rm "$tmp_file"
    else
        cat "$block_file" >> "$target"
    fi
    rm "$block_file"
}

# copy a file to <file>.<timestamp>.bak, keeping only the newest BACKUPS_KEPT copies
BACKUPS_KEPT=5
backup_file() {
    local target="$1"
    local backup
    backup="$target.$(date +%Y%m%d-%H%M%S).bak"
    cp "$target" "$backup"
    echo "Backed up $target to $backup"
    # the glob sorts by name, which is oldest first for these timestamps
    local backups=("$target".*.bak)
    local excess=$((${#backups[@]} - BACKUPS_KEPT))
    if [ "$excess" -gt 0 ]; then
        rm -f "${backups[@]:0:excess}"
    fi
}

# copy a config file, backing up the previous version when it differs
install_config() {
    local source="$1"
    local target="$2"

    mkdir -p "$(dirname "$target")"
    if [ -f "$target" ] && ! cmp -s "$source" "$target"; then
        backup_file "$target"
    fi
    cp "$source" "$target"
}

# --- where tools live, whichever package manager installed them ---

# tool_prefix <tool>: the folder a tool is installed in (above its bin folder); fails when missing.
# mise is asked first: its shims are links to mise itself, not to the tool.
tool_prefix() {
    local path
    if command -v mise > /dev/null 2>&1 && path=$(mise which "$1" 2> /dev/null) && [ -n "$path" ]; then
        :
    elif path=$(command -v "$1" 2> /dev/null); then
        path=$(readlink -f "$path")
    else
        return 1
    fi
    dirname "$(dirname "$path")"
}

# stable_prefix <prefix>: the same install with the version swapped for the link its package manager
# keeps across upgrades, so configs that name it keep working: brew's opt/<name>, mise's <tool>/latest.
# Anything else (/usr) is already stable.
stable_prefix() {
    local prefix="$1" rest
    case "$prefix" in
        */Cellar/*/*)
            rest="${prefix#*/Cellar/}"
            echo "${prefix%%/Cellar/*}/opt/${rest%%/*}"
            ;;
        */mise/installs/*/*)
            rest="${prefix#*/mise/installs/}"
            echo "${prefix%%/mise/installs/*}/mise/installs/${rest%%/*}/latest"
            ;;
        *) echo "$prefix" ;;
    esac
}

# --- configuration ---

configs() {
    # ssh
    install_config "$CLONE_DIR/src/generic/config/ssh/config" "$HOME/.ssh/config"
    touch "$HOME/.ssh/config_hosts"
    # git
    install_config "$CLONE_DIR/src/generic/config/gitconfig" "$HOME/.gitconfig"
    # your own settings, included by ~/.gitconfig: copied once from a template, never replaced
    if [ ! -e "$HOME/.gitconfig.local" ]; then
        cp "$CLONE_DIR/src/generic/config/gitconfig.local" "$HOME/.gitconfig.local"
    fi
    install_config "$CLONE_DIR/src/generic/config/gitignore" "$HOME/.gitignore"
    # btm
    install_config "$CLONE_DIR/src/generic/config/btm.toml" "$HOME/.config/btm.toml"
    # htop
    install_config "$CLONE_DIR/src/generic/config/htop/htoprc" "$HOME/.config/htop/htoprc"
    # eza
    install_config "$CLONE_DIR/src/generic/config/eza/theme.yml" "$HOME/.config/eza/theme.yml"
    # ripgrep, through RIPGREP_CONFIG_PATH in the shell rc
    install_config "$CLONE_DIR/src/generic/config/ripgrep/config" "$HOME/.config/ripgrep/config"
    # zellij and tmux for local use; hop sends its own copies to the hosts it connects to
    install_config "$CLONE_DIR/src/generic/config/zellij/config.kdl" "$HOME/.config/zellij/config.kdl"
    install_config "$CLONE_DIR/src/generic/config/tmux/tmux.conf" "$HOME/.config/tmux/tmux.conf"
    # micro: selecting with the mouse copies to the clipboard, as the terminal does outside micro, so
    # Cmd+C after it has the text (micro 2.0.14 and later). Only the bindings: micro's own settings
    # stay the user's, and its default clipboard (pbcopy, xclip...) is the right one locally. hop sends
    # these bindings with settings.hop.json, which copies through the terminal (OSC 52) instead.
    install_config "$CLONE_DIR/src/generic/config/micro/bindings.json" "$HOME/.config/micro/bindings.json"
    # generic
    touch "$HOME/.hushlogin"
    # a bit more complicated cases
    config_nano
    config_docker
    config_mc
}

config_nano() {
    # nanorc cannot read $HOME or ask where nano is installed, so setup adds both paths here.
    # Backups live outside /tmp, which the system cleans; nano does not start when backupdir is missing.
    local backup_dir="$HOME/.local/state/nano/backups"
    local prefix syntax_dir=""
    if prefix=$(tool_prefix nano); then
        syntax_dir="$(stable_prefix "$prefix")/share/nano"
    fi
    local tmp
    tmp=$(mktemp)
    mkdir -p "$backup_dir"
    cat "$CLONE_DIR/src/generic/config/nanorc" > "$tmp"
    printf 'set backupdir "%s"\n' "$backup_dir" >> "$tmp"
    if [ -n "$syntax_dir" ] && [ -d "$syntax_dir" ]; then
        printf '\n# syntax highlighting shipped with nano, added by setup\ninclude "%s/*.nanorc"\n' "$syntax_dir" >> "$tmp"
    fi
    chmod 644 "$tmp" # mktemp creates 600, and cp gives a new file the source mode
    install_config "$tmp" "$HOME/.nanorc"
    rm "$tmp"
}

config_docker() {
    local CONFIG_DIR="$HOME/.docker"
    local CONFIG_FILE="$CONFIG_DIR/config.json"
    local GENERIC_CONFIG="$CLONE_DIR/src/generic/config/docker/config.json"

    if ! command -v jq > /dev/null 2>&1; then
        echo "config_docker warning: jq is not installed; skipping the docker config." >&2
        return 0
    fi

    mkdir -p "$CONFIG_DIR"

    if [ ! -f "$CONFIG_FILE" ]; then
        cp "$GENERIC_CONFIG" "$CONFIG_FILE"
        echo "Created $CONFIG_FILE from $GENERIC_CONFIG"
    else
        local tmp
        tmp=$(mktemp)
        if ! jq -s '.[0] * .[1]' "$CONFIG_FILE" "$GENERIC_CONFIG" > "$tmp"; then
            echo "config_docker warning: $CONFIG_FILE is not valid JSON, left unchanged." >&2
            rm -f "$tmp"
            return 0
        fi
        # jq reformats the file, so compare parsed JSON: back up and replace only when a value changes
        if jq -e --slurpfile merged "$tmp" '. == $merged[0]' "$CONFIG_FILE" > /dev/null; then
            rm "$tmp"
        else
            backup_file "$CONFIG_FILE"
            mv "$tmp" "$CONFIG_FILE"
            echo "Merged $GENERIC_CONFIG into $CONFIG_FILE"
        fi
    fi
}

config_mc() {
    local CONFIG_DIR="$HOME/.config/mc"
    local SOURCE_DIR="$CLONE_DIR/src/generic/config/mc"

    install_config "$SOURCE_DIR/ini" "$CONFIG_DIR/ini"

    if ! command -v mc > /dev/null 2>&1; then
        echo "config_mc warning: mc is not installed; skipping its file actions." >&2
        return 0
    fi
    # mc reports where it keeps its default file actions; the first "Config directory" is the system one.
    # mc refuses to start, even for -F, when TERM is unset (CI runners, cron).
    local system_dir
    system_dir=$(TERM="${TERM:-dumb}" mc -F 2> /dev/null | awk -F': *' '/Config directory/ { print $2; exit }')
    system_dir="${system_dir%/}"
    if [ ! -f "$system_dir/mc.ext.ini" ]; then
        echo "config_mc warning: mc's default file actions not found; skipping them." >&2
        return 0
    fi
    # mc reads only the user extension file once it exists, so ours is followed by the system rules.
    # Those name mc's versioned install folder, which upgrades remove; point them at the stable link.
    local prefix="${system_dir%/etc/mc}"
    local stable
    stable=$(stable_prefix "$prefix")
    local tmp
    tmp=$(mktemp)
    {
        cat "$SOURCE_DIR/mc.ext.ini"
        if [ -n "$prefix" ] && [ "$prefix" != "$stable" ]; then
            sed "s|$prefix/|$stable/|g" "$system_dir/mc.ext.ini"
        else
            cat "$system_dir/mc.ext.ini"
        fi
    } > "$tmp"
    chmod 644 "$tmp" # mktemp creates 600, and cp gives a new file the source mode
    install_config "$tmp" "$CONFIG_DIR/mc.ext.ini"
    rm "$tmp"
}

scripts() {
    mkdir -p "$HOME/.local/bin"
    ln -sf "$CLONE_DIR/src/bin/goenv-scp" "$HOME/.local/bin/goenv-scp" # alias `goenv`
    ln -sf "$CLONE_DIR/src/bin/cheat" "$HOME/.local/bin/cheat"
    ln -sf "$CLONE_DIR/src/bin/edit" "$HOME/.local/bin/edit"
    ln -sf "$CLONE_DIR/src/bin/hop" "$HOME/.local/bin/hop"
    ln -sf "$CLONE_DIR/src/bin/secret" "$HOME/.local/bin/secret"
    ln -sf "$CLONE_DIR/src/bin/show" "$HOME/.local/bin/show"
    ln -sf "$CLONE_DIR/src/bin/term-reset" "$HOME/.local/bin/term-reset"
    ln -sf "$CLONE_DIR/src/bin/trick" "$HOME/.local/bin/trick"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        ln -sf "$CLONE_DIR/src/bin/power" "$HOME/.local/bin/power"
    else
        ln -sf "$CLONE_DIR/src/bin/motd-quiet" "$HOME/.local/bin/motd-quiet"
    fi
}

# Shell files go last: they call the installed tools and expect the installed configs,
# so a failed install leaves the previous, working shell setup in place.
shell_files() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        update_file "$(cat "$CLONE_DIR/src/macos/zprofile")" "$HOME/.zprofile"
        update_file "$(cat "$CLONE_DIR/src/generic/rc.sh" "$CLONE_DIR/src/macos/zshrc")" "$HOME/.zshrc"
        update_file "$(cat "$CLONE_DIR/src/macos/zsh_aliases" "$CLONE_DIR/src/generic/aliases.sh")" "$HOME/.zsh_aliases"
    else
        update_file "$(cat "$CLONE_DIR/src/linux/bash_profile")" "$HOME/.bash_profile"
        update_file "$(cat "$CLONE_DIR/src/generic/rc.sh" "$CLONE_DIR/src/linux/bashrc")" "$HOME/.bashrc"
        update_file "$(cat "$CLONE_DIR/src/linux/bash_aliases" "$CLONE_DIR/src/generic/aliases.sh")" "$HOME/.bash_aliases"
    fi
}

# ~/.unixenv marks a host as set up: hop leaves its shell alone, and src/generic/rc.sh checks it.
# dir= is the clone, for anything outside it that needs the location; scripts in it find it themselves.
# Written last, so it records the last run that finished.
# mark_host <path of the entry script>
mark_host() {
    local commit
    commit=$(git -C "$CLONE_DIR" rev-parse --short HEAD 2> /dev/null || echo unknown)
    {
        echo "# unixenv setup finished on this host; rewritten by every run"
        echo "date=$(date '+%Y-%m-%d %H:%M:%S %z')"
        echo "setup=$(basename "$1")"
        echo "dir=$CLONE_DIR"
        echo "commit=$commit"
    } > "$HOME/.unixenv"
}
