# CLI tools - installed by bootstrap.sh with: brew bundle --file=Brewfile
# INSTALL_* switches: Homebrew drops most environment variables, so
# bootstrap.sh exports them as HOMEBREW_MACBOX_INSTALL_*.
def on?(name) = ENV.fetch("HOMEBREW_MACBOX_#{name}", "1") == "1"

# Homebrew 7 loads nothing from a third-party tap until it is trusted. Trust
# only the formula we use, not the whole tap.
tap "anomalyco/tap", trusted: { formula: ["opencode"] } if on?("INSTALL_OPENCODE")

# Core
brew "git"
brew "git-lfs"
brew "gh"
brew "jq"
brew "yq"
brew "wget"
brew "direnv"
brew "shellcheck"

# Finders, viewers, TUIs
brew "ripgrep"
brew "fd"
brew "fzf"
brew "bat"
brew "eza"
brew "lazygit"
brew "neovim"
brew "procs"
brew "btop"
brew "htop"
brew "bottom"

# Archives and networking
brew "sevenzip"
brew "unp"
brew "ipcalc"
brew "wakeonlan"

# Kubernetes and containers (Docker itself comes from Docker Desktop)
brew "kubernetes-cli"
brew "helm"
brew "k9s"
brew "kubectx"
brew "kind"
brew "skopeo"

# Cloud
brew "awscli"

# Languages. "node" is the current release line; it is an LTS line (26) until
# Node 27 arrives in April 2027 - switch to node@26 then.
brew "node"
brew "uv"
brew "pipx"

# Git credentials in the macOS Keychain (wired up in files/git/gitconfig)
cask "git-credential-manager"

# AI coding agents (Claude Code uses its own native installer)
brew "pi-coding-agent" if on?("INSTALL_PI")
brew "anomalyco/tap/opencode" if on?("INSTALL_OPENCODE")
brew "herdr" if on?("INSTALL_HERDR")
