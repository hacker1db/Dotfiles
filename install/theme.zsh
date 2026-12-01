#!/usr/bin/env zsh
set -euo pipefail
source "${0:A:h}/lib.zsh"

THEME_FILE="$DOTFILES/config/theme/current"
T3_THEME_JSON="$DOTFILES/config/t3code/themes/dark-night.json"

sed_inplace() {
    if [[ "$OSTYPE" == darwin* ]]; then sed -i '' "$@"; else sed -i "$@"; fi
}

resolve_theme() {
    [[ -n "${DOTFILES_THEME:-}" ]] && { print "$DOTFILES_THEME"; return }
    head -n1 "$THEME_FILE" 2>/dev/null | tr -d '\r ' || print "eldritch"
}

list_themes() {
    local tmux_themes ghostty_themes
    tmux_themes="$(find "$DOTFILES/config/tmux/themes" -maxdepth 1 -name '*.conf' ! -name 'current*' ! -name '*-layout.conf' ! -name tmuxlayout.conf -exec basename {} .conf \; 2>/dev/null | tr '[:upper:]' '[:lower:]')" || true
    ghostty_themes="$(find "$DOTFILES/config/ghostty/themes" -maxdepth 1 -type f ! -name 'current*' -exec basename {} \; 2>/dev/null | tr '[:upper:]' '[:lower:]')" || true
    printf "%s\n%s" "$tmux_themes" "$ghostty_themes" | awk 'NF' | sort -u
}

apply_tmux() {
    local theme="$1" tmux_dir="$DOTFILES/config/tmux/themes"
    [[ -f "$tmux_dir/${theme}.conf" ]] || { warning "tmux theme not found: $theme"; return }
    ln -sfn "${theme}.conf" "$tmux_dir/current.conf"
    if [[ -f "$tmux_dir/${theme}-layout.conf" ]]; then
        ln -sfn "${theme}-layout.conf" "$tmux_dir/current-layout.conf"
    else
        rm -f "$tmux_dir/current-layout.conf"
    fi
    if grep -q 'themes/eldritch.conf' "$DOTFILES/config/tmux/tmux.conf"; then
        sed_inplace 's/themes\/eldritch.conf/themes\/current.conf/' "$DOTFILES/config/tmux/tmux.conf" || true
    fi
    if [[ -n "${TMUX:-}" ]]; then
        tmux source-file "$HOME/.config/tmux/tmux.conf" || warning "tmux reload failed"
    fi
    info "Applied tmux theme: $theme"
}

set_config_line() {
    local file="$1" match="$2" pattern="$3" line="$4" label="$5"
    if grep -q "$match" "$file"; then
        sed_inplace -E "s/${pattern}/${line}/" "$file" || true
        info "Updated $label"
    else
        printf '\n%s\n' "$line" >> "$file"
        info "Added $label"
    fi
}

apply_ghostty() {
    set_config_line "$DOTFILES/config/ghostty/config" '^[Tt]heme' \
        '^theme[[:space:]]*=.*' "theme = ${(C)1}" "Ghostty theme: ${(C)1}"
}

apply_starship() {
    set_config_line "$DOTFILES/config/starship/starship.toml" '^palette =' \
        '^palette[[:space:]]*=[[:space:]]*".*"' "palette = \"$1\"" "Starship palette: $1"
}

apply_sketchybar() {
    local theme="$1" sb_dir="$DOTFILES/config/sketchybar/themes"
    [[ -f "$sb_dir/${theme}.sh" ]] || { warning "sketchybar theme not found: $theme"; return }
    ln -sfn "${theme}.sh" "$sb_dir/current.sh"
    if command -v sketchybar &> /dev/null; then
        sketchybar --reload 2>/dev/null || true
    fi
    info "Applied sketchybar theme: $theme"
}

