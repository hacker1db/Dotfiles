#!/usr/bin/env bash

export FG=0xffbfbdb6
export FG_DIM=0xb3bfbdb6
export GREY=0xff5c6773
export ACCENT=0xff59c2ff

export GLOW_FULL=0xff59c2ff
export GLOW_EDGE=0xd959c2ff
export GLOW_RING=0x4059c2ff
export GLOW_FILL=0x2459c2ff
export GLOW_TRACE=0x1459c2ff

export BAR_COLOR=0xcc0d1017
export BAR_BORDER=0x3d59c2ff
export ITEM_BG=0xcc10161f
export PILL_BG=0x9e131a24
export HAIRLINE=0x1fbfbdb6
export POPUP_BG=0xd90d1017
export POPUP_BORDER=0x8c59c2ff

export RED=0xfff07178
export RED_BORDER=0xe6f07178
export RED_FILL=0x1ff07178
export GREEN=0xffaad94b
export GREEN_BORDER=0xe6aad94b
export GREEN_FILL=0x1faad94b
export CALM_GREEN=0x8caad94b
export YELLOW=0xffffb454
export YELLOW_BORDER=0xe6ffb454
export YELLOW_FILL=0x1fffb454
export MAGENTA=0xffd2a6ff
export MAGENTA_BORDER=0xe6d2a6ff
export MAGENTA_FILL=0x1fd2a6ff
export ORANGE=0xffff8f40
export ORANGE_BORDER=0xe6ff8f40
export ORANGE_FILL=0x1fff8f40

export INK=0xff0d1017
export TRANSPARENT=0x00000000

_SB_DIR="${CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/sketchybar}"
if [[ -f "$_SB_DIR/themes/current.sh" ]]; then
  source "$_SB_DIR/themes/current.sh"
fi
