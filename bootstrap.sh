#!/usr/bin/env bash
# =============================================================================
# bootstrap.sh - https://github.com/solival/macos-bootstrap
#
# Turns a fresh macOS install on an Apple silicon Mac into a developer
# workstation (Intel Macs are not supported):
#
#   * Homebrew, then everything in Brewfile (CLI) and Brewfile.apps (GUI)
#   * CLI: git, gh, ripgrep, fd, fzf, bat, eza, lazygit, neovim, jq, yq, ...
#     kubectl, helm, k9s, kind, kubectx, skopeo, awscli, node, uv
#   * Apps: Docker Desktop, VS Code, VSCodium, Brave, Obsidian, draw.io, VLC,
#     Stats, Herdr, Rex, JetBrains Mono Nerd Font
#   * AI agents: Claude Code, pi, opencode, Herdr
#   * zsh + oh-my-zsh (autosuggestions, completions, syntax-highlighting),
#     git aliases, LazyVim starter, Finder defaults
#   * devk8s helper: kind clusters wired to a local registry on :5001
#
# Usage, straight from GitHub (fetches the rest of the repo itself):
#   curl -fsSL https://raw.githubusercontent.com/solival/macos-bootstrap/main/bootstrap.sh | bash
# or from a clone:
#   ./bootstrap.sh
#
# Run it as your normal (admin) user, NOT with sudo: it asks for your password
# once and uses sudo only where macOS needs it. Safe to re-run: it skips what
# is done, refreshes managed files and upgrades Homebrew packages.
#
# Personal settings (never stored in this repo). First match wins:
#   1. environment variable, e.g.  GIT_USER_NAME="..." ./bootstrap.sh
#   2. ~/.config/macbox/config     KEY=value lines (see config.example)
#   3. a prompt on the terminal; the answer is saved to the file above
#   GIT_USER_NAME         git user.name   (asked only if git has none yet)
#   GIT_USER_EMAIL        git user.email  (asked only if git has none yet)
#   COMPUTER_NAME         ComputerName / HostName / LocalHostName
#
# Options (environment variables, 1|0):
#   INSTALL_APPS          GUI apps and fonts from Brewfile.apps            [1]
#   INSTALL_CLAUDE        Claude Code (native installer)                   [1]
#   INSTALL_PI            pi coding agent                                  [1]
#   INSTALL_OPENCODE      opencode coding agent                            [1]
#   INSTALL_HERDR         Herdr CLI (and its app, with INSTALL_APPS)       [1]
#   INSTALL_REX           Rex.app (signed DMG from Superlogical)           [1]
#   INSTALL_NVIM          LazyVim starter config for neovim                [1]
#   MACOS_DEFAULTS        Finder and other macOS settings                  [1]
#   PROMPT                ask for missing personal settings on the tty     [1]
#   BOOTSTRAP_REF         git ref to fetch the repo from when piped        [main]
#
# The whole script is inside main(), called on the last line, so a partly
# downloaded copy piped into bash does nothing.
# =============================================================================
set -Eeuo pipefail

# -----------------------------------------------------------------------------
# Config
# -----------------------------------------------------------------------------
REPO_SLUG=solival/macos-bootstrap
CONFIG_FILE="${MACBOX_CONFIG:-$HOME/.config/macbox/config}"
# Apple silicon only (checked in preflight), so Homebrew is always here.
BREW_PREFIX=/opt/homebrew
# Personal settings: resolved by resolve_settings (env > config file > prompt).
SETTINGS=(GIT_USER_NAME GIT_USER_EMAIL COMPUTER_NAME)

INSTALL_APPS="${INSTALL_APPS:-1}"
INSTALL_CLAUDE="${INSTALL_CLAUDE:-1}"
INSTALL_PI="${INSTALL_PI:-1}"
INSTALL_OPENCODE="${INSTALL_OPENCODE:-1}"
INSTALL_HERDR="${INSTALL_HERDR:-1}"
INSTALL_REX="${INSTALL_REX:-1}"
# The Brewfiles read these. Homebrew passes only HOMEBREW_* variables through.
export HOMEBREW_MACBOX_INSTALL_PI="$INSTALL_PI"
export HOMEBREW_MACBOX_INSTALL_OPENCODE="$INSTALL_OPENCODE"
export HOMEBREW_MACBOX_INSTALL_HERDR="$INSTALL_HERDR"
INSTALL_NVIM="${INSTALL_NVIM:-1}"
MACOS_DEFAULTS="${MACOS_DEFAULTS:-1}"
PROMPT="${PROMPT:-1}"
BOOTSTRAP_REF="${BOOTSTRAP_REF:-main}"