write_palette() {
    local src="${1:-$T3_THEME_JSON}"
    [[ -f "$src" ]] || { error "T3 theme not found: $src"; return 1 }
    command -v python3 &> /dev/null || { error "python3 is required to read the T3 theme"; return 1 }
    python3 -I - "$DOTFILES" "$src" <<'PY'
import json, math, re, sys
from pathlib import Path

root, src = Path(sys.argv[1]), Path(sys.argv[2])
theme = json.loads(src.read_text())
rel = src.relative_to(root) if src.is_relative_to(root) else src

def to_hex(value):
    value = value.strip()
    if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        return value.lower()
    m = re.fullmatch(r"oklch\(\s*([\d.]+)(%?)\s+([\d.]+)\s+([\d.]+)(?:deg)?\s*(?:/\s*[\d.%]+\s*)?\)", value)
    if not m:
        sys.exit(f"Unsupported color: {value}")
    L = float(m[1]) / (100 if m[2] else 1)
    C, H = float(m[3]), math.radians(float(m[4]))
    a, b = C * math.cos(H), C * math.sin(H)
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    mm = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    rgb = (4.0767416621 * l - 3.3077115913 * mm + 0.2309699292 * s,
           -1.2684380046 * l + 2.6097574011 * mm - 0.3413193965 * s,
           -0.0041960863 * l - 0.7034186147 * mm + 1.7076147010 * s)
    gamma = lambda x: 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
    return "#" + "".join(f"{round(max(0.0, min(1.0, gamma(v))) * 255):02x}" for v in rgb)

c = {k: to_hex(v) for k, v in theme["colors"].items()}
required = ["canvas", "text", "sidebar", "accentSurface", "toolbarBorder", "mutedForeground", "messageAction",
            "messageActionHover", "messageActionForeground", "warning", "terminalSelection", "toolbarForeground",
            "border", "terminalCursor", "terminalBackground", "terminalForeground", "errorSurface"]
missing = [k for k in required if k not in c]
if missing:
    sys.exit(f"{rel} is missing T3 color roles: {', '.join(missing)}")
ghostty = root / "config/ghostty/themes/Dark-Night"
ansi = {}
for line in ghostty.read_text().splitlines():
    m = re.fullmatch(r"palette\s*=\s*(\d+)=(#[0-9a-fA-F]{6})\s*", line)
    if m:
        ansi[int(m[1])] = m[2].lower()
if sorted(ansi) != list(range(16)):
    sys.exit("config/ghostty/themes/Dark-Night needs palette entries 0-15")
A = [ansi[i] for i in range(16)]
acc = c["messageAction"]
safe = lambda value: re.sub(r"[^A-Za-z0-9 ._/-]", "", str(value))
header = f"Generated by ./install.sh theme palette from {safe(rel)} ({safe(theme.get('name', ''))}); do not edit."
pending = {}

def write(path, text):
    pending[path] = text

def replace_block(path, start, text):
    body = pending.get(path) or (root / path).read_text()
    i = body.index(start)
    j = body.find("\n[", i + len(start))
    j = len(body) if j < 0 else j + 1
    write(path, body[:i] + text + body[j:])

tmux = {
    "thm_bg": c["canvas"], "thm_fg": c["text"],
    "thm_black": c["sidebar"], "thm_dark": c["sidebar"], "thm_bk": c["sidebar"],
    "thm_gray": c["accentSurface"], "thm_black4": c["toolbarBorder"], "thm_inactive": c["mutedForeground"],
    "thm_magenta": acc, "thm_pink": c["messageActionHover"],
    "thm_red": A[1], "thm_green": A[2], "thm_yellow": A[3], "thm_blue": A[4], "thm_cyan": A[6],
    "thm_orange": c["warning"], "thm_warning": c["warning"], "thm_selection": c["terminalSelection"],
    "thm_accent": acc, "thm_on_accent": c["messageActionForeground"],
    "thm_active": c["toolbarForeground"], "thm_pane_active": c["border"], "thm_pane": c["toolbarBorder"],
    "thm_song": c["messageActionHover"], "thm_cursor": c["terminalCursor"],
}
git = {"added": A[2], "modified": A[3], "untracked": c["warning"], "renamed": c["warning"],
       "deleted": A[1], "unmerged": A[1], "stashed": A[5], "ahead": A[4], "behind": A[6], "clean": A[2]}
write("config/tmux/themes/dark-night.conf", "\n".join(
    ["# vim:ft=tmux", f"# {header}"]
    + [f'{k}="{v}"' for k, v in tmux.items()]
    + ["# Read by bin/tmux-git-status and bin/tmux-pr-chip; install/theme.zsh clears them on theme change."]
    + [f'set -g @theme_git_{k} "{v}"' for k, v in git.items()]
    + [f'set -g @theme_chip_prs "{A[3]}"', f'set -g @theme_chip_plans "{A[6]}"']) + "\n")

write("config/ghostty/themes/Dark-Night", "\n".join(
    [f"palette = {i}={A[i]}" for i in range(16)]
    + [f"background = {c['terminalBackground'][1:]}", f"foreground = {c['terminalForeground'][1:]}",
       f"cursor-color = {c['terminalCursor'][1:]}", f"selection-background = {c['terminalSelection'][1:]}",
       f"selection-foreground = {c['terminalCursor'][1:]}"]) + "\n")

write("config/theme/dark-night.palette.json", json.dumps(
    {"source": str(rel), "name": theme.get("name"), "colors": c, "ansi": A}, indent=2) + "\n")

starship = {
    "bg_dark": c["sidebar"], "bg": c["canvas"], "bg_highlight": c["accentSurface"], "fg": c["text"],
    "fg_dark": c["mutedForeground"], "fg_gutter": c["toolbarBorder"], "comment": c["mutedForeground"],
    "black": A[0], "red": A[1], "green": A[2], "yellow": A[3], "blue": A[4], "magenta": A[5], "purple": A[5],
    "cyan": A[6], "white": A[7], "bright-black": c["mutedForeground"], "bright-red": A[9],
    "bright-green": A[10], "bright-yellow": A[11], "bright-blue": A[12], "bright-magenta": A[13],
    "bright-cyan": A[14], "bright-white": A[15], "orange": c["warning"], "accent": acc,
}
replace_block("config/starship/starship.toml", "[palettes.dark-night]",
    "[palettes.dark-night]\n# " + header + "\n"
    + "".join(f'{k} = "{v}"\n' for k, v in starship.items()) + "\n")

argb = lambda alpha, hexv: f"0x{alpha}{hexv[1:]}"
sb = [("FG", argb("ff", c["text"])), ("FG_DIM", argb("b3", c["text"])), ("GREY", argb("ff", c["mutedForeground"])),
      ("ACCENT", argb("ff", acc)), ("BORDER_ACTIVE", argb("ff", acc)),
      ("GLOW_FULL", argb("ff", acc)), ("GLOW_EDGE", argb("d9", acc)), ("GLOW_RING", argb("40", acc)),
      ("GLOW_FILL", argb("24", acc)), ("GLOW_TRACE", argb("14", acc)),
      ("BAR_COLOR", argb("cc", c["canvas"])), ("BAR_BORDER", argb("3d", acc)), ("ITEM_BG", argb("cc", c["accentSurface"])),
      ("PILL_BG", argb("9e", c["toolbarBorder"])), ("HAIRLINE", argb("1f", c["text"])),
      ("POPUP_BG", argb("d9", c["canvas"])), ("POPUP_BORDER", argb("8c", acc))]
for name, hexv in (("RED", A[1]), ("GREEN", A[2]), ("YELLOW", A[3]), ("MAGENTA", A[5]), ("ORANGE", c["warning"])):
    sb += [(name, argb("ff", hexv)), (name + "_BORDER", argb("e6", hexv)), (name + "_FILL", argb("1f", hexv))]
sb += [("CALM_GREEN", argb("8c", A[2])), ("INK", argb("ff", c["canvas"])), ("TRANSPARENT", "0x00000000")]
write("config/sketchybar/themes/dark-night.sh", "#!/usr/bin/env bash\n# " + header + "\n"
    + "".join(f"export {k}={v}\n" for k, v in sb))

fzf = (f"bg:-1,bg+:{c['accentSurface']},fg:{c['text']},fg+:{c['toolbarForeground']},hl:{A[4]},hl+:{A[12]},"
       f"info:{c['mutedForeground']},prompt:{acc},pointer:{A[5]},marker:{A[2]},spinner:{A[6]},"
       f"header:{acc},border:{c['toolbarBorder']},gutter:-1")
write("config/theme/dark-night.zsh", f"# {header}\n# Sourced by zshrc when ~/.config/theme/current is dark-night.\n"
    f'export FZF_DEFAULT_OPTS="--color {fzf}"\nexport DELTA_FEATURES="+dark-night"\n'
    'export _DOTFILES_THEME_ENV=dark-night _DOTFILES_THEME_FZF="$FZF_DEFAULT_OPTS" _DOTFILES_THEME_DELTA="$DELTA_FEATURES"\n')

write("config/hunk/themes/dark-night.toml", "\n".join([
    "[custom_theme]", 'base = "catppuccin-mocha"', 'label = "Dark Night"',
    f'accent = "{acc}"', f'panel = "{c["sidebar"]}"', f'noteBorder = "{A[5]}"', "",
    "[custom_theme.syntax_scopes]", f'"keyword" = "{A[5]}"', f'"string" = "{A[2]}"',
    f'"comment" = "{c["mutedForeground"]}"', f'"punctuation.definition.comment" = "{c["mutedForeground"]}"',
    f'"keyword.operator" = "{A[6]}"', f'"variable" = "{c["text"]}"']) + "\n")

replace_block("git/gitconfig.symlink", '[delta "dark-night"]', "\n".join([
    '[delta "dark-night"]',
    f'    file-style = "{A[4]}" bold',
    f'    file-decoration-style = "{c["toolbarBorder"]}" ul',
    "    hunk-header-style = file line-number syntax",
    f'    hunk-header-decoration-style = "{c["toolbarBorder"]}" box',
    f'    minus-style = syntax "{c["errorSurface"]}"',
    f'    minus-emph-style = syntax bold "{c["errorSurface"]}"',
    f'    line-numbers-minus-style = "{A[1]}"',
    f'    line-numbers-plus-style = "{A[2]}"',
    f'    line-numbers-zero-style = "{c["mutedForeground"]}"',
    f'    line-numbers-left-style = "{c["toolbarBorder"]}"',
    f'    line-numbers-right-style = "{c["toolbarBorder"]}"']) + "\n")

written = []
for path, text in pending.items():
    full = root / path
    if not full.exists() or full.read_text() != text:
        full.write_text(text)
        written.append(path)
print("\n".join(f"Wrote {w}" for w in written) if written else "Theme files already match the T3 theme")
PY
}

