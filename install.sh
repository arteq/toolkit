#!/usr/bin/env bash
# Sets up personal config files by symlinking them from this repository.
set -euo pipefail

TS="$(date +%s)"
TARGET_REPO="$HOME/.toolkit"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Status helpers: each prefixes the message with an icon showing what happened.
log()     { printf '🔹 %s\n' "$*"; }        # neutral info / step
ok()      { printf '✅ %s\n' "$*"; }        # succeeded
skip()    { printf '⏭️  %s\n' "$*"; }       # nothing to do, already in place
path()    { printf '📂 %s\n' "$*"; }        # directory created
linked()  { printf '🔗 %s\n' "$*"; }        # symlink created
installing() { printf '⬇️  %s\n' "$*"; }       # installing something
warn()    { printf '⚠️  %s\n' "$*" >&2; }   # non-fatal problem
fail()    { printf '❌ %s\n' "$*" >&2; }    # failure

# If the target exists (and is not already the correct symlink), rename it
# to <name>.<unix timestamp>.
backup_if_exists() {
    local path="$1"
    if [ -e "$path" ] || [ -L "$path" ]; then
        path "Target exists, renaming $path -> $path.$TS"
        mv "$path" "$path.$TS"
    fi
}

make_dir() {
    local dir="$1"
    if [ -d "$dir" ] && [ ! -L "$dir" ]; then
        skip "Directory already exists: $dir"
        return
    fi
    backup_if_exists "$dir"
    path "Creating directory $dir"
    mkdir -p "$dir"
}

link() {
    local src="$1" dest="$2"
    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
        skip "Link already in place: $dest -> $src"
        return
    fi
    backup_if_exists "$dest"
    linked "Linking $dest -> $src"
    ln -s "$src" "$dest"
}

