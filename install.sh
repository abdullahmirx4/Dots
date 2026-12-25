#!/usr/bin/env bash
# flick0/dotfiles (YoRHa look) for Arch + Hyprland 0.55 or newer.
# No SDDM, no Qt, no AUR. File manager: yazi, in the foot terminal.
#
#   bash install.sh            install everything
#   bash install.sh --configs  only (re)write the config files
set -euo pipefail

REPO=https://github.com/flick0/dotfiles
COMMIT=e060a13            # hyprland-yorha branch, June 2026
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
THEME="$CFG/hypr/yorha"
BACKUP="$HOME/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

PKGS=(
  # desktop
  hyprland hyprlock swayidle awww waybar fuzzel mako libnotify polkit-gnome
  # terminal, shell, fonts
  foot fish starship ttf-ibmplex-mono-nerd ttf-nerd-fonts-symbols noto-fonts
  # file manager and its previews
  yazi 7zip chafa fd ffmpeg fzf imagemagick jq poppler ripgrep zoxide
  # screenshots, audio, brightness, network
  grim slurp wl-clipboard brightnessctl networkmanager
  pipewire pipewire-pulse pipewire-jack wireplumber
  # portals: the -wlr one, because xdg-desktop-portal-hyprland needs qt6-base
  xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr
  xdg-user-dirs git
)

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
yes_() { local a; read -rp "$1 [y/N] " a; [[ $a == [yY]* ]]; }

[[ $EUID -ne 0 ]] || die "run this as your normal user, not root"

if [[ ${1:-} != --configs ]]; then
  command -v pacman >/dev/null || die "this script is for Arch Linux"

  say "Updating the system (Arch does not support partial upgrades)"
  sudo pacman -Syu

  say "Checking that nothing pulls in Qt"
  plan=$(pacman -Sp --needed --print-format '%n' "${PKGS[@]}") \
    || die "pacman could not resolve the package list (see above). Nothing was installed."
  if qt=$(grep -E '^(qt[456]?-|pyside|python-pyqt|kvantum)' <<<"$plan"); then
    die "these Qt packages would be installed, so I stopped:"$'\n'"$qt"
  fi
  echo "OK: no Qt packages in the install plan."

  say "Installing packages"
  sudo pacman -S --needed "${PKGS[@]}"

  if have=$(pacman -Qq | grep -E '^qt[456]-'); then
    echo "Note: Qt was already on this system. I left it alone:"
    echo "$have"
  fi
fi

say "Fetching the YoRHa theme files"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git clone -q --branch hyprland-yorha "$REPO" "$tmp/yorha"
git -C "$tmp/yorha" checkout -q "$COMMIT"

say "Backing up old configs"
for d in hypr foot waybar fuzzel mako xdg-desktop-portal; do
  if [[ -e $CFG/$d ]]; then
    mkdir -p "$BACKUP"; mv "$CFG/$d" "$BACKUP/"; echo "$CFG/$d -> $BACKUP/$d"
  fi
done

say "Writing configs"
mkdir -p "$THEME" "$CFG"/{hypr/scripts,foot,waybar,fuzzel,mako,xdg-desktop-portal,fish/conf.d}
cp "$tmp/yorha/wallpapers/nier_light.png" "$tmp/yorha/components/starship.toml" "$THEME/"

cat > "$CFG/hypr/hyprland.lua" <<'EOF'
-- Port of flick0/dotfiles (base + YoRHa light) to Hyprland's Lua config.
local home    = os.getenv("HOME")
local cfg     = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/hypr"
local scripts = cfg .. "/scripts"
local theme   = cfg .. "/yorha"

local term      = "foot"
local termfloat = "foot --title=fly_is_foot --window-size-pixels=1067x630"
local files     = "foot --title=yazi yazi"
local menu      = "fuzzel"

---- MONITORS ----
-- Example for a fixed mode: mode = "2560x1600@165", scale = 1
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---- NVIDIA: uncomment if you use the proprietary driver ----
-- hl.env("LIBVA_DRIVER_NAME", "nvidia")
-- hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")

