# CLAUDE.md

Bootstrap for a fresh macOS developer workstation. See README.md for what it
installs and why. Linux counterpart: github.com/solival/dev-vm-bootstrap —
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

- [ ] One-liner from GitHub, no clone (fetches the repo)
- [ ] Second run: blocks not duplicated, user files untouched, no prompts
- [ ] Prompts work when piped from curl; answers saved to the config file
- [ ] `PROMPT=0` and no tty: warns instead of asking
- [ ] Rex.app installs from the DMG; checks reject a tampered app
- [ ] Docker Desktop: `devk8s up dev` pulls from `localhost:5001`
- [ ] `CLAUDECODE=1 zsh -i` has no `cat`/eza aliases
- [ ] Intel Mac (`/usr/local` prefix)
