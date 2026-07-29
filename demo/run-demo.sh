#!/usr/bin/env bash
set -Eeuo pipefail

pause() {
  printf '\nPress Enter to continue...'
  read -r
}

clear
printf '%s\n' \
  '╭──────────────────────────────────────────────╮' \
  '│              CLAUDE SWITCHER                 │' \
  '│   subscriptions · usage · model routing      │' \
  '╰──────────────────────────────────────────────╯'
sleep 1

printf '\n1/3  Choose Claude, then a subscription\n'
printf '     Usage is fetched without spending model tokens.\n'
sleep 1
claude-switcher

pause
clear
printf '%s\n' \
  '2/3  Choose Requesty, then a routed model' \
  '     The picker is validated against the live catalog.'
sleep 1
claude-switcher

pause
clear
printf '%s\n\n' '3/3  Confirm the active configuration'
claude-switcher status

sleep 4
