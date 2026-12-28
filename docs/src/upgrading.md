# [Upgrading from Plots 1.x to 2.0](@id upgrading)

Most scripts need only small changes. Plots 2.0 requires Julia 1.12 or newer. The sections below are ordered by how
many scripts they affect, and [News](news.md) has the full list of changes. See [Installation](install.md) for how to
add Plots and the backend packages.

## Backends are loaded with `import`

`using Plots` still loads GR. Any other [backend](@ref backends) has to be imported before it is selected, or you get a
warning and the plot stays on GR:

```julia
# 1.x
using Plots
pythonplot()

# 2.0
using Plots
import PythonPlot
pythonplot()
```

The same holds for `plotlyjs()`, `pgfplotsx()`, `unicodeplots()`, `gaston()` and `hdf5()`, while `gr()` and
`plotly()` need no import. `pyplot()` and `pgfplots()` are removed, use `pythonplot()` and `pgfplotsx()`.
`inspectdr()` is removed too.

`using StatsPlots` alone no longer loads a backend and plotting fails, so write `using Plots, StatsPlots`.

If your `~/.julia/config/startup.jl` configures Plots, rename these, as the old names are silently ignored:

| 1.x                            | 2.0                                |
| :----------------------------- | :--------------------------------- |
| `PLOTS_DEFAULTS`               | `PLOTSBASE_DEFAULTS`               |
| `ENV["PLOTS_DEFAULT_BACKEND"]` | `ENV["PLOTSBASE_DEFAULT_BACKEND"]` |

You can also store a [default backend](@ref default-backend) once, after which `using Plots` loads it.

## Series have no label by default

Series are no longer labelled `y1`, `y2`, ..., so a plot without labels has no legend:

```julia
plot(rand(10, 2))                        # 1.x: legend with y1 and y2
plot(rand(10, 2); label = :auto)         # 2.0
plot(rand(10, 2); label = ["sin" "cos"]) # both
```

Use `default(label = :auto)` to get the old behaviour in a whole script.

## Attributes

These are ignored by 2.0 with a warning, shown once per session, and the plot is drawn without them:

| 1.x                  | 2.0                                                      |
| :------------------- | :------------------------------------------------------- |
| `orientation = :h`   | `permute = (:x, :y)`                                     |
| `ylims = :round`     | `ylimits_modifiers = (round = true,)`                    |
| `ylims = :symmetric` | `ylimits_modifiers = (symmetric = true, widen = true)`   |
| `widen = false`      | `xlimits_modifiers = :none, ylimits_modifiers = :none`   |
| `widen = 1.2`        | `xlimits_modifiers = (widen = 1.2,)`, the same for `y`   |

The same applies to `xlims` and `zlims`.

`minorticks = n` now draws `n` minor ticks between two major ticks, where it drew `n - 1`:

```julia
plot(1:10; minorticks = 5) # 1.x
plot(1:10; minorticks = 4) # 2.0, the same ticks
```

`minorticks = true` may also draw fewer ticks than before, pass `minorticks = 4` for the 1.x spacing.

Font attributes are now spelled `titlefontsize` → `title_font_size`, `xtickfontcolor` → `xtick_font_color` and so on.
The old names still work when you set them, but not when you read them:

```julia
plt = plot(1:3; titlefontsize = 20) # both
plt[1][:titlefontsize]              # 1.x
plt[1][:title_font_size]            # 2.0
```

## Data lengths have to match

`x`, `y` and `z` vectors need the same length, and `marker_z` needs one value per point. Only the `x` of a bar plot can
be one longer, to give the edges.

```julia
scatter(1:4, 1:2)          # 1.x: y was repeated
scatter(1:4, [1:2; 1:2])   # 2.0
```

## Nothing starts over on its own

A vector shorter than the points, or a row shorter than the series or subplots, used to start over. Now it throws, wrap
it in `cycle` to get the old plot:

```julia
using Plots.PlotsBase: cycle

# vectors: one value per point
scatter(1:4; mc = [:red, :blue])        # 1.x
scatter(1:4; mc = cycle([:red, :blue])) # 2.0

# rows: one column per series
plot(rand(10, 3); lw = [1 2])        # 1.x
plot(rand(10, 3); lw = cycle([1 2])) # 2.0

# and per subplot
plot(rand(10, 3); layout = 3, title = ["a" "b"])        # 1.x
plot(rand(10, 3); layout = 3, title = cycle(["a" "b"])) # 2.0
```

The series of a call are counted, so with `group` a row needs a column for each group and each column of `y`. A single
value still applies to everything, and `color_palette` and `:auto` styles still start over.

## Limits, formatters and defaults

