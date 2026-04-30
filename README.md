# arch-setup

Reproducible Arch Linux + Hyprland setup. Run `install.sh` on a fresh Arch install
and you'll get the same packages, services, and dotfiles as the reference machine.

## What you get

- **WM**: Hyprland (Wayland) with waybar / mako / wofi / wlogout / swaylock
- **Display manager**: SDDM
- **Terminal**: kitty
- **Shell**: zsh + starship + zoxide + fzf + autosuggestions + syntax highlighting
- **Editor**: Neovim (LazyVim distro)
- **Multiplexer**: tmux
- **Stack**: NetworkManager, PipeWire, Bluetooth, Tailscale, Docker, NVIDIA (proprietary)
- **Dev tooling**: node/npm, go, rust, python, jdk, android-sdk, docker
- ~110 native packages, ~30 AUR packages

## Prerequisites

- Fresh Arch Linux install (with a regular user that has sudo / wheel)
- Internet connection
- A few GB of free disk space (Android SDK + LLVM + jdk pull a lot)

## Run it

```bash
git clone <this-repo> ~/arch-setup
cd ~/arch-setup
./install.sh
```

The script is **idempotent** — re-running it won't break anything. It uses
`pacman -S --needed` and `stow --restow`. Pass `ASSUME_YES=1 ./install.sh`
to skip the confirmation prompts (useful inside automation).

## What it does

1. Verifies you're on Arch and running as a normal user.
2. `sudo pacman -Syu` (refresh + full system upgrade).
3. Installs `yay` from AUR source if no AUR helper is found.
4. Installs every package listed in `pkglist.txt` (native) and `aur-pkglist.txt` (AUR).
5. Installs GNU Stow if missing.
6. Backs up any existing files in `$HOME` that would conflict, into
   `~/.dotfiles-backup-<timestamp>/`.
7. Symlinks every module under `dotfiles/` into `$HOME` via `stow`.
8. Enables the systemd units listed in `services.txt` (system + user scopes).
9. Offers to `chsh` your default shell to zsh.
10. Prints a final manual-step checklist.

## Layout

```
arch-setup/
├── install.sh              # bootstrap script
├── pkglist.txt             # explicit native packages (pacman -Qqen)
├── aur-pkglist.txt         # foreign / AUR packages (pacman -Qqem)
├── services.txt            # systemd units to enable (scope:unit)
├── README.md
└── dotfiles/               # GNU Stow modules — one per app
    ├── git/                # ~/.gitconfig
    ├── hypr/               # ~/.config/hypr/
    ├── kitty/              # ~/.config/kitty/
    ├── mako/               # ~/.config/mako/
    ├── nvim/               # ~/.config/nvim/  (LazyVim)
    ├── starship/           # ~/.config/starship.toml
    ├── swaylock/           # ~/.config/swaylock/
    ├── tmux/               # ~/.tmux.conf
    ├── waybar/             # ~/.config/waybar/
    ├── wlogout/            # ~/.config/wlogout/
    ├── wofi/               # ~/.config/wofi/
    └── zsh/                # ~/.zshrc
```

## Manual post-install checklist

The installer prints these at the end too:

- [ ] `git config --global user.{name,email}` (or edit `~/.gitconfig` — has `CHANGE_ME` placeholders)
- [ ] `sudo tailscale up` to log into Tailscale
- [ ] Set `ANTHROPIC_AUTH_TOKEN=sk-...` in your shell env so the multi-model
      Claude Code launchers (`qwen`, `qwencoder`, `glm`, `kimi`) work
- [ ] Re-login (or `newgrp docker`) so docker group membership takes effect
- [ ] Edit `~/.config/hypr/hyprland.conf` — its `mpvpaper` lines reference
      a hardcoded wallpaper path (`/home/<orig-user>/Documents/wallpapers/*`).
      Replace with your own wallpapers or comment those `exec-once` lines out.
- [ ] In SDDM, choose the **Hyprland** session at next login.
- [ ] If you don't have an NVIDIA GPU, drop the `nvidia-*` lines from
      `pkglist.txt` *before* running `install.sh`.

## Undoing it

To remove the dotfile symlinks (packages stay installed):

```bash
cd ~/arch-setup/dotfiles
for m in */; do stow -D --target="$HOME" "${m%/}"; done
```

Originals (if any) are still in `~/.dotfiles-backup-*`.

To uninstall packages, edit `pkglist.txt` / `aur-pkglist.txt` down to the
ones you want removed, then `sudo pacman -Rns $(cat pkglist.txt)` (don't
do this blindly — read what you're removing).

## Safety notes

- Secrets are **not** committed. The shipped `~/.zshrc` redacts the
  Anthropic token to `CHANGE_ME` and reads `$ANTHROPIC_AUTH_TOKEN` from
  the environment at runtime instead.
- `~/.gitconfig` ships with `CHANGE_ME` for both name and email.
- Browser profiles, GPG/SSH keys, app data, and shell history are
  deliberately not included.
