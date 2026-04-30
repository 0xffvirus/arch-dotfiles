#!/usr/bin/env bash
# Arch Linux setup bootstrap. Idempotent; safe to re-run.

set -Eeuo pipefail

# ───────── colors / output ─────────
if [[ -t 1 ]]; then
    BOLD=$'\033[1m'; RED=$'\033[31m'; GRN=$'\033[32m'
    YLW=$'\033[33m'; BLU=$'\033[34m'; DIM=$'\033[2m'; RST=$'\033[0m'
else
    BOLD=""; RED=""; GRN=""; YLW=""; BLU=""; DIM=""; RST=""
fi
log()  { printf '%s==>%s %s\n' "$BLU$BOLD" "$RST" "$*"; }
ok()   { printf '%s ✓ %s%s\n' "$GRN" "$*" "$RST"; }
warn() { printf '%s ! %s%s\n' "$YLW" "$*" "$RST"; }
die()  { printf '%s ✗ %s%s\n' "$RED$BOLD" "$*" "$RST" >&2; exit 1; }

trap 'die "failed at line $LINENO"' ERR

confirm() {
    local prompt="${1:-continue?} [y/N] "
    if [[ "${ASSUME_YES:-0}" == "1" ]]; then
        printf '%s%s%s y (auto)\n' "$DIM" "$prompt" "$RST"
        return 0
    fi
    local ans
    read -r -p "$prompt" ans
    [[ "$ans" =~ ^[Yy]$ ]]
}

# ───────── preflight ─────────
[[ "$EUID" -ne 0 ]] || die "Run as a normal user with sudo, not as root."
[[ -f /etc/arch-release ]] || die "This script only runs on Arch Linux."
command -v sudo >/dev/null || die "sudo is required."
command -v pacman >/dev/null || die "pacman not found (??)."

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

PKG_LIST="$REPO_DIR/pkglist.txt"
AUR_LIST="$REPO_DIR/aur-pkglist.txt"
SVC_LIST="$REPO_DIR/services.txt"
DOTFILES_DIR="$REPO_DIR/dotfiles"

[[ -f "$PKG_LIST" ]] || die "missing $PKG_LIST"
[[ -f "$AUR_LIST" ]] || die "missing $AUR_LIST"
[[ -f "$SVC_LIST" ]] || die "missing $SVC_LIST"
[[ -d "$DOTFILES_DIR" ]] || die "missing $DOTFILES_DIR"

log "About to bootstrap an Arch system from this repo."
log "  repo:     $REPO_DIR"
log "  user:     $USER"
log "  home:     $HOME"
echo
confirm "Proceed?" || die "Aborted by user."

# ───────── 1. mirrors / system update ─────────
log "Refreshing mirrors and updating system (sudo pacman -Syu)..."
sudo pacman -Syu --noconfirm
ok "system up to date"

# ───────── 2. AUR helper ─────────
AUR_HELPER=""
for h in yay paru; do
    if command -v "$h" >/dev/null 2>&1; then AUR_HELPER="$h"; break; fi
done
if [[ -z "$AUR_HELPER" ]]; then
    log "No AUR helper found. Installing yay from AUR source..."
    sudo pacman -S --needed --noconfirm git base-devel
    tmp="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay.git "$tmp/yay"
    pushd "$tmp/yay" >/dev/null
    makepkg -si --noconfirm
    popd >/dev/null
    rm -rf "$tmp"
    AUR_HELPER="yay"
fi
ok "AUR helper: $AUR_HELPER"

