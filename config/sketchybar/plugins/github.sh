#!/usr/bin/env bash

source "$CONFIG_DIR/colors.sh"

THRESHOLD=15
SLOTS=10

if [ "$SENDER" = "mouse.exited.global" ]; then
  sketchybar --set "$NAME" popup.drawing=off
  exit 0
fi

PRS=$(gh search prs --review-requested=@me --state=open --json title,url,repository --limit 30 2>/dev/null)
COUNT=$(jq 'length' <<<"$PRS" 2>/dev/null)

if [ -z "$COUNT" ] || [ "$COUNT" -eq 0 ]; then
  sketchybar --set "$NAME" drawing=off popup.drawing=off
  exit 0
fi

LABEL_COLOR="$FG"
[ "$COUNT" -ge "$THRESHOLD" ] && LABEL_COLOR="$YELLOW"

ARGS=(--animate tanh 15 --set "$NAME" drawing=on
  label="$COUNT PRs" label.color="$LABEL_COLOR" icon.color="$FG")

i=0
while IFS=$'\t' read -r REPO TITLE URL; do
  if [ "$i" -eq $((SLOTS - 1)) ] && [ "$COUNT" -gt "$SLOTS" ]; then
    ARGS+=(--set "$NAME.popup.$i" drawing=on icon=→
      label="+$((COUNT - i)) more  ·  open all" \
      click_script="open https://github.com/pulls/review-requested; sketchybar --set github popup.drawing=off")
    i=$((i + 1))
    break
  fi
  ARGS+=(--set "$NAME.popup.$i" drawing=on label="$REPO: $TITLE"
    click_script="open '$URL'; sketchybar --set github popup.drawing=off")
  i=$((i + 1))
done < <(jq -r '.[] | [.repository.name, .title, .url] | @tsv' <<<"$PRS")

for ((j = i; j < SLOTS; j++)); do
  ARGS+=(--set "$NAME.popup.$j" drawing=off)
done

sketchybar "${ARGS[@]}"
