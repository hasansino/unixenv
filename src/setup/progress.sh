# Progress panel for setup and setup.light, sourced by src/setup/lib.sh.
#
# On a terminal: a small panel, redrawn in place, with a bar, the step and the latest log line, while
# all output goes to a log file (~/.local/state/unixenv/setup.log). When setup finishes the panel
# disappears, leaving one line plus the log's notes, warnings and errors (lines starting with Note:,
# Warning: or Error:, and mise's WARN and ERROR); when it fails, the step and the log's last lines.
# Without a terminal (CI, a log file) each step prints a plain "==> [2/6] step" line and the output
# stays where it was.
#
# The entry script declares its steps with weights (roughly their share of the time) and starts each
# with progress_step; installs run through progress_run, which counts packages as their lines go by.
# Panel text goes to fd 3, the terminal; everything else to stdout and stderr, which point at the log.

PROGRESS_TTY=false
PROGRESS_STEPS=() # name=weight, in order
PROGRESS_TOTAL=0  # sum of the weights
PROGRESS_BEFORE=0 # weight of the steps before the current one
PROGRESS_WEIGHT=0 # weight of the current step
PROGRESS_INDEX=0
PROGRESS_STEP=""
PROGRESS_DONE=0    # packages done in the current step
PROGRESS_OF=0      # packages expected in the current step; 0 when unknown
PROGRESS_DETAIL="" # the package being installed, or what the step is doing
PROGRESS_LOG="${XDG_STATE_HOME:-$HOME/.local/state}/unixenv/setup.log"
PROGRESS_TITLE="unixenv $(basename "$0")"
PROGRESS_SPIN=0
PROGRESS_DRAWN=0 # lines the panel takes on the screen
PROGRESS_COLS=80
ESC=$'\033'

# progress_init <step[=weight]>...: weight 1 unless given
progress_init() {
    local step weight
    for step in "$@"; do
        weight=1
        case "$step" in *=*)
            weight="${step#*=}"
            step="${step%%=*}"
            ;;
        esac
        PROGRESS_STEPS+=("$step=$weight")
        PROGRESS_TOTAL=$((PROGRESS_TOTAL + weight))
    done
    if [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] && [ -z "${CI:-}" ] && progress_size; then
        PROGRESS_TTY=true
        mkdir -p "$(dirname "$PROGRESS_LOG")"
        # fd 3 and 4 keep the terminal; from here on all output goes to the log
        exec 3>&1 4>&2
        exec > "$PROGRESS_LOG" 2>&1
        printf '%s[?25l' "$ESC" >&3
        trap progress_size WINCH
        # Ctrl-C exits through the EXIT trap, which gives the terminal back
        trap 'exit 130' INT TERM
    fi
}

progress_size() {
    local size
    size=$(stty size < /dev/tty 2> /dev/null) || return 1
    PROGRESS_COLS="${size#* }"
    [ "$PROGRESS_COLS" -ge 30 ]
}

