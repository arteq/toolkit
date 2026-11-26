# Toolkit

## Packages install
```sh
apt install \
    zsh \
    zsh-syntax-highlighting \
    git \
    git-delta \
    curl \
    wget \
    ca-certificates \
    tmux \
    htop \
    gpg \
    fzf \
    fuse \
    nodejs \
    eza
```

> `git-delta` provides the `delta` pager used by `config/git/gitconfig`
> (available in Debian 13+ / Ubuntu 24.04+; on older releases install the
> `.deb` from https://github.com/dandavison/delta/releases).

## Neovim (latest version)
The default Debian/Ubuntu repositories usually ship an outdated Neovim, and the
plugins used here (e.g. `telescope.nvim`, `coc.nvim`) need a recent one. Pick
one of the two methods below (`neovim` is intentionally not in the package list
above).

### Method 1: official release in your home directory (no sudo)
Nothing is written outside `$HOME`. `~/.local/bin` is already on `PATH` via
`config/zsh/zshenv`.
```sh
# x86_64 (use nvim-linux-arm64 on ARM)
cd "$(mktemp -d)"
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
mkdir -p ~/.local/opt ~/.local/bin
rm -rf ~/.local/opt/nvim-linux-x86_64
tar -C ~/.local/opt -xzf nvim-linux-x86_64.tar.gz
ln -sf ~/.local/opt/nvim-linux-x86_64/bin/nvim ~/.local/bin/nvim
nvim --version
```
Re-run the same commands to upgrade. Alternative: download
`nvim-linux-x86_64.appimage` from https://github.com/neovim/neovim/releases
(needs `fuse`), `chmod +x` it and save it as `~/.local/bin/nvim`.

### Method 2: apt through the `latest-debs` repository (requires sudo)
The repositories shipped with Debian carry an old Neovim, so enable the
third-party [`latest-debs`](https://github.com/latest-debs/apt-repo) repository
with `extrepo`. It rebuilds the upstream Neovim releases as `.deb` packages
(suites: bookworm, trixie, forky, sid), so the newest version is installed and
updated through plain `apt`.
```sh
sudo apt install extrepo
sudo extrepo enable latest-debs
sudo apt update
sudo apt install neovim
apt policy neovim   # should show the latest-debs repository as the candidate
nvim --version
```
> - `latest-debs` is a community project (best-effort, no SLA); a build can
>   appear a little after the upstream release. Use Method 1 if you need the
>   very newest version immediately or prefer not to add a third-party source.
> - If `extrepo enable latest-debs` reports an unknown repository, the local
>   `extrepo-data` is too old: run `sudo extrepo update` (or `sudo apt update &&
>   sudo apt upgrade extrepo-data`) and retry.
> - Undo with `sudo extrepo disable latest-debs`.
> - Ubuntu has no `extrepo` workflow here; use Method 1, or the PPA
>   `ppa:neovim-ppa/unstable` (`sudo add-apt-repository ppa:neovim-ppa/unstable`).

## Oh My Posh
`curl -s https://ohmyposh.dev/install.sh | bash -s`

## NVM (node version manager)
Installed automatically by `install.sh` into `~/.local/share/nvm` (outside the
repository; `NVM_DIR` is exported in `config/zsh/zshenv`), together with the
latest Node LTS. Manual equivalent:
```sh
export NVM_DIR="$HOME/.local/share/nvm"
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | PROFILE=/dev/null bash
. "$NVM_DIR/nvm.sh" && nvm install --lts
```

## Update default shell
```sh
which zsh
chsh
```


## Run install script
```sh
git clone <repo url> ~/.toolkit
~/.toolkit/install.sh
```

The script is idempotent. It:
1. moves the repository to `~/.toolkit` (if it is elsewhere),
2. creates the required directories,
3. links the config **file by file** into real directories
   (`~/.config/{zsh,git,herdr,nvim}`, `~/.zshenv`, `~/.gitconfig`,
   `~/.tmux.conf`); existing targets are renamed to `<name>.<unix timestamp>`,
4. installs nvm + Node LTS and the Neovim plugins,
5. prints (does not install) any missing external tools.

Directories are deliberately **not** symlinked into the repo: runtime files
written by apps (herdr logs/sockets/session, nvim history, ...) land in the real
`~/.config/<tool>` directory, so `git status` in the repo only ever shows real
changes. New files added under `config/<tool>/` are linked on the next
`install.sh` run; links to removed files are pruned.

Upgrading from the old layout (whole directories symlinked): `install.sh`
converts them to real directories and moves runtime files out of the repo.

### Manual install
Only for reference; `install.sh` does all of this.
```sh
mkdir -p ~/.config/{zsh,git,herdr,nvim} ~/.local/state/zsh ~/.local/share/zsh/plugins ~/.cache/zsh

for f in ~/.toolkit/config/zsh/*; do ln -s "$f" ~/.config/zsh/; done   # + .zshrc, minus zshenv
ln -s ~/.toolkit/config/git/gitcommit ~/.config/git/gitcommit
ln -s ~/.toolkit/config/git/ignore ~/.config/git/ignore
ln -s ~/.toolkit/config/herdr/config.toml ~/.config/herdr/config.toml
for f in ~/.toolkit/config/nvim/*; do ln -s "$f" ~/.config/nvim/; done
ln -s ~/.toolkit/config/zsh/zshenv ~/.zshenv
ln -s ~/.toolkit/config/git/gitconfig ~/.gitconfig
ln -s ~/.toolkit/config/tmux/tmux.conf ~/.tmux.conf
```

## First run
- zsh plugins are cloned automatically on the first shell start; update them with `zplugin-update`.
- Neovim bootstraps vim-plug and installs plugins on the first start (`:PlugUpdate` to update).
