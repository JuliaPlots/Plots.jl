```@setup layouts
using Plots; gr()
PlotsBase.reset_defaults()
```

# [Layouts](@id layouts)
As of v0.7.0, `Plots` has taken control of subplot positioning, allowing complex, nested grids of subplots and components.  Care has been taken to keep the framework flexible and generic, so that backends need only support the ability to precisely define the absolute position of a subplot, and they get the full power of nesting, plot area alignment, and more.  Just set the `layout` keyword in a call to `plot(...)`.

It's helpful at this point to review terminology:
- **Plot**: the whole figure/window;
- **Subplot**: one subplot, containing a title, axes, colorbar, legend, and plot area;
- **Axis**: one axis of a subplot, containing axis guide (label), tick labels, and tick marks;
- **Plot Area**: the part of a subplot where the data is shown: it contains the series, grid lines, etc ...;
- **Series**: one distinct visualization of data (for example: a line or a set of markers).

---

### Simple layouts
Pass an `Integer` to `layout` to allow it to automatically compute a grid size for that many subplots:
```@example layouts
# create a 2x2 grid, and map each of the 4 series to one of the subplots
plot(rand(100, 4); layout = 4)
```

Pass a `Tuple` to `layout` to create a grid of that size:
```@example layouts
# create a 4x1 grid, and map each of the 4 series to one of the subplots
plot(rand(100, 4); layout = (4, 1))
```

More complex grid layouts can be created with the `grid(...)` constructor:
```@example layouts
plot(rand(100, 4); layout = grid(4, 1, heights=[0.1 ,0.4, 0.4, 0.1]))
```

Titles and labels can be easily added:

```@example layouts
plot(rand(100,4); layout = 4, label=["a" "b" "c" "d"], title=["1" "2" "3" "4"])
```

---

### [Order of the subplots](@id layout_order)
The subplots of a grid are numbered row by row, so the second series of `plot(rand(100, 4); layout = (2, 2))` goes to
the right of the first one. They can be numbered column by column instead, as Julia stores a matrix, so that the second
series goes below the first one:
```@example layouts
PlotsBase.with(PlotsBase.LAYOUT_ORDER => :column) do
    plot(rand(100, 4); layout = (2, 2), title = ["1" "2" "3" "4"])
end
```
`Preferences.set_preferences!(PlotsBase, "layout_order" => "column")` makes this the default everywhere, after a restart.

The order applies to every grid, also those of an `@layout` and of combined plots as `plot(p1, p2, p3, p4)`, and to all
that goes by the number of a subplot, such as `subplot = 2` or `plt[2]`. A row and a column, as `subplot = (1, 2)` or
`plt[1, 2]`, mean the same in both orders.

A nested layout is numbered one grid at a time. `@layout [a b; c d]` is one grid of two rows and two columns, while the
rows of `@layout [a b; c d e]` differ in length, so it is a column of two rows, numbered from `a` to `e` in both orders.
A grid keeps an order of its own with `grid(2, 2; order = :row)` or `order = :column`, as a recipe which counts its
subplots needs.

---

### One subplot per value
`facet` takes a value per point, as `group` does, and draws one subplot for each, titled by it and with linked axes.
`group` splits the series within each subplot and keeps its color across them.
```@example layouts
x = repeat(1:10, 6)
y = cumsum(randn(60))
site = repeat(["north", "south", "west"], inner = 20)
year = repeat([2020, 2021], inner = 10, outer = 3)
plot(x, y; facet = site, group = year)
```
`layout` arranges the subplots, as `layout = (1, 3)`, and `link` sets which axes are shared. With several variables, as
`facet = (site, year)`, there is one subplot per combination. With `@df`, columns are given as `facet = :site`.

---

### Advanced layouts
The `@layout` macro is the easiest way to define complex layouts, using Julia's [multidimensional Array construction](https://docs.julialang.org/en/v1/manual/arrays/#man-array-concatenation) as the basis for a custom layout syntax.  Precise sizing can be achieved with curly brackets, otherwise the free space is equally split between the **plot areas** of subplots.

The symbols themselves (`a` and `b` in the example below) can be any valid identifier and don't have any special meaning:
```@example layouts
using Plots.PlotsBase: cycle
l = @layout [
    a{0.3w} [grid(3,3)
             b{0.2h}  ]
]
plot(
    rand(10, 11);
    layout = l, legend = false, seriestype = cycle([:bar :scatter :path]),
    title = ["($i)" for j in 1:1, i in 1:11], titleloc = :right, title_font = font(8)
)
```

---
### Inset subplots

Create inset (floating) subplots using the `inset_subplots` attribute. `inset_subplots` takes a list of (parent_layout, BoundingBox) tuples, where the bounding box is relative to the parent.

Use `px`/`mm`/`inch` for absolute coords, `w`/`h` for percentage relative to the parent. Origin is top-left. `h_anchor`/`v_anchor` define what the `x`/`y` inputs of the bounding box refer to.

With a subplot as parent, `(x = (x1, x2), y = (y1, y2))` in place of the bounding box places the inset in the data coordinates of that subplot, so that it moves with the limits, as `inset = (1, (x = (2, 4), y = (20, 50)))`.