apply_hunk() {
    local snippet="$DOTFILES/config/hunk/themes/${1}.toml" conf="$DOTFILES/config/hunk/config.toml" tmp
    [[ -f "$snippet" && -f "$conf" ]] || return 0
    tmp="$(mktemp)"
    {
        awk '/^[[:space:]]*\[/ { skip = ($0 ~ /^[[:space:]]*\[[[:space:]]*custom_theme([[:space:]]*\.[^]]*)?[[:space:]]*\][[:space:]]*(#.*)?$/) } !skip' "$conf" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
        print
        cat "$snippet"
    } > "$tmp"
    if cmp -s "$tmp" "$conf"; then rm -f "$tmp"; else mv "$tmp" "$conf"; fi
    info "Applied hunk theme: $1"
}

apply_borders() {
    local rc="$HOME/.config/borders/bordersrc"
    [[ -x "$rc" ]] && pgrep -x borders &> /dev/null || return 0
    "$rc" &> /dev/null || warning "borders reload failed"
    info "Reloaded borders"
}

apply_rex() {
    local rex="${commands[rex]:-$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex}"
    [[ -x "$rex" ]] || return 0
    "$rex" --autostart=false config reload &> /dev/null || return 0
    if "$rex" --autostart=false do --timeout 15s import_current_theme &> /dev/null; then
        info "Applied Rex theme: $1"
    else
        warning "Rex theme import failed; run Import Current Theme from the Rex command palette"
    fi
}

