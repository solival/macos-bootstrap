# macos-bootstrap

One script that turns a fresh **macOS** install into a developer workstation:
Homebrew, a curated set of CLI tools, the apps I use every day, AI coding
agents, zsh + oh-my-zsh, git aliases and a few Finder settings.

**Apple silicon Macs only.** Intel Macs are out of scope: the script stops on
them, and nothing here is written or tested for the `/usr/local` Homebrew
prefix. Run it from a native Terminal, not one under Rosetta.

Its companion for Linux is
[dev-vm-bootstrap](https://github.com/solival/dev-vm-bootstrap): the same CLI
tools, shell setup and git aliases, so the laptop and the dev VM feel alike.

## Quick start

Log in as your normal (admin) user, open Terminal and run — **no clone
needed**:

```bash
curl -fsSL https://raw.githubusercontent.com/solival/macos-bootstrap/main/bootstrap.sh | bash
```

The script asks for your password once (for Homebrew and app installers),
asks for any [personal settings](#personal-settings) it does not have yet, and
downloads the rest of this repo by itself.

To pin a version, use the same tag or commit in both places:

```bash
REF=v1.0.0
curl -fsSL "https://raw.githubusercontent.com/solival/macos-bootstrap/$REF/bootstrap.sh" \
  | BOOTSTRAP_REF=$REF bash
```

Or from a clone:

```bash
git clone https://github.com/solival/macos-bootstrap.git && cd macos-bootstrap
./bootstrap.sh
```

Do **not** run it with `sudo`: Homebrew refuses to run as root.

The script is safe to re-run. It skips what is done, refreshes the files it
manages and upgrades Homebrew packages. The whole script sits inside a `main`
function called on its last line, so a download cut off half-way runs nothing.

## What you get

| Area | Contents |
|---|---|
| Package manager | Homebrew (+ Xcode Command Line Tools); [`Brewfile`](Brewfile), [`Brewfile.apps`](Brewfile.apps) |
| CLI tools | git, git-lfs, gh, jq, yq, wget, ripgrep, fd, fzf, bat, eza, lazygit, neovim + LazyVim, procs, btop, htop, bottom, direnv, shellcheck, 7zip, unp, ipcalc, wakeonlan |
| Kubernetes | kubectl, helm, k9s, kubectx/kubens, kind, skopeo; `devk8s` helper with a local registry on `localhost:5001` |
| Cloud | GitHub CLI, AWS CLI v2 |
| Languages | Node.js, uv, pipx |
| AI agents | Claude Code (native installer), pi, opencode, Herdr |
| Apps | Docker Desktop, VS Code, VSCodium, Brave, Obsidian, draw.io, VLC, Stats, Herdr, Rex |
| Fonts | JetBrains Mono Nerd Font |
| Shell | oh-my-zsh with autosuggestions/completions/syntax-highlighting, fzf, eza, bat |
| Git | aliases (`st`, `co`, `hist`, `bl`, ...), `pull.ff only`, `init.defaultBranch main`, Git Credential Manager (Keychain) |
| macOS | Finder shows hidden files, path bar, status bar and extensions; no `.DS_Store` on network shares |

**Rex** has no Homebrew cask (the `rex` formula is an unrelated tool) and its
install script is Linux-only. The bootstrap reads Rex's update feed, downloads
the DMG and installs `Rex.app` only after its code signature, its Apple team ID
(pinned in `REX_TEAM_ID`) and Gatekeeper all check out. After that Rex updates
itself.

## Personal settings

Nothing personal is stored in this repo. Three settings can be personal:

| Setting | Used for |
|---|---|
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | `user.name` / `user.email` in `~/.gitconfig` |
| `COMPUTER_NAME` | Computer name, `HostName` and `LocalHostName` (`<name>.local`) |

For each one the script uses the first of:

1. **An environment variable**:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/solival/macos-bootstrap/main/bootstrap.sh \
     | GIT_USER_NAME="Jane Doe" GIT_USER_EMAIL="jane@example.com" COMPUTER_NAME="jane-mbp" bash
   ```

   Set a variable to an empty value (`COMPUTER_NAME=`) to skip it without being
   asked.
2. **`~/.config/macbox/config`**, a private `KEY=value` file outside the repo
   (template: [`config.example`](config.example)). It is parsed as data, never
   executed.
3. **A prompt on the terminal** — this works when the script is piped from
   curl. The git questions are only asked when `~/.gitconfig` has no identity
   yet; Enter skips. Answers (including "skip") are saved to
   `~/.config/macbox/config` (mode 600), so the next run does not ask again.
   Set `PROMPT=0` to turn prompts off.

If none of them gives a value, the setting is left alone and the summary at
the end shows the command to set it by hand. An identity already in
`~/.gitconfig` is only replaced when you pass a value yourself.

Things the script never handles:

- **Logins** — Claude, GitHub, AWS, Docker and the agents: you sign in after
  the run (see [After the first run](#after-the-first-run)).
- **Private aliases** (hosts, MAC addresses for `wakeonlan`, ...) — put them in
  `~/.aliases`; the shared zshrc loads it.
- **Credentials on disk** — git uses Git Credential Manager and the Keychain,
  never `credential.helper store`.

## After the first run

Open a new terminal, then:

```bash
open -a "Docker Desktop"           # accept the licence once, let the engine start
claude                             # then /login
gh auth login && gh auth setup-git
aws configure sso
open -a Rex && open -a Herdr       # Rex sets up its rex CLI on first start
rex skill setup --agent claude
devk8s up dev                      # kind cluster + registry localhost:5001
```

## Options

Environment variables, `1` = on, `0` = off.

| Variable | Default | Meaning |
|---|---|---|
| `GIT_USER_NAME`, `GIT_USER_EMAIL` | – | git identity (see [Personal settings](#personal-settings)) |
| `COMPUTER_NAME` | – | computer and host name |
| `INSTALL_APPS` | `1` | GUI apps and fonts from `Brewfile.apps` |
| `INSTALL_CLAUDE` | `1` | Claude Code |
| `INSTALL_PI` / `INSTALL_OPENCODE` | `1` | agent CLIs |
| `INSTALL_HERDR` | `1` | Herdr CLI, plus its app with `INSTALL_APPS` |
| `INSTALL_REX` | `1` | Rex.app |
| `INSTALL_NVIM` | `1` | LazyVim starter config |
| `MACOS_DEFAULTS` | `1` | Finder and window settings ([`files/macos/defaults.sh`](files/macos/defaults.sh)) |
| `PROMPT` | `1` | ask for missing personal settings |
| `MACBOX_CONFIG` | `~/.config/macbox/config` | personal settings file |
| `BOOTSTRAP_REF` | `main` | branch/tag/commit to fetch the repo from when piped |

## Shell and dotfiles

| File | Owner | On re-run |
|---|---|---|
| `~/.config/macbox/zshrc` | script | overwritten |
| `~/.config/macbox/env.zsh` | script | overwritten (PATH, Homebrew, `EDITOR`) |
| `~/.zshrc` | **you** | created once (sources the file above; add `macbox_plugins=(...)` before it for extra oh-my-zsh plugins) |
| `~/.zshenv`, `~/.zprofile` | you | only the `# >>> macbox >>>` block is replaced |
| `~/.config/macbox/gitconfig` | script | overwritten; included from your `~/.gitconfig` |
| `~/.config/nvim` | you | created once from the LazyVim starter |
| `~/.local/bin/devk8s` | script | overwritten |
| `~/.config/macbox/config` | you | the script only appends prompt answers |

If you already have a `~/.zshrc`, it is left alone and the run warns that it
does not load the shared config. Move it aside (`mv ~/.zshrc ~/.zshrc.old`)
and re-run, then copy over what you still need.

oh-my-zsh and its plugins update on every run (`git pull`), so the oh-my-zsh
self-update prompt is off.

**Agents and aliases:** Claude Code copies your shell's aliases into the shell
it runs commands in. Aliases that change output — `cat`→`bat`, `ls`→`eza`,
`tree` — are only defined when `CLAUDECODE` is unset, so agents get plain
`cat` and `ls`.

## `devk8s` — kind clusters wired to a local registry

```
devk8s up [name] [workers]    # default: name "dev", 0 workers
devk8s down [name]
devk8s ls
devk8s kubeconfig [name]      # path of ~/.kube/kind-<name>.config
```

Needs Docker Desktop running. Each node maps `localhost:5001` to the
`kind-registry` container (kind's
[local registry recipe](https://kind.sigs.k8s.io/docs/user/local-registry/)),
and each cluster gets its own kubeconfig. In zsh, `chcl` switches `KUBECONFIG`
between them and `ns` picks a namespace for `kk`.

```bash
docker buildx build --platform linux/amd64,linux/arm64 -t localhost:5001/app:dev --push .
```

## Security notes

- The repo is public: no secrets, names, emails or hostnames in it. Personal
  values come from options, a file in your home directory, or prompts.
- Homebrew packages are verified by Homebrew. Rex.app is checked against its
  code signature, a pinned team ID and Gatekeeper.
- Installers piped from `curl` run unpinned: Homebrew, Claude Code, and
  oh-my-zsh (cloned from GitHub).