# Older installs linked whole directories (~/.config/<tool> -> repo), so every
# file an app wrote at runtime (logs, sockets, caches) ended up inside the git
# repository. Turn such a symlink into a real directory and move the
# untracked/ignored files (the runtime files) out of the repo into it.
migrate_dir_symlink() {
    local dir="$1" target="$2" prefix f
    prefix="${target#"$REPO_REAL"/}"
    path "Converting directory symlink $dir into a real directory"
    rm "$dir"
    mkdir -p "$dir"
    if git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
        while IFS= read -r -d '' f; do
            mkdir -p "$dir/$(dirname "${f#"$prefix"/}")"
            mv "$REPO/$f" "$dir/${f#"$prefix"/}"
            log "Moved runtime file out of the repo: $f -> $dir/${f#"$prefix"/}"
        done < <(git -C "$REPO" ls-files -o -z -- "$prefix")
    fi
    # git never lists sockets (e.g. herdr.sock); move those too
    while IFS= read -r -d '' f; do
        mv "$f" "$dir/${f#"$target"/}"
        log "Moved socket out of the repo: ${f#"$REPO_REAL"/}"
    done < <(find "$target" -type s -print0)
}

# Make sure $1 is a real directory (not a symlink into the repo).
ensure_real_dir() {
    local dir="$1" target
    if [ -L "$dir" ]; then
        target="$(readlink -f "$dir")"
        case "$target" in
            "$REPO_REAL"/*) migrate_dir_symlink "$dir" "$target"; return ;;
        esac
    fi
    make_dir "$dir"
}

# Remove symlinks into the repo whose source file no longer exists.
prune_links() {
    local dir="$1" l
    while IFS= read -r -d '' l; do
        case "$(readlink "$l")" in
            "$REPO"/*) if [ ! -e "$l" ]; then
                           warn "Removing dangling link $l"
                           rm "$l"
                       fi ;;
        esac
    done < <(find "$dir" -type l -print0)
}

# link_tree <repo subdir> <dest dir> [relative files to leave out...]
# Symlinks every file of config/<tool> into a REAL directory, file by file,
# so files created at runtime in <dest dir> never land in the repository.
link_tree() {
    local sub="$1" dest="$2" f rel ex
    shift 2
    ensure_real_dir "$dest"
    while IFS= read -r -d '' f; do
        rel="${f#"$REPO/$sub"/}"
        for ex in "$@"; do
            [ "$rel" = "$ex" ] && continue 2
        done
        mkdir -p "$(dirname "$dest/$rel")"
        link "$f" "$dest/$rel"
    done < <(find "$REPO/$sub" -type f -print0 | sort -z)
    prune_links "$dest"
}

# 1. Move the repository to a hidden directory
if [ "$SRC" = "$TARGET_REPO" ]; then
    skip "Repository already located at $TARGET_REPO"
else
    backup_if_exists "$TARGET_REPO"
    path "Moving repository $SRC -> $TARGET_REPO"
    mv "$SRC" "$TARGET_REPO"
fi
REPO="$TARGET_REPO"
REPO_REAL="$(readlink -f "$REPO")"
cd "$HOME"

# 2. Create necessary directories
make_dir "$HOME/.config"
make_dir "$HOME/.local/state/zsh"
make_dir "$HOME/.local/share/zsh/plugins"
make_dir "$HOME/.cache/zsh"

# 3. Link config files, file by file (never whole directories)
link_tree config/zsh    "$HOME/.config/zsh"    zshenv
link_tree config/git    "$HOME/.config/git"    gitconfig
link_tree config/herdr  "$HOME/.config/herdr"
link_tree config/nvim   "$HOME/.config/nvim"
link "$REPO/config/zsh/zshenv"       "$HOME/.zshenv"
link "$REPO/config/git/gitconfig"    "$HOME/.gitconfig"
link "$REPO/config/tmux/tmux.conf"   "$HOME/.tmux.conf"

# 4. Node via nvm, installed outside the repo (same path as NVM_DIR in zshenv)
NVM_VERSION="v0.41.0"
export NVM_DIR="$HOME/.local/share/nvm"   # keep in sync with config/zsh/zshenv
export NVM_SYMLINK_CURRENT=true
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    if command -v curl >/dev/null 2>&1; then
        installing "Installing nvm $NVM_VERSION into $NVM_DIR"
        # Make sure the target (and its parents, e.g. ~/.local/share) exists
        mkdir -p "$NVM_DIR"
        if curl -fsSo- "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" \
            | PROFILE=/dev/null bash; then
            ok "nvm installed"
        else
            fail "nvm install failed, see README"
        fi
    else
        warn "curl not found, skipping nvm install"
    fi
else
    skip "nvm already installed: $NVM_DIR"
fi
if [ -s "$NVM_DIR/nvm.sh" ]; then
    # Fresh bash: nvm.sh is not compatible with this script's `set -eu`.
    # `nvm use` also (re)creates the $NVM_DIR/current symlink used by PATH.
    if bash -c '
        . "$NVM_DIR/nvm.sh"
        if ! ls "$NVM_DIR"/versions/node/* >/dev/null 2>&1; then
            nvm install --lts
        fi
        nvm use default >/dev/null 2>&1 || nvm use --lts
    '; then
        ok "Node ready: $(readlink "$NVM_DIR/current" 2>/dev/null || echo 'n/a')"
    else
        fail "Node setup via nvm failed, run: nvm install --lts"
    fi
fi

# 5. Install Neovim plugins (vim-plug is bootstrapped by init.vim)
if command -v nvim >/dev/null 2>&1; then
    installing "Installing Neovim plugins (vim-plug bootstrap + PlugInstall)"
    # coc.nvim needs node on PATH
    if PATH="$NVM_DIR/current/bin:$PATH" nvim --headless +'PlugInstall --sync' +qall; then
        ok "Neovim plugins installed"
    else
        fail "Neovim plugin install failed, run :PlugInstall manually"
    fi
else
    skip "nvim not found, skipping plugin install (install neovim and run nvim once)"
fi

# 6. Report external tools the configs rely on (nothing is installed here)
need() { command -v "$1" >/dev/null 2>&1 || warn "missing '$1': $2"; }
need zsh        "apt install zsh (then chsh -s \"\$(command -v zsh)\")"
need git        "apt install git"
need curl       "apt install curl"
need tmux       "apt install tmux"
need fzf        "apt install fzf"
need eza        "apt install eza"
need delta      "apt install git-delta (git pager)"
need nvim       "see README, 'Neovim' section"
need oh-my-posh "curl -s https://ohmyposh.dev/install.sh | bash -s"
need herdr      "optional terminal multiplexer (config/herdr)"

ok "Done. Repository is at $REPO. Start a new zsh session."
