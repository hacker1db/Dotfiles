#!/usr/bin/env bash

case "$BUTTON" in
right)
  fleet next || tmux display-message "fleet next: no waiting agents"
  ;;
*)
  tmux display-popup -E -w 90% -h 80% fleet
  ;;
esac
