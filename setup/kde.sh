#!/usr/bin/env bash
# Single-file KDE Plasma 6 setup: keyboard, touchpad, shortcuts, theme, fonts, KWin, rules, and panel/wallpaper.
# Respects XDG_CONFIG_HOME for hermetic testing (set KDE_SKIP_RELOAD=1 to skip live session reload).
set -euo pipefail

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

kwin_shortcut()    { kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "$1" "$2"; }
plasma_shortcut()  { kwriteconfig6 --file kglobalshortcutsrc --group plasmashell --key "$1" "$2"; }
service_shortcut() { kwriteconfig6 --file kglobalshortcutsrc --group services --group "$1" --key "$2" "$3"; }

# --- Keyboard & Touchpad ---
kwriteconfig6 --file kxkbrc --group Layout --key Options "caps:super"
kwriteconfig6 --file kxkbrc --group Layout --key ResetOldOptions --type bool true

kwriteconfig6 --file kcminputrc \
  --group Libinput --group 2362 --group 597 --group "SYNA3602:01 093A:0255 Touchpad" \
  --key NaturalScroll --type bool true

# --- Global Shortcuts: Virtual Desktops (Meta+1..9 switch, Meta+Q..O send window) ---
kwin_shortcut "Switch to Desktop 1" $'Meta+1,Meta+F1\tCtrl+F1,Switch to Desktop 1'
kwin_shortcut "Switch to Desktop 2" $'Meta+2,Meta+F2\tCtrl+F2,Switch to Desktop 2'
kwin_shortcut "Switch to Desktop 3" $'Meta+3,Meta+F3\tCtrl+F3,Switch to Desktop 3'
kwin_shortcut "Switch to Desktop 4" $'Meta+4,Meta+F4\tCtrl+F4,Switch to Desktop 4'
kwin_shortcut "Switch to Desktop 5" 'Meta+5,,Switch to Desktop 5'
kwin_shortcut "Switch to Desktop 6" 'Meta+6,,Switch to Desktop 6'
kwin_shortcut "Switch to Desktop 7" 'Meta+7,,Switch to Desktop 7'
kwin_shortcut "Switch to Desktop 8" 'Meta+8,,Switch to Desktop 8'
kwin_shortcut "Switch to Desktop 9" 'Meta+9,,Switch to Desktop 9'

kwin_shortcut "Window to Desktop 1" 'Meta+Q,,Window to Desktop 1'
kwin_shortcut "Window to Desktop 2" 'Meta+W,,Window to Desktop 2'
kwin_shortcut "Window to Desktop 3" 'Meta+E,,Window to Desktop 3'
kwin_shortcut "Window to Desktop 4" 'Meta+R,,Window to Desktop 4'
kwin_shortcut "Window to Desktop 5" 'Meta+T,,Window to Desktop 5'
kwin_shortcut "Window to Desktop 6" 'Meta+Y,,Window to Desktop 6'
kwin_shortcut "Window to Desktop 7" 'Meta+U,,Window to Desktop 7'
kwin_shortcut "Window to Desktop 8" 'Meta+I,,Window to Desktop 8'
kwin_shortcut "Window to Desktop 9" 'Meta+O,,Window to Desktop 9'

# --- Global Shortcuts: Window Management & Krohnkite Tiling ---
kwin_shortcut "Window Close" $'Alt+F4\tMeta+[,Alt+F4,Close Window'
kwin_shortcut "Window Fullscreen" 'Meta+Shift+F,,Make Window Fullscreen'
kwin_shortcut "Kill Window" 'Ctrl+Alt+Esc,Meta+Ctrl+Esc,Kill Window'
kwin_shortcut "Walk Through Windows" $'Alt+Tab,Meta+Tab\tAlt+Tab,Walk Through Windows'
kwin_shortcut "Walk Through Windows (Reverse)" $'Alt+Shift+Tab,Meta+Shift+Tab\tAlt+Shift+Tab,Walk Through Windows (Reverse)'

kwin_shortcut "KrohnkiteFocusLeft" 'Meta+Left,none,Krohnkite: Focus Left'
kwin_shortcut "KrohnkiteFocusDown" 'Meta+Down,none,Krohnkite: Focus Down'
kwin_shortcut "KrohnkiteFocusUp" 'Meta+Up,none,Krohnkite: Focus Up'
kwin_shortcut "KrohnkiteFocusRight" 'Meta+Right,none,Krohnkite: Focus Right'
kwin_shortcut "KrohnkiteFocusPrev" 'Meta+\,,none,Krohnkite: Focus Previous'

