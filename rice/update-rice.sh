#!/usr/bin/env bash
# update-rice.sh: update the rice from your GitHub repo (Settings > Update rice).
#
#   1. checks GitHub for new commits (changes nothing yet)
#   2. lists the new commits and the files they change
#   3. asks before applying; only then pulls and runs install.sh
#
# Stops without changing anything if ~/dotfiles has hand edits, so a pull can
# never overwrite your own changes.

set -u
DOTS="${RICE_DOTFILES:-$HOME/dotfiles}"
bold=$'\e[1m'; dim=$'\e[2m'; green=$'\e[32m'; yellow=$'\e[33m'; red=$'\e[31m'; reset=$'\e[0m'

if ! git -C "$DOTS" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "${red}No dotfiles repo at $DOTS.${reset}"
    echo "Clone it first:  git clone https://github.com/AydenLNG/dotfiles.git ~/dotfiles"
    exit 1
fi
cd "$DOTS" || exit 1

# Hand edits inside ~/dotfiles would block (or be lost in) an update.
if [[ -n "$(git status --porcelain)" ]]; then
    echo "${yellow}~/dotfiles has local changes, so nothing was updated:${reset}"
    git status --short | sed 's/^/    /'
    echo
    echo "Edit the copies in ~/.config instead of ~/dotfiles. To throw these local"
    echo "changes away and update anyway, run:"
    echo "    cd ~/dotfiles && git restore . && git clean -fd"
    exit 1
fi

echo "Checking GitHub for updates..."
if ! git fetch --quiet 2>/dev/null; then
    echo "${red}Could not reach GitHub. Check your internet connection and try again.${reset}"
    exit 1
fi

upstream="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"
[[ -z "$upstream" ]] && { echo "${red}This repo has no upstream branch set.${reset}"; exit 1; }

new=$(git rev-list --count "HEAD..$upstream")
if (( new == 0 )); then
    echo "${green}Already up to date.${reset} $(git log -1 --format='Current version: "%s" (%ad)' --date=short)"
    exit 0
fi

echo
echo "${bold}$new new update(s) on GitHub:${reset}"
git log --format='    %C(yellow)%ad%C(reset)  %s' --date=short "HEAD..$upstream"
echo
echo "${bold}Files that change:${reset}"
git diff --stat --stat-width=80 "HEAD..$upstream" | sed 's/^/  /'
echo

read -rp "Apply this update? [y/N] " r
[[ "$r" == [yY]* ]] || { echo "Nothing changed."; exit 0; }

echo
if ! git pull --ff-only --quiet; then
    echo "${red}The update could not be applied cleanly. Nothing was installed.${reset}"
    exit 1
fi
echo "${green}Downloaded.${reset} Running the installer..."
echo
bash ./install.sh || { echo "${red}The installer reported a problem (see above).${reset}"; exit 1; }

echo
echo "Restarting the bar so changes show now..."
pkill -x waybar 2>/dev/null; sleep 0.3; setsid -f waybar >/dev/null 2>&1
hyprctl reload >/dev/null 2>&1
echo "${green}Rice updated.${reset} ${dim}Some changes (keybinds, login screen) fully apply after logging out and back in.${reset}"
