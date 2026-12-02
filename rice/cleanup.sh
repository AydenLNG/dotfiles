#!/usr/bin/env bash
# cleanup.sh: disk cleanup, like Windows' Disk Cleanup.
# Opened from Settings (Super+Shift+I) > Disk cleanup, in its own window.
#
# It first measures what can be freed, then asks about each item one by one
# (Enter = skip). Nothing is removed without a "y". It only touches caches,
# logs and the trash, never your files, settings, games or installed apps.
# "Unused packages" (orphans) is the one item that uninstalls anything, so
# it lists them first and pacman asks again before removing.

set -u

bold=$'\e[1m'; dim=$'\e[2m'; green=$'\e[32m'; yellow=$'\e[33m'; reset=$'\e[0m'

PKG_CACHE="/var/cache/pacman/pkg"
YAY_CACHE="$HOME/.cache/yay"
THUMBS="$HOME/.cache/thumbnails"
TRASH="$HOME/.local/share/Trash"

bytes()  { du -sb "$1" 2>/dev/null | cut -f1; }
human()  { numfmt --to=iec --suffix=B "${1:-0}" 2>/dev/null || echo "${1:-0} B"; }
ask()    { local r; read -rp "  $1 [y/N] " r; [[ "$r" == [yY]* ]]; }
freed=0
done_item() { freed=$(( freed + ${1:-0} )); echo "  ${green}done${reset}"; }

# ---- measure ----
pkg_size=$(bytes "$PKG_CACHE"); pkg_size=${pkg_size:-0}
yay_size=$(bytes "$YAY_CACHE"); yay_size=${yay_size:-0}
thumb_size=$(bytes "$THUMBS"); thumb_size=${thumb_size:-0}
trash_size=$(bytes "$TRASH"); trash_size=${trash_size:-0}
journal_size=$(journalctl --disk-usage 2>/dev/null | grep -oE '[0-9.]+[KMGT]' | head -1)
mapfile -t orphans < <(pacman -Qdtq 2>/dev/null)

echo "${bold}What can be cleaned${reset}"
echo
printf "  %-34s %s\n" "Package cache (old downloads)"  "$(human "$pkg_size")"
printf "  %-34s %s\n" "AUR build files (yay)"          "$(human "$yay_size")"
printf "  %-34s %s\n" "Thumbnail cache"                "$(human "$thumb_size")"
printf "  %-34s %s\n" "Trash"                          "$(human "$trash_size")"
printf "  %-34s %s\n" "System logs (journal)"          "${journal_size:-unknown}"
printf "  %-34s %s\n" "Unused packages (orphans)"      "${#orphans[@]} packages"
echo
echo "${dim}Enter skips an item. Your files, games and apps are never touched.${reset}"
echo

# ---- package cache ----
if (( pkg_size > 0 )); then
    echo "${bold}Package cache${reset}: pacman keeps every version it ever downloaded."
    if command -v paccache >/dev/null; then
        if ask "Keep only the newest version of each package?"; then
            sudo paccache -rk1 -q && sudo paccache -ruk0 -q
            done_item $(( pkg_size - $(bytes "$PKG_CACHE") ))
        fi
    else
        echo "  ${yellow}paccache is missing: run the rice installer again (it is in pacman-contrib).${reset}"
    fi
    echo
fi

# ---- yay ----
if (( yay_size > 0 )); then
    echo "${bold}AUR build files${reset}: sources and packages yay keeps after building."
    if ask "Delete them? (AUR apps stay installed)"; then
        rm -rf -- "$YAY_CACHE"
        done_item "$yay_size"
    fi
    echo
fi

# ---- thumbnails ----
if (( thumb_size > 0 )); then
    echo "${bold}Thumbnail cache${reset}: small previews of pictures and videos; rebuilt when needed."
    if ask "Delete them?"; then
        rm -rf -- "$THUMBS"
        done_item "$thumb_size"
    fi
    echo
fi

# ---- trash ----
if (( trash_size > 0 )); then
    echo "${bold}Trash${reset}: files you deleted in the file manager."
    if ask "Empty the trash? (cannot be undone)"; then
        rm -rf -- "$TRASH/files" "$TRASH/info" "$TRASH/expunged"
        done_item "$trash_size"
    fi
    echo
fi

# ---- journal ----
echo "${bold}System logs${reset}: currently ${journal_size:-unknown}."
if ask "Trim them to the last 100 MB?"; then
    sudo journalctl --vacuum-size=100M -q
    echo "  ${green}done${reset}"
fi
echo

# ---- orphans ----
if (( ${#orphans[@]} > 0 )); then
    echo "${bold}Unused packages${reset}: installed as helpers for something since removed."
    printf '    %s\n' "${orphans[@]}"
    if ask "Remove these? (pacman lists them again and asks to confirm)"; then
        sudo pacman -Rns "${orphans[@]}"
    fi
    echo
fi

# ---- flatpak ----
if command -v flatpak >/dev/null; then
    echo "${bold}Unused Flatpak runtimes${reset}: left over after Flatpak apps (like Sober) were updated."
    if ask "Check and remove them? (Flatpak lists them and asks first)"; then
        flatpak uninstall --unused
    fi
    echo
fi

echo "${bold}Finished.${reset} Freed about $(human "$freed") (logs, packages and Flatpak not counted)."