# Rex.app: Sparkle update feed and the Apple Developer team that signs it.
REX_APPCAST=https://blob.superlogical.com/public/rex-app/stable/appcast.xml
REX_DMG_PREFIX=https://blob.superlogical.com/public/rex-app/stable/
REX_TEAM_ID=AG92C3PT77

export HOMEBREW_NO_ENV_HINTS=1

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------
c_blue=$'\e[1;34m'; c_yel=$'\e[1;33m'; c_red=$'\e[1;31m'; c_grn=$'\e[1;32m'; c_off=$'\e[0m'
WARNINGS=()
step() { printf '\n%s==> %s%s\n' "$c_blue" "$*" "$c_off"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '%s[warn]%s %s\n' "$c_yel" "$c_off" "$*" >&2; WARNINGS+=("$*"); }
die()  { printf '%s[error]%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

# True when we can talk to the user: /dev/tty opens (it does not under
# launchd, CI or ssh without -t, even though the device file exists).
have_tty() { { : </dev/tty; } 2>/dev/null; }

# Ask on the terminal (works when the script itself is piped into bash).
ask() { # prompt default -> answer on stdout
  local reply
  printf '%s' "$1${2:+ [$2]}: " >/dev/tty
  IFS= read -r reply </dev/tty || reply=""
  printf '%s\n' "${reply:-$2}"
}

# Install a repo file (relative to files/). Managed: overwritten on every run.
put() { # src dest mode
  mkdir -p "$(dirname "$2")"
  install -m "$3" "$FILES/$1" "$2"
}

# Install a repo file only if the destination does not exist yet (the user
# owns it afterwards).
put_once() { # src dest mode
  if [[ -e "$2" || -L "$2" ]]; then info "$2 exists - left unchanged"; return; fi
  put "$1" "$2" "$3"
}

# Replace (or append) the "# >>> macbox >>>" ... "# <<< macbox <<<" block in a
# user-owned file with the block from files/. Everything else is kept.
put_block() { # src dest
  local src="$FILES/$1" dest="$2" kept="$TMP/block.kept"
  : > "$kept"
  if [[ -f "$dest" ]]; then
    awk '/^# >>> macbox >>>/{skip=1} !skip{print} /^# <<< macbox <<</{skip=0}' "$dest" > "$kept"
  fi
  {
    cat "$kept"
    if [[ -s "$kept" && -n "$(tail -n 1 "$kept")" ]]; then echo; fi
    cat "$src"
  } > "$TMP/block.new"
  [[ -f "$dest" ]] || { touch "$dest"; chmod 644 "$dest"; }
  cat "$TMP/block.new" > "$dest"   # keeps the file's mode (and a symlink's target)
}

# Clone a repo, or fast-forward it if it is there.
git_sync() { # url dir
  if [[ -d "$2/.git" ]]; then
    git -C "$2" pull --ff-only -q </dev/null || warn "could not update $2"
  else
    git clone -q --depth 1 "$1" "$2" </dev/null || warn "could not clone $1"
  fi
}

# Find the repo (Brewfiles + files/) next to this script, or download it from
# GitHub when the script was piped into bash.
locate_repo() {
  local self="${BASH_SOURCE[0]:-}" dir
  if [[ -n "$self" && -f "$self" ]]; then
    dir="$(cd "$(dirname "$self")" && pwd -P)"
    if [[ -d "$dir/files" && -f "$dir/Brewfile" ]]; then ROOT="$dir"; FILES="$dir/files"; info "repo: $ROOT"; return; fi
  fi
  info "repo files not found next to the script - fetching $REPO_SLUG@$BOOTSTRAP_REF"
  mkdir -p "$TMP/repo"
  curl -fsSL "https://codeload.github.com/$REPO_SLUG/tar.gz/$BOOTSTRAP_REF" \
    | tar -xz -C "$TMP/repo" --strip-components=1 \
    || die "could not download $REPO_SLUG@$BOOTSTRAP_REF"
  [[ -d "$TMP/repo/files" && -f "$TMP/repo/Brewfile" ]] || die "$REPO_SLUG@$BOOTSTRAP_REF is missing files/ or Brewfile"
  ROOT="$TMP/repo"; FILES="$TMP/repo/files"
}

# -----------------------------------------------------------------------------
# Personal settings: environment > ~/.config/macbox/config > prompt
# -----------------------------------------------------------------------------
# The config file is parsed as data, never sourced.
# config_has: does the file have KEY (even with an empty value)? Call it
# directly in a condition - never inside $(...): with set -E the ERR trap runs
# inside command substitutions and would report a false error.
config_has() { # key
  [[ -f "$CONFIG_FILE" ]] && grep -E "^$1=" "$CONFIG_FILE" >/dev/null
}

# Value of KEY (last occurrence wins); empty if the key is missing. Always
# returns 0, so it is safe inside $(...).
config_get() { # key -> value
  local line val=""
  if [[ -f "$CONFIG_FILE" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      if [[ "$line" == "$1="* ]]; then val="${line#*=}"; fi
    done < "$CONFIG_FILE"
  fi
  # Strip one pair of matching surrounding quotes.
  if [[ "$val" =~ ^\"(.*)\"$ || "$val" =~ ^\'(.*)\'$ ]]; then val="${BASH_REMATCH[1]}"; fi
  printf '%s\n' "$val"
}

config_save() { # key value
  mkdir -p "$(dirname "$CONFIG_FILE")"
  chmod 700 "$(dirname "$CONFIG_FILE")"
  [[ -f "$CONFIG_FILE" ]] || { : > "$CONFIG_FILE"; chmod 600 "$CONFIG_FILE"; }
  printf '%s=%s\n' "$1" "$2" >> "$CONFIG_FILE"
}

# What the machine has now, used as the prompt default and to decide whether
# asking is needed at all.
# On a fresh Mac /usr/bin/git is only a stub until the Command Line Tools are
# installed (Homebrew's installer does that), and running it pops up Apple's
# "install developer tools" dialog. Ask git only when a real one exists; a
# fresh Mac has no git identity anyway.
have_git() { xcode-select -p >/dev/null 2>&1 || [[ -x "$BREW_PREFIX/bin/git" ]]; }

setting_current() {
  case "$1" in
    GIT_USER_NAME)  if have_git; then git config --global user.name  2>/dev/null || true; fi ;;
    GIT_USER_EMAIL) if have_git; then git config --global user.email 2>/dev/null || true; fi ;;
    COMPUTER_NAME)  scutil --get ComputerName 2>/dev/null || true ;;
  esac
}

setting_label() {
  case "$1" in
    GIT_USER_NAME)  echo "Git user name (Enter = skip)" ;;
    GIT_USER_EMAIL) echo "Git email (Enter = skip)" ;;
    COMPUTER_NAME)  echo "Computer name (Enter = keep)" ;;
  esac
}

