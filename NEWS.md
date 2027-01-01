
# Plots.jl NEWS

## Unreleased

### Features
- `typst()`, a backend which writes [Typst](https://typst.app) code and compiles it to pdf, svg or png, with
  `import Typst_jll`. It draws lines, scatter plots, shapes, heatmaps, contours and colorbars, with `fillstyle` and
  `colorbar_extend`, not yet polar or 3D plots. `savefig("plot.typ")` saves the code (#6566)
- PythonPlot backend: `rasterized = true` draws a series, such as a large surface, as an image in pdf and svg files,
  while the axes, labels and other series stay vector graphics, where the keyword was ignored (#4667)
- StatsPlots: `errorline` takes long form data, `errorline(x, y)` with a vector `y`, and computes the center and the
  error over the values with the same `x`, also per `group`. `centertype` and `errortype` take any function, as
  `errortype = iqr`, where a `y` with repeated `x` was drawn value by value, without an error band (#5523)
- `smooth` takes a function `(x, y) -> f` whose curve is drawn over the range of the data, as
  `smooth = (x, y) -> (m = loess(x, y); t -> predict(m, t))` with Loess.jl, where it only drew a regression line
  (#5525)
- `plotattr(search = "limit")` lists the attributes whose name or description matches a string or a `Regex`, and
  `plotattr` describes magic arguments, as `plotattr("marker")`, and series types, as `plotattr("scatter")`, where
  there was no search and these were unknown attributes (#676)
- StatsPlots: `ecdfplot(x, d)` with a distribution `d` draws the ECDF of `x` against the CDF of `d` with a pointwise
  confidence band, and `difference = true` draws their difference, where `d` was ignored (#5413)
- `heatmap(x, y, z)` takes long data, three vectors with a value of `z` per row, as the columns of a table, where it
  threw a `MethodError`. `contour`, `contourf`, `contour3d` and `wireframe` take it too when the rows fill a whole
  grid, where they threw on some backends, and PythonPlot's `wireframe` drew filled triangles (#5493)
- `default(; check = false, key = value)` stores the value of a keyword which only recipes know, for every recipe
  which declares it, where `default` could not set it (#3380)
- An inset can be placed in data coordinates of its parent subplot, as
  `inset = (1, (x = (2, 4), y = (20, 50)))`, so that it moves with the limits, where it could only be placed
  relative to the plot area or in lengths. `lens!` takes it too (#2359)
- PythonPlot and PGFPlotsX backends: `contour_labels` takes a function from a level to its text, or a vector with a
  text per level, as `contour_labels = l -> "$(round(Int, 100l))%"`, where the labels were the values of the levels.
  The other backends keep the values, with a warning (#4531)
- StatsPlots: `cornerplot` takes `density = true` for densities instead of the histograms, `quantiles` to mark them,
  and `seriestype` as `:density`, `:histogram2d` or a tuple such as `(:scatter, :density)` for the panels of a pair,
  where these panels were always scatter plots and the edges histograms. The densities take `bandwidth` and
  `kernel` (#5491, #5442)
- A dendrogram, `plot(hc::Hclust)`, colors the branches by cluster when given a number of clusters `k` or a height
  `h` to cut the tree at, as in Clustering's `cutree` (#5434)
- `size = :auto` grows the figure until each subplot has a plot area of at least 40mm by 30mm, and
  `size = (800, :auto)` or `(:auto, 400)` fit one side only. With an `aspect_ratio` the automatic side follows the
  shape of the plot area, where the size had to be picked by hand, and many subplots at the default size left almost
  no room to draw in. The frames of an animation still need a `size` in numbers (#4046, #1238)
- `corrplot` takes `margin`, the space around each panel, where it was fixed at `1mm` (#5474)
- `plot_xlabel` and `plot_ylabel` add a label below and left of the subplots, as `plot_title` adds one above them, with
  the `plot_xlabel_font_*` and `plot_ylabel_font_*` font attributes and the spans `plot_xlabelvspan` and
  `plot_ylabelhspan`, each in a subplot of its own that is not counted by `length(plt)`. Combined plots keep the labels
  of each of them (#2689)
- PGFPlotsX backend: `:omit => :theme` in `extra_kwargs` leaves out the look of the Plots theme, so that the style of
  the LaTeX document applies, where each of these options had to be named (#4695)
- `savefig([p1, p2], "plots.pdf")` saves several plots as the pages of one pdf, each with its own size, for GR, where
  each plot needed a file of its own (#2908)
- `using Plots` loads the package of the default backend set with `PlotsBase.set_default_backend!`, as `PythonPlot` or
  `UnicodePlots`, when it is installed, and activates the backend, where the package had to be imported first (#6299)
- `@layout` takes a layout made earlier with `$`, as `@layout [a; $l]`, where that was a syntax error (#3280)
- Fonts have a weight: `fontweight = :bold`, or `titlefontweight`, `guidefontweight`, `tickfontweight`,
  `legendfontweight`, `annotationfontweight`... for one part, and `text("a", :bold)`, where only GR took a bold font,
  in the family name. Formulas stay regular on GR and PythonPlot (#4131)
- `histogram2d` and `histogram3d` take `normalize = :y`, so that the bins of each column sum to 1, and `normalize = :x`,
  so that those of each row do (#1564)
- StatsPlots: `marginalkde` takes a `group`, with contours and densities in one color and one legend entry per group,
  where it did not support one (#5310)
- `graphplot` takes a vector with one value per edge as `edgecolor`, `edgewidth`, `edgestyle` or `edge_z`, and a single
  color or number, where only a row matrix, a matrix, a dictionary, a function or a `Symbol` worked (#5251)
- `plot!` without data changes the labels, colors, lines, markers and fills of the series already drawn, as
  `plot!(label = ["a" "b"])` or `plot!(linecolor = :red, subplot = 2)`, where it did nothing without a message (#2054,
  #2851)
- StatsPlots: `raincloud` draws half a `violin`, a narrow `boxplot` and a `dotplot` for each category, where the three
  had to be layered by hand (#5302)
- Plotly and PlotlyJS draw a `volume`, where it was unsupported (#3194)
- `@recipe` keeps the type annotations of keyword arguments, so that a value of another type throws a `TypeError` as for
  a function, where the type was discarded with a warning (#4434)
- `graphplot` takes the edge weights of a graph from `Graphs.weights`, as those of a `SimpleWeightedGraph`, for
  `edgewidth = (s, d, w) -> w` and for the `:sfdp` and `:spectral` layouts, where every edge of a graph weighed 1
  (#5243)
- `plot!(p1, p2; inset = (1, bbox(...)))` places the plot `p2` as an inset of `p1`, where the plots were put side by
  side and `inset` did nothing (#4066)
- StatsPlots: `boxplot` takes two quantiles as `whisker_range`, as `whisker_range = (0.05, 0.95)`, for the ends of the
  whiskers, where it only took a multiple of the interquartile range (#5415)
- StatsPlots: `covellipse` takes a 2d `MvNormal`, as `covellipse(MvNormal(μ, Σ))`, where it only took `μ` and `Σ`
  (#5392)
- An axis left on `:auto` fits the points of paths and scatters inside the limits given for the other axis, as
  `xlims = (0, 2)` fitting `y` to the part of the line over `0 ≤ x ≤ 2`, where it fitted all the data. Not for 3d,
  polar or linked axes (#4002)
- The colorbar gets a pointed end, in its end color, on the side where values go beyond `clims`, with the `gr` and
  `pythonplot` backends. `colorbar_extend = :min`, `:max`, `:both` or `:neither` sets the ends by hand (#2266)
- `formatter = :offset`, as `yformatter = :offset`, takes a common offset and power of ten out of the tick labels and
  writes them with the guide, as `(×1e-12 +10)`, where ticks of data such as `10 .+ 1e-13 .* (1:10)` all read alike
  (#2341, #5201)
- `savefig("plot.svgz")` saves a gzip-compressed svg, for the backends that can show svg (#4916)
- Font sizes, as `titlefontsize`, `guidefontsize`, `tickfontsize`, `legendfontsize` or `font(10pt)`, take lengths, as
  `10pt` or `4mm`, turned into points (#4350)
- `plot(p1, p2, ...)` sizes the combined plot from a plain grid of plots which all have an explicit `size`, with the
  widest plot of each column and the tallest of each row, where it used the size of the largest plot (#1431)
- `markevery` draws the markers of a path at every n-th point, or at the points of the given indices, as
  `markevery = 10`, the legend keeping the line and the marker. PythonPlot and PGFPlotsX legends show the marker of
  such paths and of steps with markers, where they showed the line alone (#2523)
- `subplot = (2, 3)` puts a series in the subplot of row 2 and column 3 of a grid layout, as `subplot = 6` does in a
  `layout = (2, 3)` (#2231)
- `marker_palette` sets the shapes `markershape = :auto` cycles through, as `color_palette` does for colors, as
  `marker_palette = [:circle, :rect, :utriangle]` (#1509)
- `legend_linewidth` sets the width of the lines in the legend keys, in the units of `linewidth`, on GR and PythonPlot.
  `:series` takes the width of each series, and the default `:auto` keeps the widths as they were (#2655)
- `permute = (:x, :y)` fills a `ribbon` or `fillrange` between the line and its range horizontally, as a shape drawn
  before the line, where the fill stayed along the old x axis (#2702)
- `errorbar_capsize` sets the size of the caps of error bars, as `markersize`, apart from the markers of the series,
  with `0` for none. The caps take the color of the bars, where they took the marker color (#2156)
- The plotly html output fills the width of its page or cell with `extra_plot_kwargs = Dict(:responsive => true)`,
  keeping the height of `size`, where it had the width of `size` in pixels (#4775)
- `fontsize = 16`, as a plot attribute, in `default` or in `with`, sets the size of the axis guides and scales the
  other fonts with it, where each font had to be set on its own (#4131)
- `interpolate = true` colors a heatmap linearly between the centers of its cells, the outer values running out to its
  edges, on GR, PythonPlot, PGFPlotsX and Plotly, also on log axes (#2857)
- `fmt` takes several formats in IJulia, as `fmt = (:svg, :pdf)` to show the svg and keep a pdf in the notebook for
  its conversion to pdf (#4288)
- `seriestype = :pixel` draws a dot per point, a `scatter` with `markershape = :pixel` or, on backends without that
  marker, with tiny circles. PythonPlot draws the `:pixel` marker at the size of a pixel, where it was a square of
  `markersize` with a stroke (#2859)
- `size` takes lengths, as `size = (7cm, 4cm)`, turned into pixels at 100 to the inch, where it threw (#3788)
- `facet = column` draws one subplot per value of `column`, titled by it and with linked axes, while `group` splits
  the series within each, where `group` and `layout` handed the series to the subplots in turn (#839)
- `formatter = :si` writes the thousands of a tick value as an SI prefix, as `500µ`, `1.5m` or `2.5M`, for the axes and
  as `colorbar_formatter`. An unknown formatter throws an error naming the ones there are, where it failed in a
  conversion (#2717)
- GR backend: `legend_rotation` turns the legend keys by that angle in degrees, their markers staying upright, so
  with `legend_font_rotation = 90` an entry runs up the side of the plot (#3938)
- `lighting = false` draws surfaces and meshes in their plain colors, as on the colorbar, where GR, Plotly and
  PythonPlot's `fill_z` surfaces were always shaded. The default is unchanged (#4790)
- Arrays of DynamicQuantities.jl quantities plot with their unit in the axis guide, as Unitful ones do. `yunit = us"km"`
  picks the unit of an axis, and the series added to it are converted, or throw for another dimension (#5067)
- GR's subplot `extra_kwargs` can set physical distances for the x and y axis titles on any side
  of a 2D Cartesian plot and for the colorbar title (#1988)
- `hexbin` draws on GR, Plotly, PGFPlotsX, Gaston and UnicodePlots, with the hexagons of matplotlib's `hexbin`, where only
  PythonPlot drew it (#3031)
- StatsPlots: `boxplot` takes `weights` for its quartiles and median, as `violin` does for its density (#5514)
- `@plot plot(x, y)` takes the series labels and axis guides from the expressions of the arguments, as
  `@plot plot(time, [position velocity])`, where they had to be written out as keywords (#1072)
- `surface`, `contour`, `contourf`, `heatmap` and `wireframe` take a function of two variables without a grid, as
  `surface(f)` over the current limits (-5 to 5 for a new plot) or `surface(f, xmin, xmax, ymin, ymax)` (#3946)
- StatsPlots: `density`, `cdensity` and `violin` take a `kernel`, such as `Uniform`, for the kernel density estimate,
  `Normal` by default (#5418)
- `stem` and `stem!` draw a stem plot, the same as `sticks`, after the `:stem` alias of its series type (#4754)
- PlotThemes: `theme(:tokyo_night)` is a dark theme with the colors of
  [Tokyo Night](https://github.com/tokyo-night/tokyo-night-vscode-theme)
- GR backend: `colorbar = :left`, `:top` and `:bottom` put the colorbar on that side of the plot area, where it was
  always on the right, as does a `legend` on one of these sides with the default `colorbar = :legend` (#4636). A
  horizontal colorbar takes its length from `colorbar_width` and its thickness from `colorbar_height`
- `theta_offset` turns a polar plot: it is the angle, in radians counterclockwise from the right, at which the zero
  angle lies, so `theta_offset = π / 2` puts it at the top (#4223), and `xflip = true` runs the angles clockwise
  (#3396). Supported by the `gr`, `pythonplot` and `plotly`/`plotlyjs` backends
- `animate(anim, file)` saves an `Animation` in the format given by the extension of `file`: gif, mp4, mov, webm or
  an animated png, and so does `animate(itr, file)` for an iterator, which only made gifs (#3626)
- `gif`, `mp4` and the other animation savers return an `AnimationFile`, named for any format, and `AnimatedGif` is a
  deprecated alias of it (#3862)
- StatsPlots: `corrplot(...; colorbar = true)` adds one colorbar for the correlations that color the scatters, on a
  subplot of its own (#5470)
- `quiver([x, y,] f)` draws the vector field `f(x, y) = (u, v)` as arrows on a grid, the longest one grid step
  long (#4890)
- A keyword that is neither an attribute nor used by the backend warns that it is ignored, so a typo no longer
  goes unnoticed (#4861). PGFPlotsX, Plotly and HDF5 pass every keyword on, so they take them all
- `histogram3d` draws a two-dimensional histogram as boxes standing on the x-y plane, binned as in `histogram2d`
  (#3507), and colored by their height when `color` is a gradient, or bin by bin from a vector. Drawn by the
  `gr`, `pythonplot`, `plotly`/`plotlyjs` and `unicodeplots` backends
- `heatmap` takes `x` and `y` as matrices, for a curvilinear grid: the centers of the cells, the size of `z`, or
  their corners, one more along both sides. Drawn by the `gr` and `pythonplot` backends (#4298)
- `legend_order` sets the order of the legend entries: `:reversed` lists them from the last series to the
  first, which suits a stack such as `areaplot` whose first series is at the bottom (#5029), and a
  permutation such as `[3, 1, 2]` gives any other order. Supported by the `gr`, `pythonplot` and
  `plotly`/`plotlyjs` backends, and by `pgfplotsx` for `:reversed`
- PythonPlot backend: `legend_column` takes any number of columns, filled row by row as in GR, where it
  used to put every entry in one row for anything above `1` (#4678)
- `@df` names the axes of a new plot after the columns, as `@df t scatter(:a, :b)` or `@df t violin(:g, :v)`, where
  they had no labels. It does so for a plot with one subplot, of a call whose two or three arguments are all single
  columns, and not for `plot!` or series types whose axes show something else, as `histogram`. Labels given, as with
  `xlabel`, win (#5284)
- `getattr(obj, attr)` returns the value of an attribute of a `Plot`, `Subplot`, `Axis` or
  `Series`, resolving aliases (#4900). The object sets the scope, and one value comes back as
  itself where several come back as a row matrix. A magic attribute comes back as a named
  tuple of the attributes it sets, and what comes back is valid input for the same attribute.
  Asking an `Axis` for another letter's attribute is an error
- A magic attribute takes a named tuple of the attributes it sets, as in
  `line = (linewidth = 2, linecolor = :red)`, and an axis attribute takes one value per axis,
  as in `lims = (x = (0, 1), y = :auto)`
- GR backend: Add support for `colorbar_ticks` to customize tick positions and labels on colorbars (#3560)
- the attribute pages of the docs link the gallery examples using an attribute, or show a one-line example, and
  `plotattr` names them, where only the description was given (#5676)
- New colorbar attributes `colorbar_border_color`, `colorbar_border_width`, `colorbar_tick_color`,
  `colorbar_tick_line_width`, `colorbar_width` and `colorbar_height`, supported by the `gr`,
  `plotly`/`plotlyjs`, `pgfplotsx` and `pythonplot` backends (#3174).
  `colorbar_width`/`colorbar_height` are given as a fraction of the plot area, `:auto` keeps the backend default.
  `colorbar_tick_font` joins `colorbar_title_font` as a magic attribute, so `colorbar_tick_font = (10, :red, 30.0)` works
- The `plotly`/`plotlyjs` colorbar now also honors `colorbar_ticks`, `colorbar_formatter` and the colorbar title / tick fonts
- `scaling` scales `fonts`, `lines` and `markers` on their own, as `scaling = (lines = 1.2, markers = 1.2)`, on top of
  `thickness_scaling`, where that could only scale everything together (#2811)
- The plotly html output loads Plotly and MathJax as modules, once per page, where every plot fetched RequireJS first.
  `include_mathjax = "cdn"` loads MathJax 3, and `PLOTSBASE_HOST_DEPENDENCY_LOCAL` puts Plotly into the html (#5172)
- PythonPlot and PlotlyJS backends: `gui(plt; wait = true)` returns once the window is closed, so that a script can
  wait for it, where `gui` returned at once. The other backends warn (#4920)
- The colorbar font attributes are now spelled with underscores, like the other font families:
  `colorbar_title_font`, `colorbar_tick_font`, `colorbar_font_family` and the per-attribute names
  `colorbar_<title|tick>_font_<family|size|halign|valign|rotation|color>`.
  The previous spellings (`colorbar_titlefont`, `colorbar_tickfontsize`, `colorbar_fontfamily`, ...) still work when setting attributes
- Recipes can read an attribute without hard-coding its canonical name: `$attr` inside a `@recipe` body
  expands to a lookup through `RecipesBase.canonical_key`, so aliases resolve and an internal rename does
  not break the recipe. `target <-- :attr` is the same read in assignment position.
  `$` keeps its usual meaning inside quoted code (`:( ... )`, `quote ... end`, `@eval` and other macros),
  where it is left untouched
- `savefig` takes `overwrite = false` to throw rather than replace a file that exists (#3001). Its default is the
  scoped value `PlotsBase.SAVEFIG_OVERWRITE`, so `with(PlotsBase.SAVEFIG_OVERWRITE => false) do ... end` makes
  that the default within the block, and the `savefig_overwrite` preference of PlotsBase everywhere
- A formatter given as a function labels an axis of dates and times too, called with the values as they were
  given, `Date`s, `DateTime`s, `Time`s or periods, where the formatter of their type replaced it (#4817). The
  ticks stay on round dates. A type recipe hands the numbers back as its type with a third function
- `contour3d` draws on GR, Plotly and UnicodePlots too: the contour lines at the height of their level, colored by it
- `ticks = (steady = true,)`, alone or with the numbers of ticks, keeps the tick step from jumping back and forth in most
  animations whose limits grow, as from 10 to 5 and back around `ylims = (0, 35)` (#4136)
- PGFPlotsX backend: `fillstyle` hatches bars, shapes, `fillrange` and ribbons with a TikZ pattern in the fill color (#5742)
- `decimate = n` draws a large `heatmap` in at most `n` cells per side, each in the value of its block of cells farthest
  from the median of `z`, or in the value `f` gives for the block with `decimate = (n, f)`, as `(500, maximum)`, so
  that narrow peaks stay, where every cell was drawn and which of them showed was left to the backend (#702)
- GR and PythonPlot draw the error bars of a series across its legend key, in their color and width (#2360)
- A subplot and its twins at the same `legend_position` share one legend with the series of all of them, on GR and
  PythonPlot, where each drew its own, the twin's over the other one or on the other side (#2417). An outer legend
  keeps clear of the axes of all twins. PGFPlotsX and Gaston keep one legend per twin
- Plotly backend: each subplot has a legend of its own, in its plot area, where plotly.js drew one legend for the
  whole plot (#673). A twin adds its entries to the legend of its subplot. `plotly()` loads plotly.js 2.35.2, the
  version PlotlyJS ships, where it loaded 2.3.0
- `border_width` and `tick_line_width` set the width of the axis lines, with the frame on their sides, and of the tick
  marks, per axis as `xborder_width`, on GR, PythonPlot, Plotly and PGFPlotsX. `:auto` keeps the backend default
  (#1099, #4261)
- `legend_markersize` sets the size of the markers in the legend keys, in the units of `markersize`, on GR and
  PythonPlot. The default `:auto` keeps sizing them from `legend_font_size` (#2655, #2620)
- GR and PythonPlot backends: `mesh3d` without `connections` joins the points by the triangles of their projection on
  the xy plane, as Plotly does, where it threw an error (#4692)
- StatsPlots: `gantt(names, start, stop)` draws a Gantt chart from dates, datetimes or numbers, or from the duration
  of each task, where it took a permuted `bar` with `fillrange` (#4381)
- TAB after `plot(` or `plot!(` in the REPL also lists the signatures of the recipes defined with `@recipe`, narrowed
  by the arguments already typed, where only the methods of `plot` were listed (#4433)
- `ticks = (min = 4, max = 8, ideal = 6)`, with any of these, and `ticks = (exact = 7,)` set the number of ticks within
  the limits, as do `xticks`, `yticks`, `zticks` and `colorbar_ticks`, where only `ticks = n` asked for a number (#4632)
- StatsPlots: `cornerplot` takes `diagonal = true` to put the histograms or densities on the diagonal, and `upper` for
  what the panels above it show, where they stood along the edges and both triangles showed the same (#5442)
- PythonPlot backend: `contour_label_positions` takes `(x, y)` points and labels the contour line nearest to each one,
  as `contour_label_positions = [(0, 1), (-2, 0)]`, where only the backend placed the labels. The other backends keep
  their own places, with a warning (#4531)
- The subplots of a layout can be numbered column by column, so that the second series of `layout = (2, 2)` goes below
  the first one, with the `layout_order` preference of PlotsBase set to `"column"`, or within
  `with(PlotsBase.LAYOUT_ORDER => :column) do ... end`, where they were numbered row by row, which stays the default
  (#2047)
- GR, PythonPlot, Plotly and PlotlyJS backends: `padding = (left = 30mm,)` sets the distance from the edge of a subplot
  to its plot area, for axes in the same place across plots and animation frames, where it always depended on the
  labels (#4804)
- `decimate = n` thins a long line to the first, last and extreme points of each of `n` chunks of it, keeping gaps and
  axis limits, where every point was drawn (#1597)
- `mesh3d` takes a value for each vertex in `fill_z`, without `connections` or when their number differs from that of
  the faces: Plotly shades between the vertices, the other backends color a face by the mean of its vertices, where it
  threw an error with fewer vertices than faces and colored the faces by the first values with more (#3480)
- The lines of a `contour` given a `label` get a legend entry, in the color of their mean level when they are colored
  by their levels, on GR, PythonPlot, Plotly and PGFPlotsX. A contour without a `label` stays out of the legend, its
  colorbar standing for it (#4187)

### Fixed
- Values which only differ by rounding errors, as of a normalized `histogram2d`, take a single color, where they were
  spread over the whole colormap. GR draws the colorbar of a narrow range, as `1` to `1 + 1e-11`, where it was left
  empty (#6657)
- `seriestype = :curves` draws constant data as a flat line, where rounding errors turned it into a zigzag, and takes
  68 or more points, where it threw an `OverflowError` (#6656)
- `append!` of coordinates with different lengths, and a `group` longer than the data, throw an error that says so, where
  the plot failed to draw or a `BoundsError` was thrown
- the warnings of the examples run during precompilation, as with PGFPlotsX, are only shown when `JULIA_DEBUG` is set (#6564)
- PythonPlot backend: a `contour` with a number of levels draws no line at the minimum of the data, where a 2D
  `density(x, y)` showed triangles and lines in the empty corners, traced through its rounding noise
- An inset in data coordinates, of `plot!` or of `lens!`, takes dates, categories and quantities as its axes do, as
  `inset = (1, (x = (Date(2020, 1, 2), Date(2020, 1, 5)), y = (6, 9)))`, where these threw (#2359)
- `savefig` of a plot that cannot be drawn leaves the file as it was, where it emptied an existing file or left an empty
  one behind
- `using PlotsBase` and `using Plots` load faster, as `Pkg` is only loaded when `set_default_backend!` or
  `diagnostics` need it, where it was always loaded
- PGFPlotsX defines the colormap of each axis among its options, so figures can share one preamble, where each needed
  a `plots1` colormap of its own there (#2741)
- `marker_z`, `line_z` and `fill_z` take quantities when the axes have no unit, and an annotation takes a quantity for
  only one of its coordinates, as `(1, 1.5u"m", "a")`, where these threw
- `colorbar_scale = :log` is `:log10`, as for the axes, where the colorbar stayed linear, and `xscale = :log` no longer
  warns that it is unsupported
- Packages reach `partialcircle`, `translate`, `rotate`, `Surface` and others as `Plots.partialcircle` again, and
  `PlotsBase` as `StatsPlots.Plots`, where `pzmap` of ControlSystems and the StatsPlots extension of MCMCChains failed
- Warnings about unsupported keywords name the backend, as `gr`, where they had `GRExt.GRBackend()`
- an axis attribute given with the axis letter, as `ygrid`, wins over the one without, as `grid`, given in the same
  call, where `plot(1:3; grid = false, ygrid = true)` drew no y grid
- `:=` in a recipe forces an axis attribute given without the axis letter, as `ticks := [1, 2]`, where a `ticks` or
  `yticks` of the user won over it
- GR backend: a plot with an aspect ratio and a colorbar fills the room beside the colorbar, where its plot area was
  also shorter than that of the plot next to it (#2424)
- GR backend: a colorbar and an outer legend leave room for a guide across the plot from its tick labels, as with
  `yguide_position = :right`, where the colorbar was drawn against the guide and the legend over the tick labels
- PGFPlotsX backend: an inset fills its box, as with `inset = bbox(...)` or `lens!`, where pgfplots also took the room
  for the labels out of it and the tick labels ran into each other
- `using Plots` starts with GR when `PLOTSBASE_DEFAULT_BACKEND=gr` and another default backend is stored in the
  preferences, where no backend was loaded
- A plot keeps the size it was made with, as one made in `with(size = (300, 200))` or before `default(size = ...)`
  is changed, where it took the default of the moment it was drawn
- GR backend: the outer circle of a polar plot stays light gray, where it took the color of a marker or line after a
  plot with many colors, such as one with `marker_z`
- PGFPlotsX backend: the colorbar makes room for the tick labels of a `twinx` axis, where it was drawn over them
- PGFPlotsX backend: labels with `ℝ` and other symbols of `amssymb` compile, and characters without a LaTeX command,
  as Chinese ones, are set in the font of the document, where they were put in math mode
- GR puts an outer legend beyond the colorbar and its title on the same side of the plot area, as
  `legend = :outerright` with a colorbar, where the legend was drawn over the colorbar
- GR backend: the first PNG of a session with colored markers, a colorbar, a heatmap or a histogram is drawn in a fraction of
  the time, where only the first gallery example was drawn during precompilation. Precompiling takes slightly longer
  (#6571)
- `legend = :best` finds its place faster, in 2 ms instead of 110 ms for a line of 10^5 points, where each point
  allocated. Saving such a labeled line with GR as `svg` takes 60 ms instead of 170 ms
- Categorical axes are faster, 10^5 points in 20 categories are added in 6 ms instead of 30 ms, and 10^5 distinct
  categories in 0.15 s instead of 1.6 s, where the time grew with the square of their number
- StatsPlots: `density`, `cdensity`, `ea_histogram`, `marginalkde`, `cornerplot` and `corrplot` leave out `NaN` and
  `missing` values, along with their weights, where they threw or left the points uncolored
- StatsPlots: `groupedbar` of a vector draws it as a single group, where it threw a `BoundsError`
- GraphRecipes: `graphplot` takes a range or a view for the node properties, as `nodecolor = 1:5`, where these were
  ignored or threw
- GraphRecipes: `graphplot` leaves the vectors given in `layout_kw` as they are, where it moved their values
- Saving in a format the backend cannot write, as `pdf` with UnicodePlots, says so, where it threw a `MethodError`
  of the internal `_show`, and `plotly` names `PlotlyKaleido`, which it needs to save images (#4440)
- each backend selected before its package is loaded warns, as `pgfplotsx()` after `pythonplot()`, where only the
  first warned and the plot was silently drawn with the previous backend
- GR backend: polar plots draw their guides, `xlabel` below the circle and `ylabel` left of it as on PythonPlot, where
  both were left out
- Annotations of a polar plot are placed at their angle and radius on GR, PlotlyJS, Plotly and PGFPlotsX, where GR left
  them out and the others took them as cartesian coordinates
- PythonPlot draws the markers of a series with `marker_z` or a vector of sizes or colors with one `scatter` call, where
  a call for each point took 200 s for 10^4 points (now 0.3 s) and 7.9 s for a `bar` with 1000 colored bars (now 0.8 s).
  PGFPlotsX converts polar angles and shapes once per series, where it did so for each segment (10^4 polar points with
  `marker_z`: 0.53 s and 875 MB, now 0.23 s and 92 MB).
- Plotly and PlotlyJS write compact data in their html output, about half the size, where it was indented. A `scatter`
  with `marker_z` of 10^4 points takes about half the time and a ninth of the memory, and saving json to a file takes
  less than half the time with JSON.jl 0.21
- Plotly and PlotlyJS draw data with `NaN` or `Inf` with JSON.jl 1.x as well, where that threw, and a label with
  `</script>` or `<!--` no longer breaks the html output
- A type recipe applies to the elements of a vector which it turns into series, as `plot([MyType(a), MyType(b)])` or
  `plot([a, MyType(b)])`, where that errored with "Cannot convert MyType to series data" (#4000)
- Plots combined with `plot(p1, p2)` or as an inset keep their own `fontfamily`, where it was that of the first plot
  for all of them (#4131)
- GR, Plotly and UnicodePlots backends: `contour3d` with `NaN` values in `z` draws its lines, with gaps there, where
  no line was drawn and Plotly threw a `BoundsError`
- PGFPlotsX backend: the cells of a `heatmap` with unevenly spaced `x` or `y` have their own sizes, where they had
  one size and could stop short of the axis limits
- The `lens!` inset keeps the flipped axes of its parent, as the rows of a `gantt`, where it drew them the other way
  round
- An object that can be called, as `(::MyFun)(x) = sin(x)`, is plotted as a function, where it errored with "Cannot
  convert MyFun to series data for plotting" (#1087)
- The colorbar of a `surface` with `fill_z` spans `fill_z` on GR, PythonPlot and Plotly, where it spanned `z` too, so
  that GR drew nearly one color and the colorbar of PythonPlot did not match its colors
- Plotly backends flip an axis with `ticks = :native`, where `flip = true` on it threw a `KeyError`
- Calling a recipe without a plotting package loaded, as `graphplot(g)` after only `using GraphRecipes`, says to load
  one with `using Plots`, where it only reported that no method of `plot` exists (#4431)
- A `palette` given when combining plots, as `plot(p1, p2; palette = :Dark2)`, recolors the series whose colors were
  chosen automatically, where they kept the colors of the plots they came from (#3429)
- GR draws the start of a label, title or other text with a line of 500 bytes or more, where it dropped the text and
  printed `String is too long in routine TEXT` (#2318)
- `limits_modifiers` without an axis letter works as `xlimits_modifiers` and the others do, as with
  `limits_modifiers = (widen = false,)`, where the axes were still widened and a misspelled name such as `wdien` was
  applied as `symmetric`
- UnicodePlots draws `bar` and `histogram` without a marker on top of every bar, where each bar had a `⚬` (#4313)
- PythonPlot backend: `foreground_color_minor_grid` colors the minor grid, where it took `foreground_color_grid`
- `subplot` with plots as arguments, as `plot!(pl, pl2; subplot = 2)`, throws an `ArgumentError` which says so, where
  drawing the result threw a `MethodError` (#4066)
- GR mirrors `mesh3d`, `histogram3d`, curvilinear surfaces, `Shape` markers, annotations and arrows on flipped 3d axes,
  and surfaces and wireframes on flipped axes with a log scale, where only the tick labels reversed. A `surface` on a
  flipped z axis keeps the colors of its values, where the gradient ran the other way
- StatsPlots: the plot button and the bins slider of `dataviewer` draw the chosen plot, where the button threw an
  `UndefVarError` for `cdensity`, and errors for the column names as axis labels and legend entries (#5400)
- GR and PythonPlot backends: a plot with `marker_z` and a legend draws with a `twinx`, where the legend threw an
  `InexactError`
- A function returning complex numbers, as in `plot(t, t -> exp(im * t))`, is plotted as the vector of its values is,
  where it errored (#1517).
- Units given to an empty plot, as `plot(; xunit = u"mm")`, apply to the series added to it, where they were replaced
  by the units of the data (#4793)
- GR puts `Shape` markers and arrow heads at their points on 3d log axes, where they were placed as on linear ones
- GR draws the near faces of `mesh3d`, `histogram3d` and curvilinear surfaces over the far ones in the orthographic
  projection, where the hidden faces covered them
- `graphplot` sizes a node or an edge label box after the longest line and the number of lines of a multi-line name,
  where it was as wide as all the lines together and one line high (#5333)
- `@layout` takes a whole number of `w` or `h`, as `a{1w}`, where the plot threw a `MethodError` (#1238)
- `plotattr` and the attribute pages of the docs describe every attribute, where font, `plot_title` and a few other
  attributes had no description and `plotattr` threw a `KeyError` for them. The subplot attribute page is split into
  sections as Legend and Colorbar, and the search of the docs links each attribute to its section (#5648)
- GR draws a `wireframe` with matrices for `x` and `y`, as of a sphere, where it threw
- GR draws the near faces of `mesh3d`, `histogram3d` and curvilinear surfaces over the far ones in the orthographic
  projection, where the hidden faces covered them
- PythonPlot backend: an outer legend goes beyond the colorbar, its tick labels and title on the same side of the
  plot area, as `legend = :outerright` with a colorbar, where it was drawn over them
- StatsPlots: `violin` and `density` keep their shape with values far from the rest, where one outlier left a coarse
  or empty plot (#1389)
- A margin given as a plain number, as `margin = 10`, throws an `ArgumentError` asking for a length such as `10mm`,
  where drawing threw a `MethodError`
- PGFPlotsX backend: the guides of a polar plot are below and left of the circle, as on PythonPlot, where they were
  inside it and over the angle labels
- The autoscale button of the plotly backends, and `ticks = :native`, keep to the data of a plot with `hline`, `vline`,
  `hspan`, `vspan` or `abline!`, where they zoomed out to the far ends of those (#2404)
- GR backend: `svg` and `pdf` output is faster for plots with many markers or many subplots, where the colors and
  sizes were set again for each marker and the ticks of each axis, the unused z axis too, were computed three times
  as often as needed (#6571)
- GR backend: `pdf`, `png` and `svg` output is made in memory, without a temporary file, and needs GR 0.73.31 (#3513)
- PGFPlotsX backend: a polar plot is a circle in the middle of its plot area, where it was an ellipse filling it
- PythonPlot backend: `contourf` and `contour3d` draw a single level given as `levels = [2]`, where matplotlib threw
- PythonPlot backend: `contour3d` draws with `fill = true`, of a constant `z` and with `levels` outside the data, where
  these threw
- A `Char` title or axis label, as `xlabel = 'a'`, is drawn as a string, where the PGFPlotsX backend threw an
  `ArgumentError` (#4046)
- An empty series with `line_z`, `marker_z` or `fill_z`, as in the first frame of an animation, draws, where GR,
  PythonPlot and Plotly could throw a `BoundsError`
- IJulia shows a plot in the format of `fmt` alone, `png` by default for GR, PythonPlot and PGFPlotsX, where it sent
  every format the plot could be shown in, so that notebooks had an inlined svg despite `fmt = :png` (#4875)
- PGFPlotsX backend: a `heatmap` with a single row or column is drawn, where the LaTeX run failed
- GR backend: a polar plot stays within its radial limits, as with `ylims = (0.5, 1.5)`, where data above them was drawn
  outside the circle and data below them was mirrored through the center. PlotsBase needs GR 0.73.8 or later
- PythonPlot and PGFPlotsX run the dashes on through neighboring segments of the same look in a path split for its
  attributes, as with `line_z` and `ls = :dash`, where they started anew at each segment, so short ones looked solid
- Gaston draws an inset in its bbox within the plot area of its parent, where it was drawn over the whole figure
- GR fades the colorbar of a `line_z` series by its `linealpha` and that of a `marker_z` series by its `markeralpha`,
  where both took the `fillalpha`, as of a line with a faint `fillrange`
- The inset of `lens!` draws a series with `permute` as the parent plot does, where `x` and `y` were swapped back, so
  that the bars of a permuted `bar` or a `gantt` were missing or upright
- GR backend: an inset which reaches outside the figure, as one in data coordinates beyond the limits, is left out with
  a warning, where it was drawn over the other subplots
- PGFPlotsX backend: a `surface` takes its colors and the limits of its colorbar from `fill_z`, where it ignored it
- The inset of `lens!` on a plot with units has no guides, as on other plots, where the units were written over the
  parent
- PGFPlotsX backend: a categorical gradient shows all of its colors, with bands of the right widths on the colorbar,
  where the last color was left out and the others were stretched over its place
- GR backend: a `surface` or `wireframe` standing at a constant `x` or `y` is drawn, as is a translucent one or a
  wireframe over descending or repeated coordinates, where the axes came out empty (#5447)
- PGFPlotsX backend: the angles of a polar plot are labelled in degrees and `xticks` are placed at their angles, where
  the labels showed radians followed by `0` and `45` at the wrong places
- StatsPlots: `marginalkde`, `marginalhist`, `marginalscatter` and `cornerplot` draw densities with `bandwidth` or
  `kernel` without a warning, where it said that the keyword was ignored
- Plotly backend: an x guide stays by its tick labels, where it was drawn onto the subplot below in a layout (#4046)
- The strips of `plot_title`, `plot_xlabel` and `plot_ylabel` take `background_color_outside`, where they showed as
  bars of `background_color` (#4353)
- A legend finds its corner next to a series with matrices as `x` and `y`, as a `surface` or `heatmap` over a
  curvilinear grid, where it threw a `MethodError`
- Plotly and PlotlyJS apply the axis settings on polar plots: limits, ticks and their labels, tick fonts, grid, `flip`
  and `showaxis`, where they were written to keys plotly does not read.
- GR backend: a font family can name its file, as `fontfamily = "Hiragino Sans GB.ttc"` or with a full path, where only
  `.ttf` fonts could be loaded and Japanese text was missing on macOS (#5749)
- GR backend: a log `colorbar_scale` with a color limit of 0 or below, given or from the data, takes the smallest or
  largest positive value instead, where the colorbar was linear and a `heatmap` of data with zeros threw
- HDF5 backend: a file with a `heatmap`, `contour`, `surface` or `wireframe` whose `x` and `y` differ in length can be
  read, where reading it threw
- HDF5 backend: a plot read back keeps LaTeX strings, the units of its guides, step, `hexbin` and `contour3d` series,
  `plot_title`, `link` and a `layout` given as rows and columns, custom marker shapes and error bars given as integers
  and floats can be written, `hdf5plot_read` takes `name`, and no keyword warns as unsupported
- Gaston backend: an apostrophe or a new line in a title, guide, label or annotation is drawn, where gnuplot rejected
  it, an empty plot, `plot_title`, `plot_xlabel` and `plot_ylabel` are drawn, and the first two together no longer throw
- Unitful: `xlims!`, `bins`, `levels`, `bar_width`, a vector as `fill_z`, and limits given as a vector or with `:auto`
  take quantities, where they threw or were ignored
- Unitful: an error bar or ribbon of 1 K on data in °C is 1 °C, where it was -272.15 °C
- DynamicQuantities: `us"km"` data converts to an axis in `us"m"`, and annotations, a tuple as `ribbon` and limits with
  `:auto` take quantities, where they threw or were ignored
- `yerror` and `xerror` vectors work with `group` and `facet`, where they threw a `BoundsError`
- PGFPlotsX backend: `yflip = true` on a polar plot puts the upper radial limit at the center, where it mirrored the angles
- PythonPlot backend: `@gif`, `@animate` and `frame` close the figure they saved, where IJulia also showed the last
  frame as a still image above the animation (#1786)
- GR backend: a polar plot draws the angle ticks given by `xticks` and labels them with `xformatter`, where it always
  labeled the angles every 45°
- `show = :inline` and `show = :ijulia` display the plot without IJulia, as in the notebooks of VS Code, where they
  threw a `MethodError` of `inline` (#4494)
- PGFPlotsX backend: `contour`, `contourf` and `contour3d` draw on `x` and `y` matrices, such as a skewed grid, where
  they threw a `MethodError` (#2290).
- A `Symbol` title or axis label, as `xlabel = :time`, or the `CategoricalValue` of a data column, as
  `title = levels` when faceting by group, is drawn as a string, and `title = nothing` draws none, where the backends
  threw a `MethodError` or an `ArgumentError` (#839)
- PGFPlotsX backend: a polar plot is a circle in the middle of its plot area, where it was an ellipse filling it
- A `line_z` or `fill_z` with more values than the series has points throws, as ``"`line_z` has 6 values for 5
  points"``, as `marker_z` does, where the extra values were dropped without a word (#4596)
- Gaston follows `clims` and `colorbar_scale` in the colors and the colorbar, and draws the colorbar ticks and labels
  of GR, with `colorbar_formatter` too, where the colors and the colorbar spanned the data linearly and the formatter was
  ignored unless `colorbar_ticks` were given.
- `lens!` takes categories as the ends of the region it magnifies, as `lens!(["b", "d"], [1.5, 3])`, where these threw,
  and its inset labels a categorical axis with the categories, where it showed numbers
- Plotly backends: `:ln` and `:log2` axes are drawn as log axes labelled in their base, where the data stayed on a
  linear axis with limits taken in the log scale, which showed only a corner of it (#316).
- PGFPlotsX backend: `mesh3d` takes a `palette`, its faces colored from it as on GR, where it threw
- GR backend: a heatmap with evenly spaced cells follows a flipped axis with limits other than its own, and an image a
  flipped log axis, where the heatmap was not moved and the image was misplaced
- The strip of `plot_title` grows with the lines and the font size of the title, and a top margin wider than the default
  also goes above it, where a two-line title ran into the plot and `margin` left it at the top edge (#4353)
- PGFPlotsX backend: the powers labelling a log colorbar or axis are written in math mode with `formatter = :plain` or a
  function as well, where LaTeX failed with `Missing $ inserted`
- PythonPlot backend: `contour` and `contour3d` with `rasterized = true` are rasterized without a warning, where
  matplotlib warned that it ignores the rasterization
- Plotly backend: a y guide stays by its tick labels beside `plot_ylabel` or a colorbar, and a colorbar and an outer
  legend on the right go beyond a right y axis, such as that of `twinx`, and the legend beyond the colorbar, where
  they were drawn over one another. A colorbar of a `twinx` subplot alone has its room next to the plot area
- GR draws the legend key of a series with a `Shape` marker, where it threw a `MethodError`
- GR backend: pdf, eps and ps files have the size asked for, at 100 pixels to the inch as with PythonPlot, so that
  `size = (8cm, 5cm)` gives a page of 8 by 5 cm. pdf and eps files were 1.39 times larger, 600 by 400 points at the
  default size, now 432 by 288, and ps files tiny (#3788)
- A `heatmap` with descending `x` or `y`, as `4:-1:1`, draws each value at its own coordinate, where it was blank or
  drawn in the wrong cells
- The x axis of a `volume` spans its extents, where it also took in the indices `1:size(v, 1)` (#3194)
- A `volume` takes any 3d array, as `plot(reshape(1:24, 2, 3, 4); seriestype = :volume)`, where one that is not an
  `Array` threw a `MethodError`
- UnicodePlots backend: a `heatmap` shows every cell whatever the coordinates of its grid, where rows and columns came out
  black, as all of `heatmap(10:10:30, 10:10:20, z)`
- GR draws the near faces of `mesh3d`, `histogram3d` and curvilinear surfaces over the far ones in the orthographic
  projection, where the hidden faces covered them
- `plot(p1, p2; plot_title = "t")` keeps the `plot_title` of each plot above it, within the new one, where only one of
  the titles was shown (#2689)
- A `seriestype` which needs a recipe, given to plots as in `histogram(h1, h2)` or `bar(h1, h2)` with plots `h1` and
  `h2`, throws an error pointing to `plot`, where the combined plot was blank (#2171)
- `twinx`, `twiny` and insets work on a plot with a `plot_title`, where they threw since #6289
- GraphRecipes: the boxes of the nodes and edge labels of a computed layout grow with the axis limits, so names stay
  inside them with `axis_buffer = 1.0`, where the text spilled out (#5333)
- GR backend: a polar `heatmap` stays within its radial limits, with the lower one at the center, where it spilled past the
  circle with `ylims` and ignored the lower limit
- PythonPlot backend: a contour with a single level, as `levels = [2]`, gets a colorbar over the color limits with a
  line at the level, where it failed with an `IndexError`
- GR and PythonPlot backends: a formula with `\\` row breaks, as `title = L"a \\ b"`, is drawn one formula per
  line, where GR drew nothing and PythonPlot failed with a matplotlib parse error (#3883)
- `push!(p, y)` adds to `x` too when it is a range, as in `p = plot(1:3); push!(p, 7)`, and a wrong series index or number
  of coordinates throws at `push!`, where drawing the plot, or `push!` itself, threw a `BoundsError`
- `plot(p, data)` adds the data to a copy of the plot `p`, where it threw `Cannot convert PlaceHolder to series data`
- `animate(anim, "a.apng"; loop = -1)` plays the animation once, where `ffmpeg` failed, and `loop = n` repeats it `n`
  times as in a gif, where it played it `n` times
- `permute = (:x, :y)` takes the date and time labels to the other axis along with the data, where they stayed on the
  axis the data came from, so that one axis showed day numbers and the other `0001-01-01` (#4381)
- GR backend: the title of a colorbar keeps clear of the tick labels, which it touched as they were taken as shorter than
  they are drawn
- GR backend: the guides of a 3d plot raise no deprecation warning, which was an error with `--depwarn=error`
- `formatter = :none` and `colorbar_formatter = :none` keep the ticks and leave out their labels on GR, PythonPlot,
  PGFPlotsX and Plotly, categories included, where only GR axes did: a GR colorbar and polar plot threw, as did a
  PythonPlot colorbar, and the others kept the labels. A GR colorbar also draws `:latex` and other math labels as math,
  where it showed their dollars or, with a command such as `\times`, drew none
- PythonPlot backend: `contour`, `contourf` and `contour3d` draw scattered points given as three vectors, where
  matplotlib threw that `z` must be 2D (#2290)
- a `palette` colors the levels of a `contour`, `contour3d`, `heatmap` or `surface` as categories, as on GR, where
  PGFPlotsX failed on these and PythonPlot on contours
- PGFPlotsX draws a `surface` of vectors whose points form a grid in any order, or a sheared one listed line by line,
  and says so for other points, where LaTeX failed or the mesh came out tangled (#2290)
- StatsPlots: `marginalhist` leaves out points with a `NaN`, `Inf` or `missing` value, where it threw that `x` and `y` differ
  in length
- StatsPlots: `groupedhist` leaves out `NaN` and `missing` values, along with their weights, where it threw, and gives each
  value its own weight when the groups are interleaved, where it silently used those of other values
- StatsPlots: `errorline` takes `missing` values as `NaN`, where it threw a `MethodError`
- StatsPlots: `groupedbar` stacks columns with `missing` values, where it threw, and fills its bars on a log axis with `NaN`
  or `missing` values, where only their tops were drawn
- StatsPlots: `dotplot` takes a group without values, and `dotplot` and `boxplot` leave out points with a `missing` label,
  where they threw
- StatsPlots: `qqplot` and `qqnorm` leave out `NaN`, `Inf` and `missing` values, where they threw
- StatsPlots: `ecdfplot` of a vector uses its `weights`, which it ignored
- StatsPlots: `ecdfplot` leaves out `NaN` and `missing` values, where the curve ended below 1, and draws nothing for no data,
  where it threw a `BoundsError`
- StatsPlots: `andrewsplot` draws the rows with a `missing` label as a group of their own, where it threw
- `pie` leaves out slices with a `NaN`, `Inf` or `missing` value, where it threw
- `smooth = true` draws no line when no point is finite, where it threw
- A `markersize` vector takes `missing`, where GR and PythonPlot threw, and PythonPlot takes `NaN` and `Inf` sizes, where it
  threw
- PythonPlot backend: `hexbin` without finite points is empty, where it drew a black rectangle
- StatsPlots: `groupedbar` with a `layout` dodges and stacks the columns or groups of each subplot among themselves,
  where those of all subplots were counted, which left the bars narrow and apart and stacked bars floating (#5429)
- The angle ticks of a polar plot are labelled in degrees and a full turn once, and `xticks = n` or `(exact = n,)`
  divide the circle into `n` equal angles, where PythonPlot labelled radians, with 0 and 2π on top of each other, GR
  ignored a count and printed given angles in radians, and PlotlyJS and PGFPlotsX put counted ticks at odd angles
- GR and PythonPlot backends warn that `polar` is ignored, and PythonPlot also for `orientation`, and for `bar_edges`
  and `bar_position` outside of the StatsPlots recipes, where these were dropped silently
- GR runs the dashes on through neighboring segments of the same look in a path split for its attributes, as along
  each line of `contour3d(x, y, f; ls = :dash)`, where they started anew at each segment, so short ones looked solid
- StatsPlots: `xlims` and `ylims` given to `marginalhist` or `marginalscatter` are those of `x` and `y`, where the counts or
  densities at the edges took them too
- PythonPlot backend: the colorbar of a 3D plot stands clear of an outer legend on the right, as with
  `legend = :outerright`, where the two were drawn over each other
- PythonPlot backend: the tick labels and the title of the colorbar of a 3D plot stay inside the figure, where the
  labels lost their last digit and the title was off the figure
- GR backend: the colorbar title moves beyond large or long colorbar tick labels, where it was drawn over them
- GR, PythonPlot, PGFPlotsX and Plotly draw the grid lines opaque, blended with the background of the subplot, where
  their transparency made PDF files slow or impossible to print. Grids over a transparent background, heatmap, image or
  filled contour stay transparent (#4940)
- GR backend: a `surface` takes its colors from `fill_z`, where it threw a `MethodError`
- StatsPlots: `marginalkde` draws the density of `y` along the right edge, where it showed as a vertical line
- GR backend: `savefig` writes `eps` files, at the size of the `pdf`, where it threw a `MethodError` (#649)
- A function as `z` with matrices `x` and `y`, as `surface(X, Y, f)`, is evaluated at each grid point, where it was
  flattened to a vector, which drew wrong values or threw an error
- PythonPlot backend: `guide_position` without an axis letter, as `:top` or `:right`, moves the guide of the axis
  which has that side, where it threw a `ValueError`
- PythonPlot sizes the margins of native ticks by the labels it draws, and the common factor or offset such as `1e8`,
  where labels of ticks outside the limits left the plot area much too small, as with `xticks = :native`.
- GR and Plotly draw the lines of `contour3d` in a single color given as `c` or `linecolor`, where they drew the default
  gradient.
- `twinx`, `twiny` and insets work on a plot with a `plot_title`, where they threw since #6289
- GR, Plotly and UnicodePlots backends: `contour3d` takes matrices `x` and `y`, as for a sheared grid, where it threw a
  `MethodError` or `ArgumentError`
- `foreground_color_title` sets the color of the subplot title, where no backend read it
- `@df` labels the series of a vector of columns with their names in a call without `group`, as with the matrix
  `[:a :b]`, so that `@df t corrplot([:a, :b])` names its panels, where they were unnamed
- StatsPlots: `boxplot(...; primary = false)` takes the color of the series before it and no legend entry, where it was
  a primary series anyway (#5302)
- More than 50 ticks, as with `xticks = 10000`, are placed at round steps, or evenly with `(exact = n,)`, which writes
  `plot(1:10; xticks = 10000)` to svg on GR in 1 s, where it did not return after a minute
- Ticks of the same limits are computed once per output, which writes a 10x10 `link = :all` layout to html on Plotly
  in 0.07 s, where every subplot computed them again and it took 0.09 s
- A `fill_z` with a value for each corner of many shapes is averaged once per output, which writes 10^4 shapes to svg
  on GR in 0.15 s, where the data was read again for every shape and it took 1.1 s
- Plotly and PythonPlot backends draw the series in the order set by `z_order`, as `z_order = :back`, where they kept
  the order in which the series were added
- PythonPlot draws the segments of a line with a value per point, as with `line_z` or a vector `linewidth`, and shapes
  with `fill_z` or a vector `fillcolor` as one collection each, where an artist per segment or shape made 10000 points
  take 8 to 17 s to draw, and 10000 shapes 47 s, where they now take under 0.7 s
- PythonPlot draws step lines with a value per point as one collection too, where 10000 points took 3.5 s to save as
  png, and now take 0.2 s
- PGFPlotsX draws a solid line with `line_z` as one `mesh` plot, where an `\addplot` per segment made 1000 points take
  28 s to save as pdf, and now take 14 s
- `spy` of a matrix with only zeros draws empty axes of its size, where it threw
- `spy` keeps a given `aspect_ratio`, as `:none` to fill the plot area, where it forced it to 1 (#1407)
- PythonPlot and PGFPlotsX backends: a `scatter` with `marker_z` and `colorbar_entry = false` is colored by its own range,
  where it threw an `InexactError`
- A `line_z`, `fill_z` or `marker_z` with too few values says so, as ``"`line_z` has 2 values, too few to color
  segment 3"``, where drawing the plot threw a `BoundsError`
- Plotly backends color the axis lines and frame with `foreground_color_border`, where they used
  `foreground_color_axis`
- Plotly and PlotlyJS backends: the y label of a `twinx` axis stays clear of the subplot to the right, where it was
  drawn over it
- Plotly and PlotlyJS fill shapes and paths on polar plots, so that `fill_z` shows, where they were left unfilled
- StatsPlots: `groupedbar` with a `group` keeps the error bars of a matrix `y` with their bars when `yerror` is a matrix
  of the size of `y`, where they stayed in the order of the columns while the groups were sorted (#5423)
- PythonPlot backend: `xformatter` given as a function formats the ticks of `xticks = :native`, and `:plain` and
  `:scientific` set how they are written, where they were always written by matplotlib (#1595)
- A plot with many series or subplots is made faster, 0.24 s to 0.08 s for `plot(rand(100, 2000))` and 24 ms to
  8 ms for a 10x10 layout, where every series updated the attributes of its subplot again
- `annotate!` in a loop is faster, 0.46 s to 0.11 s for 400 calls, where every call built a font for each
  annotation added before
- A plot with a `group` of many values is made faster, 5 s to 0.12 s for `scatter(x, y; group = g)` with 10^6 rows
  in 1000 groups and 0.18 s to 0.03 s in 3 groups, where every group converted all the rows
- PythonPlot backend: the colorbar spans a plot with a numeric `aspect_ratio`, where it was as long as with
  `aspect_ratio = :equal`, taller than a wide plot and far from a narrow one
- GR backend: a surface on a log `zscale` is colored by the scale of its colorbar, as a heatmap is, where it was
  colored by log z while the colorbar was linear
- GR backend: the temporary file of an output is removed when drawing it throws, where it was left behind (#3513)
- StatsPlots: `errorline` with `errortype = :sem` divides by the square root of the number of values at each `x`,
  where `NaN` values were counted, which made the error too small
- PGFPlotsX backend: the colorbar of `contourf` is drawn as flat bands at the levels, where it was a smooth bar which
  some viewers render as a two color gradient
- PythonPlot backend: a `surface` with a single color, as `c = :blue`, is drawn in it and a `heatmap` with a `palette`
  in its categories, matching the other backends, where both used the default gradient
- GR backend: a `surface` takes a `fill_z` with a value for each face, as PythonPlot does, where it threw a
  `MethodError`, or ignored it on a curvilinear grid
- GR backend: a long `x` tick label next to the edge of the figure, as a date on the last tick, is moved inwards, where it
  was cut off
- A row of `text(...)` titles or guides, one per subplot, sets each subplot's title and font, where it errored
- A subplot with limits of its own keeps them when linked and narrows the plot areas linked to it to match, where a
  line linked to a `spy` got wider limits than the matrix, and where Plotly ignored the aspect ratio of the first of
  several subplots (#1407)
- PGFPlotsX backend: the radial axis of a polar plot starts at its lower limit, as in the other backends, where the
  center stayed at radius 0 and a lower limit above 0 cut a hole (#1244)
- UnicodePlots draws `plot_title`, `plot_xlabel` and `plot_ylabel` as text next to a grid of subplots, where
  `plot_xlabel` or `plot_ylabel` threw about a nested layout and `plot_title` came with an empty frame
- `formatter = :si` tick labels use the next prefix when a value rounds up to 1000, as `1k` for `999.99999999`,
  where it showed `1000` (#2717)
- `curves` with a `line_z` vector or function, one value per control point, color the curve with the values
  interpolated along it, where they threw a `BoundsError`
- GR backend: a heatmap draws only the cells within the axis limits, where it drew the whole image and relied on
  clipping, which a resized window can lose (#2816)
- `colorbar_ticks` given as Unitful quantities, as `colorbar_ticks = [150u"cm", 3u"m"]`, are converted to the unit of
  the colorbar, where they threw a `MethodError`
- A `subplot` given by a row and column outside the layout, as `subplot = (2, 3)`, says the size of the layout, where
  it threw a `BoundsError`
- A function plotted with `ylims` is sampled finely where it is within reach of the limits, as `plot(x -> x^-6,
  ylims = (0, 10))`, where the values near the pole left the visible curve with a few long segments (#4893)
- A polar plot with a log radius, as `yscale = :log10`, has its radial axis start at the data, where it started at 0,
  labeled `10^{-∞}`. PGFPlotsX draws it, where LaTeX failed with a PGF Math error
- PlotlyJS backend: precompiles building the plot and the json output as well as the html, so the first `savefig` of
  a png or svg compiles less, where only html was precompiled (#6300)
- PGFPlotsX backend: the tex output of a plot is part of the precompile workload, where the workload stopped before it
  as the `Colors` extension of PGFPlotsX was not loaded (#6301)
- GraphRecipes: `graphplot` draws each edge of a `Multigraph` or `DiMultigraph` (Multigraphs.jl) as many times as its
  multiplicity, where the repeated edges were drawn once (#5250)
- Iterating a plot, as `for sp in plt`, yields its subplots, where it threw
- `ticks = n` stays within limits which are not expanded to the ticks, as those of `xlims = (-3, 3)`, a colorbar or a
  polar radius, with fewer than `n` ticks if need be, where ticks outside them were returned and GR drew their labels
- PythonPlot backend: a log `colorbar_scale` with a color limit of 0 or below, given or from the data, takes the
  smallest or largest positive value instead, where it threw `Invalid vmin or vmax`
- `ticks = n` takes round ticks within the limits when `n` of them fit there, as `[0, 5, 10]` for `xticks = 3` on
  `plot(sin, 0, 10)`, where the limits were widened to `(-20, 20)` (#4632)
- `text("a", 14)` annotations and `series_annotations` without a color take the foreground color of the plot, as
  `theme(:dark)` sets, where they were drawn black (#2707)
- PythonPlot backend: a plot with a log axis, an `aspect_ratio` and a colorbar keeps the shape it has without the
  colorbar, with the colorbar along it, where its plot area collapsed
- Date and time limits can be one-sided, as `xlims = (Date(2020, 1, 10), :auto)`, or reversed to flip the axis, where
  the first was ignored with a warning and reversed dates gave a range of one day
- GR backend: a `surface` or `wireframe` on a log axis leaves out the cells touching nonpositive values and draws the
  rest, where it drew nothing or stray lines, and the z limits of a surface on a log z axis ignore nonpositive values
- A series recipe giving `seriestype = :scatter`, as `dotplot` does, draws circle markers, where it drew none unless
  a marker was given
- A backend which lacks some of the methods it should implement gets the usual warnings, where logging them failed with
  a `MethodError` for `supported_styles` and the like, and the error for a series type it cannot draw names
  `is_seriestype_supported`, and `markershape = :auto` or `linestyle = :auto` warn where no marker or style is
  supported, where they threw a `DivideError` (#4440)
- A shape takes a value for each corner in `fill_z`, as `plot(Shape(x, y); fill_z = v)`, which PythonPlot shades
  between the corners over triangles from the first one on linear axes and which is colored by their mean elsewhere,
  where the first value colored the whole shape (#3044)
- A title or axis label given as `text("T", 12, :red)` is the string with the font the text sets, where it errored on
  every backend
- `contour` and `contourf` of data with no finite value draw an empty plot, where GR and PGFPlotsX threw
  "start and stop must be finite"
- GraphRecipes: nodes and edge label boxes are wider for names with wide letters, as capitals, `m`, `w` or CJK, keep
  their width in plots wider than 3:2 and their height in plots taller than wide, where the names spilled out of them
  (#5333)
- GraphRecipes: `graphplot` colors the nodes by a range given as `node_z`, as `node_z = 1:5`, where they were all
  black
- GraphRecipes: a node named with a font, as `names = [text("a", :red), "b"]`, is as wide as its text, where it covered
  the other ones
- `using GraphRecipes` loads about 0.6 s faster, as it loads `PlotsBase` before its other dependencies, after which
  `PlotsBase` compiled its initialisation again
- GraphRecipes: `graphplot` widens the limits it sets to take in every named node, where a node with a long name was cut
  off at the edge of the plot (#5333)
- PythonPlot backend: `heatmap(z; c = :blue)` fills the cells with that color, as the other backends do, where the
  cells took the default gradient
- GR backend: a polar plot with a log radius places it by its log, where it drew the radius linearly under log labels
- GraphRecipes: `graphplot` draws the loops of self edges with `curves = false`, where only an arrowhead showed
- StatsPlots: `boxplot`, `violin` and `dotplot` of many groups are built much faster, as their data is gone through once
  instead of once per group, and a `dotplot` of many points allocates a tenth of the memory, where with 1000 groups of
  10^5 points each took 11 s and 6 GB, and now take up to 0.2 s and 80 MB
- StatsPlots: `errorline` with `errorstyle = :stick` draws the sticks of each line as one series, as with 10^4 values of
  `x` it took 1.4 s and now takes 40 ms, where each stick was a series of its own
- `sticks`, `bar`, `quiver` and `plots_heatmap` of many points are built faster, as with 10^5 values `sticks` took
  340 ms and now takes 4 ms, `bar` 160 ms and now 25 ms, `quiver` 240 ms and now 8 ms, and `spy` of 10^6 entries and
  a vector of 10^4 shapes allocate less than half and a thirtieth of the memory
- The first plot is faster with other packages loaded, 2.3 s to 1.4 s with StaticArrays, 1.8 s to 0.9 s with OffsetArrays
  and 2.7 s to 2.1 s with DataFrames, as less precompiled code is thrown away (#6571)
- StatsPlots: `corrplot` and `cornerplot` color the points by group when given a `group`, and by a vector with one color
  per row passed as `markercolor`, where they colored them by the correlation, or turned the vector into a gradient.
  With a `group` and no `label` the axes keep the names of the columns, where they took the name of a group and
  `cornerplot` of a matrix threw (#5524)
- `heatmap(z; interpolate = true)` on GR, PythonPlot and PGFPlotsX leaves only a `NaN` cell blank, the cells around it
  colored up to it, as on Plotly, where a hole of 2x2 cells was left (#2857)
- GR backend: `contourf` and its colorbar draw the lowest and highest of the given `levels` as edges when `z` and the
  color limits reach beyond them, as `4` of `levels = [4, 8, 12]` with `z` from 2 to 18, where the outer levels were
  replaced by the extremes of `z` (#2266)
- StatsPlots: `errorline` with `errortype = :percentile` leaves a gap at an `x` whose values are all `NaN`, as with
  `:std`, where it threw an `ArgumentError`
- `length(plot)` and `plot[end]` count the subplots that hold data, and `subplot = i` or the cycling of series over
  subplots skips the one showing the `plot_title`, where a series could land in it (#4612)
- Plotly and PlotlyJS backends: an outer legend has room of its own on its side of the subplot, where it was drawn
  over the title, the x guide or the next subplot
- PythonPlot and PGFPlotsX backends: with limits on one axis only, `steppre`, `stepmid` and `steppost` series fit the
  other axis to the steps inside them, as on GR, where it was fitted to all of the data
- A lower limit of 0 or below on a log axis, as `ylims = (0, 100)`, starts the axis at the data, where the ticks were
  labelled `10^{−∞}` or `10^{NaN}`
- PythonPlot backend: a polar `heatmap` draws the part of each cell within the radial limits, where a cell reaching
  below the lower limit, or beyond the upper one with `yflip = true`, was left out entirely
- `formatter = :scientific` and `:engineering` label a log axis with powers of its base, as `10^{3}`, where the
  exponent was written in scientific notation too, as `10^{3.0×10⁰}`
- PGFPlotsX backend: a `:best` legend goes in the corner away from the data, as with GR, where it went outside the axes
  and pushed a colorbar under the next subplot (#2424)
- Unitful and DynamicQuantities: `plot!` with `permute = (:x, :y)` converts the data to the units of the axes it goes
  to, where it took those of the other axes, which threw a `DimensionError` or, for units of one dimension, scaled the
  data wrongly
- A matrix `alpha` of the size of the `z` of a `heatmap` gives each cell its own opacity on GR and PythonPlot, where it
  was sliced by column. PGFPlotsX and Plotly draw the cells opaque, where Plotly threw (#3865)
- `extra_kwargs` given to `plot!` without data reach the plot or the subplots, and a new series keeps those of a
  subplot, where both were lost (#2741)
- Plotly and PlotlyJS: the colorbar of a polar subplot colored by `marker_z`, `line_z` or `fill_z` adds no cartesian
  axes, where these hid other subplots and drew a stray line across a lone polar plot
- `dotplot` skips NaN and `missing` values, as `boxplot` and `violin` do, where it threw an error
- GR backend: `yflip = true` puts the upper radial limit of a polar plot at its center, where it was ignored
- Gaston backend: `contour_labels = true` puts a few small labels along each level, where the labels of all levels
  piled up in one spot
- PGFPlotsX backend: an outer legend on the right has room of its own, where it covered or was cut off by the next
  subplot of a layout
- PythonPlot backend: the colorbar of a polar plot goes next to its circle and is as long as it, on the side given by
  `colorbar`, and takes `colorbar_width` and `colorbar_height`, where it was at one place in the figure, over other
  subplots and the colorbars of other polar plots
- Gaston backend: `yscale = :ln` and `xscale = :ln` draw a log axis, where gnuplot rejected the base and the axis
  stayed linear (#6171)
- `Plots.mm`, `Plots.cm`, `Plots.px` and the other lengths are back, as are `using Plots.PlotMeasures` and
  `Plots.Plot`, `Plots.Subplot`, `Plots.Series` and `Plots.Axis`, which were only in `PlotsBase` (#3788)
- GR backend: a `scatter` with `marker_z`, or a size or color per point, draws faster, 10^5 points to `svg` in about 1 s
  instead of 1.3 s with 40% less memory, where line colors were set for each point without a line to draw
- GR backend: many shapes draw faster, 10^4 polygons to `svg` in 0.17 s instead of 0.26 s with half the allocations,
  where the limits of the axes were looked up again for each shape
- GR backend: a large `heatmap` draws faster and allocates a quarter of the memory objects, or next to none on an uneven
  grid, where it allocated 4 to 8 times per cell (#357)
- Gaston backend: a `path3d` with a `fillrange` draws its line, where gnuplot could not fill it and the plot stayed
  empty (#6171)
- `barh` draws horizontal bars, as `bar` with `permute = (:x, :y)`, where it threw an error (#6438)
- `test_examples` works with only `Plots` installed, where it needed `PlotsBase` and `Random` too (#6438)
- Gaston backend: the debug mode prints the settings and plot lines of each subplot, where it threw a `FieldError`
  (#6171)
- `set_default_backend!(:plotly)` sets the default backend, where it warned that the package `nothing` is not
  compatible and set nothing (#6171)
- PGFPlotsX backend escapes the backslashes of a plain string, such as the path `C:\Users\me`, where the output failed
  to compile (#4697)
- PGFPlotsX draws `contour`, `contourf`, `contour3d` and `wireframe` of three vectors whose points form a sheared grid listed
  line by line as it does their matrices, where these threw or drew lines and stripes (#2290)
- GR backend: a line whose alpha or color changes along it is drawn with flat ends on its segments, where their round
  caps overlapped and added up their alpha (#4673)
- `xlims` and `ylims` of a plot with an `aspect_ratio` report the limits drawn, as they are after the plot is shown or
  saved, where they gave the limits before the widening to the plot area (#3479)
- A vector of labels given to a call making several series gives each its own, as a row does, where every series took
  the whole vector, shown as such in the legend (#996)
- `with` restores the `xgrid`, `ygrid` and `zgrid` defaults it had before the block, where `with(:canvas)` and
  `with(:grid)` set them all to the value of `grid`
- The labels of a `contour` scale with the `fonts` of `scaling` on PythonPlot, PGFPlotsX and Plotly, and with
  `thickness_scaling` on the first two, where they kept one size
- A scatter given `markershape = :none` draws no markers, as for `series_annotations` alone, where it took circles;
  a scatter without a shape still gets circles (#994)
- PythonPlot backend: a filled contour draws without a warning, where matplotlib warned that `label` is not used by
  `contour`
- `legend = false` no longer hides the colorbar: with the default `colorbar = :legend` the colorbar goes where the
  legend is but stays when the legend is hidden, so `colorbar = false` hides it (#2756)
- `Plots.AnimatedGif` names the type of a saved animation again, where `Plots` did not define it
- PythonPlot backend: an image of `Gray` pixels is drawn when ColorVectorSpace is loaded, as with Images.jl, where
  matplotlib got an array of colors rather than numbers and threw
- PGFPlotsX backend: `contour`, `contourf` and `contour3d` leave a hole at the `NaN` values of `z`, where the lines
  were missing and the filled contours were torn into slivers
- PythonPlot backend: `contour` and `contourf` with `clims` and a number of `levels` spread them over `clims`, as GR
  does, where matplotlib spread them over the data, so the colorbar ran past `clims`
- A legend position given as a NamedTuple, as `legend = (at = (0.5, 0.5), anchor = "north")`, is kept as it is for the
  PGFPlotsX backend, and drawn at the top right by GR and PythonPlot, where it threw an error
- GR backend: the legend key of a dashed, dotted or dash-dotted line thicker than 2 is drawn 2 wide, so its dashes show,
  where GR's dashes, which grow with the width, made it look solid (#4892)
- The PlotlyJS window opens with the plot at its `size` and the plot follows the window when that is resized, where
  the plot kept its size (#1074)
- PythonPlot backend: `arrow = :tail` and `arrow = :both` draw the head at the start of the path, as GR and Plotly do,
  where only the head at its end was drawn
- A range given to `xaxis`, `yaxis`, `zaxis` or `axis`, as `xaxis = 30:5:60`, sets the limits to its extrema as well as
  the ticks, where it only set the ticks (#2687)
- A method made by `@recipe` reports the file and line of the recipe, in `methods`, `methodswith` and backtraces,
  where it reported a line of RecipesBase (#4433)
- PGFPlotsX and Plotly backends: `mesh3d` given a vector of fill colors colors each face, as GR and PythonPlot do, so a
  `shape` in 3d takes a color for each polygon there too, where both threw. Plotly takes `connections` of polygons of
  different sizes, where it took one size only
- PGFPlotsX backend: `contourf` with a number of `levels` spreads them over `clims`, as GR does, where pgfplots spread
  them over the data and failed in LaTeX on those beyond `clims`
- An `aspect_ratio` no longer widens a log axis to zero or below, where GR drew it as linear, PlotlyJS threw a
  `DomainError`, PGFPlotsX wrote a `NaN` limit and PythonPlot drew a blank plot the second time
- Plotly backend: a heatmap given the edges of its cells, as `heatmap(0:5, 0:4, z)` for a `4 x 5` matrix `z`, draws its
  cells between them, where it took them for centers, adding a cell and shifting all by half of one
- StatsPlots: the components of a mixture distribution are scaled by their weights, so that they fit a normalized
  histogram of the data, where each was drawn as a distribution of its own (#5410)
- `link` reaches into plots with layouts of their own: `:all` and `:square` link every subplot, and `:x`, `:y` and
  `:both` link the rows or columns of side by side layouts of the same shape, where only the subplots of the outer
  layout were linked (#4934)
- StatsPlots: `corrplot` and `cornerplot` take a single color as `markercolor`, as `:black`, to color all the points
  alike, where it threw as an unknown color gradient (#5442)
- StatsPlots: `cornerplot(M; histpct = 0)` leaves the histograms out, where it threw for heights outside `(0, 1)`
  (#5491)
- A `missing` error bar, as `yerror = [0.5, missing, 0.5]`, leaves its point without a bar, where it threw, and a
  `missing` among strings is a gap, as a `missing` number is, where it became an empty category (#1706)
- `lens!` draws its connector between the magnified region and the inset on log and flipped axes, where it could
  stretch the limits of a log axis over many decades and missed an inset placed by `bbox` on a flipped axis
- GraphRecipes: opposite curved edges between two nodes one above the other bow to different sides, and the limits
  take in all the curves of several edges between two nodes, where the two edges were drawn on top of each other and the
  outer edges and large self edges were cut off (#5332)
- PGFPlotsX backend: a `quiver` colored by `line_z`, or given a vector of colors or widths, draws each arrow in its
  own, where they all took one color, and arrows with an end that isn't finite are left out, as on the other backends,
  where they broke the LaTeX output (#2925)
- PythonPlot and Plotly backends: the colors of a `surface` with `fill_z` follow `clims`, where only the colorbar
  did
- PythonPlot backend: the colors of a `surface` with `fill_z` follow `colorbar_scale` and `fill_alpha`, a face is the
  mean of its corners as on GR, and a `NaN` leaves out the faces which have it, where the whole surface disappeared
- An arrow on a path colored by `line_z`, as a `quiver` colored by the length of its arrows, takes the color of the
  segment it ends, where PythonPlot and Plotly drew every head in the color of the first value, so the heads of a
  `quiver` were left out, and GR drew a head at the end of each segment (#2925)
- StatsPlots: `marginalkde` with `bandwidth` or `kernel` fits the axes of the densities on its edges to them, where a
  narrow `bandwidth` cut their peaks off
- With `permute`, an axis attribute of a later series, as `xflip` or `ylabel`, leaves that of the other axis, where it
  reset it to its default
- A `shape` in 3d given a vector, as `fill_z` or `fillcolor`, takes a value of it for each polygon, as in 2d, where its
  triangles took one each, so the polygons came out in several colors or the plot threw a `BoundsError`
- GR, PythonPlot and PGFPlotsX backends: `mesh3d` and `shape3d` with a gradient color, as `c = :viridis`, take one
  color of it, as a `shape` does, where they threw
- A plot with a twin or an inset, put in a layout, keeps each of them once, where they were added again for every
  subplot of the plot, so the legend shared by twins listed the entries of the twin twice
- PythonPlot backend: `contourf` with `levels` fills the values beyond its outer levels with the end colors, as GR
  does, where they were left blank as `NaN` values are, and its colorbar ends in a point on each side with such values.
  Colorbar ticks beyond the bar are left out, where they widened it with blank space (#2266)
- A category added by a later series is one apart from the last one, as for `bar!(["c"], [3])` after
  `bar(["a", "b"], [1, 2])`, where the width of the bars widened the gap
- A grid size with a `:`, as `layout = (2, :)`, takes as many columns or rows as the series need, where it threw a
  `MethodError` unless whole plots were put in the layout
- PythonPlot backend: with `colorbar_scale = :log10`, shapes, `fillrange` areas and `mesh3d` faces colored by `fill_z`
  match the colorbar, as do the legend keys of these and of `line_z` lines, where they were colored on a linear scale
- GR backend: a legend with `legend_font_rotation` fits its rotated labels in its box, each centered in its row, and
  pads the box by a line of the font, where the labels ran out of the box and a tall box out of the plot (#3938)
- GR backend: a marker whose fill color has another alpha than its stroke, as `markercolor = :transparent` or
  `RGBA(1, 0, 0, 0.3)`, draws its stroke with its own alpha, as PythonPlot does, where the whole marker took the alpha
  of the fill. `markercolor = :transparent` gives an open marker, where nothing was drawn (#4616)
- `permute = (:x, :y)` transposes a matrix `z`, along with the colors of an image, the `fill_z` of a surface and the
  matrix `alpha` of a heatmap, where only `x` and `y` were swapped, so that the cells stayed in place and a matrix that
  is not square threw an `ArgumentError`
- Plotly backends: `legend_column = -1` puts the legend in one row, where it was ignored. Other numbers of columns still
  draw one column, as plotly has no such option
- PythonPlot backend: the lines of a `contour` of one color, as `color = :black`, are drawn in that color, where they
  took the default matplotlib colormap
- GraphRecipes: `graphplot` takes a `nodesize` per node, as `nodesize = [0.1, 0.2, 0.3]`, where it threw a `MethodError`
- GraphRecipes: `graphplot` in 3d draws nodes at a `nodesize` of 5 by default, scaled by `node_weights`, where they were
  too small to see and the weights were ignored
- GraphRecipes: `graphplot` takes `fit_names = false` to draw every node at `nodesize` whatever its name (#5287)
- PythonPlot backend: the numbers on the axes and the colorbar use `tick_font_family` and `colorbar_tick_font_family`,
  which only applied to labels given as text
- `legend_markersize = :series` keeps the marker size of each series in its legend key, on GR and PythonPlot, so series
  that differ only by their marker size can be told apart in the legend (#2655)
- GR and PythonPlot backends: a matrix `alpha` applies to a `heatmap` with `interpolate = true`, shaded between the
  centers of the cells like the colors, where it was ignored
- GR backend: a heatmap on a log axis or with unevenly spaced cells takes a `fillalpha` below 1, as a number or a
  matrix, where the alpha was ignored with a warning
- PythonPlot backend: a translucent heatmap with `interpolate = true` on evenly spaced cells, linear axes and without
  `NaN`s is drawn as an image, where the edges of the triangles showed
- Ticks of a categorical axis can be given as its categories, as `xticks = names[1:4:end]` or with labels of their own
  as `xticks = (names[1:4:end], labels)`, and go at their positions, where numbers had to be given, which fall half a
  step off the categories (#3548)
- `PlotsBase.formatter_ticks(formatter, amin, amax)` gives the ticks and labels for values from a type with that
  formatter, as `Date`s get whole days, months or years, so a package can define a method for the formatter of its
  type recipe (#3475)

### Fixed
- `histogram` of complex numbers counts them over the complex plane, as `histogram2d` of their real and imaginary
  parts, where it counted the imaginary parts alone under axes named `Re(x)` and `Im(x)` (#4280)
- A 3d annotation at quantities, as `(1u"m", 2u"s", 3u"kg", "label")`, goes at its point, where its third coordinate
  was taken for the label and the label for its font
- GR backend: the guides of the x and y axes of a 3d plot run along their axes as projected, kept upright, where they
  were level whatever the angle of the axis, but for an axis seen nearly end on (#4413)
- StatsPlots: `wand_bins` with `t_run = false` counts the points outside the grid in its end bins, where it threw an
  `UndefVarError` for `lt`
- PythonPlot backend: a `surface` colored by `fill_z` and a `heatmap` of categories are drawn, where they threw
- GR backend: `display_type = :inline` shows the plot in the terminal, where it threw an `UndefVarError` for `Base64`,
  and draws it as `savefig` does, where the page cut its top off
- `ohlc` takes a vector of tuples `(open, high, low, close)`, with or without `x`, where both threw as the recipes for
  them were never reached
- GR backend: `legend_title_font_halign` puts the legend title at the left or right of the legend box, where `:left`
  pushed it out on the right, and a title wider than the entries sets the width of the box, where it also left room
  for a legend key next to it (#3786)
- `histogram` draws steps instead of bars when it has more than 400 bins, too many to tell apart, where it went by the
  number of points: two million points in 10 bins gave steps and 1000 bins of 100 points gave bars (#3400)
- GR backend: a shape or box reaching zero or below on a log axis is drawn down to the bottom of the plot, where GR
  dropped its corners there and drew a slanted polygon, as `boxplot` of values around zero with `yscale = :log10` (#5445)
- `default()` and `theme` reset the legend attributes with the others, where they kept what the last theme or
  `default` call had set: the legend of the `:default` theme stayed white on white after `theme(:dark)`
- GR and PythonPlot backends: `markerstrokestyle` dashes the stroke of the markers, which they ignored, in 2D on GR
  and except in the legend on PythonPlot. PGFPlotsX no longer warns that it is not supported, and Plotly, which
  cannot dash a marker, does (#4877)
- PlotThemes: the axis guides of the `:gruvbox_dark` theme are as light as the rest of its text, where they were
  dark on its dark background and hard to read
- A recipe keyword named like an attribute alias, as `nbins`, takes the value given for it, where the alias was
  renamed to its attribute before the recipe ran and the keyword kept its default. It also takes a value given
  under the attribute's own name, as `bins` (#4427)
- `plot` of a vector of vectors of points or tuples draws one series per inner vector, where it drew one series per
  point or threw (#4001)
- PGFPlotsX backend: `mesh3d` with `fill_z` colors each face by its value, as GR, PythonPlot and Plotly do, where the
  LaTeX output failed on the gradient (part of #3480)
- RecipesPipeline: a `DefaultsDict` iterates without collecting its keys first, so it allocates nothing, where
  iterating over 200 attributes allocated 48 kB, and is about 70 times faster (#4437)
- PlotlyJS backend: its HTML output is precompiled, so the first plot shown in a notebook or browser takes about
  0.3 s, where it took 2.7 s (#357)
- StatsPlots: `marginalkde` builds the interpolation of the 2D density once, where it built it for each point to
  set the contour levels: 20000 points take 0.02 s, where they took 19 s (#5383)
- PGFPlotsX backend: the picture keeps a small frame of background around the plot, where it was cropped at the
  outermost labels
- PGFPlotsX backend: a surface with `NaN`s leaves a hole there, where the LaTeX run failed
- Plotly backend: the series annotations of a 3d plot are placed in its scene, where they were placed on the paper by
  their `x` and `y`
- PGFPlotsX backend: a `^` in a string, as in `xlabel = "m^2"`, is printed, where the LaTeX run failed
- GR backend: a surface with a single `fillcolor` is drawn in it, where it threw an error
- On a log axis a fill down to zero, as of `areaplot` or `fillrange = 0`, reaches the bottom of the plot area, where GR
  filled upwards, and a `NaN` in one layer of an `areaplot` keeps the layers above it (#6635)
- GR backend: a `fillrange` of `Inf` fills up to the top of the plot area, as `-Inf` fills down to its bottom,
  where it drew nothing (#4075)
- Plotly backend: a `Shape` marker, which plotly cannot draw, falls back to a circle after its warning, where it threw
- `sticks` takes categories for `x`, as `bar` does, where it threw an error on every backend
- `plots_heatmap` draws a matrix, with or without `x` and `y`, where it threw an error
- `abline!` is exported, as its docstring has it (#4831)
- PGFPlotsX backend: a scatter with a marker shape for each point draws the last one in its shape, where it drew the
  first shape over it
- PGFPlotsX backend: a colorbar of a single value, as for a constant heatmap or one `marker_z`, or of no finite
  value, gets a span for pgfplots, where the LaTeX run failed
- PGFPlotsX backend: a marker drawn as lines only, as `:x`, `:+`, `:vline` or `:hline`, takes the marker color as on
  the other backends, where it was drawn in the stroke color, black by default
- `histogram2d` with uneven `bins` draws its cells between the given edges, where their sides moved to the middles
  between the centers of the bins (#6633)
- `histogram2d` of one point, or with one of its variables constant, is drawn, where the automatic binning threw an
  `InexactError`
- Gaston backend: a png is drawn by gnuplot's `pngcairo` terminal, which draws dashed lines, the transparency of
  lines and `:pentagon` markers, where its `png` terminal drew them solid, opaque and as crosses
- Gaston backend: a heatmap draws a cell around each value, where it filled the space between the values, one cell
  less in each direction
- Gaston backend: a ribbon, or a `fillrange` of two bounds, fills between its bounds, where it filled between the line
  and the straight line from its first point to its last
- Gaston backend: a `fillrange` of `Inf` or `-Inf` fills up to the edge of the plot area, where `Inf` filled from the
  line down to the bottom (#4075)
- `ohlc` takes a vector of a concrete `OHLC` type, such as `OHLC.(o, h, l, c)` makes, where only `OHLC[...]` worked
- GR and PGFPlotsX backends: the series annotations of a 3d plot are put at their points, where they were put at
  their `x` and `y` as in 2d
- Gaston backend: a legend placed by `(x, y)` or by an angle, a scale gnuplot has no log for, `formatter = :none`
  and a surface of matrix `x` and `y` are drawn, and `mesh3d` without `connections` says they are needed, where
  they threw errors
- Gaston backend: `linealpha`, `fillalpha` and `markeralpha` give gnuplot the transparency, where they gave it the
  opacity, so an alpha of 1 hid a line and 0 drew it opaque, and `markeralpha = 1` drew open markers. A color keeps its
  own alpha, and a marker with `markeralpha = 0` and a visible stroke is drawn open in its stroke color
- An `OffsetArray` keeps its indices as x and y and its values go to the backend 1-based, so `plot`, `surface` and
  `contour` of an `OffsetMatrix` are drawn, where they threw an error on some backends
- PGFPlotsX backend: images, and heatmaps given the edges of their cells, are drawn, where the LaTeX run failed on
  a mesh one row and column too large
- PGFPlotsX backend: `mesh3d` splits polygons other than triangles given in `connections` into triangles, as
  Plotly, UnicodePlots and Gaston do, where it threw an error
- `bar` with a negative value on a log axis draws the other bars from below the smallest positive one, where it
  threw a `DomainError`
- PythonPlot backend: tick labels of a log axis show the exponent as a superscript, where they read `10^2`, as on
  Plotly with #6120
- PGFPlotsX backend: a tuple `fillrange` fills between its two bounds, as on the other backends, where it threw
  an `UndefVarError` unless it came from a `ribbon`
- PGFPlotsX backend: a `fillrange` of `Inf` or `-Inf` fills up to the top or down to the bottom of the plot area,
  where it drew nothing (#4075)
- PGFPlotsX backend: `quiver` takes a vector of tuples, a number or a function of the point, as on the other
  backends, and `quiver([x, y,] f)` draws its arrows, where it drew nothing
- Gaston backend: `xrotation` and `yrotation` rotate the tick labels, which they left level, and a rotated x tick
  label hangs from its tick, as on GR
- PythonPlot backend: a `fillrange` of `Inf` or `-Inf` fills up to the top or down to the bottom of the plot area,
  where it drew nothing (#4075)
- PythonPlot backend: a polar plot with negative radii leaves the series data as it is, and takes angles given as
  a range, which threw an error
- PythonPlot backend: the `series_annotations` of a 3d plot sit at their points, where they were placed by their `x`
  and `y` alone and most fell outside the axes
- UnicodePlots backend: a scale it cannot draw, such as `:sqrt` or `:asinh`, falls back to a linear axis, where it
  threw an error
- GR backend: a ribbon whose line can't be seen, as with `alpha = 0`, shows its fill in the legend, where its entry
  was empty (part of #3162)
- UnicodePlots backend: html output falls back to the text of the plot when png cannot be made without FreeType
  and FileIO, where showing the plot in Jupyter or Pluto threw an error. `html_output_format = :txt` wraps the
  text in `<pre>`
- PythonPlot backend: `scale = :ln` draws a natural log axis, where matplotlib rejected its base
- PythonPlot backend: the legend key of a marker without fill, as `:x`, `:+`, `:vline` or `:hline`, is drawn in the
  marker color as on the plot, where it took the stroke color, black by default
- GR backend: GR is no longer pinned to 0.73.27, so 0.73.30 keeps the transparency of the lines drawn first in a pdf,
  as the x grid lines of a transparent plot, where they came out opaque (#4992)
- PGFPlotsX and UnicodePlots backends: a surface or wireframe of matrix `x` and `y`, such as a sphere, is drawn,
  where it threw an error
- GraphRecipes: the legend of a `graphplot` has the color of each node, without black dots and an empty entry, a row of
  labels goes to the nodes in order, and a chord diagram of three or four nodes is drawn whole, without
  overlapping arcs
- GraphRecipes: `graphplot` given `z` draws in 3d unless `dim` says otherwise, where `z` was left out (#5242)
- GraphRecipes: `method = :spectral` lays out a graph of three nodes or fewer in 2d, where it threw a `BoundsError`,
  and `plot` of a `Graph` draws each edge once, as `graphplot` does, where it drew every edge twice
- GR and PythonPlot backends: a png has the pixel size given by `size` and `dpi`, where rounding could make it up to
  2 pixels smaller (#2303)
- Plotly backends: `colorbar = :left`, `:top` or `:bottom` puts the colorbar on that side, where it stayed on the right
- Gaston backend: saving or showing a plot again no longer draws everything on top of the earlier drawing, which made
  each file larger than the last and transparent colors darker
- Gaston backend: `savefig("plot.tex")` writes a TikZ picture at the size of the plot, where the file was empty, and
  says so when the gnuplot in use has no `tikz` terminal
- Gaston backend: `colorbar_ticks` sets the ticks of the colorbar, which it ignored (#4658)
- Gaston backend: a png takes the `dpi` as on GR, where the text and lines grew on a canvas of the same size, and a
  pdf or eps file is `size` points, as on GR, where it was `size` inches, as is the plot on a PostScript page. The
  `dpi` no longer scales the text and lines of a vector file, as on GR
- GR backend: a plot that throws while it is drawn no longer leaves GR printing to its file, where the svg, png or pdf
  drawn next came out empty
- GraphRecipes: `method = :tree` puts the root on the side given by `root`, where `:bottom`, `:left` and `:right` were
  turned twice and came out on another side (part of #5248)
- `mp4`, `mov` and `webm` take frames of an odd width or height, cropped by a pixel, where ffmpeg failed
- PythonPlot backend: a plot keeps its layout at any `dpi`, where the margins and the gap of an outer legend shrank as
  the dpi grew, making the plot area up to 6% of the figure larger at `dpi = 300` (part of #733)
- GR backend: `contour` of matrices `x` and `y` that are not a rectangular grid draws the lines, where it threw an
  error, and `contourf` draws their lines too, with a warning that GR can't fill them (#4405)
- Tick labels, and the PGFPlotsX unit of a guide, are made for the backend of their plot, where a plot shown after
  switching to another backend took its labels, such as a literal `10^{−5}` (#6119)
- Plotly and PlotlyJS backends: the room beside an axis fits its log or scientific tick labels as they are shown, where
  their superscript markup was counted too and the plot area lost up to a quarter of the width
- Plotly and PlotlyJS backends: tick labels of a log axis show the exponent as a superscript, where they read `10^-2`
  (#3959)
- Plotly backend: `:vline` and `:hline` markers take the marker color as on the other backends, also in the legend of a
  step series, where they were drawn in the stroke color, black by default
- `formatter = :latex` writes the same labels on every backend, as `$10^{-4}$` and `$1.0\times10^{-5}$`, where
  PythonPlot, Plotly, Gaston and UnicodePlots wrote `$10^-4$`, and GR and PGFPlotsX `$1.0\times10^{^{-5}}$`
- HDF5 backend: a plot read back keeps a `Shape` marker and the `Date` or `Time` formatter of its axes, where they
  were lost
- PGFPlotsX backend: points more than 10 axis spans outside the limits are left out, where pgfplots failed with
  "Dimension too large", as for `plot(sin, 0, 1000; xlims = (0, 5))` (#685)
- A plot keeps the axis defaults it was made with, where a default changed afterwards changed its axes too, so that a
  plot made in `with(scalefonts = 2)` lost the size of its axis fonts once the block ended
- PythonPlot backend: a 3d inset of the whole figure draws its colorbar, where it threw a `KeyError`
- A `brush` given to `fill` or `line`, as `fill = brush(0, :blue, 0.3)`, sets the fill, where it threw a `FieldError`,
  and a font family given after a color, as `titlefont = (:red, "Helvetica")`, is used, where it was dropped
- Plots of degenerate data that threw: a PythonPlot colorbar of a single value or of NaN only, `pie` of zeros,
  dates or times with `missing`, which are now gaps, and `missing` in `marker_z`, `line_z` or `fill_z`, which gets no
  color
- A `missing` in a `ribbon` or `fillrange` leaves a gap in the fill, as it does in the line, where it threw an error on
  every backend
- A number in the tuple of `xerror`, `yerror` or `quiver` stands for every point, so `yerror = (0.1, 0.3)` and
  `quiver = (1, 0.5)` draw, where they threw a `MethodError`, and `yerror = (lower, 0.5)` with a vector `lower` gives each
  point its own lower error, where all took the first
- Series annotations of `sticks` and the step series types label the given points, where they went around the points
  of the drawn path, and twice with markers. The GR backend draws no marker of size 0
- Plots with units that threw: an axis without guide when `unitformat` is a function, `quiver` vectors with units,
  and a heatmap, contour or surface with units on UnicodePlots
- A layout such as `grid(1, 2)` can be given to several plots, where the ones after the first came out blank (#4579)
- Plotly backend: images are drawn as an image trace, where they were a heatmap with a colorscale stop for each
  pixel, which was slow to draw (#5050)
- Plotly backend: a ribbon whose line can't be seen, with a `linealpha` or `linewidth` of 0, shows its fill in the
  legend, where its entry was empty (#3162)
- Linked axes line up: a linked axis takes the limits the aspect ratio of any of its subplots needs (#1990), and
  on `gr` subplots linked on x in a column, or on y in a row, keep the same plot area when a colorbar, an outer
  legend or the aspect ratio narrows one of them (#1912)
- PGFPlotsX backend: `draw_arrow` only adds the arrows, where it also reset the guide font and position on a
  mirrored or `:origin` axis and the tick direction (#5166)
- `@userplot` throws an error for an all-lowercase type name, whose plotting function would become a method of
  the type's constructor and return the type when called with one argument (#4428)
- Plotly backend: annotations take their `rotation`, which was passed under a name Plotly doesn't know (#3769)
- Plotly backend: a number as `fillrange` fills up to it, where it filled down to zero or to the series before, and
  `Inf` or `-Inf` fills up to the top or down to the bottom of the plot area (#4075). The series drawn to fill to no
  longer shows its line and markers along the `fillrange`, and `scatter` with a `ribbon` no longer throws a `KeyError`
- `plot(x, y, img)` takes `x` and `y` as the pixel centers, as `plot(img)` does, where the `gr` and `pythonplot`
  backends drew the image from the first to the last of them, half a pixel short on each side (#4158)
- `limits_modifiers = :round` rounds the limits of a log axis out to powers of its base, where it rounded them as on
  a linear axis and could give a lower limit of 0 (#2225)
- Bars on a log axis reach down to its lower limit when that is given, where they started at the power of the base
  below the smallest bar (#2922)
- GR backend: `line_z`, `fill_z` and `marker_z` take their colors on the scale of `colorbar_scale`, where only the
  colorbar was on it (#4791)
- GR backend: the outline of a `Shape` marker is closed, where the segment back to its first point was left out (#4260)
- GR backend: a line of width 0 is left out, where GR drew its thinnest line (#1416)
- GR backend: `background_color_inside` fills the circle of a polar plot, where it filled the whole plot area (#3296)
- GR backend: tick labels and guides keep their distance from the axis in plots wider or taller than 600 px, where it
  grew with the size of the plot and pushed the guides into the neighbouring subplots (#5036, #3378)
- GR backend: an arrow keeps the line style of its line, where the head drew the last segment again over it and
  broke the dashes (#4852)
- An error bar takes the values of its data point from a vector attribute such as `linecolor` or `seriesalpha`,
  where it took them from the wrong points, giving all error bars one color or swapping their alphas. Its bar and
  caps take `markerstrokecolor`, or `linecolor` when that is not set, where `linecolor` won for the bar only (#5097)
- `bar` with a `NaN` keeps the colors of the bars after it, as given by `fill_z` or a vector of colors, where each took
  the color of the bar before it (#6634)
- Error bars no longer take the `ribbon` or `fillrange` of their data series, which filled them as shapes against
  the ribbon and corrupted the plot (#4457)
- GR backend: a `surface` takes its colors from `clims`, where they followed the z axis and only the colorbar took them
  (#3289)
- GR backend: a fully transparent marker stroke (`markerstrokealpha = 0` or `markerstrokecolor = :transparent`) is left
  out, where it was drawn opaque (#2494)
- GR backend: `contour` and `contourf` take `x`, `y` and `z` as vectors of scattered points, where they threw, and
  `surface` keeps points that already lie on a grid instead of interpolating them (#5042)
- `markershape = :auto` and `linestyle = :auto` cycle through the shapes and styles in their usual order, starting
  from `:circle` and `:solid`, where they went alphabetically and gave `:+` and `:cross`, which look alike, to the
  first and third series (#5005)
- PythonPlot backend: the frame of a colorbar takes `colorbar_border_color`, which follows `foreground_color`, where
  it stayed black unless a border width was set (#5030)
- PGFPlotsX backend: each bar or shape of a series takes its own value of a vector `fillcolor` or `fillalpha`, where
  they all took the first (#5278)
- Plotly backend: the colorbar of `marker_z`, `line_z` and `fill_z` sits next to its subplot with its title and
  ticks, where Plotly put it at the right edge of the figure, one on top of the other in a layout (#4942)
- Plotly backend: the step series types show their marker in the legend, as on GR, where it showed the line alone
  (#4928)
- GR backend: the margin on the right of a colorbar grows with its tick labels, which ran off the plot when wider than
  the fixed space kept for them, as on a wide plot or with long negative values (#4946)
- GR backend: `arrow` draws the heads of a 3d path, and of a 3d `quiver`, which it left out (#4953)
- GR backend: the colorbar of `contourf` has the colors of its bands when the levels are not evenly spaced, where it
  took them from the values of the levels (#4950), and values below `clims` take the lowest color, as those above
  take the highest, where they were left blank (#5043)
- GR backend: the grid and the ticks of a polar heatmap are drawn over it, where the heatmap hid them (#5759)
- GR and PythonPlot backends: series annotations in shapes, as `series_annotations = (["a", "bb"], Shape(:circle))`,
  draw their shapes around their text, where they threw an `UndefVarError`
- GR backend: a legend without entries is left out, where an outer one took room from the plot area and one with
  `legend_column` above 1 drew an empty box, a line over the plot
- PythonPlot backend: the axes of `twinx` and `twiny` line up with those of their subplot when a colorbar or the
  aspect ratio narrows it, and a colorbar comes after the y axis on the right, of a twin or mirrored, where it
  covered its labels (#5763)
- PythonPlot backend: the title of a subplot goes over the top axis of its `twiny`, where it sat on its tick labels
- GR backend: the axes of `twinx` and `twiny` line up with those of their subplot when a colorbar, an outer legend
  or the aspect ratio narrows it, and a colorbar comes after the y axis on the right, of a twin or mirrored, where
  it covered its labels (#5763)
- GR backend: arrows follow their line on flipped and log axes, where they were drawn as on a plain axis (#5744)
- A heatmap throws when `x` and `y` fit `z` neither as the centers of its cells nor as their edges, on all
  backends, where swapping them was drawn as a different picture, and the axes end at the edges when they are
  given, where they went half a cell beyond (#4874)
- `mesh3d` with PythonPlot draws each face, where triangles given as `(i, j, k)` came out as one polygon, or
  threw with matplotlib 3.11, and connections given as vectors threw
- A matrix of complex numbers plots each column as a series in the complex plane, as a vector does, where it threw
  (#4989)
- A formatter given as a function labels the categories of a discrete axis too, as for strings, where it was
  ignored (#4817)
- Log axes put minor ticks all the way to their limits when the major ticks are several decades apart, where
  those more than a decade beyond the outer major ticks were missing (#4652)
- StatsPlots: the 2d histograms of `corrplot` show their color gradient again, where they were solid black, and only
  the histograms on the diagonal take the foreground color (#5443)
- Plotly backend: `aspect_ratio` holds at whatever size plotly draws the plot, such as a browser window, a
  notebook or the VS Code plot pane, where it held only at `size`. The axes shrink to keep it (#4891)
- `warn_on_unsupported` given to a plot holds for its series, so `false` silences the warnings on unsupported
  attributes, series types and markers, where only `default(warn_on_unsupported = false)` did
- GR and PythonPlot backends: `mesh3d` takes `connections` as a vector of tuples, as its example says, where it
  used to throw, and Plotly, UnicodePlots and Gaston split polygons other than triangles into triangles. `fill_z`
  colors each polygon of a `mesh3d` in GR, PythonPlot and Plotly, where it was ignored
- PythonPlot backend: `aspect_ratio = :equal` gives the axes of a 3D plot equal units, sizing the box by their
  spans as Plotly does, where it drew a cube (#1949). GR keeps its cube, but no longer shrinks a 3D plot by
  the 2D aspect correction
- A row given to `default` holds one value per series or subplot, as one given to the plot does:
  `default(label = ["a" "b"])` labels the series `a` and `b`, where each used to get the whole row (#3496).
  The same goes for subplot and axis attributes, such as `default(title = ["A" "B"])`
- Bars and histograms with `permute = (:x, :y)` get the limits of the plot without it, swapped, so the counts
  start at 0, the bars no longer run into the ends of their axis and log scales work (#5009, #4949)
- StatsPlots: the side histograms of `marginalhist` and `cornerplot` lie along y again, where they stood
  upright since `orientation` was removed (#5007)
- StatsPlots: `aspect_ratio` given to `marginalhist`, `marginalscatter` or `marginalkde` sets that of the main plot
  only, where it squeezed the marginal plots too and left the figure unreadable (#5541)
- Histograms on a log axis are binned evenly in the log, as in `histogram(x; xscale = :log10)`, where the bins
  used to be linear and a 1D histogram lost its axes. Values the axis cannot show are left out like NaNs, and
  a NaN with `weights` no longer throws
- GR backend: colors come out right after a session has drawn more than about 900 of them, where they
  used to come out wrong, for example after a few `zcolor` plots with different gradients (#5215)
- GR backend: titles, axis labels and tick labels get the room they need in plots that are not square,
  where they used to be cut off in wide or tall ones such as `size = (800, 300)` (#4064). The default
  plot is wide too, so it gets a little more room above and below its text
- A row of `series_annotations` takes `nothing` for a series without any, as in
  `permutedims([nothing, ["a", "b"]])`, where that series used to be labelled `nothing`
- `levels` takes a row with one per series, as in `levels = [3 6]`, where it used to fail with
  `the levels keyword argument must be an integer or AbstractVector`
- `grid` and `minorgrid` take a row with one per subplot, as in `xgrid = [true false]` or `grid = [:x :y]`,
  where a row of flags used to be read as line widths and left the grid on everywhere
- `grid = :yes` and `grid = :show` turn the grid on for every axis, and `showaxis = :show` shows every axis, where
  they turned them off, all but the y axis for `:yes`. A string given to `showaxis`, as `"x"`, is read as the symbol,
  where it set the guide of every axis
- `xshowaxis`, `yshowaxis` and `zshowaxis` take the symbols and strings `showaxis` takes, alone or in a row with one
  per subplot, as `xshowaxis = :hide`, where they made the plot fail with
  `TypeError: non-boolean (Symbol) used in boolean context`
- PythonPlot backend: the `contour_labels` of a filled contour are drawn in the foreground color, where they took the
  color of their band and could not be seen (#4888)
- PythonPlot backend: a hatched fill takes one legend entry, where it used to push the entries after it out of
  step with their labels
- GR backend: `legend_column` below `-1` falls back to one column with a warning, as `0` does
- GR backend: the legend keys and padding stop growing with the width of the plot area at a size set by the legend
  font, where wide plots got overlong keys (#3851)
- `xaxis = :red` and other axis colours no longer fail with ``UndefVarError: `handleColors!` not defined``
- GR backend: the tick labels of a colorbar with automatic ticks take `colorbar_tick_font_size` and the rest of the
  colorbar tick font, where they took the font of the axis ticks, so larger axis tick labels pushed them off the plot
  (#4413)
- GR backend: `colorbar_tick_font_rotation` rotates the tick labels of the colorbar, where it was ignored
- `arrow` takes a row with one per series: `arrow = [true false]` draws an arrow on the first series
  alone, where the row used to be skipped with a warning and both series got one
- A vector of vectors whose element type does not say so, such as `Any[y1, y2]`, goes through the
  type recipes of its elements, so `Date`s and Unitful values with `missing` plot as they do in `[y1, y2]` (#5035)
- `smooth` and the error bars take a row with one per series: `smooth = [true false]` no longer fails with
  a `TypeError`, and `yerror = [nothing 0.5]` draws error bars on the second series alone instead of failing
- The `smooth` line is fitted on the scales of the axes, so it is a power law on log axes and stays straight there,
  where it was a linear fit drawn as a chord (#2227). It no longer takes the markers of its series
- `xlimits_modifiers` and the other lettered forms take a row with one per subplot, as in
  `ylimits_modifiers = [:symmetric :none]`, where the whole row used to be rejected as invalid
- A recipe setting `link --> :x` no longer fails with `MethodError: no method matching iterate(::Symbol)`
  when its data goes through a type recipe, as `Date`s do (#5092)
- `yformatter` formats the y axis for `vline`, `vspan` and the histograms, where it used to
  be moved to the x axis (#5762). A formatter the data carries, as a `Date` vector does,
  still follows the data to whichever axis draws it
- A recipe keyword without a default is required, as it is for a function: `@recipe function f(r; ε_max)`
  now defines the recipe instead of failing with `FieldError: type Symbol has no field args`, and
  plotting it without `ε_max` throws `UndefKeywordError` (#5114)
- `plotattr` looks up a lettered axis attribute, so `plotattr("xlims")` and `plotattr("ylabel")`
  describe `lims` and `guide` instead of erroring
- `PlotsBase` no longer reaches into its extensions through `Base.get_extension` (#5191).
  An extension registers itself with `PlotsBase.register_extension` from its `__init__`,
  which the backend ones get from `@extension_static`, and `PlotsBase.extension(name)`
  reads it back
- `heatmap` accepts an `OffsetArray` again: the edge computation assumed 1-based indices (#4623)
- GR backend: a contour `levels` range no longer errors when its highest level is below the data
  maximum, and drawing no longer mutates the levels it was given (#4806)
- `push!` and `append!` on a plot: extending a series whose data is a range no longer silently drops
  the new points, an integer argument is no longer read as a series index, and `append!` accepts a
  collection per coordinate, as in `append!(pl, xs, ys)` (#4825)
- Log scale minor ticks are no longer duplicated, and no longer drawn on top of major ticks, when the
  major ticks are more than one decade apart (#5789)
- `hspan` and `vspan` with an infinite bound, as in `hspan([3, Inf])`, reach to the edge of the plot area, where nothing
  was drawn (#6636)
- `hline`, `vline`, `hspan`, `vspan` and their `!` forms accept a single position, so `hline(0.73)` no
  longer errors and `vline(100)` draws one line instead of a hundred empty series (#2129).
  This is handled in the pipeline, so it also covers `plot(0.73; seriestype = :vline)` and a recipe
  that sets `seriestype := :vline` and returns a lone number
- GR backend: `colorbar_ticks` no longer errors with `GR ≥ 0.73.25` (`GR.drawaxis` signature change)
- GR backend: `colorbar_formatter` is now applied (it was ignored unless `colorbar_ticks` was given explicitly)
- PGFPlotsX backend: the colorbar now shows custom tick labels, from either `colorbar_ticks` pairs or `colorbar_formatter`
- PythonPlot backend: colorbar tick labels honor `colorbar_tick_font_rotation`, colorbar tick marks point outward
  as with the other backends, and `colorbar_scale` now maps the colors, not just the tick labels
- Adding a series no longer finds the color limits of every series in its subplot again, which made plots of many
  large series slow: 100 heatmaps of 512×512 take 0.2 s, where they took 4.8 s (#4520)
- GR backend: a shape reaching far out of the plot area, as when zoomed in, is filled and outlined where it is, where it
  filled the whole plot area in png and its outline moved in svg (#5209)
- GR backend: a marker with a transparent fill (`markeralpha = 0`) keeps its stroke when `markerstrokealpha` is set, as in
  the other backends, instead of vanishing (#1469)
- Plotly backends: `dpi` scales a png, as with GR, where it was left out (#3199)
- StatsPlots: `marginalscatter(x, y; density = true)` draws the densities of `x` and `y` on the margins, where it drew
  that of the constant marker positions (#5397)
- A `@userplot` such as `areaplot!` can be added to a subplot, as in `areaplot!(plt[1], x, y)` (#4898)
- A type recipe gets its keywords for each argument of its type, as in `plot(x, x; mysize = 8)`, where only the first
  got them and the others the defaults (#4430)
- PGFPlotsX backend: arrow heads take their size from tikz, scaled by `headlength` and `headwidth`, where those were
  taken as points and gave heads too small to see (#4909)
- PGFPlotsX backend: `aspect_ratio` shrinks the axis of a 2d plot as with the other backends, where it was left out and
  only took effect through the limits, so not at all when they were given (#4766)
- PGFPlotsX backend: `yguide_font_valign` places the y guide along the axis, as in GR, where `yguide_font_halign` moved it (#3524)
- PGFPlotsX backend: `guide_position` moves a guide to the side it names, as `xguide_position = :top`, where the guide
  stayed by its tick labels
- PGFPlotsX backend: plotting empty vectors, as in `plot([], [])`, gives an empty plot instead of a `BoundsError` (#2795)
- Log axes put minor ticks and a minor grid between major ticks less than a decade apart, as when zoomed in to
  `xlims = (1, 1.2)`, where there were none (#4443)
- `mesh3d` without `connections` throws an error saying they are needed on all backends but plotly, the only one
  that finds the triangles itself (#4692)
- `ohlc` takes `Date` and `DateTime` x values, where it failed with an `InexactError` from the bar width (#4086)
- StatsPlots: a distribution far from its bound, as `LogNormal(0, 1e-3)`, is plotted around its quantiles and no
  longer as a flat line from the bound (#5404)
- StatsPlots: `boxplot` and `violin` drop `missing` and `NaN` values of each group, where they threw that quantiles are
  undefined (#5401)
- StatsPlots: `dotplot` no longer throws on values that are almost identical (#5306)
- StatsPlots: `ecdfplot` with `group` computes the ECDF of each group, where it drew the ECDF of all the data for
  every group (#5292)
- StatsPlots: `errorline` with date or time `x` values no longer fails when drawing, and keeps them as dates on the axis (#5290)
- A series asking for a subplot the plot does not have, as `marginalkde!` does on a plot with one subplot, gives a
  clear error where it gave a `BoundsError` (#5384)
- StatsPlots: `corrplot` and `cornerplot` take a vector of columns, as in `@df df corrplot([:x1, :x2])`, where it
  threw a `MethodError` (#5513)
- StatsPlots: stacked `groupedbar` with `Date` or other non-numeric `x` places the bars at the ticks, as with `bar_position = :dodge` (#5387, #5550)
- StatsPlots: `groupedbar` with categorical `x` applies `xformatter` to the tick labels (#5280)
- StatsPlots: `groupedbar` and `groupedhist` with `permute` apply `ylims` to the same axis as `bar` does (#5300)
- Error bars no longer repeat the `series_annotations` of their data points, so `yerror` with `series_annotations` labels each point once (#5448)
- GraphRecipes: `graphplot` draws self edges on graphs with one node, on every node of a circular layout, and in 3d,
  and draws `dim = 3` graphs with `curves = false` and nodes sharing a position, where they threw (#5335, #5241, #5354,
  #5247, #5238), and an edge label on a self edge is drawn once when `curves = false` (#5108)
- GraphRecipes: nodes with an empty name are drawn, `nothing` and `missing` names are left blank, `edgelabel`
  accepts any `AbstractDict` and is no longer changed, `method = :tree` and `:buchheim` draw `edgelabel`, and
  `TreePlot` plots a tree of one node (#5244, #5245, #5252, #5279, #5265, #5239)
- `Date` ticks given as `xticks` are labeled with the date alone, as `2021-01-10`, rather than `2021-01-10T00:00:00` (#4323)
- `xticks = 1`, and the same for the other axes and `colorbar_ticks`, draws one tick, the middle category on a
  categorical axis, where it threw an error on every backend. A count below one draws none
- `link = :all` (or `:x`, `:y`) no longer errors for plots that are themselves a plot nested in a plot (#2767)
- `fillrange` takes `Date` and `DateTime` values, so `bar` of dates filled down to a date no longer errors (#4397)
- `Shape(Any[], Any[])` makes an empty shape, where it ran into a `StackOverflowError` (#3578)
- StatsPlots: `groupedbar` with `group` and `series_annotations` gives each group its own annotations, where it threw
  (#5398)
- A subplot keeps `framestyle = :box` under `twinx` or `twiny`, where it became `:axes`, and the box no longer repeats
  the ticks of an axis on the side where the twin has its own. PythonPlot puts the labels of a mirrored axis in a box
  on its side, and PGFPlotsX keeps the ticks of a boxed twin off the other side too (#4951)
- StatsPlots: `density` of a distribution draws its pdf as `plot` does, where it drew a kernel density estimate of the pdf values (#5509, #4882)
- A `NaN` between dates or times in a data vector, which breaks the line into segments, no longer errors (#1465)
- GR backend: a grid of plots with a negative `margin` no longer draws over itself: tick labels of hidden axes took up
  room, and the outer subplots were pushed off the canvas (#2817)
- `ribbon` takes the distances below and above the line as a vector of two vectors, as it does as a tuple (#3162)
- `palette` (`color_palette`) takes the name of a color scheme as a `String`, as it does a `Symbol` (#4839)
- A keyword that starts with an axis letter and is no attribute, such as `xribbon`, is ignored with a warning, where it threw a `KeyError` (#2702)
- Plotly backend: a `ribbon` no longer draws markers on its bounds (#3537)
- GR backend: the axis labels of a 3d plot take `xguidefontrotation`, `yguidefontrotation` and `zguidefontrotation`, where
  they followed the rotation of the tick labels (#3900)
- GR backend: a marker takes the alpha of its color when `markeralpha` is not given, where it was drawn opaque (#3144)
- GR backend: contour lines take their `linealpha`, where they took `fillalpha` and stayed opaque (#2228)
- `hline` and `vline` give each line its own entry of a `color`, `linecolor`, `linewidth`, `linealpha` or `linestyle` vector, where the entries were picked per drawn point and mixed up the colors of the lines after the first (#3159)
- `steppre`, `stepmid` and `steppost` with markers draw them in the color of the line, where `mc = :match` gave them the next color of the palette (#3226)
- Plotly backend: a guide that is not a string, such as `ylabel = true`, is shown as its text, where the plot came out
  blank (#3569)
- Plotly backend: a mirrored axis, as from `twinx` or `ymirror = true`, is drawn on the other side, where it lay over
  the axis on the left or bottom, and a twin no longer covers the series of its subplot in a plot of several (#2956)
- Plotly backend: a polar plot stays in its own subplot, where it took over the whole figure
  and hid the others (#2963)
- Plotly backend: `minorticks` and `minorgrid` draw the minor ticks and grid lines (#4653)
- `plot(x, y)` with real `x` and complex `y` draws the real and imaginary parts of `y` against `x` in 3d again,
  where it errored (#1517)
- PythonPlot backend: `colorbar_ticks = false` or `:none` hides the colorbar tick marks and labels, as in GR and Plotly (#4659)
- PythonPlot backend: `surface` and `wireframe` leave out the cells outside `xlims`, `ylims` and `zlims`, which used to overflow the 3d axes box (#2475)
- PythonPlot backend: `contourf` with a categorical `cgrad` fills each band with one of its colors, as GR does, instead of interpolating between them (#4425)
- GR backend: `plot_title` is drawn again, where the title gap of #5756 placed it above the canvas
- UnicodePlots backend: histograms and bars are drawn in their series color, not in the default black outline that
  vanishes on dark terminals (#4509)
- UnicodePlots backend: every series of a polar plot is drawn in one frame, in its color and with its label in the
  legend, where only the last series was drawn, without its color, label or the title
- GR backend: the room kept for text grows with `thickness_scaling` as the text does, where it was scaled by it a
  second time and squeezed the plot into a corner (#4094)
- A plot saved as HTML states its encoding, so a browser no longer shows `±` as `Â±` in a large file (#4776)
- `xticks!`, `yticks!` and `zticks!` take ticks that are dates or other non-numeric values, as the `xticks` keyword does (#4829)
- GR backend: `ribbon` works with `projection = :polar`, where it threw a `MethodError` (#4041)
- GR draws an image at its position and the right way round on a flipped axis, where `xlims`, `ylims` or an
  offset array put it at the mirrored position, and `xflip` did not mirror it (#4903)
- GR leaves room between the lines of a legend of LaTeX labels, which overlapped (#4787)
- Axes whose limits are around `1e-16` get ticks, where `PlotUtils` warned `No strict ticks found` and only `0` was labeled (#3830)
- GR backend: `volume` draws the volume again, it left an empty box, and a volume of integers or one given with its
  x, y and z extents no longer overflows the stack (#4689)
- PythonPlot backend: `xrotation`, `yrotation` and `zrotation` rotate the tick labels, which stayed horizontal (#2992, #3185)
- GR backend: a LaTeX string in one of the standard fonts, such as `"times"`, is drawn sharp and at its size, where
  GR drew it as a small raster image (#5208), and a pdf shows the minus of their negative tick labels, where it had
  `?` (#3004, #4929)
- A function returning `missing` leaves a gap: `plot(f)` and `plot(f, a, b)` threw and `plot(x, f)` drew the missing
  values as categories (#1706)
- Plotly backend: annotations and `series_annotations` on a log axis are placed at their value, they landed far off (#2604)
- `heatmap(Symmetric(m))` and other series data that cannot be written to element by element, such as `Hermitian`, no longer throw (#5177)
- A recipe or `@series` block that ends by setting an attribute, as in `ribbon := ...`, returns no data, where the
  value it set was taken as the data of the series (#4426)
- GR backend: `contourf` and its colorbar take the values below the lowest of the given `levels` as those above the highest,
  with the lowest color, where they were left blank (#3106)
- GR backend: a polar plot is no longer mirrored when a plot with a flipped axis was drawn before it
- `xdiscrete_values` and the other `discrete_values` attributes no longer error with `UndefVarError: discrete_value!` (#5439)
- GR and Plotly backends: a ribbon or fillrange with `NaN` gaps is filled on each side of them, where the fill was
  joined across the gaps (#2923)
- Plotly backends: a scatter whose markers vary from point to point is one trace taking them per point, where it was a
  trace a point and slow to draw: 2500 points in 3d with a color each render in 1.8 s, where they took 6.8 s (#3778)
- Plotly and PlotlyJS: a `surface` whose `x`, `y` and `z` do not have matching dimensions throws an `ArgumentError`, where it
  silently drew nothing (#3498)
- GR draws `contour` and `contourf` with `projection = :polar` inside the polar axes, where it drew a
  cartesian square over them (#5760)
- A `twinx` or `twiny` overlay takes the aspect-extended limits of the axis it shares with its parent, as with `aspect_ratio = :equal` on the parent, where it kept its own and drew out of line (#4987)
- GR backend: the bars of a polar `histogram` (any `bar` or `shape` series in a polar plot) are drawn around the center instead of in cartesian coordinates, so `histogram(θ; projection = :polar)` no longer shows rectangles (#1952)
- GR backend: 3d axes, grids and back walls follow the camera azimuth, so the axes stay on the front edges for
  cameras such as `(-45, 50)` and `(135, 30)` (#4699)
- `plot3d(x, y, f)` with a function of two variables no longer errors, and `plot(x, y, f)` draws the contours as a matrix `z` does, where it drew a line (#4628)
- GR draws `surface`, `wireframe` and `mesh3d` series on a log x or y axis, where they were drawn as on a linear one
  (#4969)
- PythonPlot backend: the panes of a 3d plot take `background_color_inside`, and `framestyle = :box` draws their edges in the axis color (#1930)
- `quiver` keeps a label that is given, and `line_z` with one value per arrow colors the arrows, where it threw a
  `BoundsError` (#1589, #2925)
- `@df` accepts a column name written as `Symbol("a b")` (#5444), and a dotted operator such as `.|>` at the top
  of the expression (#5297)
- Subplots whose padding takes up the whole plot share what is left of it, where the last ones were pushed off the
  bottom or right edge (#4246)
- A log axis leaves values ≤ 0 out of its limits, which came out as `(0, NaN)`, so GR drew an empty axis and PythonPlot
  threw `Axis limits cannot be NaN or Inf`, also when the scale is set after the data (#5071)
- A `Shape` made from vectors with `missing` entries takes them as `NaN`, where it ended in a `StackOverflowError` (#4257)
- Plotly backend: contour lines take `linewidth` and `linestyle`, where they were drawn thin and solid
- PGFPlotsX backend: a `Shape` marker is sized by `markersize` like the other markers and drawn in 3d, where it was
  sized in axis units, so it hardly showed unless the axes spanned about 0 to 1, and two series could share a shape
- A histogram of no data, such as `histogram(Float64[])`, `histogram([NaN])` or the empty series of `histogram(2)`, is
  drawn empty, where it threw `ArgumentError: reducing over an empty collection` (#931)
- Plotly backend: the legend shows when any subplot has one, where the last subplot decided it for the whole plot
- The axis limits of a quiver that the backend draws itself (PGFPlotsX, Gaston) reach the tips of the arrows, which
  were cut off
- Gaston backend: each subplot has only its own settings, where gnuplot carried the annotations, grid, zero lines,
  guides and the flat view of a heatmap of a subplot over to the ones drawn after it
- Plotly backend: `legend = :outerright` puts the legend beside the plot, where it covered the right of it, and the
  outer legend positions use anchors plotly.js knows
- PythonPlot backend: a log axis shows values below `1e-16` apart, they were squashed into its linear part (#4206)
- `framestyle = :origin` draws an axis whose origin is outside the limits at the nearest edge: GR left it out and
  PythonPlot drew an empty image (#1848)
- GR backend: the outermost tick labels are no longer clipped by the edge of the plot when a tick sits at the end of an axis, as with `xlims = (0, 10)` and a large tick font (#3223)
- UnicodePlots backend: `showable(MIME("image/png"), plt)` is `false` unless FreeType and FileIO are loaded for png
  output, so VS Code shows the plot as text instead of failing (#4956)
- PythonPlot backend: a colorbar on the left, top or bottom goes past the tick labels, guide and title on its side,
  with its tick labels facing out, where it covered them
- PythonPlot backend: an outer legend goes past the title, tick labels and guide on its side, where `:outertop`,
  `:outerbottom` and `:outerleft` covered them
- PGFPlotsX backend: a heatmap or contour with `xflip = true` keeps its y axis on the left, where it moved to the right
- `annotations = (x, y, z, "text")` on a 3d plot is read as a 3d annotation, where the text was taken as a font family and the `z` as its label. The Plotly backend places the text of a 3d annotation in the scene, in data coordinates, where it was drawn on the 2d axes (#362)
- PGFPlotsX backend: a surface on a log z axis is colored by z, where pgfplots took the log of z against the
  color limits of z, so it came out in the lowest color
- GR draws a text with several scripts, such as `\mu_1 = 1, \mu_2 = 2`, where it printed `duplicate expression`
  and left the text out (#3936)
- GR draws `surface(X, Y, Z)` with matrices for `X` and `Y` as it does with vectors, and a curvilinear grid such as
  a sphere cell by cell, where it drew a garbled mesh (#4794)
- Plotly backend: the 3d subplots of a plot with several subplots keep their axis scales, limits, ticks and guides,
  where plotly.js ignored them, as it names the first scene `scene` and the axes of a scene `xaxis`, `yaxis`, `zaxis`
- GR backend: the tick labels of a 3d axis stay off it when x and y span different ranges, where they could sit on
  the axis line
- GR backend: the title goes above a `legend = :outertop`, where the legend covered it
- GR, PGFPlotsX and Plotly backends: a `wireframe` takes its `linecolor` and `linewidth`, where GR drew it black,
  PGFPlotsX in the default blue of pgfplots, and Plotly only widened the lines it highlights on hover
- GR backend: the tick labels of a log axis in 3d sit at their ticks, where they bunched up at one end, and a log z
  axis is no longer drawn linear when the plot before had z limits reaching 0
- GR backend: a `Shape` marker in 3d is drawn at its point, where it was left out or misplaced unless x and y
  spanned about -1 to 1
- PythonPlot backend: the x axis keeps its minor ticks when the y axis has some, where they were reset to matplotlib's
  automatic ones
- PGFPlotsX backend: `legend = :outerbottom` no longer overlaps the x tick labels and the x label (#4189)
- PGFPlotsX backend: data that is nearly constant, such as `[1000, 1000, 999.999]`, no longer fails to compile with
  `Dimension too large`, as the axis limits are widened to a span pgfplots can handle (#685)
- PGFPlotsX backend: the `:dash`, `:dashdot` and `:dashdotdot` line styles use longer dashes, which grow with the line
  width, so they tell apart from each other and from `:dot` in the lines and the legend (#4044)
- PGFPlotsX backend: arrows and quivers on a log axis are drawn as paths with arrow tips, where pgfplots' `quiver`
  failed to compile there, and a quiver has arrow heads as on the other backends
- `line_z`, `marker_z` and `fill_z` use the color gradient of `seriescolor` when `linecolor`, `markercolor` or
  `fillcolor` is a single color, where the default gradient was used (#4674)
- A `shape` given `z` is filled in 3d, as a mesh of the triangles of each polygon, where only its outline was drawn
  (#2845)
- `steppre` and `steppost` take categorical (string) values, where they threw a conversion error
- PGFPlotsX backend: a 3d path with an `arrow` draws, with its head in 3d, where the LaTeX run failed on a table without z
- GraphRecipes: the `:tree` and `:buchheim` layouts of a graph with a cycle draw, where an edge looping back against the
  tree threw a `DimensionMismatch`, depending on the random layout
- PythonPlot backend: a number as the `aspect_ratio` of a 3d plot makes a y unit that many times as long as an x unit,
  as in 2d, where it threw a `ValueError`
- PGFPlotsX and PythonPlot backends: a gradient as the fill or marker color of a series without `fill_z` or `marker_z`
  (`bar(x; fillcolor = :viridis)`) draws in its middle color, where it threw
- PGFPlotsX backend: an axis with `ticks = nothing` or `false` has no ticks and grid lines, where pgfplots drew its own, and
  one with no ticks, guide or title fills its size, so the small axes of `marginalhist`, `marginalkde`, `marginalscatter`
  and `cornerplot` compile, where pgfplots refused to leave room for labels in them
- UnicodePlots backend: a contour with a vector of `levels` (as `marginalkde` has) draws as many levels, evenly spread, with a
  warning, where it threw a `TypeError`
- PGFPlotsX backend: a series annotation at a point that is not drawn (a `NaN`, or the gaps of `hline`) is left out,
  where its node failed the LaTeX run
- UnicodePlots backend: a contour, heatmap, surface or wireframe of a single color draws, where it threw a `MethodError`
- UnicodePlots backend: a `Shape` marker, which UnicodePlots cannot draw, falls back to a circle, where it threw a
  `TypeError`
- PGFPlotsX and Plotly backends: a legend placed by its angle (`legend = 45` or `(0, :outer)`) is drawn, where it threw an
  `UndefVarError`, and on PGFPlotsX it is anchored on the side it points to
- Plotly backend: a ribbon or fillrange pair on a line with gaps (`NaN` or `missing`) fills each part of the line,
  where it threw a `BoundsError`
- PGFPlotsX backend: a contour, heatmap or surface of a single color draws, where it threw a `MethodError`, and contour
  lines of a single color take it, where they took the colormap of the axis
- Plotly backend: a bar, histogram or shape with `marker_z`, `line_z` or `fill_z` draws again, it threw a `KeyError`
  for `:colorbar`
- PythonPlot backend: a 3d axis leaves its guide where matplotlib puts it, where `guide_position = :right` (or `:left`)
  threw a `ValueError`
- A log axis with no data to show takes the limits 1 to 10, where it got `(0, NaN)`, which PythonPlot refused
- `line_z`, `linecolor`, `linewidth`, `linealpha` and `linestyle` with one value per point follow the points of `sticks`,
  `steppre`, `stepmid` and `steppost`, and `line_z` the lines of `hline` and `vline`, where they threw a `BoundsError`
- UnicodePlots backend: `scatter3d` draws its points as pixels, the only 3d markers UnicodePlots has, where it threw
  `unsupported scatter with 3D data`
- UnicodePlots backend: annotations and series annotations of a 3d plot are placed at their points, where an annotation
  threw an error and series annotations were placed by their `x` and `y` on the canvas, mostly off it
- Plotly backend: `arrow` and `quiver` draw their arrow heads (#4593)
- PythonPlot backend: a `:best` legend goes where matplotlib's `loc = "best"` puts it, away from the data, where it was
  always in the top right corner (#4725)
- PGFPlotsX backend: `colorbar = :top` puts the bar above the title, which it covered
- StatsPlots: `density`, `cdensity`, `ecdfplot` and `ea_histogram` put the unit or formatter of their samples on the x
  axis, as `histogram` does, where a Unitful unit or a date formatter went to the y axis (#5637)
- GR backend: the stroke of a `Shape` marker is scaled once by `thickness_scaling`, where it was scaled twice
- GR backend: `markerstrokewidth` no longer scales with the plot size, so a marker stroke is as wide as a line of the same
  width, where it was thinner at the default size and thicker in larger plots (#5765)
- GR backend: `aspect_ratio` in 3D sizes the axes box by the axis spans, for equal units as in PythonPlot and Plotly,
  where the box was always a cube (#5044)
- Reversed limits, as in `xlims = (10, 1)`, flip the axis like `xflip = true`, where they gave an empty axis (#3160, #4836)

## Breaking changes
- The default colors changed with PlotUtils.jl 2.0, to the palette `:seaborn_colorblind` and the gradient `:haline`. The
  old ones are the palette `:plots_v1` and the gradient `:inferno`,
  `theme(:default; palette = :plots_v1, colorgradient = :inferno)` sets both
- `RGB`, `RGBA`, `colorant"..."`, `cgrad`, `palette` and `plot_color` are the only color names exported, where `using Plots`
  brought in all of Colors.jl and PlotUtils.jl, such as `red`, `hue`, `Gray` or `hex`. Get these back with
  `using Plots.Colors`, or write `Plots.Colors.red`. Names of PlotUtils.jl, such as `cvec`, are `PlotsBase.cvec` (#3626)
- `KW`, `coords`, `backend_object`, `test_examples`, `AbstractBackend`, `AbstractLayout` and `GR` are not exported
  any more, write `Plots.KW` and so on. Neither are `plotarea`, `plots_heatmap`, `RecipeData`, `Surface`, `Formatted`,
  `Segments`, `rotate`, `translate`, `center` and the deprecated `set_theme`, which stay in `PlotsBase`.
  `BezierCurve` is `PlotsBase.BezierCurves.BezierCurve` and `wrap` is now `protect` (#3626)
- `png`, `gif`, `mov`, `mp4`, `webm`, `frame`, `Animation` and `@gif` are not exported any more: save plots with
  `savefig` and animations with `animate`, or write `Plots.gif`, `Plots.@gif` and so on. `Plots` now defines these, and
  `Plots.pdf`, `Plots.svg` and the other file formats (#3626)
- A vector of shapes is one series again, the shapes apart by `NaN`, with one color and one legend entry, where each
  shape was a series of its own with the next color of the palette, which was three times slower. A vector of an
  attribute, row or column, gives each shape its value; a row of shapes still gives a series per shape (#3384)
- `x`, `y` and `z` given as vectors have to be of the same length, as their values pair up point by point, but for
  bars, whose `x` can be their edges, one longer: other lengths throw an `ArgumentError`, where GR drew a scatter with
  the shorter one cycled, PythonPlot drew both, and the other backends threw a `BoundsError` when drawing (#2980).
  The series types of recipes are left to read their data their own way, as `boxplot` and `violin` take one category
  for many values
- `marker_z` takes one value per point: a vector of another length throws an `ArgumentError`, where a longer one was
  cut and a shorter one threw a `BoundsError` when drawing (#4077). A series with `markershape = :none` takes any
- StatsPlots: `density(x, y)` of two real vectors draws the contours of their 2D kernel density, where `x` was ignored
  and it drew the density of `y` (#5501). `plot(x, y; seriestype = :density)` still draws the density of `y`
- `gif` throws an `ArgumentError` for a file name that does not end in `.gif`, pointing to `animate`, where
  `gif(anim, "x.mp4")` gave an mp4 many players could not show, and `"x.png"` failed in ffmpeg (#3764, #3982)
- `margin` is the whole border of a subplot, so `margin = 0mm` leaves none, where GR added 2mm and Plotly 20px
  above and below of their own (#3942). The default is 3mm, which is what GR drew, so plots without a margin
  look the same there, and the backends agree on what a margin is
- `boxplot`, `violin` and `density` are defined by StatsPlots, next to their recipes, so they need
  `using StatsPlots` (#2001). PlotsBase no longer warns that they moved, and `:density` is no longer one
  of its own series types, so `line = :density` does not pick it
- Every font attribute is now spelled `<name>_font_<property>`, so `titlefontsize` is
  `title_font_size`, `xtickfontcolor` is `xtick_font_color`, `guidefontfamily` is
  `guide_font_family`, `plot_titlefontsize` is `plot_title_font_size`, `fontfamily` is
  `font_family` and `legend_font_pointsize` is `legend_font_size`. Annotations gain the
  missing `font` segment, so `annotationhalign` is `annotation_font_halign`, and pick up
  `annotation_font` as a magic attribute. The previous names remain aliases on the input
  side, reading one back throws as it already did for the legend and colorbar fonts.
  The underscored magic names `title_font`, `plot_title_font`, `tick_font` and `guide_font`
  were silently ignored before and now work
- `lims` takes limits only: `:auto`, or a two-element tuple or vector. `xlims = :round` and
  `xlims = :symmetric` are now `xlimits_modifiers = (round = true,)` and `(symmetric = true, widen = true)`,
  which also compose with `:widen` (#3556)
- The `widen` axis attribute is replaced by `limits_modifiers`, which composes. It takes a named tuple
  of modifiers applied left to right, as in `xlimits_modifiers = (symmetric = true, widen = 1.2)`;
  `:widen`, `:round` and `:symmetric` are available, a bare name switches one on, and `:none` applies
  nothing. The default `:auto` behaves as `widen = :auto` did (#3556)
- `minorticks` now counts minor ticks, not minor intervals, matching its name and its documentation.
  `minorticks = n` draws `n` ticks between two major ticks, where it used to draw `n - 1`.
  Passing `n - 1` where you passed `n` restores the old spacing.
  The `dao` and `ggplot2` themes were adjusted so they still look the same (#4532)
- Reading a colorbar font attribute back by its old name now throws, as it already does for the legend fonts:
  use `sp[:colorbar_title_font_size]` rather than `sp[:colorbar_titlefontsize]`.
  The old names remain aliases on the input side, so passing them to `plot` keeps working.
- StatsPlots: `boxplot`, `density`, `cdensity` and `dendrogram` lie on their side with `permute = (:x, :y)`, as any
  series does, where they read `orientation`, which v2 removed
- The automatic minor steps (`minorticks = :auto` or `true`) are 1 or 5 times a power of 10, so a major step of 1 or 10
  is cut in two and one of 2 in four, where it was always cut in 5 and the minor ticks fell on multiples of 0.2, 0.4
  and 2. Pass `minorticks = 4` for the old spacing (#5874)
- StatsPlots: `groupedhist` with `group` normalizes each group on its own, as `histogram` does, so with `normalize = true`
  each group has area 1, where the bars of all groups together summed to 1 whatever the bin width. `normalize = :pdf`,
  `:probability` and `:density` work with `group` too, they threw a `TypeError` (#5190)
- `legend = :horizontal` throws, as any unknown legend position does, where it put the legend at an angle of -1°.
  `legend_column = -1` puts the entries in one row
- `legend_column` takes a number: a symbol throws an `ArgumentError`, where `:horizontal` gave one row on PGFPlotsX
  and GR and PythonPlot threw a `MethodError`
- A series with `colorbar_entry = false` is colored by the range of its own values, whatever the `clims` of the
  subplot, so it keeps colors of its own next to the series of the colorbar, where it was squeezed into those `clims`
  (#1669, #2301). `clims` no longer reach such a series. PGFPlotsX has one color range per axis
- The axis keywords given to `xaxis!`, `xgrid!` and their `y` and `z` versions set that axis only, so
  `xaxis!(formatter = f)` sets `xformatter`, where it set the formatter of every axis (#2768)
- The series of a `twinx` or `twiny` subplot carry on the color cycle of the subplot they twin, in its palette, as do
  `:auto` line styles and markers, where they started over at the first color of the default palette (#2417)
- StatsPlots: `violin`, `boxplot` and `dotplot` given only `y` number their positions from 1 in each call, as matplotlib
  does, so a `dotplot!` or `boxplot!` of the same data sits on the `violin`. A second `violin!` of `y` alone now
  overlaps the first one, where it went to the next position (#4958)

---

## v2

- deprecated backends `pgfplots` and `pyplot` removed
- deprecated keyword `orientation` removed
- backends are extensions now so the backend code must be explicitly loaded using `import` with the backend package, e.g.
    ```julia
    using Plots
    import PythonPlot # loads backend code, `using Plots` already loads GR

    ```
- The default `label` is now `:none`, use `:auto` to restore the previous behaviour
- UnitfulExt changes:
  - The `P_str` macro is no longer provided as API. The intended goal was simply to not put
  units on axis labels which were "protected strings". To achieve this now, pass `unitformat=:nounit`.
  - The axis option `unitformat=:none`, `unitformat=nothing`, and `unitformat=false` previously
    printed the axis guide as `string(label, " ", unit)`. That behavior is now moved to `unitformat=:space`,
    and `:none`, `nothing`, and `false` print the axis guide without units.


---

#### notes on release changes, ongoing development, and future planned work

## NOTE: this file is deprecated, see the [TagBot](https://github.com/marketplace/actions/julia-tagbot) auto-generated changelogs instead

## 0.28.3
- support generalized array interface
- save to pdf, svg and eps in plotlyjs
- fix for clims in line_z
- optimize heatmap logic in gr

## 0.26.3
- fix `vline` with dates
- fix PyPlot logscale bug
- avoid annotation clipping for PyPlot
- allow plotting of Any vectors and 3D plotting again in convertToAnyVector
- specify legend title font in GR and PyPlot
- delete `pushtomaster.sh`
- use `=== nothing`

## 0.26.2
- improve empty animation build error
- fix GR axis flip for heatmaps and images
- fix ribbons specified as tuples
- add Char recipe
- fix Plotly plots with single-element series
- rewrite PlotlyJS backend

## 0.26.1
- handle `Char`s as input data
- fix html saving for Plotly
- expand ~ in paths on UNIX systems
- convertToAnyVector clean-up
- fix color_palette grouping issue

## 0.26.0
- use FFMPEG.jl
- add missing method for convertToAnyVector

## 0.25.3
- add areaplot
- allow missing in z_color arguments
- more general tuple recipe
- stephist logscale improvements

## 0.25.2
- improvements to handle `missing`s
- pyplot: allow setting the color gradient for z values
- document :colorbar_entry
- limit number of automatic bins
- fix ENV['PLOTS_DEFAULT_BACKEND']
- don't let aspect_ratio impact subplot size
- implement arrowstyle for GR
- fix bug in plotly_convert_to_datetime
- improve missing support
- gr: polar heatmaps
- make sure show returns nothing

## 0.25.1
- fix gr_display

## 0.25.0
- Replace StaticArrays with GeometryTypes
- Contour fixes for GR

## 0.24.0
- Update to the new PyCall and PyPlot API
- fix drawing of ticks
- fix y label position with GR

## 0.23.2
- pyplot fixes
- Add option :tex_output_standalone to set the 'include_preamble' argument in the PGFPlots backend.
- fix ticks
- support plotly json mime
- fix image axis limits
- default to radius 0 at center for polar plots

## 0.23.1
- slightly faster load time
- fixed errant MethodError
- fix bar plots with unicodeplots
- better colorbars for contour
- add volume seriestype for GR
- fix passing a tuple to custom ticks
- add vline to pgfplots
- add tex output for pyplot
- better 3d axis labels for GR

## 0.23.0
- compatible with StatPlots -> StatsPlots name shift
- fix histograms for vectors with NaN and Inf
- change gif behaviour (remove cache-busting)
- improved docstrings for shorthands functions
- fix font rotation for pyplot
- fix greyscale images for pyplot
- clamp greyscale images with values outside 0,1
- support keyword argument for font options
- allow vector of markers for pyplot scatter

## 0.22.5
- improve behaviour of plotlyjs backend

## 0.22.4
- Add support for discrete contourf plots with GR

## 0.22.3
- Fix the `showtheme` function

## 0.22.2
- Allow annotations to accept a Tuple instead of the result of a text call (making it possible to specify font characteristics in recipes). E.g. `annotations = (2, 4, ("test", :right, 8, :red))` is the same as `annotations = (2, 4, text("test", :right, 8, :red))`

## 0.22.1
- push PlotsDisplay just after REPLDisplay

## 0.22.0
- deprecate GLVisualize
- allow 1-row and 1-column heatmaps
- add portfoliodecomposition recipe from PlotRecipes
- solve Shape bug
- simplify PyPlot backend installation
- fix wireframe bug in PyPlot
- fix color bug in PyPlot
- minor bug fixes in gr and pyplot

## 0.21.0
- Compatibility with StaticArrays 0.9.0
- Up GR min version to 0.35
- fix :mirror

## 0.20.6
- fixes for PlotDocs.jl
- fix gr axis color argument
- Shapes for inspectdr
- don't load plotly js file by default

## 0.20.5
- fix precompilation issue when depending on Plots

## 0.20.4
- honour `html_output_format` in Juno

## 0.20.3
- implement guide position in gr, pyplot and pgfplots
- inspectdr fixes
- default appveyor
- rudimentary `missing`s support
- deprecation fixes for PGFPlots

## 0.20.0
Many updates, min julia 1.0
- change display type to use PlotsDisplay (fixes Juno integration)
- change all internal uses of `d` to `plotattributes` (no user change)
- change spy implementation to use `scatter` not `heatmap`
- sort x axes when passing a vector of strings as x
- improve performance of marker_z
- update CI to 1.0
- minor depwarn ifixes
- only draw one colorbar with GR
- add colorbar_title to GR and pgfplots
- fix savefig with latexstrings for PyPlot
- fix NamedTuple integration
- don't export `P2` and `P3`
- make it possible to use 2-argument function as argument to marker_z
- make `plotattr` work again

## 0.19.3
- fix some julia 0.7 deprecations
- fix 32-bit OS functionality

## 0.19.2
- several small fixes for 1.0 compatibility

## 0.19.1
- don't broadcast plot_color

## 0.19.0
- Refactor conditional loading to use Requires
- Many fixes for 1.0 compatibility

## 0.18.0
- update minor version to 0.7

## 0.17.4
- fix thickness_scaling for pyplot

## 0.17.3
- Log-scale heatmap edge computation
- Fix size and dpi for GR and PyPlot
- Fix fillrange with line segments on PyPlot and Plotly
- fix flip for heatmap and image on GR
- New attributes for PGFPlots
- Widen axes for most series types and log scales
- Plotly: fix log scale with no ticks
- Fix axis flip on Plotly
- Fix hover and zcolor interaction in Plotly
- WebIO integration for PlotlyJS backend

## 0.17.2
- fix single subplot in plotly
- implement `(xyz)lims = :round`
- PyPlot: fix bg_legend = invisible()
- set fallback tick specification for axes with discrete values
- restructure of show methods

## 0.17.1
- Fix contour for PGFPlots
- 32Bit fix: Int64 -> Int
- Make series of shapes and segments toggle together in Plotly(JS)
- Fix marker arguments
- Fix processing order of series recipes
- Fix Plotly(JS) ribbon
- Contour plots with x,y in grid form on PyPlot

## 0.17.0
- Add GR dependency to make it the default backend
- Improve histogram2d bin estimation
- Allow vector arguments for certain series attributes and support line_z and fill_z on GR, PyPlot, Plotly(JS) and PGFPlots
- Automatic scientific notation for tick labels
- Allow to set the theme in PLOTS_DEFAULTS
- Implement plots_heatmap seriestype providing a Plots recipe for heatmaps

## 0.16.0
- fix 3D plotting in PyPlot
- Infinite objects

## 0.15.1

- fix scientific notation for labels in GR
- fix labels with logscale
- fix image cropping with GR
- fix grouping of annotations
- fix annotations in Plotly
- allow saving notebook with plots as pdf from IJulia
- fix fillrange and ribbon for step recipes
- implement native ticks that respond to zoom
- fix bar plot with one bar
- contour labels and colorbar fixes
- interactive linked axis for PyPlot
- add `NamedTuple` syntax to group with named legend
- use bar recipe in Plotly
- implement categorical ticks

## 0.15.0

- improve resolution of png output of GR with savefig()
- add check for ticks=nothing
- allow transparency in heatmaps
- fix line_z for GR
- fix legendcolor for pyplot
- fix pyplot ignoring alpha values of images
- don't let `abline!` change subplot limits
- update showtheme recipe

## 0.14.2

- fix plotly bar lines bug
- allow passing multiple series to `ribbon`
- add a new example for `line_z`

## 0.14.1

- Add linestyle argument to the legend
- Plotly: bar_width and stroke_width support for bar plots
- abline! does not change axis limits
- Fix default log scale ticks in GR backend
- Use the :fontsize keys so the scalefontsizes command works
- Prepare support for new PlotTheme type in PlotThemes

## 0.14.0

- remove use of imagemagick; saving gifs now requires ffmpeg
- improvements to ffmpeg gif quality and speed
- overhaul of fonts, allows setting fonts in recipes and with magic arguments
- added `camera` attribute to control camera position for 3d plots
- added `showaxis` attribute to control which axes to display
- improvements of polar plots axes, and better backend consistency
- changed the 'spy' recipe back to using heatmap
- added `scatterpath` seriestype
- allow plotlyjs to save svg
- add `reset_defaults()` function to reset plot defaults
- update syntax to 0.6
- make `fill = true` fill to 0 rather than to 1
- use new `@df` syntax in StatsPlots examples
- allow changing the color of legend box
- implement `title_location` for gr
- add `hline` marker to pgfplots - fixes errorbars
- pyplot legends now show marker types
- pyplot colorbars take font style from y axis
- pyplot tickmarks color the same as axis color
- allow setting linewidth for contour in gr
- allow legend to be outside plot area for pgfplots
- expand axis extrema for heatmap
- extendg grid lines to axis limits
- fix `line_z` for pyplot and gr
- fixed colorbar problem for flipped axes with gr
- fix marker_z for 3d plots in gr
- fix `weights` functionality for histograms
- fix gr annotations with colorbar
- fix aspect ratio in gr
- fix "hidden window" problem after savefig in gr
- fix pgfplots logscale ticks error
- fix pgfplots legends symbols
- fix axis linking for plotlyjs
- fix plotting of grayscale images

## 0.13.1

- fix a bug when passing a vector of functions with no bounds (e.g. `plot([sin, cos])`)
- export `pct` and `px` from Plots.PlotMeasures

## 0.13.0

- support `plotattributes` rather than `d` in recipes
- no longer export `w`, `h` and names from Measures.jl; use `using Plots.PlotMeasures` to get these names back
- `bar_width` now depends on the minimum distance between bars, not the mean
- better automatic x axis limits for plotting Functions
- `tick_direction` attribute now allows ticks to be on the inside of the plot border
- removed a bug where `p1 = plot(randn(10)); plot(p1, p2)` made `display(p1)` impossible
- allow `plot([])` to generate an empty plot
- add `origin` framestyle
- ensure finite bin number on histograms with only one unique value
- better automatic histogram bins for 2d histograms
- more informative error message on passing unsupported seriestype in a recipe
- allow grouping in user recipes
- GR now has `line_z` and `fill_z` attributes for determining the color of shapes and lines
- change GR default view angle for 3D plots to match that of PyPlot
- fix `clims` on GR
- fix `marker_z` for plotly backend
- implement `framestyle` for plotly
- fix logscale bug error for values < 1e-16 on pyplot
- fix an issue on pyplot where >1 colorbar would be shown if there was >1 series
- fix `writemime` for eps

## 0.12.4

- added a new `framestyle` argument with choices: :box, :semi, :axes, :grid and :none
- changed the default bar width to 0.8
- added working ribbon to plotly backend
- ensure that automatic ticks always generate 4 to 8 ticks
- group now groups keyword arguments of the same length as the input
- allow passing DateTime objects as ticks
- allow specifying the number of ticks as an integre
- fix bug on errorbars in gr
- fixed some but not all world age issues
- better margin with room for text
- added a `match` option for linecolor
- better error message un unsupported series types
- add a 'stride' keyword for the pyplot backend

## 0.12.3

- new grid line style defaults
- `grid` is now an axis attribute and a magic argument: it is now possible to modify the grid line style, alpha and line width
- Enforce plot order in user recipes
- import `plot!` from RecipesBase
- GR no longer automatically handles _ and ^ in texts
- fix GR colorbar for scatter plots

#### 0.12.2

- fix an issue with Juno/PlotlyJS compatibility on new installations
- fix markers not showing up in seriesrecipes using :scatter
- don't use pywrap in the pyplot backend
- improve the bottom margin for the gr backend

#### 0.12.1

- fix deprecation warnings
- switch from FixedSizeArrays to StaticArrays.FixedSizeArrays
- drop FactCheck in tests
- remove julia 0.5 compliant uses of transpose operator
- fix GR heatmap bugs
- fix GR guide padding
- improve legend markers in GR
- add surface alpha for Plotly(JS)
- add fillrange to Plotly(JS)
- allow usage of Matplotlib 1.5 with PyPlot
- fix GLVisualize for julia 0.6
- conform to changes in InspectDR

#### 0.12.0

- 0.6 only

#### 0.11.3

- add HDF5 backend
- GR replaces PyPlot as first-choice backend
- support for legend position in GR
- smaller markers in GR
- better viewport size in GR
- fix glvisualize support
- remove bug with three-argument method of `text`
- `legendtitle` attribute added
- add test for `spy`

#### 0.11.0

- julia 0.6 compatibility
- matplotlib 2.0 compatibility
- add inspectdr backend
- improved histogram functionality:
- added a `:stephist` and `:scatterhist` series type as well as ``:barhist` (the default)
- support for log scale axes with histograms
- support for plotting `StatsBase.Histogram`
- allowing bins to be specified as `:sturges`, `:rice`, `:scott` or :fd
- allow `normalization` to be specified as :density (for unequal bins) or :pdf (sum to 1)
- add a `plotattr` function to access documentation for Plots attribute
- add `fill_z` attribute for pyplot
- add colorbar_title to plotlyjs
- enable standalone window for plotlyjs
- improved support for pgfplots, ticks rotation, clims, series_annotations
- restore colorbars for GR
- better axis labels for heatmap in GR
- better marker sizes in GR
- fix color representation in GR
- update GR legend
- fix image bug on GR
- fix glvisualize dependencies
- set dotted grid lines for pyplot
- several improvements to inspectdr
- improved tick positions for TimeType x axes
- support for improved color gradient capability in PlotUtils
- add a showlibrary recipe to display color libraries
- add a showgradient recipe to display color gradients
- add `vectorfield` as an alias for `quiver`
- use `PlotUtils.adaptedgrid` for functions


#### 0.9.5

- added dependency on PlotThemes
- set_theme --> theme
- remove Compat from REQUIRE
- warning for DataFrames without StatsPlots
- closeall exported and implemented for gr/pyplot
- fix DateTime recipe
- reset theme with theme(:none)
- fix link_axes! for nested subplots
- fix plotly lims for log scale

#### 0.9.4

- optimizations surrounding Subplot.series_list
- better Atom support, support plotlyjs
- gr:
    - gks_wstype defaults and gr_set_output
    - heatmap uses GR.drawimage
- histogram2d puts NaN for zeros
- improved support of NaN in heatmaps
- rebuilt spy recipes to output scatters with marker_z set
- deprecate png support in plotly... point to plotlyjs
- fixes:
    - axis widen with lims set
    - reset_extrema, setxyz
    - bar plot widen
    - better tick padding
    - consistent tick rotation
    - consistent aspect_ratio
    - pyplot dpi
    - plotly horizontal bars
    - handle series attributes when combining subplots
    - gr images transposed
    - converted Date/DateTime to new type recipe approach for arrays
- issues closed include: #505 #513 #479 #523 #526 #529

#### 0.9.3

- support pdf and eps in plotlyjs backend
- allow curly after grid: `@layout [a b; grid(4,4){0.8h}]`
- add_backend redesign

#### 0.9.2

- glvisualize backend (@SimonDanisch)
    - too much to list! ready for alpha testing
- Volume and volume seriestype
- Atom: support for PlotPane and proper gui display
- gr:
    - clims
    - aspect ratio
- pgfplots:
    - fixes for ticks, axes, and more
- pyplot:
    - font families
    - colorbar guide
    - pixel marker
- unicodeplots
    - basic support for shapes
- improved add_backend
- refactor of is_supported methods
- element-wise type recipes (see https://github.com/tbreloff/Plots.jl/issues/460#issuecomment-248428908)
- several other fixes/improvements

#### 0.9.1

- Pkg.dir --> dirname (@tkelman)
- `axis = nothing` magic
- fixes:
    - clim for line_z
    - sticks default range for log scale
    - rotate method
    - pyplot heatmap
    - spurious scale warnings
    - gr image/alpha
    - plotly.js path
    - orientation extrema
    - bar, reset orientation
- switch transpose_z to use permutedims
- skinny x/+ markers
- ticks in pgfplots
- eps in savefig (@anriseth)
- add_backend convenience
- type recipes for Date/DateTime (@maximsch2)
- mirror attribute and twinx convenience
- Axis.sp --> Axis.sps
- recipe postprocessing for allowing aliases and magic args in recipe bodies



#### 0.9.0

- fixes to cycle
- add back single function recipe: `plot!(cos)`
- new axis formatter attribute... accepts functions to convert numbers to strings
- fix for inset plots
- GR:
	- fillrange fix
	- annotations fix
	- force double buffering in display

---

## 0.8

#### 0.8.2 (backported bug fixes for julia 0.4)

- plotly ticks fix
- unicodeplots size fix
- remove mkdir call in tests

#### 0.8.1

- manual drawing of axes/ticks/labels
- get_ticks uses optimize_ticks and Showoff
- changed PLOTS_DEFAULTS to be a global variable, not ENV key
- parameterized Segments for pushing tuples
- fix to axis extrema for Bool/nothing
- GR:
	- manually draw 2D axes... fixes several issues and missing features
	- fontsize fix
- PGFPlots: pass axis style

#### 0.8.0

- added dependency on PlotUtils
- BREAKING: removed DataFrames support (now in StatsPlots.jl)
- BREAKING: removed boxplot/violin/density recipes (now in StatsPlots.jl)
- GR:
    - inline iterm2 support
    - trisurface support
    - heatmap fix
- PyPlot:
    - ijulia display fix
- GLVisualize:
    - first try with shapes
- iter_segments improvements
- bar_width support
- horizontal bars
- improve tick display
- better shape handling in pyplot, plotly
- improved padding calcs
- internal reorg of _plots method, add pipeline.jl

---

## 0.7

#### 0.7.5

- GR: LaTeX support
- Changed docs url to juliaplots.github.io
- added `contourf` seriestype
- allow `plt[1]` to return first Subplot
- allow `sp[1]` to return the first Series of the Subplot
- `series[k]` now passes through to `series.d[k]`
- allow calling `plot!(sp, ...)` to update a target Subplot
- PyPlot: zorder fix
- new DataFrames logic/recipe: more flexible/robust and allow Symbols for:
	- `(:fillrange, :line_z, :marker_z, :markersize, :ribbon, :weights, :xerror, :yerror)`
- new `display_type` and `extra_kwargs` plot attributes
- surface fix

#### 0.7.4

- added snooped precompiles, but left commented out
- GR fixes: markersize, shapes, legends
- fixes to recipes
- turned on Appveyor

#### 0.7.3

- rebuild violin and boxplot recipes
- "plot recipes"
- `cgrad` method for easy color gradient creation
- improvements to inset subplots
- Segments and iter_segments for NaN-separated vectors
- `bar` recipe now creates a `shape` series
- writemime fix for Interact.jl
- `link = :square` option
- !!! set `shape` attributes with line/fill, NOT marker/markerstroke !!!
- basic DPI support
- moved chorddiagram to PlotRecipes
- GR:
	- use temp files for img output
	- basic support for marker strokes and other marker fixes
- PyPlot:
	- Switch to recipes for bar, histogram, histogram2d
- GLVisualize
	- subplots
	- path/scatter and path3d/scatter3d
	- initial drawing of axes
- many smaller fixes and improvements

#### 0.7.2

- line_z arg for multicolored line segments
- pyplot
	- line_z (2d and 3d)
	- pushed all fig updates into display pipeline
	- remove native sticks/hline/vline in favor of recipes
- unicodeplots cleanup, ijulia fixes, ascii canvas
- `curves` series type
- `iter_segments` iterator
- moved arcdiagram out and into PlotRecipes (thanks @diegozea)
- several other fixes/checks

#### 0.7.1

- inset (floating) subplots
- change: when setting subplot/axis args from user recipes, they should apply only to their own subplot
- trim for violin/boxplot
- scatter3d recipe
- removed plotly.js in favor of build.jl download
- improvements/fixes to pgfplots backend
- improvements/fixes to plotly/plotlyjs backends
	- titles are annotations and properly placed with title_position
	- hover attribute
	- shapes (almost)
	- scattergl
- minimum perimeter logic in layout calc... fixed misaligned subplots
- new clims attribute
- more options for test_examples
- GR refactor
	- added transparency
	- moved axis/grid logic out of series loop
	- generalized 3d and polar projections
- renamed get_mod to Base.cycle
- pyplot log scale fixes
- PLOTS_DEFAULTS environment var processing
- rename :ellipse to :circle, :ellipse is now an alias
- supported args/types cleanup
- seriestype dependency methods and `@deps` macro
- bbox `h_anchor`/`v_anchor`
- new axis arg: `:link` is a list of subplots to link axes with
- cleanup/simplification of glvisualize backend


#### 0.7.0

- Check out [the summary](http://juliaplots.github.io/plots_v0.7/)
- Revamped and simplified internals
- [Recipes, recipes, recipes](https://github.com/JuliaPlots/RecipesBase.jl/issues/6)
- [Layouts and Subplots](https://github.com/tbreloff/Plots.jl/issues/60)
- DataFrames is loaded automatically when installed
- Overhaul to GroupBy mechanic (now offloads to a recipe)
- Replaced much of the argument processing with recipes
- Added series recipes, and began to strip down un-needed backend code.  Some recipes:
	- line, step, sticks, bar, histogram, histogram2d, boxplot, violin, quiver, errorbars, density, ohlc
- Added `@shorthands` and `@userplot` macros for recipe convenience
- Better handling of errorbars and ribbons
- New Axis type
	- Tracks extrema and discrete values
	- New `link_axes` functionality
- `linetype` has been renamed `seriestype` (the alias is reversed)
- Many fixes and huge cleanup in GR
- Brand new subplot layout mechanics:
	- `@layout` macro
	- AbstractLayout, Subplot, GridLayout, and everything related
	- Added dependency on Measures.jl
	- Computations of axis/guide sizes and precise positioning
- Refactored and compartmentalized default dictionaries for attributes
- Deprecated Gadfly and Immerse backends
- Added `series_annotations` attribute (previously that functionality was merged with `annotations`, which are not series-specific)
- Removed `axis` attribute... currently not supporting twin (right) y axes
- Check for `ENV["PLOTS_USE_ATOM_PLOTPANE"]` and default to false
- Improved backend interface to reduce redundant code.  Template updated.
- Added `html_output_format`, primarily for choosing between png and svg output in IJulia.
- Partial support of Julia v0.5
- Switched testing to dump reference images to JuliaPlots/PlotReferenceImages.jl
- Moved docs-specific code to new JuliaPlots/PlotDocs.jl
- Moved example list from ExamplePlots into Plots.
- Added several examples and improved others.
- Many other smaller changes and bug fixes.


---

## Version 0.6

#### 0.6.2

- `linewidth` fixes
- `markershape` fix
- converted center calc to centroid for shapes
- new dependency on [RecipesBase](https://github.com/JuliaPlots/RecipesBase.jl)
- REQUIRE upper limit for RecipesBase: 0.0.1
- GR fixes/improvements (@jheinen)
  - support `zlims`, `bins`
  - allow Plots colormaps
  - other bug fixes
  - native image support
- PGFPlots fixes/improvements (@pkofod)
- DataFrames are handled by recipes
- Plotly: zaxis, tick rotation, 3d axis fix
- Improvements in handling discrete data
- Support for image display
- `arrow` keyword and support for adding arrows to paths
- changed quiver recipe to use arrows
- Bug fixes for boxplots, heatmaps, and more

#### 0.6.1

- `rotation` keyword
- improved supported graphs
- subplot bug fix

#### 0.6.0

- `apply_series_recipe` framework for built-in recipes
- [boxplot/violin recipes](https://github.com/tbreloff/ExamplePlots.jl/blob/master/notebooks/boxplot.ipynb)
- [errorbar/ribbon recipes](https://github.com/tbreloff/ExamplePlots.jl/blob/master/notebooks/errorbars.ipynb)
- [quiver recipe](https://github.com/tbreloff/ExamplePlots.jl/blob/master/notebooks/quiver.ipynb)
- `polar` coordinates
- better support for shapes and custom polygons (see [batman](https://github.com/tbreloff/ExamplePlots.jl/blob/master/notebooks/batman.ipynb))
- z-axis keywords
- 3D indexing overhaul: `push!`, `append!` support
- matplotlib colormap constants (`:inferno` is the new default colormap for Plots)
- `const KW = Dict{Symbol,Any}` used in place of splatting in many places
- png generation for plotly backend using wkhtmltoimage
- `normalize` and `weights` keywords
- background/foreground subcategories for fine-tuning of looks
- `add_theme`/`set_theme` and ggplot2 theme (see [this issue](https://github.com/tbreloff/Plots.jl/issues/201))
- `PLOTS_DEFAULT_BACKEND` environment variable
- `barh` linetype
- support for non-gridded surfaces with pyplot's trisurface
- pyplot surface zcolor
- internal refactor of supported.jl
- `wrap` method to bypass input processing
- `translate`, `scale` and `rotate` methods for coordinates and shapes
- and many more minor fixes and improvements

---

## Version 0.5

#### 0.5.4

- old heatmaps have been renamed to hist2d, and true heatmaps implemented (see https://github.com/tbreloff/Plots.jl/issues/147)
- lots of reorganization and redesign of the internals
- lots of renaming to keep to conventions: AbstractPlot, AbstractBackend, etc
- initial redesign of layouts
- integration with Atom PlotPane
- arc diagram and chord diagram (thanks to @diegozea: see https://github.com/tbreloff/Plots.jl/issues/163)
- work on GR, GLVisualize, and PGFPlots backends (thanks @jheinen @dlfivefifty @pkofod)
- improvements to Plotly setup (thanks @spencerlyon2)
- overhaul to series creation logic and groupby mechanic
- replace Dict with `typealias KW Dict{Symbol,Any}` in many places, also replacing keyword arg splatting
- new `shape` linetype for plotting polygons in plot-coordinates (see https://github.com/tbreloff/ExamplePlots.jl/blob/master/notebooks/batman.ipynb)
- many other fixes

#### 0.5.3

- `@gif` macro with `every`/`when` syntax
- bezier curves and other graph drawing helpers
- added FixedSizeArrays dependency with relevant functionality
- merged lots of improvements to GR (thanks @jheinen)
- `overwrite_figure`/`reuse` arg for reusing the same figure window
- deprecated Qwt, Winston, and Bokeh backends
- improved handling of 3D inputs (call `z=rand(10,10); surface(z)` for example)
- fix IJulia display issue
- lots of progress on PlotlyJS backend
- and many other changes and fixes...

#### 0.5.2

- Added [GR.jl](https://github.com/jheinen/GR.jl) as a backend (unfinished but functional) All credit to @jheinen
- Set defaults within backend calls (i.e. `gadfly(legend=false)`)
- `abline!`; also extrema allows plotting functions without giving x (i.e. `plot(cos, 0, 10); plot!(sin)`) @pkofod @joshday
- Integration with [PlotlyJS.jl](https://github.com/spencerlyon2/PlotlyJS.jl) for using Plotly inside a Blink window @spencerlyon2
- The Plotly backend has been split into my built-in version (`plotly()`) and @spencerlyon2's backend (`plotlyjs()`)
- Revamped backend setup code for easily adding new backends
- New docs (WIP) at http://juliaplots.github.io/
- Overhaul to `:legend` keyword (see https://github.com/tbreloff/Plots.jl/issues/135)
- New dependency on Requires, allows auto-loading of DataFrames support
- Support for plotting lists of Tuples and FixedSizeArrays
- new `@animate` macro for super simple animations (see https://github.com/tbreloff/Plots.jl/issues/111#issuecomment-181515616)
- allow Function for `:fillrange` and `zcolor` arguments (for example: `scatter(sin, 0:10, marker=15, fill=(cos,0.4), zcolor=sin)`)
- allow vectors of PlotText without x/y coords (for example: `scatter(rand(10), m=20, ann=map(text, 1:10))`)
- Lots and lots of fixes

#### 0.5.1

#### 0.5.0

- `with` function for temporary defaults
- contours
- basic 3D plotting
- preliminary support for Bokeh
- `stroke` and `brush` for more fine-tuned control over visuals
- smarter "magic" arguments: `line`, `marker`