- With `xlims`, the automatic `ylims` fit the data drawn within them. Pass `ylims` for the 1.x limits.
- A function `formatter` now also applies to date and time axes, where it gets a `Date` or `DateTime`:

  ```julia
  plot(dates, y; xformatter = d -> Dates.format(d, "mm/dd"))
  ```

- `default(...)` and `scalefontsizes` only change plots made after the call.
- `theme(...)` resets `default(label = ...)`, so set the label after the theme.
- `plot(p1, p2)` of plots which were all given a `size` is as large as they are together. Pass `size` for another one.

## Names that are no longer exported

| 1.x                                             | 2.0                                                |
| :---------------------------------------------- | :------------------------------------------------- |
| `red`, `hue`, `Gray`, `hex`, other color names  | `using Plots.Colors`                               |
| `rotate`, `rotate!`, `translate`, `center`, ... | `Plots.rotate` etc.                                |
| `Surface`, `Segments`                           | `Plots.Surface` etc.                               |
| `Formatted`, `cvec`, `optimize_ticks`, ...      | `Plots.PlotsBase.cvec` etc.                        |
| `BezierCurve`                                   | `PlotsBase.BezierCurves.BezierCurve`               |
| `KW`, `backend_object`, `coords`                | `Plots.KW` etc.                                    |
| `curve_points`, `shape_coords`                  | `Plots.coords`                                     |
| `aliases`                                       | `PlotsBase.Commons.aliases`                        |
| `iter_segments`                                 | `PlotsBase.DataSeries.iter_segments`               |
| `scalefontsize`                                 | `PlotsBase.Fonts.scalefontsize`                    |
| `png`                                           | `savefig` or `Plots.png`                           |
| `gif`, `mp4`, `mov`, `webm`                     | `animate`, or `Plots.gif` etc.                     |
| `@gif`, `frame`, `Animation`                    | `@animate`, or `Plots.@gif` etc.                   |
| `wrap(x)`                                       | `protect(x)`                                       |
| `P"time (s)"`                                   | `"time (s)"` and `unitformat = :nounit`            |

`RGB`, `RGBA`, `colorant"..."`, `cgrad`, `palette`, `plot_color` and `Shape` are still exported.

## StatsPlots

`density`, `boxplot` and `violin` come from StatsPlots, as before, so add `using Plots, StatsPlots` if you get an
`UndefVarError`. Some calls now give a different plot:

```julia
boxplot(g, y; orientation = :h)    # 1.x: horizontal, 2.0 warns and draws it upright
boxplot(g, y; permute = (:x, :y))  # 2.0

density(a, b)   # 1.x: the density of b
density(b)      # 2.0, as density(a, b) now draws 2D contours
```

The other StatsPlots recipes ignore `orientation` as well. With `permute`, limits, ticks and guides swap too, so the
`xlims` of a horizontal dendrogram become `ylims`.

`groupedhist` normalizes each group on its own, the components of a mixture model are scaled by their weights, and
`@df` labels the axes with the column names.

## Animations

`animate` saves an animation in the format given by the extension of the file, and replaces the functions which are
no longer exported:

```julia
gif(anim, "movie.mp4")               # 1.x
animate(anim, "movie.mp4")           # 2.0

gif(anim, "a.gif")                   # 1.x
animate(anim, "a.gif")               # 2.0

@gif for i in 1:10 plot(1:i) end     # 1.x
animate(@animate for i in 1:10 plot(1:i) end)  # 2.0

png(p, "a")                          # 1.x
savefig(p, "a.png")                  # 2.0
```

`Plots.gif` only writes `.gif` files.

## Output that looks different

- `legend = false` no longer hides the colorbar, use `colorbar = false`.
- The default colors changed, to `:seaborn_colorblind` for series and `:haline` for gradients. Get the old ones with
  `theme(:default; palette = :plots_v1, colorgradient = :inferno)`.
- A vector of shapes is one series, with one color and one legend entry. Pass a row of shapes, as
  `plot(permutedims(shapes))`, for one series per shape.
- Series of a `twinx` or `twiny` subplot continue the color cycle instead of starting with the first color again.
- With GR, pdf files have the `size` asked for at 100 pixels to the inch, so a default figure is 432 by 288 points
  instead of 600 by 400. Check the figure widths in your LaTeX documents.

## Less common

- `lims = :round` is now `limits_modifiers = :round`.
- With Unitful, `unitformat = :none`, `nothing` or `false` leave the unit out of the guide, use `:space` for the old
  `guide unit`.
- `legend = :horizontal` is an error, use `legend_column = -1` for a legend in one row.
- Some attribute spellings are gone, such as `x_tickfontsize`, now `xtick_font_size`.
- [News](news.md) lists the changes for recipe authors and everything else.
