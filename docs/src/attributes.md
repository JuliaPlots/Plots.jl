# [Attributes](@id attributes)

```@setup attr
using Plots
```

### Introduction to Attributes
In Plots, input data is passed positionally (for example, the `y` in `plot(y)`), and attributes are passed as keywords (for example, `plot(y; color = :blue)`).
Most of the information on this page is available from your `Julia` `REPL`.

### [REPL Help](@id repl-help)
After `using Plots` in the REPL, `?plot`, `?contour`, and other plotting functions
show their docstrings. Plotting shorthands such as `contour3d`, `scatter`, and `bar`
are conveniences for `plot(...; seriestype = ...)` and accept the same Plot, Subplot,
Axis, and Series attributes as `plot`. Julia's `?` help cannot list keyword arguments,
so use `plotattr` to discover them in the REPL.

Call `plotattr` with a symbol to print a list of all supported attributes for either
series, plots, subplots, or axes:
```julia
# valid operations
plotattr(:Plot)
plotattr(:Series)
plotattr(:Subplot)
plotattr(:Axis)
```

Once you acquire the list of attributes, you can either use the aliases of a specific attribute or investigate a specific attribute to print that attribute's aliases, type, default, and description:
```@repl attr
plotattr("size")  # specific attribute example
```

For example, `plotattr("levels")` shows the contour levels attribute. To see every
attribute available to a contour plot, call `plotattr(:Series)` and `plotattr(:Plot)`.

To find an attribute, search the names and descriptions with a string or a `Regex`. `plotattr`
also describes magic arguments and series types:
```julia
plotattr(search = "limit")
plotattr("marker")
plotattr("scatter")
```

!!! note
    Do not forget to enclose the attribute you are attempting to use with double quotes!

`plotattr` describes an attribute, `getattr` returns the value set in a plot you already have.
The object you ask sets the scope: a `Plot` returns attributes for all of its subplots and
series, a `Subplot` for itself and its own series, an `Axis` for its subplot with its letter
implied, and a `Series` for itself. One value comes back as itself, several as a row matrix.

```@repl attr
pl = plot(rand(5, 2); layout = 2, title = ["A" "B"], linestyle = :dash);
getattr(pl, :title)
getattr(pl[1], :title)
getattr(pl, :linestyle)
getattr(pl[1][:yaxis], :lims)
```

Aliases are resolved, so `getattr(pl, :c)` and `getattr(pl, :seriescolor)` are equivalent.
A magic attribute comes back as a named tuple of the attributes it sets, and an axis
attribute asked without a letter as one value per axis. Both are taken back as input, so
`plot(y; line = getattr(pl, :line))` draws the line of `pl` again.

```@repl attr
getattr(pl[1], :line)
getattr(pl[1], :grid)
```

---

### [Aliases](@id aliases)
Keywords can take a range of values through the **alias mechanic**.  For example, `plot(y, color = :blue)` is really interpreted as `plot(y, seriescolor = :blue)`.  Each attribute has a number of aliases (see the charts below), which are available to avoid the pain of constantly looking up plotting API documentation because you forgot the argument name.  `c`, `color`, and `seriescolor` all mean the same thing, and in fact those are eventually converted into the more precise attributes `linecolor`, `markercolor`, `markerstrokecolor`, and `fillcolor` (which you can then override if desired).

!!! tip
    Use aliases for one-off analysis and visualization, but use the true keyword name for long-lived library code to avoid confusion.

---

### [Magic Arguments](@id magic-arguments)
Some arguments encompass smart shorthands for setting many related arguments at the same time.
`Plots` uses type checking and multiple dispatch to smartly "figure out" which values apply to which argument.
Pass in a `Tuple` of values.  Single values will be first wrapped in a `Tuple` before processing.

