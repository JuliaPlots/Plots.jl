# ---------------------------------------------------------------------------
# Raincloud Plot

"""
    raincloud(x, y; kw...)
    raincloud!(x, y; kw...)
    raincloud(y; kw...)

Draw a raincloud plot of the values `y` for each distinct value of `x`: half a `violin`, a narrow `boxplot` and, on
the other side, a `dotplot`. `permute = (:x, :y)` turns them on their side.

# Keyword arguments
- `side = :right`: the side of the violin, `:right` or `:left`; the dots are on the other one.
- `bar_width`: width of the violin (0.8 by default).
- `box_bar_width`, `dot_bar_width`: widths of the box and the dots, scaled with `bar_width` by default (0.15 and 0.6).
- `boxshift = 0`, `dotshift = 0`: move the box and the dots away from the violin.
- `mode = :uniform`: as for `dotplot`.
- `outliers = false`: whether the box plot marks the outliers, which are among the dots anyway.
- other keywords are passed on to `violin`, `boxplot` and `dotplot`.

# Example
```julia
using Plots, StatsPlots
raincloud(repeat(["a", "b", "c"], outer = 50), randn(150), permute = (:x, :y))
```
"""
@shorthands raincloud

# keywords of one part only, which the other two would hand on to the backend
const _raincloud_keys = (
    violin = (:trim, :show_mean, :show_median, :quantiles, :bandwidth, :kernel),
    boxplot = (:notch, :whisker_range, :outliers, :whisker_width, :sort_labels_by),
    dotplot = (:mode,),
)

@recipe function f(
        ::Type{Val{:raincloud}},
        plt::AbstractPlot;
        side = :right,
        mode = :uniform,
        outliers = false,
        box_bar_width = nothing,
        dot_bar_width = nothing,
        boxshift = 0,
        dotshift = 0,
    )
    x = plotattributes[:x]
    # without `x` each column is a category, which its parts cannot tell by their own index
    if x isa AbstractRange && step(x) == first(x) == 1
        x = fill(plotattributes[:series_callindex], length(plotattributes[:y]))
    end
    bw = something(get(plotattributes, :bar_width, nothing), 0.8)
    away = side ≡ :left ? 1 : -1  # from the violin

    @series begin
        seriestype := :violin
        side := side
        x := x
        # the lines of the mean, median and quantiles are outlines, as that of the violin
        lines = any(k -> get(plotattributes, k, false) != false, (:show_mean, :show_median, :quantiles))
        linewidth --> (lines ? 1 : 0)
        foreach(k -> delete!(plotattributes, k), (_raincloud_keys.boxplot..., _raincloud_keys.dotplot...))
        ()
    end

    @series begin
        seriestype := :boxplot
        primary := false
        label := ""
        x := x
        bar_width := something(box_bar_width, 0.1875 .* bw)
        xshift := away * boxshift
        fillalpha --> 0.75
        outliers := outliers
        foreach(k -> delete!(plotattributes, k), (_raincloud_keys.violin..., _raincloud_keys.dotplot...))
        ()
    end

    primary := false
    label := ""
    seriestype := :dotplot
    x := x
    side := side ≡ :left ? :right : :left
    bar_width := something(dot_bar_width, 0.75 .* bw)
    xshift := away * dotshift
    mode := mode
    markersize --> 2
    markeralpha --> 0.6
    markerstrokewidth --> 0
    foreach(k -> delete!(plotattributes, k), (_raincloud_keys.violin..., _raincloud_keys.boxplot...))
    ()
end

PlotsBase.@deps raincloud violin boxplot dotplot
