#!/usr/bin/env bash
# update-system.sh: Settings > Update system.
#   1. Official Arch packages (sudo pacman -Syu). These are signed and checked by Arch.
#   2. Optional: AUR apps (yay). Lists what has updates first, then asks y/N.
#      AUR packages are NOT checked by Arch: yay shows each PKGBUILD change, so
#      read the diff before saying yes to the build.

set -u
bold=$'\e[1m'; dim=$'\e[2m'; green=$'\e[32m'; yellow=$'\e[33m'; reset=$'\e[0m'

echo "${bold}1. Official packages${reset}"
sudo pacman -Syu || echo "${yellow}pacman reported a problem (see above).${reset}"
echo

command -v yay >/dev/null || exit 0

echo "${bold}2. AUR apps${reset}"
echo "Checking for AUR updates..."
mapfile -t aur < <(yay -Qua 2>/dev/null)
if (( ${#aur[@]} == 0 )); then
    echo "${green}All AUR apps are up to date.${reset}"
    exit 0
fi

echo "${#aur[@]} AUR app(s) have updates:"
printf '    %s\n' "${aur[@]}"
echo
echo "${dim}AUR packages are written by other users and not checked by Arch.${reset}"
echo "${dim}When yay asks \"Diffs to show?\", choose A (all) and read what changed:${reset}"
echo "${dim}watch for new download URLs, curl/wget piped into bash, or base64 blobs.${reset}"
echo
read -rp "Also update AUR apps? [y/N] " r
if [[ "$r" == [yY]* ]]; then
    yay -Sua
else
    echo "Skipped. Run Update system again any time to do them."
fi
