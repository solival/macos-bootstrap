# Managed by macos-bootstrap - overwritten on every run.
# Sourced from ~/.zshenv and ~/.zprofile (see the "macbox" blocks there).
# Safe to source more than once.

# Homebrew: /opt/homebrew on Apple silicon, /usr/local on Intel.
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [[ -x "$_brew" ]]; then eval "$("$_brew" shellenv)"; break; fi
done
unset _brew

typeset -U path PATH fpath FPATH

# Put Homebrew back in front even if path_helper moved it.
[[ -n "${HOMEBREW_PREFIX:-}" ]] && path=("$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin" $path)

# Tools that install into the home directory, only when they are there.
[[ -d "$HOME/go/bin" ]]          && path+=("$HOME/go/bin")
[[ -d "$HOME/.docker/bin" ]]     && path+=("$HOME/.docker/bin")
[[ -d "$HOME/.lmstudio/bin" ]]   && path+=("$HOME/.lmstudio/bin")
if [[ -d "$HOME/Library/pnpm" ]]; then
  export PNPM_HOME="$HOME/Library/pnpm"
  path=("$PNPM_HOME" $path)
fi

# ~/.local/bin first: Claude Code, devk8s, your own scripts.
path=("$HOME/bin" "$HOME/.local/bin" $path)
path=(${^path}(N-/))   # drop directories that do not exist

export LANG="${LANG:-en_US.UTF-8}"
export EDITOR=nvim VISUAL=nvim