# Sets each SETTINGS variable and records where it came from in SRC_<key>:
#   env | config | prompt | none
resolve_settings() {
  local k v cur can_ask=0
  [[ "$PROMPT" == 1 ]] && have_tty && can_ask=1
  for k in "${SETTINGS[@]}"; do
    if [[ -n "${!k+x}" ]]; then
      printf -v "SRC_$k" env
    elif config_has "$k"; then
      printf -v "$k" '%s' "$(config_get "$k")"; printf -v "SRC_$k" config
    else
      cur="$(setting_current "$k")"
      if ((can_ask)) && [[ "$k" == COMPUTER_NAME || -z "$cur" ]]; then
        v="$(ask "$(setting_label "$k")" "$cur")"
        # "Keep the current name" is stored as empty: nothing to change.
        [[ "$v" == "$cur" ]] && v=""
        config_save "$k" "$v"
        printf -v "$k" '%s' "$v"; printf -v "SRC_$k" prompt
      else
        printf -v "$k" '%s' ""; printf -v "SRC_$k" none
      fi
    fi
  done
  if ((can_ask == 0)) && [[ "$SRC_GIT_USER_NAME" == none && -z "$(setting_current GIT_USER_NAME)" ]]; then
    warn "git identity not set - pass GIT_USER_NAME / GIT_USER_EMAIL or add them to $CONFIG_FILE"
  fi
}