---- AUTOSTART ----
hl.on("hyprland.start", function()
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")
    hl.exec_cmd(scripts .. "/wallpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd(scripts .. "/idle")
end)

---- LOOK (YoRHa) ----
hl.config({
    general = {
        border_size = 0,
        gaps_in     = 20,
        gaps_out    = 20,
        layout      = "dwindle",
        col = {
            active_border   = "rgba(00000000)",
            inactive_border = "rgba(00000000)",
        },
    },
    decoration = {
        rounding      = 0,
        screen_shader = theme .. "/gridlines.frag", -- paper grid + soft vignette
        blur   = { enabled = true, size = 5, passes = 2, noise = 0.05 },
        shadow = {
            enabled        = true,
            range          = 1,
            render_power   = 1,
            offset         = { 5, 5 },
            color          = "rgba(48463d55)",
            color_inactive = "rgba(48463d11)",
        },
    },
    animations = { enabled = true },
    dwindle    = { preserve_split = true },
    xwayland   = { force_zero_scaling = true },
    input      = {
        kb_layout = "us",
        touchpad  = { natural_scroll = true },
    },
    misc = {
        disable_hyprland_logo        = true,
        disable_splash_rendering     = true,
        animate_manual_resizes       = true,
        animate_mouse_windowdragging = true,
    },
})

hl.curve("inout", { type = "bezier", points = { { 0.65, -0.01 }, { 0, 0.95 } } })
hl.curve("woa",   { type = "bezier", points = { { 0, 0 }, { 0, 1 } } })
hl.animation({ leaf = "windows",    enabled = true, speed = 2,  bezier = "woa",     style = "popin" })
hl.animation({ leaf = "border",     enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "fade",       enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5,  bezier = "inout",   style = "slide" })

hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })

---- RULES ----
hl.window_rule({ name = "float-term", match = { title = "^(fly_is_foot)$" }, float = true, center = true })
hl.window_rule({ name = "float-spotify", match = { title = "^(Spotify)$" }, float = true })

---- KEYS ----
local M = "SUPER + "

hl.bind(M .. "Return",      hl.dsp.exec_cmd(termfloat))
hl.bind("ALT + Return",     hl.dsp.exec_cmd(term))
hl.bind(M .. "space",       hl.dsp.exec_cmd(menu))
hl.bind(M .. "E",           hl.dsp.exec_cmd(files))
hl.bind(M .. "L",           hl.dsp.exec_cmd(scripts .. "/lock"))
hl.bind(M .. "SHIFT + S",   hl.dsp.exec_cmd(scripts .. "/screenshot"))

hl.bind(M .. "Q",   hl.dsp.window.close())
hl.bind(M .. "M",   hl.dsp.exit())
hl.bind(M .. "S",   hl.dsp.window.float({ action = "toggle" }))
hl.bind(M .. "P",   hl.dsp.window.pseudo())
hl.bind(M .. "F",   hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(M .. "C",   hl.dsp.window.center())
hl.bind(M .. "G",   hl.dsp.group.toggle())
hl.bind(M .. "Tab", hl.dsp.group.next())

for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(M .. d, hl.dsp.focus({ direction = d }))
end

-- SUPER + number: go there.  ALT + number: take the window there.
for i = 1, 10 do
    local key = tostring(i % 10)
    hl.bind(M .. key,        hl.dsp.focus({ workspace = i }))
    hl.bind("ALT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(M .. "mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(M .. "mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(M .. "mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(M .. "mouse:273",  hl.dsp.window.resize(), { mouse = true })

local rep = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), rep)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      rep)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"), rep)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), rep)
EOF

# Upstream shader, with texture2D() replaced: it does not exist in GLSL ES 3.00.
cat > "$THEME/gridlines.frag" <<'EOF'
#version 300 es
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;

const float PI = 3.14159265358979;
const float limbShading = 0.45;
const float gridSpacing = 10.0;
const float gridShading = 0.97;

void main() {
    vec4 c = texture(tex, v_texcoord);
    float width = float(textureSize(tex, 0).x);
    c.rgb *= limbShading * sin(PI * gl_FragCoord.x / width) + (1.0 - limbShading);
    if (int(mod(gl_FragCoord.x, gridSpacing)) == 0 ||
        int(mod(gl_FragCoord.y, gridSpacing)) == 0)
        c.rgb *= gridShading;
    fragColor = c;
}
EOF

cat > "$CFG/hypr/scripts/wallpaper" <<'EOF'
#!/usr/bin/env bash
pgrep -x awww-daemon >/dev/null || awww-daemon &
for _ in {1..50}; do awww query >/dev/null 2>&1 && break; sleep 0.1; done
awww img "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/yorha/nier_light.png" --transition-type simple --transition-step 255
EOF

