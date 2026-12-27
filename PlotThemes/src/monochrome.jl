# a black-and-white theme, in the spirit of Mathematica's "Monochrome" plot theme:
# every series is drawn in black, while the line style cycles from solid over
# dashed and dotted to dash-dot, so that series stay distinguishable when printed
const _monochrome = [
    :palette => palette([RGB(0, 0, 0)]),
    :linestyle => :auto,
    :colorgradient => cgrad(:Greys),
] |> Dict |> PlotTheme