# ───────── 3. native packages ─────────
log "Installing pacman packages from $(basename "$PKG_LIST")..."
mapfile -t native_pkgs < <(grep -vE '^\s*(#|$)' "$PKG_LIST")
if (( ${#native_pkgs[@]} > 0 )); then
    sudo pacman -S --needed --noconfirm "${native_pkgs[@]}"
fi
ok "native packages installed (${#native_pkgs[@]})"

# ───────── 4. AUR packages ─────────
log "Installing AUR packages from $(basename "$AUR_LIST")..."
mapfile -t aur_pkgs < <(grep -vE '^\s*(#|$)' "$AUR_LIST")
if (( ${#aur_pkgs[@]} > 0 )); then
    "$AUR_HELPER" -S --needed --noconfirm "${aur_pkgs[@]}"
fi
ok "AUR packages installed (${#aur_pkgs[@]})"

# ───────── 5. stow ─────────
if ! command -v stow >/dev/null 2>&1; then
    log "Installing GNU Stow..."
    sudo pacman -S --needed --noconfirm stow
fi
ok "stow available"

# ───────── 6. backup conflicting dotfiles ─────────
backup_dir="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
log "Backing up conflicting files to $backup_dir (only if conflicts exist)..."

backup_one() {
    local target="$1"
    if [[ -e "$target" || -L "$target" ]] && [[ ! -L "$target" || "$(readlink -f "$target")" != "$DOTFILES_DIR"* ]]; then
        mkdir -p "$backup_dir"
        local rel="${target#$HOME/}"
        mkdir -p "$backup_dir/$(dirname "$rel")"
        mv "$target" "$backup_dir/$rel"
        warn "  backed up $target"
    fi
}

# Walk every file under each module and back up the corresponding $HOME path
for module_dir in "$DOTFILES_DIR"/*/; do
    [[ -d "$module_dir" ]] || continue
    while IFS= read -r -d '' f; do
        rel="${f#$module_dir}"
        backup_one "$HOME/$rel"
    done < <(find "$module_dir" -mindepth 1 \( -type f -o -type l \) -print0)
done

if [[ -d "$backup_dir" ]]; then
    ok "backups stored in $backup_dir"
else
    ok "no conflicts to back up"
fi

# ───────── 7. stow dotfiles ─────────
log "Stowing dotfile modules..."
cd "$DOTFILES_DIR"
shopt -s nullglob
for module in */; do
    module="${module%/}"
    log "  stow $module"
    stow --restow --target="$HOME" "$module"
done
shopt -u nullglob
cd "$REPO_DIR"
ok "dotfiles stowed into \$HOME"

# ───────── 8. services ─────────
log "Enabling services from $(basename "$SVC_LIST")..."
while IFS= read -r line; do
    [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
    scope="${line%%:*}"
    unit="${line#*:}"
    case "$scope" in
        system)
            if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
                ok "  [system] $unit already enabled"
            else
                sudo systemctl enable --now "$unit" || warn "  failed to enable $unit"
                ok "  [system] enabled $unit"
            fi
            ;;
        user)
            if systemctl --user is-enabled --quiet "$unit" 2>/dev/null; then
                ok "  [user] $unit already enabled"
            else
                systemctl --user enable --now "$unit" || warn "  failed to enable user $unit"
                ok "  [user] enabled $unit"
            fi
            ;;
        *)
            warn "  unknown scope '$scope' (line: $line)"
            ;;
    esac
done < "$SVC_LIST"

# ───────── 9. shell ─────────
current_shell="$(getent passwd "$USER" | cut -d: -f7)"
if [[ "$current_shell" != "$(command -v zsh)" ]]; then
    log "Default shell is $current_shell. Change to zsh?"
    if confirm "Run chsh -s $(command -v zsh)?"; then
        chsh -s "$(command -v zsh)"
        ok "default shell changed to zsh (effective on next login)"
    fi
fi

# ───────── 10. summary ─────────
echo
printf '%s%s========== DONE ==========%s\n' "$GRN" "$BOLD" "$RST"
cat <<EOF

Manual post-install checklist:

  1. Set your git identity:
       git config --global user.name  "Your Name"
       git config --global user.email "you@example.com"
     (or edit ~/.gitconfig — currently has CHANGE_ME placeholders)

  2. Log into Tailscale:
       sudo tailscale up

  3. Set the Claude Code multi-model token in your shell env, e.g.
     in ~/.config/zsh/secrets.zsh (then \`source\` it from .zshrc) or
     systemd user environment:
       export ANTHROPIC_AUTH_TOKEN="sk-..."
     The qwen / qwencoder / glm / kimi shell functions read this var.

  4. Add yourself to the docker group (already done if you used this repo's
     pkglist), then re-login:
       sudo usermod -aG docker "\$USER"

  5. Wallpapers / Hyprland: review ~/.config/hypr/hyprland.conf — it
     references /home/<orig-user>/Documents/wallpapers/* paths. Adjust
     to your own wallpapers or remove those mpvpaper exec-once lines.

  6. SDDM session: log out and pick "Hyprland" from the session menu.

  7. NVIDIA-only: if you don't have an NVIDIA GPU, you may want to skip
     nvidia-* packages. Edit pkglist.txt before re-running.

  8. Backups (if any) live at: ~/.dotfiles-backup-*/

EOF