cat > "$CFG/hypr/scripts/lock" <<'EOF'
#!/usr/bin/env bash
pidof hyprlock >/dev/null && exit 0
setsid -f hyprlock >/dev/null 2>&1
sleep 1   # let the lock appear before the machine suspends
EOF

cat > "$CFG/hypr/scripts/idle" <<'EOF'
#!/usr/bin/env bash
lock="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/lock"
exec swayidle -w \
  timeout 300 "$lock" \
  timeout 600 "hyprctl dispatch 'hl.dsp.dpms({ action = \"disable\" })'" \
       resume "hyprctl dispatch 'hl.dsp.dpms({ action = \"enable\" })'" \
  before-sleep "$lock"
EOF

cat > "$CFG/hypr/scripts/screenshot" <<'EOF'
#!/usr/bin/env bash
area=$(slurp) || exit 0
grim -g "$area" - | wl-copy && notify-send "Screenshot copied to clipboard"
EOF
chmod +x "$CFG"/hypr/scripts/*

cat > "$CFG/hypr/hyprlock.conf" <<'EOF'
$font = BlexMono Nerd Font
background {
    monitor =
    path = screenshot
    blur_passes = 3
    blur_size = 6
}
label {
    monitor =
    text = $TIME
    font_family = $font
    font_size = 80
    color = rgb(48463d)
    position = 0, 120
    halign = center
    valign = center
}
input-field {
    monitor =
    size = 360, 56
    outline_thickness = 2
    rounding = 0
    outer_color = rgb(48463d)
    inner_color = rgb(c2bda6)
    font_color = rgb(48463d)
    check_color = rgb(076678)
    fail_color = rgb(9d0006)
    font_family = $font
    placeholder_text = password
    fade_on_empty = false
    position = 0, -20
    halign = center
    valign = center
}
EOF

cat > "$CFG/foot/foot.ini" <<'EOF'
shell=fish
font=BlexMono Nerd Font:size=14
pad=7x7

[colors-dark]
background=c2bda6
foreground=48463d
cursor=c2bda6 48463d
selection-background=48463d
selection-foreground=c2bda6
regular0=f9f5d7
regular1=9d0006
regular2=79740e
regular3=b57614
regular4=076678
regular5=8f3f71
regular6=427b58
regular7=504945
# upstream uses bdae93 here, which is unreadable on this background
bright0=827c68
bright1=9d0006
bright2=79740e
bright3=b57614
bright4=076678
bright5=8f3f71
bright6=427b58
bright7=282828
EOF

cat > "$CFG/fish/conf.d/yorha.fish" <<'EOF'
if status is-interactive
    set -q XDG_CONFIG_HOME; or set -l XDG_CONFIG_HOME $HOME/.config
    set -gx STARSHIP_CONFIG $XDG_CONFIG_HOME/hypr/yorha/starship.toml
    set -q EDITOR; or set -gx EDITOR nano
    starship init fish | source
    zoxide init fish | source

    # y: open yazi, and stay in the folder you were in when you quit
    function y
        set -l tmp (mktemp -t yazi-cwd.XXXXXX)
        command yazi $argv --cwd-file="$tmp"
        set -l cwd (command cat -- "$tmp")
        if test -n "$cwd" -a "$cwd" != "$PWD" -a -d "$cwd"
            builtin cd -- "$cwd"
        end
        command rm -f -- "$tmp"
    end
end
EOF

cat > "$CFG/waybar/config.jsonc" <<'EOF'
{
  "layer": "top",
  "position": "top",
  "height": 38,
  "modules-left": ["ext/workspaces"],
  "modules-center": ["clock"],
  "modules-right": ["tray", "network", "wireplumber", "backlight", "battery"],
  "ext/workspaces": { "format": "{name}", "on-click": "activate", "sort-by-id": true },
  "clock": { "format": "{:%H:%M  -  %a %d %b}", "tooltip-format": "<tt>{calendar}</tt>" },
  "tray": { "spacing": 8 },
  "network": {
    "format-wifi": "NET {essid}",
    "format-ethernet": "NET wired",
    "format-disconnected": "NET off",
    "on-click": "foot --title=fly_is_foot nmtui"
  },
  "wireplumber": {
    "format": "VOL {volume}%",
    "format-muted": "VOL mute",
    "on-click": "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
  },
  "backlight": { "format": "LUM {percent}%" },
  "battery": { "format": "BAT {capacity}%", "format-charging": "BAT {capacity}%+", "states": { "critical": 15 } }
}
EOF

cat > "$CFG/waybar/style.css" <<'EOF'
* {
  font-family: "BlexMono Nerd Font", monospace;
  font-size: 15px;
  border: none;
  border-radius: 0;
  min-height: 0;
  box-shadow: none;
  text-shadow: none;
}
window#waybar { background: #c2bda6; color: #48463d; border-bottom: 3px double #48463d; }
#workspaces button { padding: 0 14px; margin: 5px 3px; color: #48463d; background: #aea98f; }
#workspaces button:hover { background: #d6d1ba; }
#workspaces button.active { color: #c2bda6; background: #48463d; }
#workspaces button.urgent { color: #f9f5d7; background: #9d0006; }
#clock, #tray, #network, #wireplumber, #backlight, #battery { padding: 0 12px; }
#battery.critical:not(.charging) { color: #f9f5d7; background: #9d0006; }
tooltip { background: #c2bda6; border: 1px solid #48463d; }
tooltip label { color: #48463d; }
EOF

cat > "$CFG/fuzzel/fuzzel.ini" <<'EOF'
font=BlexMono Nerd Font:size=14
terminal=foot
lines=10
width=40
horizontal-pad=20
vertical-pad=16

[colors]
background=c2bda6ff
text=48463dff
prompt=48463dff
placeholder=827c68ff
input=48463dff
match=9d0006ff
selection=48463dff
selection-text=c2bda6ff
selection-match=f9f5d7ff
border=48463dff

[border]
width=2
radius=0
EOF

cat > "$CFG/mako/config" <<'EOF'
font=BlexMono Nerd Font 12
background-color=#c2bda6
text-color=#48463d
border-color=#48463d
border-size=2
border-radius=0
default-timeout=5000

[urgency=critical]
border-color=#9d0006
default-timeout=0
EOF

cat > "$CFG/xdg-desktop-portal/hyprland-portals.conf" <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
EOF

say "Starting Hyprland from the text login on tty1 (no greeter)"
shell=$(basename "$(getent passwd "$USER" | cut -d: -f7)")
mark="# >>> hyprland on tty1 >>>"
if [[ $shell == fish ]]; then
  cat > "$CFG/fish/conf.d/hyprland-tty1.fish" <<'EOF'
if status is-login; and test -z "$WAYLAND_DISPLAY"; and test "$XDG_VTNR" = 1
    exec start-hyprland
end
EOF
else
  if [[ $shell == zsh ]]; then
    rc="${ZDOTDIR:-$HOME}/.zprofile"
  else
    rc="$HOME/.bash_profile"
    for f in .bash_profile .bash_login .profile; do
      if [[ -f $HOME/$f ]]; then rc="$HOME/$f"; break; fi
    done
  fi
  if ! grep -qsF "$mark" "$rc"; then
    cat >> "$rc" <<EOF

$mark
if [ -z "\$WAYLAND_DISPLAY" ] && [ "\$XDG_VTNR" = 1 ]; then
  exec start-hyprland
fi
# <<< hyprland on tty1 <<<
EOF
  fi
  echo "added to $rc"
fi

if [[ ${1:-} != --configs ]]; then
  if ! systemctl is-enabled -q NetworkManager 2>/dev/null; then
    echo "NetworkManager is not enabled. Say no if you already use iwd or systemd-networkd."
    if yes_ "Enable NetworkManager?"; then sudo systemctl enable NetworkManager; fi
  fi
  if dm=$(readlink -f /etc/systemd/system/display-manager.service) && [[ -e $dm ]]; then
    dm=$(basename "$dm")
    echo "A graphical login screen is enabled: $dm"
    if yes_ "Disable it and log in on the text console instead?"; then sudo systemctl disable "$dm"; fi
  fi
fi

if command -v Hyprland >/dev/null; then
  say "Checking the Hyprland config"
  Hyprland --verify-config -c "$CFG/hypr/hyprland.lua" || echo "Hyprland reported a problem, see above."
fi

say "Done. Reboot, log in on tty1, and Hyprland starts."
[[ ! -d $BACKUP ]] || echo "Old configs: $BACKUP"
