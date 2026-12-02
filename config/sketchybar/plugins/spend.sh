#!/usr/bin/env bash

source "$CONFIG_DIR/colors.sh"

TOTAL=$(sessions report --today --stdout 2>/dev/null | jq -r '.summary.totalCostUSD // 0')

if [ -z "$TOTAL" ] || [ "$(printf '%.0f' "$TOTAL")" -eq 0 ]; then
  sketchybar --set "$NAME" drawing=off
  exit 0
fi

if [ "$(printf '%.0f' "$TOTAL")" -ge 10 ]; then
  LABEL=$(printf '%.0f' "$TOTAL")
else
  LABEL=$(printf '%.2f' "$TOTAL")
fi

sketchybar --animate tanh 15 --set "$NAME" drawing=on \
  label="$LABEL" label.color="$FG" icon.color="$GREY"