# progress_step <name>: a step declared to progress_init
progress_step() {
    local entry before=0 index=0
    for entry in "${PROGRESS_STEPS[@]}"; do
        index=$((index + 1))
        if [ "${entry%%=*}" = "$1" ]; then
            PROGRESS_BEFORE=$before
            PROGRESS_WEIGHT="${entry#*=}"
            PROGRESS_INDEX=$index
            break
        fi
        before=$((before + ${entry#*=}))
    done
    PROGRESS_STEP="$1"
    PROGRESS_DONE=0
    PROGRESS_OF=0
    PROGRESS_DETAIL=""
    # to the terminal without one, to the log with one
    echo "==> [$PROGRESS_INDEX/${#PROGRESS_STEPS[@]}] ${PROGRESS_STEP//_/ }"
    progress_draw
}

# progress_detail <text>: what the current step is doing now
progress_detail() {
    PROGRESS_DETAIL="$1"
    progress_draw
}

# progress_run <parser> <command...>: runs the command with its output passed through line by line.
# The parser is called with each line: it may count a package (PROGRESS_DONE, PROGRESS_OF,
# PROGRESS_DETAIL), and returns 1 to drop the line. Returns the command's exit code.
progress_run() {
    local parser="$1" line status_file="$TMP_DIR/progress-status"
    shift
    while IFS= read -r line || [ -n "$line" ]; do
        # dropped lines redraw too: mise's status blocks keep the spinner going while it downloads
        if "$parser" "$line"; then
            printf '%s\n' "$line"
        fi
        progress_draw
    done < <(if "$@" 2>&1; then echo 0 > "$status_file"; else echo "$?" > "$status_file"; fi)
    return "$(cat "$status_file")"
}

# progress_pad <text> <width>: PADDED, cut or filled with spaces to exactly width characters
progress_pad() {
    local text="${1:0:$2}"
    while [ "${#text}" -lt "$2" ]; do
        text="$text "
    done
    PADDED="$text"
}

progress_draw() {
    if [ "$PROGRESS_TTY" != true ]; then
        return 0
    fi
    local done=$PROGRESS_DONE sub=0 permille width inner cells filled i bar pct title line status last
    local spinner=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) dim="" blue="" reset=""
    if [ -z "${NO_COLOR:-}" ]; then
        dim="${ESC}[38;5;244m"
        blue="${ESC}[38;5;74m"
        reset="${ESC}[0m"
    fi
    # thousandths: the steps before, plus the current step's share of its packages
    if [ "$PROGRESS_OF" -gt 0 ]; then
        if [ "$done" -gt "$PROGRESS_OF" ]; then
            done=$PROGRESS_OF
        fi
        sub=$((PROGRESS_WEIGHT * 1000 * done / PROGRESS_OF))
    fi
    permille=$(((PROGRESS_BEFORE * 1000 + sub) / PROGRESS_TOTAL))
    PROGRESS_SPIN=$(((PROGRESS_SPIN + 1) % 10))

    # 48 columns, less on a narrow terminal: a line wider than the screen would wrap and break the redraw
    width=48
    if [ "$PROGRESS_COLS" -lt $((width + 2)) ]; then
        width=$((PROGRESS_COLS - 2))
    fi
    inner=$((width - 4))

    # [=====>     ] and the percentage
    printf -v pct ' %3d%%' $((permille / 10))
    cells=$((inner - ${#pct} - 2))
    filled=$((permille * cells / 1000))
    bar="["
    for ((i = 0; i < cells; i++)); do
        if [ "$i" -lt $((filled - 1)) ] || { [ "$i" -eq $((filled - 1)) ] && [ "$permille" -ge 1000 ]; }; then
            bar="$bar="
        elif [ "$i" -eq $((filled - 1)) ]; then
            bar="$bar>"
        else
            bar="$bar "
        fi
    done
    bar="$bar]"

    status="${PROGRESS_STEP//_/ }"
    if [ -n "$PROGRESS_DETAIL" ]; then
        status="$status · $PROGRESS_DETAIL"
    fi
    # the latest line in the log, without control characters
    last=$(tail -n 5 "$PROGRESS_LOG" 2> /dev/null | grep -v '^[[:space:]]*$' | tail -n 1 | tr -d '\000-\037\177')

    # ${line}, not $line, before a box character: bash 3.2 (macOS) in a UTF-8 locale reads the
    # character's first byte as part of the variable name
    title=" ${spinner[$PROGRESS_SPIN]} $PROGRESS_TITLE "
    line="╭─${title}"
    while [ "${#line}" -lt $((width - 1)) ]; do
        line="${line}─"
    done
    local out=""
    if [ "$PROGRESS_DRAWN" -gt 0 ]; then
        out="${ESC}[${PROGRESS_DRAWN}A"
    fi
    out="$out"$'\r'"${ESC}[2K${dim}${line}╮${reset}"$'\n'
    out="$out"$'\r'"${ESC}[2K${dim}│${reset} ${blue}${bar}${reset}${pct} ${dim}│${reset}"$'\n'
    progress_pad "$status" "$inner"
    out="$out"$'\r'"${ESC}[2K${dim}│${reset} ${PADDED} ${dim}│${reset}"$'\n'
    progress_pad "$last" "$inner"
    out="$out"$'\r'"${ESC}[2K${dim}│${reset} ${dim}${PADDED}${reset} ${dim}│${reset}"$'\n'
    line="╰"
    while [ "${#line}" -lt $((width - 1)) ]; do
        line="${line}─"
    done
    out="$out"$'\r'"${ESC}[2K${dim}${line}╯${reset}"$'\n'
    printf '%s' "$out" >&3
    PROGRESS_DRAWN=5
}

# progress_stop [exit code]: gives the terminal back (the EXIT trap, and progress_finish). After a
# failure it says in which step, with the log's last lines.
progress_stop() {
    local code="${1:-0}" i red="" dim="" reset=""
    if [ "$PROGRESS_TTY" != true ]; then
        return 0
    fi
    PROGRESS_TTY=false
    trap - WINCH
    exec 1>&3 2>&4
    if [ "$PROGRESS_DRAWN" -gt 0 ]; then
        printf '%s[%dA' "$ESC" "$PROGRESS_DRAWN"
        for ((i = 0; i < PROGRESS_DRAWN; i++)); do
            printf '\r%s[2K\n' "$ESC"
        done
        printf '%s[%dA' "$ESC" "$PROGRESS_DRAWN"
    fi
    printf '%s[?25h' "$ESC"
    if [ "$code" -ne 0 ]; then
        if [ -z "${NO_COLOR:-}" ]; then
            red="${ESC}[38;5;203m"
            dim="${ESC}[38;5;244m"
            reset="${ESC}[0m"
        fi
        echo "${red}✗${reset} $PROGRESS_TITLE failed during ${PROGRESS_STEP//_/ } (exit $code). The log's last lines:"
        grep -v '^[[:space:]]*$' "$PROGRESS_LOG" | tail -n 15 | sed "s/^/  ${dim}/; s/\$/${reset}/"
        echo "log: $PROGRESS_LOG"
    fi
}

progress_finish() {
    local took line mark shown=false green="" yellow="" red="" blue="" reset=""
    printf -v took '%d:%02d' $((SECONDS / 60)) $((SECONDS % 60))
    if [ "$PROGRESS_TTY" != true ]; then
        echo "Finished in $took."
        return 0
    fi
    progress_stop 0
    if [ -z "${NO_COLOR:-}" ]; then
        green="${ESC}[38;5;114m"
        yellow="${ESC}[38;5;221m"
        red="${ESC}[38;5;203m"
        blue="${ESC}[38;5;74m"
        reset="${ESC}[0m"
    fi
    echo "${green}✓${reset} $PROGRESS_TITLE finished in $took"
    # notes, warnings and errors from the log, each once
    while IFS= read -r line; do
        case "$line" in
            Note:*) mark="${blue}i${reset}" ;;
            Error:* | "mise ERROR"*) mark="${red}✗${reset}" ;;
            *) mark="${yellow}!${reset}" ;;
        esac
        echo "$mark ${line}"
        case "$line" in Note:*) ;; *) shown=true ;; esac
    done < <(grep -E '^(Note|Warning|Error):|^mise (WARN|ERROR)|^[a-z_]+ warning:' "$PROGRESS_LOG" | awk '!seen[$0]++')
    if [ "$shown" = true ]; then
        echo "log: $PROGRESS_LOG"
    fi
}