apply_t3() {
    local json="$DOTFILES/config/t3code/themes/${1}.json"
    [[ -f "$json" ]] || return 0
    if command -v t3 &> /dev/null; then
        t3 theme set "$json" --base-dir "$HOME/.t3" && info "Applied T3 theme: $1" || warning "T3 theme apply failed"
    else
        warning "Skipping T3 theme; install the t3 CLI"
    fi
}

apply_all() {
    local theme="$1"
    [[ "$theme" =~ '^[a-z0-9][a-z0-9-]*$' ]] || { error "Invalid theme name: $theme"; return 1 }
    mkdir -p "${THEME_FILE:h}"
    print -r -- "$theme" > "$THEME_FILE"
    info "Theme recorded: $theme"
    apply_tmux "$theme"
    apply_ghostty "$theme"
    apply_starship "$theme"
    apply_sketchybar "$theme"
    apply_borders
    apply_hunk "$theme"
    apply_rex "$theme"
    apply_t3 "$theme"
    success "Theme applied: $theme"
}

[[ "${1:-}" == theme ]] && shift

case "${1:-sync}" in
    list) list_themes ;;
    current) resolve_theme ;;
    apply) shift || error "Theme name required"; apply_all "${1:?theme name}" ;;
    sync) apply_all "$(resolve_theme)" ;;
    palette) shift; write_palette "${1:-}" ;;
    *) print -u2 "Usage: theme {list|current|apply <name>|sync|palette [t3-theme.json]}"; exit 1 ;;
esac
