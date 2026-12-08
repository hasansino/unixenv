# unixenv cheat

## Files and search

| Command                | What it does                                           |
|------------------------|--------------------------------------------------------|
| `show file`            | view anything: text, Markdown, JSON, archive, binary   |
| `show main.go:42`      | view it at line 42                                     |
| `show --diff file`     | changed lines only; plain `show` marks them + ~ - too  |
| `bat file`             | cat with colors; `-A` shows tabs and line ends         |
| `ll`                   | ls -la, folders first (eza); ls -alho without eza      |
| `fd -e go test`        | find files by name; dotfiles yes, .gitignore no        |
| `rg -t go 'func main'` | fast grep -r; `-l` lists files only                    |
| `z uni` · `z` · `zi`   | jump to a known folder · pick with fzf · zoxide picker |
| `dust -d 2` · `ds`     | disk usage tree · du summary                           |
| `btm` · `htop`         | system monitor                                         |
| `tldr tar`             | short examples instead of man                          |
| `trash file`           | rm into the Trash                                      |
| `glow -p file.md`      | render markdown                                        |
| `cnt` · `path`         | count files here · PATH one per line                   |

## Keys

| Key                       | What it does                                      |
|---------------------------|---------------------------------------------------|
| `Ctrl-R`                  | search history; again sorts by time               |
| `Ctrl-T`                  | paste a file path                                 |
| `Alt-C`                   | jump into a subfolder (iTerm2: Option sends Esc+) |
| `Ctrl-G`                  | navi cheat sheets                                 |
| `→`                       | accept the gray history suggestion                |
| `↑` · `↓`                 | history lines starting with what's typed (bash)   |
| `'exact ^start end$ !not` | fzf search syntax; space means AND                |

## Git

| Command                           | What it does                                                                                              |
|-----------------------------------|-----------------------------------------------------------------------------------------------------------|
| `gs` · `gb` · `gl` · `gco` · `ga` | status · branches · graph log · checkout · add .                                                          |
| `grb 3`                           | rebase the last 3 commits, stashing local changes                                                         |
| `git commit --fixup=<sha>`        | the next `grb` squashes it into that commit                                                               |
| `tig` · `gh pr create`            | history browser · GitHub CLI                                                                              |
| automatic                         | diff3 conflicts · rerere · recent branches first                                                          |
| diffs                             | delta: syntax colors and line numbers; `n` / `N` jump between files; side by side: `git diff \| delta -s` |

## Docker and Kubernetes

| Command                | What it does                                            |
|------------------------|---------------------------------------------------------|
| `dc up -d` · `dc ps`   | docker compose; `ps` as a compact table                 |
| `dcr api` · `dcrb api` | restart + logs · recreate (removes volumes) + logs      |
| `dnet postgres`        | live network traffic of a container                     |
| `k get pods` · `k9s`   | kubectl · cluster UI, both use ./.kubeconfig if present |
| `helm list -A`         | Kubernetes packages                                     |

## Go

| Command                          | What it does                                            |
|----------------------------------|---------------------------------------------------------|
| `goenv /opt 1.25.0`              | switch Go version; downloads and verifies it if missing |
| `gotest` · `gobench` · `goclean` | race tests ./... · benchmarks · clear caches            |
| `goinstall pkg@latest`           | go install bypassing the module proxy                   |

## AI agents (no permission prompts)

| Command                                  | What it does                              |
|------------------------------------------|-------------------------------------------|
| `clauded` · `coded` · `agyd` · `crushed` | Claude Code · Codex · Antigravity · Crush |

## Remote hosts