kwin_shortcut "KrohnkiteShiftLeft" 'Meta+Shift+H,none,Krohnkite: Move Left'
kwin_shortcut "KrohnkiteShiftDown" 'Meta+Shift+J,none,Krohnkite: Move Down/Next'
kwin_shortcut "KrohnkiteShiftUp" 'Meta+Shift+K,none,Krohnkite: Move Up/Prev'
kwin_shortcut "KrohnkiteShiftRight" 'Meta+Shift+L,none,Krohnkite: Move Right'

kwin_shortcut "KrohnkiteShrinkWidth" 'Meta+Ctrl+H,none,Krohnkite: Shrink Width'
kwin_shortcut "KrohnkiteGrowHeight" 'Meta+Ctrl+J,none,Krohnkite: Grow Height'
kwin_shortcut "KrohnkiteShrinkHeight" 'Meta+Ctrl+K,none,Krohnkite: Shrink Height'
kwin_shortcut "KrohnkitegrowWidth" 'Meta+Ctrl+L,none,Krohnkite: Grow Width'

kwin_shortcut "KrohnkiteSetMaster" 'Meta+Return,none,Krohnkite: Set master'
kwin_shortcut "KrohnkiteMonocleLayout" 'Meta+F,none,Krohnkite: Monocle Layout'
kwin_shortcut "KrohnkiteNextLayout" 'Meta+\\,none,Krohnkite: Next Layout'
kwin_shortcut "KrohnkitePreviousLayout" 'Meta+|,none,Krohnkite: Previous Layout'

# Clear conflicting KWin defaults
kwin_shortcut "Edit Tiles" ',Meta+T,Toggle Tiles Editor'
kwin_shortcut "Overview" ',Meta+W,Toggle Overview'
kwin_shortcut "Show Desktop" ',Meta+D,Peek at Desktop'
kwin_shortcut "Switch One Desktop Down" ',Meta+Ctrl+Down,Switch One Desktop Down'
kwin_shortcut "Switch One Desktop Up" ',Meta+Ctrl+Up,Switch One Desktop Up'
kwin_shortcut "Switch One Desktop to the Left" ',Meta+Ctrl+Left,Switch One Desktop to the Left'
kwin_shortcut "Switch One Desktop to the Right" ',Meta+Ctrl+Right,Switch One Desktop to the Right'
kwin_shortcut "Window Maximize" ',Meta+PgUp,Maximize Window'
kwin_shortcut "Window Minimize" ',Meta+PgDown,Minimize Window'
kwin_shortcut "Window Quick Tile Bottom" ',Meta+Down,Quick Tile Window to the Bottom'
kwin_shortcut "Window Quick Tile Left" ',Meta+Left,Quick Tile Window to the Left'
kwin_shortcut "Window Quick Tile Right" ',Meta+Right,Quick Tile Window to the Right'
kwin_shortcut "Window Quick Tile Top" ',Meta+Up,Quick Tile Window to the Top'

# Plasma Shell & App/Spectacle shortcuts
plasma_shortcut "activate application launcher" $'Meta,Meta\tAlt+F1,Activate Application Launcher'
plasma_shortcut "next activity" 'Meta+A,none,Walk through activities'
plasma_shortcut "previous activity" 'Meta+Shift+A,none,Walk through activities (Reverse)'
plasma_shortcut "manage activities" ',Meta+Q,Show Activity Switcher'
plasma_shortcut "clipboard_action" ',Meta+Ctrl+X,Automatic Action Popup Menu'
for i in {1..9}; do
  plasma_shortcut "activate task manager entry $i" ",Meta+$i,Activate Task Manager Entry $i"
done

service_shortcut "org.kde.dolphin.desktop" "_launch" ""
service_shortcut "org.kde.konsole.desktop" "_launch" ""
service_shortcut "org.kde.krunner.desktop" "_launch" ""
service_shortcut "org.kde.spectacle.desktop" "CurrentMonitorScreenShot" ""
service_shortcut "org.kde.spectacle.desktop" "OpenWithoutScreenshot" ""
service_shortcut "org.kde.spectacle.desktop" "RecordRegion" "Meta+Shift+R"
service_shortcut "systemsettings.desktop" "_launch" "Tools"

# --- Spectacle: instant save + clipboard copy, no viewer/notification popup ---
kwriteconfig6 --file spectaclerc --group General --key autoSaveImage --type bool true
kwriteconfig6 --file spectaclerc --group General --key clipboardGroup PostScreenshotCopyImage
kwriteconfig6 --file spectaclerc --group General --key useReleaseToCapture --type bool true
kwriteconfig6 --file spectaclerc --group GuiConfig --key quitAfterSaveCopyExport --type bool true
kwriteconfig6 --file spectacle.notifyrc --group Event/newScreenshotSaved --key Action ""

# --- Look & Feel, Color Scheme, Icons, Fonts, Default Apps (kdeglobals / plasmarc) ---
kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage org.fedoraproject.fedoradark.desktop
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Breeze
kwriteconfig6 --file kdeglobals --group KDE --key contrast 4
kwriteconfig6 --file kdeglobals --group KDE --key frameContrast 0.2

