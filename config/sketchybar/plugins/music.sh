#!/usr/bin/env bash

source "$CONFIG_DIR/colors.sh"

NP=$("$CONFIG_DIR/../../bin/current-song" --json 2>/dev/null)
SONG=$(jq -r '.song // empty' <<<"$NP" 2>/dev/null)
STATE=$(jq -r '.state // empty' <<<"$NP" 2>/dev/null)

if [ -z "$SONG" ]; then
  sketchybar --set "$NAME" drawing=off
  exit 0
fi

LABEL_COLOR="$FG" NOTE_COLOR="$MAGENTA"
[ "$STATE" = "paused" ] && LABEL_COLOR="$FG_DIM" NOTE_COLOR="$GREY"

ART=$("$CONFIG_DIR/../../bin/album-art" <<<"$NP" 2>/dev/null)
if [ -n "$ART" ]; then
  sketchybar --animate tanh 30 --set "$NAME" drawing=on \
    label="$SONG" label.color="$LABEL_COLOR" \
    icon="" icon.width=30 \
    icon.background.drawing=on \
    icon.background.image="$ART" \
    icon.background.image.scale=0.5 \
    icon.background.corner_radius=4 \
    icon.background.height=24
else
  sketchybar --animate tanh 30 --set "$NAME" drawing=on \
    label="$SONG" label.color="$LABEL_COLOR" \
    icon="♪" icon.color="$NOTE_COLOR" icon.width=dynamic icon.background.drawing=off
fi