| Command                                 | What it does                                                                                      |
|-----------------------------------------|---------------------------------------------------------------------------------------------------|
| `hop server`                            | session "main" over mosh if possible, else ssh; in zellij, tmux or screen, whichever the host has |
| `hop --ssh server`                      | skip mosh, e.g. when the host's firewall blocks UDP 60000-61000                                   |
| a start folder for `ssh` and `hop`      | `~/.ssh/config_hosts`: `RemoteCommand cd DIR; exec "$SHELL" -l` under `Match … sessiontype shell` |
| hosts without unixenv                   | hop brings your shell files (aliases, functions); undo: delete ~/.cache/unixenv-hop               |
| leaving a hop session                   | clears the screen; a failed connection keeps its messages                                         |
| `Enter` then `~.`                       | end a frozen ssh session immediately                                                              |
| `Ctrl-^` then `.`                       | quit a mosh that hangs on "Connecting…"                                                           |
| `term-reset`                            | fix a window that prints garbage on mouse moves; keeps the scrollback, unlike `reset`             |
| `Ctrl-B` then `p` · `t` · `s` · `o`     | zellij: panes · tabs · scroll and search · sessions                                               |
| `Ctrl-B` `p` then `r` · `d` · `x` · `f` | zellij pane: new right · new below · close · fullscreen                                           |
| `Ctrl-B` `o` then `d`                   | leave zellij; the session keeps running                                                           |
| `Ctrl-B` then `q`                       | quit zellij and end the session; the next hop starts a fresh one, nothing is restored             |
| click a file path in zellij             | opens it in a floating pane with `edit` (micro, nano or vi); a folder opens a file picker         |
| `Ctrl-B` then a tmux key                | tmux (where the host has no recent zellij): same Ctrl-B, `d` leaves; 24-bit colour like zellij    |

## Tools

| Command                       | What it does                                                       |
|-------------------------------|--------------------------------------------------------------------|
| `edit file`                   | opens it in micro, else nano, else vi; git and zellij use it too   |
| micro: `^S` `^Q` `^E` `Alt-N` | save · quit · command bar · next match gets a cursor too           |
| micro: select with the mouse  | copies it, so Cmd+C has it too; Cmd+V pastes (also over hop)       |
| micro via `edit`              | margin marks lines changed since the last commit (diffgutter)      |
| `mc`                          | file manager; quitting leaves you in its folder                    |
| `broot`                       | tree navigator; `broot --install` adds `br`                        |
| `dc logs -f \| gonzo`         | log analysis UI                                                    |
| `man rsync`                   | man pages in color (bat); plain less without bat                   |
| `jq` · `yq`                   | query JSON · YAML                                                  |
| `hf 'cmd'` · `watch -n 5 cmd` | benchmark · repeat a command                                       |
| `gping host1 host2`           | live ping graph, several hosts side by side                        |
| `sudo trip host`              | live traceroute: loss and latency per hop; `-u` tries without sudo |

## Automatic

| Feature | What it does                                                     |
|---------|------------------------------------------------------------------|
| direnv  | a folder's .envrc loads on cd; approve with `direnv allow`       |
| history | 100k lines shared by all shells; a leading space skips saving    |
| prompt  | red user@host, folder, git branch without starship (bash)        |
| ssh     | connections to a host are reused for 10 minutes                  |
| ssh     | a dead link drops after ~45 s; the terminal is reset after drops |
| nano    | each save keeps a backup in ~/.local/state/nano/backups          |

## Your settings (setup never overwrites)

| Where                        | What goes there                                            |
|------------------------------|------------------------------------------------------------|
| `~/.gitconfig.local`         | personal git settings; GPG and SSH signing examples inside |
| `~/.ssh/config_hosts`        | ssh hosts; override the defaults                           |
| `~/.zshrc`, `~/.zsh_aliases` | your lines outside the UNIXENV block                       |
| below the UNIXENV block      | `export NAME=$(secret get NAME)`: a secret, kept elsewhere |
| `*.<timestamp>.bak`          | the last 5 versions of each replaced config                |

## Misc

| Command                  | What it does                                                                    |
|--------------------------|---------------------------------------------------------------------------------|
| `cheat`                  | this page                                                                       |
| `trick`                  | one trick with a live demo; ⏎ puts its command on your command line             |
| `saver`                  | pipes screensaver (pipes.sh); `-h` lists its options                            |
| `secret set NAME`        | save a secret (asks for it): macOS keychain, Linux ~/.config/unixenv/secrets    |
| `secret get NAME`        | print it; in your rc: `export NAME=$(secret get NAME)`, read once per shell     |
| `secret list`            | names of the saved secrets; `secret rm NAME` deletes one                        |
| `power on` · `power off` | macOS deep sleep off · back on (sudo)                                           |
| `rmdsstore`              | delete .DS_Store under /opt (macOS, sudo)                                       |
| `motd-quiet`             | turn off Ubuntu's login messages, keep the reboot-required notice (Linux, sudo) |
| `gogh` · `gogek`         | terminal color schemes · gogek on :8888                                         |
| `c` · `xx` · `..`        | clear · exit · cd ..                                                            |
