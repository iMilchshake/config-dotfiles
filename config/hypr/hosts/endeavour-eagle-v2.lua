-- Verify output names with `hyprctl monitors`
local dp2 = { output = "DP-2", mode = "1920x1080@165", position = "0x0", scale = "auto" }

return {
    default = "Desk",
    layouts = {
        {
            name = "Desk",
            icon = "extend",
            main = "DP-2",
            monitors = {
                dp2,
                { output = "HDMI-A-1", mode = "preferred", position = "1920x0", scale = "auto" },
            },
            workspaces = {
                ["DP-2"] = { 1, 2, 3, 4, 5, 6, 7 },
                ["HDMI-A-1"] = { 8, 9, 10 },
            },
        },
        {
            name = "Mirror to TV",
            icon = "mirror",
            main = "DP-2",
            monitors = {
                dp2,
                -- TV reports a bogus physical size (16x9 cm), so "auto" scale may be wrong
                { output = "HDMI-A-2", mode = "preferred", scale = 1, mirror = "DP-2" },
            },
        },
        {
            name = "TV only",
            icon = "tv",
            main = "HDMI-A-2",
            monitors = {
                { output = "HDMI-A-2", mode = "preferred", position = "0x0", scale = 1 }, -- bogus size, see above
            },
        },
    },
}
