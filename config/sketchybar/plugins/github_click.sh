#!/usr/bin/env bash

case "$BUTTON" in
right)
  open https://github.com/pulls/review-requested
  ;;
*)
  sketchybar --set github popup.drawing=toggle
  ;;
esac