# =============================================================================
main() {
  # set -E carries this trap into $(...) subshells, where a failing command is
  # often expected (scutil --get on an unset name); report only in the main
  # shell. An explicit die still works everywhere.
  trap 'on_err "$LINENO" "$BASH_COMMAND"' ERR
  TMP="$(mktemp -d)"
  SUDO_PID=""
  trap 'cleanup' EXIT

  # ---------------------------------------------------------------------------
  # Preflight
  # ---------------------------------------------------------------------------
  step "Preflight"
  [[ "$(uname -s)" == Darwin ]] || die "this script is for macOS"
  [[ $EUID -ne 0 ]] || die "run as your normal user, not with sudo (Homebrew refuses root)"
  # Apple silicon only. Intel Macs are out of scope. A Rosetta shell on Apple
  # silicon also reports x86_64, so tell that case apart.
  ARCH="$(uname -m)"
  if [[ "$ARCH" != arm64 ]]; then
    if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]]; then
      die "this shell runs under Rosetta (x86_64) - open a native arm64 Terminal and run again"
    fi
    die "Apple silicon Macs only; Intel Macs ($ARCH) are not supported"
  fi
  info "user=$USER arch=$ARCH macOS=$(sw_vers -productVersion)"
  locate_repo
  resolve_settings

  # Ask for the password once; keep the sudo timestamp fresh while we run.
  # sudo reads the password from the terminal itself, so this works when the
  # script is piped from curl.
  if ! sudo -n true 2>/dev/null; then
    have_tty || die "sudo needs a password and there is no terminal - run from Terminal"
    info "sudo is used for Homebrew's first install, cask installers and scutil"
    sudo -v || die "sudo failed"
  fi
  ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done ) &
  SUDO_PID=$!
  disown "$SUDO_PID"   # no "Terminated" job notice when cleanup stops it

  # ---------------------------------------------------------------------------
  # Homebrew (also installs the Xcode Command Line Tools)
  # ---------------------------------------------------------------------------
  step "Homebrew"
  if [[ ! -x "$BREW_PREFIX/bin/brew" ]]; then
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null \
      || die "Homebrew install failed"
  else
    info "already installed - updating"
    "$BREW_PREFIX/bin/brew" update --quiet </dev/null || warn "brew update failed"
  fi
  eval "$("$BREW_PREFIX/bin/brew" shellenv)"
  info "$(brew --version | awk 'NR == 1')"

  # ---------------------------------------------------------------------------
  # Packages
  # ---------------------------------------------------------------------------
  step "CLI tools (Brewfile)"
  # ($ROOT may be a temporary download, so the hints say "re-run bootstrap".)
  brew bundle --file="$ROOT/Brewfile" </dev/null \
    || warn "some Brewfile entries failed (see 'Failed to install' above) - fix, then re-run bootstrap.sh"

  if [[ "$INSTALL_APPS" == 1 ]]; then
    step "Apps and fonts (Brewfile.apps)"
    brew bundle --file="$ROOT/Brewfile.apps" </dev/null \
      || warn "some apps failed (see 'Failed to install' above) - fix, then re-run bootstrap.sh"
  fi

  if [[ "$INSTALL_REX" == 1 ]]; then
    step "Rex"
    install_rex || warn "Rex install failed - download it from https://superlogical.com/rex"
  fi

  if [[ "$INSTALL_CLAUDE" == 1 ]]; then
    step "Claude Code"
    if brew list --cask claude-code >/dev/null 2>&1; then
      warn "the claude-code Homebrew cask is installed too - remove it so one claude is on PATH: brew uninstall --cask claude-code"
    fi
    if bash -c 'curl -fsSL https://claude.ai/install.sh | bash' </dev/null >/dev/null; then
      info "$("$HOME/.local/bin/claude" --version 2>/dev/null || echo installed)"
    else
      warn "Claude Code install failed - run: curl -fsSL https://claude.ai/install.sh | bash"
    fi
  fi

  # ---------------------------------------------------------------------------
  # Shell, git, editor
  # ---------------------------------------------------------------------------
  step "Shell (zsh + oh-my-zsh)"
  setup_zsh

  step "Git"
  put git/gitconfig "$HOME/.config/macbox/gitconfig" 0644
  # Literal "~": git expands it.
  # shellcheck disable=SC2088
  local inc='~/.config/macbox/gitconfig'
  if ! git config --global --get-all include.path 2>/dev/null | grep -xF "$inc" >/dev/null; then
    git config --global --add include.path "$inc"
  fi
  if [[ -n "$GIT_USER_NAME" ]]; then git config --global user.name "$GIT_USER_NAME"; info "user.name set ($SRC_GIT_USER_NAME)"; fi
  if [[ -n "$GIT_USER_EMAIL" ]]; then git config --global user.email "$GIT_USER_EMAIL"; info "user.email set ($SRC_GIT_USER_EMAIL)"; fi
  git lfs install --skip-repo >/dev/null 2>&1 || true

  if [[ "$INSTALL_NVIM" == 1 ]]; then
    step "Neovim (LazyVim starter)"
    if [[ -e "$HOME/.config/nvim" ]]; then
      info "$HOME/.config/nvim exists - left unchanged"
    elif git clone -q --depth 1 https://github.com/LazyVim/starter "$HOME/.config/nvim" </dev/null; then
      # The starter becomes your own config: drop its git history (LazyVim docs).
      rm -rf "$HOME/.config/nvim/.git"
      info "plugins install on the first start of nvim"
    else
      warn "could not clone the LazyVim starter"
    fi
  fi

  # ---------------------------------------------------------------------------
  # macOS settings
  # ---------------------------------------------------------------------------
  if [[ -n "$COMPUTER_NAME" ]]; then
    step "Computer name"
    set_computer_name "$COMPUTER_NAME"
  fi

  if [[ "$MACOS_DEFAULTS" == 1 ]]; then
    step "macOS defaults"
    bash "$FILES/macos/defaults.sh" || warn "some macOS defaults could not be written"
  fi

  # ---------------------------------------------------------------------------
  # Kubernetes helper
  # ---------------------------------------------------------------------------
  step "Helper commands"
  mkdir -p "$HOME/.kube"; chmod 700 "$HOME/.kube"
  put bin/devk8s "$HOME/.local/bin/devk8s" 0755
  info "devk8s -> ~/.local/bin"

  self_check
  summary
}

