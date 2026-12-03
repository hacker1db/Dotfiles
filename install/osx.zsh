#!/usr/bin/env zsh
set -uo pipefail
source "${0:A:h}/lib.zsh"

if [[ "$OSTYPE" != darwin* ]]; then
    print "Skipping macOS setup: not running on macOS"
    exit 0
fi

title "Creating standard folders"
mkdir -p "$HOME/.vim-tmp" "$HOME/Developer" "$HOME/Developer/Sites" "$HOME/Screenshots"

title "Applying macOS preferences"
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.Finder AppleShowAllFiles -bool true
defaults write com.apple.terminal StringEncodings -array 4
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
chflags nohidden ~/Library
defaults write NSGlobalDomain AppleKeyboardUIMode -int 3
defaults write NSGlobalDomain AppleFontSmoothing -int 2
defaults write com.apple.dock no-glass -bool false
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock showhidden -bool true
defaults write com.apple.dock itunes-notifications -bool true
defaults write com.apple.dock launchanim -bool true
defaults write com.apple.menuextra.battery ShowPercent -string "YES"
defaults write NSGlobalDomain AppleShowScrollBars -string "Auto"
defaults write com.apple.finder DisableAllAnimations -bool true
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
defaults write com.apple.screencapture disable-shadow -bool true
defaults write com.apple.screencapture location ~/Screenshots
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false
defaults write NSGlobalDomain KeyRepeat -int 2
defaults write NSGlobalDomain InitialKeyRepeat -int 15
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
defaults write com.apple.Safari IncludeInternalDebugMenu -bool true

title "Installing NvimTmux.app"
CLITOOLS="$(clitools_dir)"
APP_SOURCE="$CLITOOLS/NvimTmux.app"
APP_DEST="$HOME/Applications/NvimTmux.app"
BUNDLE_ID="dev.hacker1db.nvimtmux"
if [[ -d "$APP_SOURCE" ]]; then
    mkdir -p "$HOME/Applications"
    rm -rf "$APP_DEST"
    cp -R "$APP_SOURCE" "$APP_DEST"
    print "Installed NvimTmux.app to ~/Applications"
    /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f "$APP_DEST"
    if command -v duti >/dev/null 2>&1; then
        typeset -a file_types=(
            net.daringfireball.markdown public.plain-text public.json public.yaml
            public.shell-script public.source-code public.python-script public.ruby-script
            public.perl-script public.c-source public.c-header public.c-plus-plus-source
            public.swift-source public.html public.css com.netscape.javascript-source
            com.apple.property-list public.xml go rs ts tsx js jsx mjs cjs cs lua
            tf tfvars hcl dockerfile toml ini conf cfg env
        )
        typeset t
        for t in $file_types; do duti -s "$BUNDLE_ID" "$t" editor 2>/dev/null || true; done
        print "File associations configured for NvimTmux"
    else
        warning "duti not installed, skipping file associations"
    fi
    ZED_SHIM="$APP_DEST/Contents/Resources/zed"
    ZED_LINK="$HOME/.local/bin/zed"
    if [[ -x "$ZED_SHIM" ]]; then
        if [[ -d /Applications/Zed.app || -d "$HOME/Applications/Zed.app" ]]; then
            print "Zed.app is installed, so apps will use it; skipping the NvimTmux zed shim"
        elif [[ ! -e "$ZED_LINK" || "$(readlink "$ZED_LINK")" == "$ZED_SHIM" ]]; then
            mkdir -p "${ZED_LINK:h}"
            ln -sfn "$ZED_SHIM" "$ZED_LINK"
            print "Linked ~/.local/bin/zed to the NvimTmux shim"
        else
            warning "~/.local/bin/zed already exists and is not the NvimTmux shim, leaving it"
        fi
    fi
else
    warning "NvimTmux.app not found at $APP_SOURCE, skipping"
fi

title "Configuring Rex"
REX_ID="com.superlogical.rex"
if [[ -d /Applications/Rex.app || -d "$HOME/Applications/Rex.app" ]]; then
    defaults write "$REX_ID" Workspace.terminalFontName -string "JetBrainsMono Nerd Font Mono"
    defaults write "$REX_ID" Workspace.terminalFontStyle -string "SemiBold Italic"
    defaults write "$REX_ID" Workspace.terminalFontPointSize -float 14
    defaults write "$REX_ID" Workspace.terminalCopyOnSelect -bool true
    defaults write "$REX_ID" Workspace.terminalUseThemePalette -bool true
    defaults write "$REX_ID" Workspace.cursorShadersEnabled -bool true
    defaults write "$REX_ID" Workspace.appearance -string "dark"
    defaults write "$REX_ID" Workspace.interfaceStyle -string "blendTheme"
    defaults write "$REX_ID" Workspace.inactivePaneFadeMode -string "both"
    defaults write "$REX_ID" Workspace.paneDensity -string "comfortable"
    defaults write "$REX_ID" Workspace.showsPaneHeaders -bool false
    defaults write "$REX_ID" Workspace.paneHeaderVisibility -string "onHover"
    defaults write "$REX_ID" Workspace.usesPaneGlass -bool true
    defaults write "$REX_ID" Workspace.toolbarBehavior -string "onHover"
    defaults write "$REX_ID" Workspace.sidebarPosition -string "left"
    defaults write "$REX_ID" Workspace.tabBarEdge -string "top"
    defaults write "$REX_ID" Workspace.tabStyle -string "vertical"
    defaults write "$REX_ID" Workspace.tabIconTintMode -string "off"
    defaults write "$REX_ID" Workspace.sidebarCollapsed -bool true
    defaults write "$REX_ID" Workspace.sidebarShowsActivity -bool false
    defaults write "$REX_ID" Workspace.activityGrouping -string "priority"
    defaults write "$REX_ID" Workspace.usesStandardInactiveWindowPaneStyles -bool true
    defaults write "$REX_ID" Workspace.terminalSmoothScrolling -bool true
    defaults write "$REX_ID" Workspace.terminalCustomSchemeLinks -string "ask"
    defaults write "$REX_ID" Workspace.lightThemeID -string "merino-light"
    defaults write "$REX_ID" Workspace.playsProgramActivitySounds -bool false
    defaults write "$REX_ID" rex.agents.names-sessions -bool true
    defaults write "$REX_ID" rex.client.remoteControl -bool true
    defaults write "$REX_ID" rex.server.automatic-restart-enabled -bool true
    print "Rex preferences applied (restart Rex to load them)"
else
    warning "Rex.app not found, skipping Rex preferences"
fi

typeset app
for app in Safari Finder Dock Mail SystemUIServer; do killall "$app" >/dev/null 2>&1 || true; done
success "macOS setup complete"
