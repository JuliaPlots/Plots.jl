# colors chosen according to https://arxiv.org/abs/2107.02270,
# and names taken from Table 1 therein.
const petroff6_palette = [
    colorant"#5790FC", # blue
    colorant"#F89C20", # orange
    colorant"#E42536", # red
    colorant"#964A8B", # purple
    colorant"#9C9CA1", # gray
    colorant"#7A21DD", # purple (darker)
]

const petroff8_palette = [
    colorant"#1845fb", # blue
    colorant"#ff5e02", # orange
    colorant"#c91f16", # red
    colorant"#c849a9", # purple
    colorant"#adad7d", # gray
    colorant"#86c8dd", # light blue
    colorant"#578dff", # blue
    colorant"#656364", # gray (darker)
]

const petroff10_palette = [
    colorant"#3f90da", # blue
    colorant"#ffa90e", # orange
    colorant"#bd1f01", # red
    colorant"#94a4a2", # gray
    colorant"#832db6", # purple
    colorant"#a96b59", # brown
    colorant"#e76300", # orange (darker)
    colorant"#b9ac70", # tan
    colorant"#717581", # gray
    colorant"#92dadd", # light blue
]

const _petroff6 = [
    :bg => colorant"white",
    :palette => petroff6_palette,
    :colorgradient => cgrad(:viridis).colors,
] |>
    Dict |>
    PlotTheme

const _petroff8 = [
    :bg => colorant"white",
    :palette => petroff8_palette,
    :colorgradient => cgrad(:viridis).colors,
] |>
    Dict |>
    PlotTheme

const _petroff10 = [
    :bg => colorant"white",
    :palette => petroff10_palette,
    :colorgradient => cgrad(:viridis).colors,
] |>
    Dict |>
    PlotTheme
