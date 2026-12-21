#!/usr/bin/env bash
# macOS settings, applied by bootstrap.sh when MACOS_DEFAULTS=1.
# One setting per line, so any of them is easy to drop. Safe to re-run.
set -uo pipefail

# Finder: hidden files, path bar, status bar, all file extensions
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# No .DS_Store files on network shares
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true

# Ctrl+Cmd+drag moves a window from any point inside it (apps pick this up
# when they next start; all of them after logging out and back in)
defaults write NSGlobalDomain NSWindowShouldDragOnGesture -bool true

killall Finder >/dev/null 2>&1 || true
echo "    Finder and window settings applied"