# ERR trap. Arguments are expanded before anything else in the trap runs, so
# they still hold the failing line and command. BASH_SUBSHELL, not BASHPID:
# macOS /bin/bash is 3.2.
on_err() { # line command
  (( BASH_SUBSHELL == 0 )) || return 0
  die "failed at line $1: $2"
}

cleanup() {
  [[ -n "${SUDO_PID:-}" ]] && kill "$SUDO_PID" 2>/dev/null
  rm -rf "$TMP"
}

# -----------------------------------------------------------------------------
# Install steps used by main
# -----------------------------------------------------------------------------
setup_zsh() {
  local omz="$HOME/.oh-my-zsh" p
  git_sync https://github.com/ohmyzsh/ohmyzsh "$omz"
  for p in zsh-autosuggestions zsh-completions zsh-syntax-highlighting; do
    git_sync "https://github.com/zsh-users/$p" "$omz/custom/plugins/$p"
  done
  put shell/env.zsh "$HOME/.config/macbox/env.zsh" 0644
  put shell/zshrc   "$HOME/.config/macbox/zshrc"   0644
  put_once shell/zshrc.stub "$HOME/.zshrc" 0644
  if ! grep -q '.config/macbox/zshrc' "$HOME/.zshrc" 2>/dev/null; then
    warn "$HOME/.zshrc does not load the shared config - add: source \"\$HOME/.config/macbox/zshrc\" (or move it aside and re-run)"
  fi
  # .zshenv: every zsh, including non-interactive ones (agents, ssh host cmd).
  # .zprofile: again for login shells, after /etc/zprofile's path_helper has
  # moved the system directories to the front of PATH.
  put_block shell/zshenv.block   "$HOME/.zshenv"
  put_block shell/zprofile.block "$HOME/.zprofile"
  info "login shell: $(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')"
}

