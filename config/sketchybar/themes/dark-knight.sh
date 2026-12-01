#!/usr/bin/env bash
# dark-knight — sketchybar palette (0xAARRGGBB), rendered by bin/theme from
# themes/templates/sketchybar.sh.tpl. Same var set as config/sketchybar/colors.sh,
# which sources this when the theme is active.

export FG=0xffebfafa     # default text
export FG_DIM=0xb3ebfafa # window title, secondary text
export GREY=0xff70798f   # comment / muted counts
export ACCENT=0xffa48cf2 # borders active_color

# Glow ramp — accent at four alphas
export GLOW_FULL=0xffa48cf2
export GLOW_EDGE=0xd9a48cf2
export GLOW_RING=0x40a48cf2
export GLOW_FILL=0x24a48cf2
export GLOW_TRACE=0x14a48cf2

# Surfaces
export BAR_COLOR=0xcc212337
export BAR_BORDER=0x3da48cf2
export ITEM_BG=0xcc292e42
export PILL_BG=0x9e3b4261
export HAIRLINE=0x1febfafa
export POPUP_BG=0xd9212337
export POPUP_BORDER=0x8ca48cf2

# Semantic hues + border/fill alphas
export RED=0xfff16c75
export RED_BORDER=0xe6f16c75
export RED_FILL=0x1ff16c75
export GREEN=0xff37f499
export GREEN_BORDER=0xe637f499
export GREEN_FILL=0x1f37f499
export CALM_GREEN=0x8c37f499
export YELLOW=0xfff1fc79
export YELLOW_BORDER=0xe6f1fc79
export YELLOW_FILL=0x1ff1fc79
export MAGENTA=0xffa48cf2
export MAGENTA_BORDER=0xe6a48cf2
export MAGENTA_FILL=0x1fa48cf2
export ORANGE=0xfff7c67f
export ORANGE_BORDER=0xe6f7c67f
export ORANGE_FILL=0x1ff7c67f

export INK=0xff212337
export TRANSPARENT=0x00000000