##### `axis` (and `xaxis` / `yaxis` / `zaxis`)
Passing a tuple of settings to the `xaxis` argument will allow the quick definition of `xlabel`, `xlims`, `xticks`, `xscale`, `xflip`, and `xtick_font`.
The following are equivalent:
```julia
plot(y; xaxis = ("my label", (0,10), 0:0.5:10, :log, :flip, font(20, "Courier")))

plot(y;
    xlabel = "my label",
    xlims = (0,10),
    xticks = 0:0.5:10,
    xscale = :log,
    xflip = true,
    xtick_font = font(20, "Courier")
)
```
Note that `yaxis` and `zaxis` work similarly, and `axis` will apply to all.

Passing a tuple to `xticks` (and similarly to `yticks` and `zticks`) changes the position of the ticks and the labels:
```julia
plot!(xticks = ([0:π:2π;], ["0", "\\pi", "2\\pi"]))
yticks!([-1:1:1;], ["min", "zero", "max"])
```

##### Number of ticks
`ticks = 5` asks for about 5 ticks, and a named tuple says how many there have to be, always within the limits:
```julia
plot(sin, 0, 10; xticks = (min = 6, max = 12))  # round ticks, from 6 to 12 of them
plot(sin, 0, 10; xticks = (ideal = 10,))        # round ticks, preferably 10 of them
plot(sin, 0, 10; yticks = (exact = 7,))         # 7 ticks
```
Any of `min`, `max` and `ideal` can be given together, and `max = 0` removes the ticks.
When no round ticks fit, as `exact = 7` can ask, they are evenly spaced from one limit to the other.
The same holds for `yticks`, `zticks` and `colorbar_ticks`.

In an animation whose limits grow, `steady = true` keeps the tick step from jumping back and forth in most cases,
alone or together with the numbers above. It has no effect on log scales, dates and the angles of polar plots:
```julia
anim = @animate for h in 10:60
    plot(range(0, h, 50); yticks = (steady = true,))
end
animate(anim)
```

##### `line`
Set attributes corresponding to a series line, it aliases to `l`.
The following are equivalent:
```julia
plot(y; line = (:steppre, :dot, :arrow, 0.5, 4, :red))

plot(y;
    seriestype = :steppre,
    linestyle = :dot,
    arrow = :arrow,
    linealpha = 0.5,
    linewidth = 4,
    linecolor = :red
)
```

##### `fill`
Set attributes corresponding to a series fill area, it aliases to `f`, `area`.
The following are equivalent:
```julia
plot(y; fill = (0, 0.5, :red))

plot(y;
    fillrange = 0,
    fillalpha = 0.5,
    fillcolor = :red
)
```

##### `marker`
Set attributes corresponding to a series marker, it aliases to `m`, `mark`.
The following are equivalent:
```julia
scatter(y; marker = (:hexagon, 20, 0.6, :green, stroke(3, 0.2, :black, :dot)))

scatter(y;
    markershape = :hexagon,
    markersize = 20,
    markeralpha = 0.6,
    markercolor = :green,
    markerstrokewidth = 3,
    markerstrokealpha = 0.2,
    markerstrokecolor = :black,
    markerstrokestyle = :dot
)
```

### [Notable Arguments](@id notable-arguments)
This is a collection of some notable arguments that are not well-known:
```julia
scatter(y; thickness_scaling = 2)  # increases fontsizes and linewidth by factor 2, good for presentations and posters
# if your backend does not support this, use the function `scalefontsizes(2)` that scales  the default fontsizes.

# the size of the axis guides, with the other fonts in proportion to it; sizes given on their own win
scatter(y; fontsize = 16, titlefontsize = 18)

# bold text, all of it or per part (`titlefontweight`, `tickfontweight`...); also `text("label", :bold)`
# formulas stay regular on GR and PythonPlot, GR draws text with characters outside its bold fonts in the regular
# font, and `series_annotations` ignore `fontweight` as they do `fontfamily`
scatter(y; fontweight = :bold, tickfontweight = :normal)

# scale `fonts`, `lines` and `markers` on their own, on top of `thickness_scaling`
scatter(y; scaling = (fonts = 1.2, lines = 2, markers = 1.5))

scatter(y; ticks=:native)  # tells backends to calculate ticks by itself
# good idea if you use interactive backends where you perform mouse zooming.

scatter(rand(100); smooth=true)  # adds a regression line to your plots
```