kwriteconfig6 --file kdeglobals --group General --key ColorScheme Matugen
kwriteconfig6 --file kdeglobals --group Icons --key Theme Papirus-Colors-Dark

kwriteconfig6 --file kdeglobals --group General --key BrowserApplication zen.desktop
kwriteconfig6 --file kdeglobals --group General --key TerminalApplication ghostty
kwriteconfig6 --file kdeglobals --group General --key TerminalService com.mitchellh.ghostty.desktop

kwriteconfig6 --file kdeglobals --group General --key XftAntialias --type bool true
kwriteconfig6 --file kdeglobals --group General --key XftHintStyle hintslight
kwriteconfig6 --file kdeglobals --group General --key XftSubPixel none
kwriteconfig6 --file kdeglobals --group General --key fixed "IBM Plex Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group General --key font "IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group General --key menuFont "IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "IBM Plex Sans,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group General --key toolBarFont "IBM Plex Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group WM --key activeFont "IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"

kwriteconfig6 --file plasmarc --group Theme --key name default

# --- KWin: Desktops, Plugins, OSD, Task Switcher ---
kwriteconfig6 --file kwinrc --group Desktops --key Number 9
kwriteconfig6 --file kwinrc --group Desktops --key Rows 1
kwriteconfig6 --file kwinrc --group Plugins --key desktopchangeosdEnabled --type bool true
kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled --type bool true
kwriteconfig6 --file kwinrc --group Plugins --key slideEnabled --type bool false
kwriteconfig6 --file kwinrc --group Plugins --key videowallEnabled --type bool true
kwriteconfig6 --file kwinrc --group Script-desktopchangeosd --key TextOnly --type bool true
kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapLeft 10
kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapRight 10
kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapTop 10
kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapBottom 10
kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapBetween 10
kwriteconfig6 --file kwinrc --group TabBox --key DesktopMode 0
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName modern_informative
kwriteconfig6 --file kwinrc --group Xwayland --key Scale 1

# --- Plasma Desktop & Panel (patch dynamically by plugin name) ---
APPLETS_RC="$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
if [[ -f "$APPLETS_RC" ]]; then
  while read -r kind cid aid; do
    case "$kind" in
      desktop)
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --key wallpaperplugin org.kde.image
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --group Wallpaper --group org.kde.image --group General \
          --key Image "file:///usr/share/wallpapers/ScarletTree/"
        ;;
      panel)
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --key location 3
        kwriteconfig6 --file plasmashellrc \
          --group PlasmaViews --group "Panel $cid" --key floating 1
        kwriteconfig6 --file plasmashellrc \
          --group PlasmaViews --group "Panel $cid" --group Defaults --key thickness 34
        ;;
      pager)
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --group Applets --group "$aid" \
          --group Configuration --group General --key displayedText Number
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --group Applets --group "$aid" \
          --group Configuration --group General --key showWindowIcons --type bool true
        ;;
      icontasks)
        kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc \
          --group Containments --group "$cid" --group Applets --group "$aid" \
          --group Configuration --group General --key launchers ""
        ;;
    esac
  done < <(awk '
    /^\[/ { section = $0; next }
    /^plugin=/ {
      plugin = substr($0, 8)
      if (section ~ /^\[Containments\]\[[0-9]+\]$/) {
        cid = section
        gsub(/^\[Containments\]\[|\]$/, "", cid)
        if (plugin == "org.kde.plasma.folder") print "desktop", cid, ""
        if (plugin == "org.kde.panel") print "panel", cid, ""
      } else if (section ~ /^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/) {
        s = section
        gsub(/^\[Containments\]\[|\]$/, "", s)
        split(s, parts, /\]\[Applets\]\[/)
        if (plugin == "org.kde.plasma.pager") print "pager", parts[1], parts[2]
        if (plugin == "org.kde.plasma.icontasks") print "icontasks", parts[1], parts[2]
      }
    }
  ' "$APPLETS_RC")
fi

# --- Reload live KDE Plasma 6 session ---
if [[ "${KDE_SKIP_RELOAD:-0}" != "1" && "${KDE_FULL_SESSION:-}" == "true" && "$CONFIG_HOME" == "$HOME/.config" ]]; then
  qdbus-qt6 org.kde.KWin /KWin org.kde.KWin.reconfigure
  qdbus-qt6 org.kde.kded6 /kded org.kde.kded6.reconfigure
  dbus-send --session --type=signal /Layouts org.kde.keyboard.reloadConfig
  systemctl --user daemon-reload
  systemctl --user enable --now matugen-kde.path
  "$HOME/.local/bin/matugen-kde" apply --force
fi
