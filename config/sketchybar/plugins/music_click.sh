#!/usr/bin/env bash

CMD=togglePlayPause
[ "$BUTTON" = "right" ] && CMD=next
nowplaying-cli "$CMD" 2>/dev/null

sleep 0.3
exec "$CONFIG_DIR/plugins/music.sh"