# Rex has no Homebrew cask (the "rex" formula is an unrelated tool) and its
# install.sh is Linux/FreeBSD only, so: read the app's Sparkle feed, download
# the DMG, check the code signature, team and Gatekeeper, copy the app.
# Once installed, Rex updates itself.
install_rex() {
  if [[ -d /Applications/Rex.app ]]; then info "Rex.app installed (it updates itself)"; return 0; fi
  local url mnt="$TMP/rex-dmg" app
  url="$(curl -fsSL "$REX_APPCAST" | grep -o 'enclosure url="[^"]*"' | sed 's/^enclosure url="//; s/"$//' | awk 'NR == 1')" || return 1
  [[ "$url" == "$REX_DMG_PREFIX"*.dmg ]] || { warn "unexpected Rex download URL: ${url:-none}"; return 1; }
  info "downloading ${url##*/}"
  curl -fsSLo "$TMP/rex.dmg" "$url" || return 1
  mkdir -p "$mnt"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mnt" "$TMP/rex.dmg" || return 1
  app="$mnt/Rex.app"
  if [[ ! -d "$app" ]]; then hdiutil detach -quiet "$mnt"; warn "no Rex.app in the DMG"; return 1; fi
  if ! codesign --verify --deep --strict "$app" 2>/dev/null \
     || ! codesign -dv "$app" 2>&1 | grep -x "TeamIdentifier=$REX_TEAM_ID" >/dev/null \
     || ! spctl --assess --type execute "$app" 2>/dev/null; then
    hdiutil detach -quiet "$mnt"
    warn "Rex.app signature, team ($REX_TEAM_ID) or Gatekeeper check failed"
    return 1
  fi
  ditto "$app" /Applications/Rex.app 2>/dev/null || sudo ditto "$app" /Applications/Rex.app
  hdiutil detach -quiet "$mnt"
  info "Rex.app installed - open it once to set up the rex CLI"
}

set_computer_name() {
  local name="$1" host
  # HostName / LocalHostName allow only letters, digits and hyphens.
  host="$(printf '%s' "$name" | tr -cs 'A-Za-z0-9-' '-' | sed 's/^-*//; s/-*$//')"
  [[ -n "$host" ]] || { warn "COMPUTER_NAME '$name' has no usable characters"; return; }
  [[ "$(scutil --get ComputerName 2>/dev/null)" == "$name" ]] || sudo scutil --set ComputerName "$name"
  [[ "$(scutil --get LocalHostName 2>/dev/null)" == "$host" ]] || sudo scutil --set LocalHostName "$host"
  [[ "$(scutil --get HostName 2>/dev/null)" == "$host" ]] || sudo scutil --set HostName "$host"
  info "$name ($host.local, source: $SRC_COMPUTER_NAME)"
}

# -----------------------------------------------------------------------------
# Self-check
# -----------------------------------------------------------------------------
self_check() {
  step "Self-check"
  local t
  for t in git gh nvim fzf rg fd bat eza lazygit jq yq kubectl helm k9s kind aws node uv claude pi opencode herdr docker; do
    if zsh -c "command -v $t" </dev/null >/dev/null 2>&1; then
      local vcmd="$t --version"
      case "$t" in
        kubectl) vcmd="kubectl version --client" ;;
        helm|k9s) vcmd="$t version --short" ;;
      esac
      info "$t: $(zsh -c "$vcmd" </dev/null 2>/dev/null | awk 'NR == 1')"
    else
      case "$t" in
        claude)   [[ "$INSTALL_CLAUDE"   == 1 ]] || continue ;;
        pi)       [[ "$INSTALL_PI"       == 1 ]] || continue ;;
        opencode) [[ "$INSTALL_OPENCODE" == 1 ]] || continue ;;
        herdr)    [[ "$INSTALL_HERDR"    == 1 ]] || continue ;;
        docker)   info "docker: not on PATH yet (start Docker Desktop once)"; continue ;;
      esac
      warn "$t not found on PATH"
    fi
  done

  if zsh -i -c 'exit 0' </dev/null >/dev/null 2>&1; then
    info "zsh starts cleanly"
  else
    warn "zsh -i reported an error - open a new shell and check the output"
  fi
  if CLAUDECODE=1 zsh -i -c 'alias cat' </dev/null >/dev/null 2>&1; then
    warn "cat is aliased when CLAUDECODE=1 - agents would get bat output"
  else
    info "no output-changing aliases for agents (CLAUDECODE=1): OK"
  fi
}

# -----------------------------------------------------------------------------
# Done
# -----------------------------------------------------------------------------
summary() {
  printf '\n%s==> Done%s\n' "$c_grn" "$c_off"
  cat <<EOF

Next steps (open a new terminal first):

  1. Docker:    open Docker Desktop once - accept the licence, let it start
  2. Sign in:   claude   then  /login
                gh auth login  &&  gh auth setup-git
                aws configure sso
                pi  /  opencode                    (log in on first start)
  3. Apps:      open Rex and Herdr once (Rex sets up its rex CLI)
                rex skill setup --agent claude     (Rex integration)
  4. Clusters:  devk8s up dev                      (kind + registry localhost:5001)
  5. Personal:  aliases you keep private go in ~/.aliases
                settings for the next run:  $CONFIG_FILE
EOF
  if [[ -z "$(setting_current GIT_USER_NAME)" ]]; then
    printf '  6. Git:       git config --global user.name  "..."\n'
    printf '                git config --global user.email "..."\n'
  fi
  echo
  if ((${#WARNINGS[@]})); then
    printf '%sWarnings:%s\n' "$c_yel" "$c_off"
    printf '  - %s\n' "${WARNINGS[@]}"
  fi
}

main "$@"
