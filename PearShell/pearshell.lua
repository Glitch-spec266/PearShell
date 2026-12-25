-- >>> PearShell module (added by install.sh) >>>
-- autostart (remove other bars / docks / notification daemons first).
-- install.sh adds this for you; pearshell-start waits for the compositor and restarts the shell if it crashes.
-- A host desktop that draws the wallpaper itself says so in settings.json ("externalWallpaper": true): no wallpaper daemon then.
local function external_wallpaper()
    local f = io.open((os.getenv("HOME") or "") .. "/.config/macbar/settings.json")
    if not f then return false end
    local s = f:read("*a") or ""
    f:close()
    return s:find('"externalWallpaper"%s*:%s*true') ~= nil
end
hl.on("hyprland.start", function()
    if not external_wallpaper() then hl.exec_cmd("awww-daemon") end
    -- Install/update Hypridle's before_sleep_cmd hook (lid close is covered when it suspends).
    hl.exec_cmd("sh ~/.config/quickshell/PearLock/enable-sleep-lock.sh")
    hl.exec_cmd("sh ~/.local/bin/pearshell-start")
end)
-- The Settings window floats and centres itself: the shell registers its own window rule at start-up, so this file needs none.

-- keybinds (the name after -c is the config folder name, case-sensitive)
local qs = "qs -c PearShell ipc call "

hl.bind("SUPER + V",          hl.dsp.exec_cmd(qs .. "spotlight clipboard"))
hl.bind("SUPER + period",     hl.dsp.exec_cmd(qs .. "spotlight emoji"))
hl.bind("SUPER + Space",      hl.dsp.exec_cmd(qs .. "spotlight toggle"))
hl.bind("ALT + TAB",          hl.dsp.exec_cmd(qs .. "switcher next"))
hl.bind("PRINT",              hl.dsp.exec_cmd(qs .. "screenshot region"))

-- Mission Control: swipe up with three fingers (again, or down, to leave); swipe down = the windows of the app you are in.
-- A global shortcut of the shell (no process is started), fired by `start`: as soon as Hyprland recognises the swipe, not when the
-- fingers are lifted. Needs Hyprland 0.55+ (Lua gestures). Inside Mission Control a three-finger sideways swipe changes desktop: the shell borrows
-- the horizontal 3-finger gesture while it is open and gives Hyprland's `action = "workspace"` back when it closes.
pcall(hl.gesture, { fingers = 3, direction = "up",   action = { start = function() hl.dispatch(hl.dsp.global("pearshell:missionControl")) end } })
pcall(hl.gesture, { fingers = 3, direction = "down", action = { start = function() hl.dispatch(hl.dsp.global("pearshell:appExpose")) end } })
hl.layer_rule({ name = "macmission", match = { namespace = "macmission" }, no_anim = true })   -- the view animates itself

-- Hardware keys (laptop buttons too): volume, mute, brightness, media. PearShell handles them itself and shows its
-- on-screen display. If the shell is not running, wpctl / brightnessctl do the work instead.
-- "locked" keeps the keys working on the lock screen. Any earlier bind on the same key is dropped first, so a key never fires twice.
local function hw(action, fallback)
    return "sh -c '" .. qs .. "hardware " .. action .. " >/dev/null 2>&1 || " .. fallback .. "'"
end
local hwkeys = {
    { "XF86AudioRaiseVolume",  hw("volumeUp",       "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),   true  },
    { "XF86AudioLowerVolume",  hw("volumeDown",     "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        true  },
    { "XF86AudioMute",         hw("mute",           "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       false },
    { "XF86AudioMicMute",      hw("micMute",        "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     false },
    { "XF86MonBrightnessUp",   hw("brightnessUp",   "brightnessctl -q -c backlight set 5%+ 2>/dev/null || ddcutil setvcp 10 + 5"),                      true  },
    { "XF86MonBrightnessDown", hw("brightnessDown", "brightnessctl -q -n1 -c backlight set 5%- 2>/dev/null || ddcutil setvcp 10 - 5"),                  true  },
    { "XF86KbdBrightnessUp",   "brightnessctl -q -d '*kbd_backlight*' set 10%+",                         true  },
    { "XF86KbdBrightnessDown", "brightnessctl -q -d '*kbd_backlight*' set 10%-",                         true  },
    { "XF86AudioPlay",         "playerctl play-pause",                                                   false },
    { "XF86AudioPause",        "playerctl pause",                                                        false },
    { "XF86AudioNext",         "playerctl next",                                                         false },
    { "XF86AudioPrev",         "playerctl previous",                                                     false },
}
for _, k in ipairs(hwkeys) do
    pcall(hl.unbind, k[1])
    hl.bind(k[1], hl.dsp.exec_cmd(k[2]), { locked = true, repeating = k[3] })
end

-- PearLock (lock screen)
hl.bind("SUPER + L",          hl.dsp.exec_cmd("sh ~/.config/quickshell/PearLock/lock-via-ipc.sh"))
-- <<< PearShell module <<<
