# CLAUDE.md

Bootstrap for a fresh macOS developer workstation. See README.md for what it
installs and why.

**Scope: Apple silicon (arm64) only.** Intel Macs are out of scope - preflight
stops on x86_64. Homebrew is always `/opt/homebrew`; don't add `/usr/local`
fallbacks or Intel branches. (`/usr/local/share/gcm-core` in the gitconfig is
Git Credential Manager's own install path on every Mac, not an Intel prefix.)

Linux counterpart: github.com/solival/dev-vm-bootstrap —
keep the shared parts (zshrc, gitconfig aliases, devk8s) in step with it.

## Layout

- `bootstrap.sh` — the only entry point. Runs as the user (not root); uses
  sudo only where macOS needs it. Everything is inside `main()`, called on the
  last line.
- `Brewfile` (CLI, always) and `Brewfile.apps` (GUI + fonts, `INSTALL_APPS`).
  They are Ruby: `INSTALL_*` switches are read with `on?("NAME")`. Homebrew
  drops most environment variables, so `bootstrap.sh` exports each switch a
  Brewfile needs as `HOMEBREW_MACBOX_<NAME>`.
- `files/` — everything installed as a file. `bootstrap.sh` finds the repo next
  to itself, or downloads `solival/macos-bootstrap@$BOOTSTRAP_REF` from
  codeload.github.com when piped from curl.
  - `shell/` zsh config; `*.block` files are marked blocks
  - `git/gitconfig` aliases and defaults (included, not copied)
  - `bin/devk8s` → `~/.local/bin`
  - `macos/defaults.sh` `defaults write` settings, one per line
- `config.example` — template for the user's private `~/.config/macbox/config`.

## Rules

- **The repo is public.** No secrets, tokens, hostnames, IPs, MAC addresses,
  emails or personal names in any file. Personal values come from env vars,
  `~/.config/macbox/config` or prompts (`resolve_settings`); logins happen
  interactively after the bootstrap.
- **Re-runnable.** Every step must be safe to run again. One ownership model
  per file:
  - managed (overwritten every run): `put`
  - created once (user owns it afterwards): `put_once`
  - shared (user file with our section): `put_block`, markers
    `# >>> macbox >>>` / `# <<< macbox <<<`
- **Config goes in `files/`, not heredocs** in `bootstrap.sh`.
- Packages go in a Brewfile, not `brew install` calls. Use a direct download
  only when there is no formula/cask, and then verify it (see `install_rex`:
  code signature + pinned team ID + Gatekeeper).
- **Never add `brew "rex"`** — that formula is Rexify, not Superlogical's Rex.
- **bash 3.2.** `curl | bash` on a fresh Mac runs Apple's `/bin/bash` 3.2:
  no `BASHPID`, `mapfile`, associative arrays, `${x,,}`, and no `"${arr[@]}"`
  on an empty array under `set -u`. Test with `/bin/bash`, not Homebrew's.
- The ERR trap only reports in the main shell (`BASH_SUBSHELL == 0`); inside
  `$(...)` a failing command is often expected. Use an explicit `die` there.
- `die` for anything that must stop the run; `warn` (collected and printed at
  the end) for optional parts.
- Commands that might read stdin get `</dev/null`: when piped from curl, stdin
  is the script itself. Prompts read from `/dev/tty` (`ask`, `have_tty`).
- `pipefail` is on: never end a pipeline with a reader that stops early
  (`grep -q`, `head`, `awk '{...; exit}'`). Use `grep ... >/dev/null`,
  `awk 'NR == 1'` instead.
- Shell config must not change command output for agents: output-changing
  aliases go behind `[[ -z "${CLAUDECODE:-}" ]]`.
- New option → add it to the header comment of `bootstrap.sh`, the Config
  block, and the README options table. New personal setting → also
  `SETTINGS`, `setting_current`, `setting_label`, `config.example`.

## Checks before committing

```bash
bash -n bootstrap.sh files/bin/* files/macos/defaults.sh \
  && shellcheck -S warning bootstrap.sh files/bin/* files/macos/defaults.sh \
  && zsh -n files/shell/zshrc files/shell/zshrc.stub files/shell/env.zsh \
            files/shell/zshenv.block files/shell/zprofile.block \
  && ruby -c Brewfile Brewfile.apps \
  && ! git grep -nIiE '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}|([0-9a-f]{2}:){5}[0-9a-f]{2}|/Users/[a-z]' \
       -- ':!README.md' ':!CLAUDE.md'
```

The last line looks for emails, MAC addresses and home paths
(`gitleaks detect` is a stronger optional check). To unit-test a helper
function, source the script without its last line:
`sed '$d' bootstrap.sh > /tmp/lib.sh && bash -c 'source /tmp/lib.sh; ...'`.

## Test checklist (fresh macOS user or VM)

First tested 2026-12-13 in a Tart VM (`ghcr.io/cirruslabs/macos-golden-gate-vanilla`,
macOS 27.2, arm64). Tart now installs with `brew install openai/tools/tart`.
That image gives `admin` passwordless sudo, so the password prompt is untested.

- [x] One-liner from GitHub, no clone (fetches the repo). Run 1 found: false
      `[error]` lines from the ERR trap inside `$(...)`, opencode refused
      from an untrusted tap (Homebrew 7), blank kubectl/helm/k9s versions,
      a "Terminated" notice from the sudo keep-alive - all fixed
- [x] Second run from a clone: blocks not duplicated, user files untouched,
      no prompts, no warnings
- [x] Prompts work when piped from curl; answers saved to the config file
- [ ] `PROMPT=0` and no tty: warns instead of asking
- [ ] sudo password prompt when piped from curl (needs an image without
      passwordless sudo)
- [x] Rex.app installs from the DMG (signature, team, Gatekeeper pass)
- [ ] A tampered Rex.app is rejected
- [x] No Command Line Tools dialog from the `/usr/bin/git` stub
- [ ] Docker Desktop: `devk8s up dev` pulls from `localhost:5001` (real
      hardware only - a macOS VM cannot run Docker Desktop's VM)
- [x] `CLAUDECODE=1 zsh -i` has no `cat`/eza aliases

VM gotcha: if the host runs its own DNS server on port 53 (e.g. Homebrew
dnsmasq), the VM's DNS at 192.168.64.1 does not answer. Inside the VM:
`sudo networksetup -setdnsservers Ethernet 1.1.1.1 8.8.8.8`.
