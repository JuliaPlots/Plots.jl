"""
    marginalhist(x, y; kw...)
    marginalhist!(x, y; kw...)

Draw a 2D histogram of `x` and `y`, with the 1D histogram of each variable along the top and right edges. Non-finite points are dropped.

# Keyword arguments
- `bins = :auto`: bin specification, shared by all three histograms
- `density = false`: draw the marginals as kernel density estimates instead of histograms

# Example
```julia
using Plots, StatsPlots
marginalhist(randn(1000), randn(1000))
```
"""
@shorthands marginalhist

@recipe function f(::Type{Val{:marginalhist}}, plt::AbstractPlot; density = false)
    x, y = plotattributes[:x], plotattributes[:y]
    i = isfinite.(x) .& isfinite.(y)
    x, y = x[i], y[i]
    plotattributes[:x], plotattributes[:y] = x, y
    if (weights = get(plotattributes, :weights, nothing)) ≢ nothing
        plotattributes[:weights] = weights[i]
    end
    bns = get(plotattributes, :bins, :auto)
    scale = get(plotattributes, :scale, :identity)
    edges1, edges2 = PlotsBase._hist_edges((x, y), bns)
    xlims, ylims = map(
        x -> PlotsBase.Axes.scale_lims(
            PlotsBase.ignorenan_extrema(x)...,
            PlotsBase.Axes.default_widen_factor,
            scale,
        ),
        (x, y),
    )

    # set up the subplots
    legend --> false
    link := :both
    grid --> false
    x := x  # all series need the filtered data, as their lengths have to match
    y := y
    layout --> @layout [
        tophist _
        hist2d{0.9w, 0.9h} righthist
    ]

    # main histogram2d
    @series begin
        seriestype := :histogram2d
        if density  # these are for the edges, and here they would warn as unused
            delete!(plotattributes, :bandwidth)
            delete!(plotattributes, :kernel)
        end
        right_margin --> 0mm
        top_margin --> 0mm
        subplot := 2
        colorbar --> :none
        bins := (edges1, edges2)
        xlims --> xlims
        ylims --> ylims
    end

    # these are common to both marginal histograms
    aspect_ratio := :auto
    ticks --> nothing
    xguide := ""
    yguide := ""
    foreground_color_border --> nothing
    fillcolor --> PlotsBase.fg_color(plotattributes)
    linecolor --> PlotsBase.fg_color(plotattributes)

    if density
        trim := true
        seriestype := :density
    else
        seriestype := :histogram
    end

    # upper histogram
    @series begin
        subplot := 1
        bottom_margin --> 0mm
        bins := edges1
        y := x
        xlims --> xlims
        ylims := :auto  # limits given for `y` are not for the counts
    end

    # right histogram
    @series begin
        permute := (:x, :y)
        subplot := 3
        left_margin --> 0mm
        bins := edges2
        y := y
        ylims --> ylims
        xlims := :auto
    end
end

# # now you can plot like:
# marginalhist(rand(1000), rand(1000))