```@example layouts_2
# boxplot is defined in StatsPlots
using PlotsBase  # hide
using StatsPlots
gr(leg = false, bg = :lightgrey)

# Create a filled contour and boxplot side by side.
plot(contourf(randn(10, 20)), boxplot(rand(1:4, 1000), randn(1000)))

# Add a histogram inset on the heatmap.
# We set the (optional) position relative to bottom-right of the 1st subplot.
# The call is `bbox(x, y, width, height, origin...)`, where numbers are treated as
# "percent of parent".
histogram!(
    randn(1000);
    inset = (1, bbox(0.05, 0.05, 0.5, 0.25, :bottom, :right)),
    ticks = nothing,
    subplot = 3,
    bg_inside = nothing
)

# Add sticks floating in the window (inset relative to the window, as opposed to being
# relative to a subplot)
sticks!(
    randn(100);
    inset = bbox(0, -0.2, 20PlotsBase.px, 100PlotsBase.px, :center),
    ticks = nothing,
    subplot = 4
)
```

An existing plot with one subplot can be placed as an inset too. It keeps its series, axes and colors, and the plot
passed in is not changed:
```julia
p1 = plot(rand(10, 3))
p2 = histogram(randn(100))
plot!(p1, p2; inset = (1, bbox(0.6, 0.05, 0.35, 0.3)))
```

### Fixed axis positions
The room around the axes is measured from the tick labels, guides and title, so two plots with different labels have
their axes in different places. `padding` sets the distance from the edges of a subplot to its plot area instead:
```julia
using Plots.PlotsBase: mm
plot(sin; padding = (left = 30mm,))
plot(x -> 10000sin(x); padding = (left = 30mm,))
```
The sides are `left`, `top`, `right` and `bottom`, and those not given are still measured. With all four and `size`
given, the size of the plot area is fixed as well. This keeps the axes still in an animation whose labels change:
```julia
anim = @animate for a in (1, 100, 10_000)
    plot(x -> a * sin(x); padding = (left = 30mm, top = 5mm, right = 5mm, bottom = 10mm))
end
gif(anim; fps = 2)
```
Columns and rows of a layout still take the largest padding among their subplots. A colorbar or outer legend which a
backend counts in the plot area stays inside it. The GR, PythonPlot, Plotly and PlotlyJS backends support `padding`.

### Broken axes
To leave out a range of values, plot the data in two subplots with linked `x` axes and give each one its own `ylims`.
The `//` annotations mark the break:
```@example layouts
x = 0:0.1:10
y = @. sin(x) + 100exp(-20(x - 5)^2)
kw = (; xlims = (-0.3, 10.3), legend = false)
top = plot(x, y; kw..., ylims = (20, 105), xaxis = false)
annotate!(top, -0.3, 20, text("//", 10))
bottom = plot(x, y; kw..., ylims = (-1.5, 1.5))
annotate!(bottom, -0.3, 1.5, text("//", 10))
plot(top, bottom; layout = (2, 1), link = :x)
```

### Adding subplots incrementally
You can also combine multiple plots to a single plot. To do this, simply pass the variables holding the previous plots to the `plot` function:
```julia
l = @layout [a ; b c]
p1 = plot(...)
p2 = plot(...)
p3 = plot(...)
plot(p1, p2, p3; layout = l)
```

### Composing layouts
A layout made earlier is placed into a new one with `$`:
```julia
l1 = @layout [grid(2, 3) a{0.25w}]
l2 = @layout [b{0.25h}; $l1]
```

### [Automatic figure size](@id auto_size)
With `size = :auto`, the figure grows from its default size until the plot area of each subplot is at least 40mm wide
and 30mm high:
```julia
plot([plot(rand(20); xlabel = "x", legend = false) for _ in 1:24]...; layout = (8, 3), size = :auto)
```
One side alone is fitted with `size = (800, :auto)` or `size = (:auto, 400)`.

With an `aspect_ratio`, the automatic side follows the shape of the plot area, so that no blank canvas is left around
it, and the figure can shrink if all subplots have one:
```julia
heatmap(rand(10, 30); aspect_ratio = 1, colorbar = false, size = (800, :auto))
```
The 40mm by 30mm minimum does not apply to those subplots, and an automatic side is at most 10000 pixels.

PGFPlotsX and Gaston lay out their axes themselves and draw smaller plot areas than these.

The size is fitted again each time the plot is shown or saved. A plot with an automatic size counts as one without a
size when combined with others, so give `size` to the combined plot to fit it too. The frames of an animation must all
have the same size for `gif`, so give them a `size` in numbers.

Some limits remain: a narrow cell, as in `@layout [a{0.1h}; b]`, makes the whole figure large enough for its minimum,
the strip of a `plot_title` grows with the height of the figure, and a colorbar can leave blank space next to a subplot
with an `aspect_ratio`.

### Ignore plots in layout
You can use the `_` character to ignore plots in the layout (they will be rendered as blank plots):
```julia
plot((plot() for i in 1:7)...; layout=@layout([_ ° _; ° ° °; ° ° °]))
```
