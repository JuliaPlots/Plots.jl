# https://github.com/tokyo-night/tokyo-night-vscode-theme
const tokyo_night_palette = [
    colorant"#7aa2f7", # blue
    colorant"#ff9e64", # orange
    colorant"#9ece6a", # green
    colorant"#bb9af7", # purple
    colorant"#f7768e", # red
    colorant"#7dcfff", # cyan
    colorant"#e0af68", # yellow
]

const tokyo_night_bg = colorant"#1a1b26"
const tokyo_night_fg = colorant"#a9b1d6"

const _tokyo_night = [
    :bg => tokyo_night_bg,
    :bginside => colorant"#16161e",
    :fg => tokyo_night_fg,
    :fgtext => tokyo_night_fg,
    :fgguide => tokyo_night_fg,
    :fglegend => tokyo_night_fg,
    :palette => expand_palette(tokyo_night_bg, tokyo_night_palette),
    :colorgradient =>
        cgrad([colorant"#3d59a1", colorant"#7aa2f7", colorant"#7dcfff", colorant"#b4f9f8"]),
] |> Dict |> PlotTheme
