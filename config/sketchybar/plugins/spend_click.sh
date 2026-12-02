#!/usr/bin/env bash

[ "$BUTTON" = "right" ] || exit 0

JQ="$HOME/.cache/spend-popup.jq"
cat >"$JQ" <<'EOF'
"today: $\(.summary.totalCostUSD*100|round/100)  ·  \(.summary.sessions) sessions  ·  \(.summary.messages) msgs",
"",
"by tool:",
(.byTool[] | "  \(.label)  $\(.costUSD*100|round/100)"),
"",
"by model:",
(.byModel[:6][] | "  \((.label | split("/") | last))  $\(.costUSD*100|round/100)")
EOF

tmux display-popup -E -w 55% -h 40% \
  "echo 'crunching sessions…'; sessions report --today --stdout 2>/dev/null | jq -rf '$JQ'; echo; read -r"
