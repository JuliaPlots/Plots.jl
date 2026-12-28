"""
    marginalscatter(x, y; kw...)
    marginalscatter!(x, y; kw...)

Draw a scatter plot of `x` and `y`, with the points of each variable projected onto the top and right edges. Non-finite points are dropped.

# Keyword arguments
- `density = false`: draw the marginals as kernel density estimates instead of scatters

# Example
```julia
using Plots, StatsPlots
marginalscatter(randn(1000), randn(1000))
```
"""
@shorthands marginalscatter

@recipe function f(::Type{Val{:marginalscatter}}, plt::AbstractPlot; density = false)
    x, y = plotattributes[:x], plotattributes[:y]
    i = isfinite.(x) .& isfinite.(y)
    x, y = x[i], y[i]
    scale = get(plotattributes, :scale, :identity)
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
    layout --> @layout [
        topscatter _
        scatter2d{0.9w, 0.9h} rightscatter
    ]

    # main scatter2d
    @series begin
        seriestype := :scatter
        if density  # these are for the edges, and here they would warn as unused
            delete!(plotattributes, :bandwidth)
            delete!(plotattributes, :kernel)
        end
        right_margin --> 0mm
        top_margin --> 0mm
        subplot := 2
        xlims --> xlims
        ylims --> ylims
    end

    # these are common to both marginal scatter
    aspect_ratio := :auto
    ticks --> nothing
    xguide := ""
    yguide := ""
    fillcolor --> PlotsBase.fg_color(plotattributes)
    linecolor --> PlotsBase.fg_color(plotattributes)

    if density
        # the density of each sample, as in `marginalhist`
        trim := true
        seriestype := :density
        @series begin
            subplot := 1
            bottom_margin --> 0mm
            y := x
            xlims --> xlims
            ylims := :auto  # limits given for `y` are not for the density
        end
        @series begin
            permute := (:x, :y)
            subplot := 3
            left_margin --> 0mm
            y := y
            ylims --> ylims
            xlims := :auto
        end
    else
        seriestype := :scatter
        # upper scatter
        @series begin
            subplot := 1
            bottom_margin --> 0mm
            showaxis := :x
            x := x
            y := ones(y |> size)
            xlims --> xlims
            ylims := (0.95, 1.05)
        end
        # right scatter
        @series begin
            showaxis := :y
            subplot := 3
            left_margin --> 0mm
            y := y
            x := ones(x |> size)
            xlims := (0.95, 1.05)
        end
    end
end

# # now you can plot like:
# marginalscatter(rand(1000), rand(1000))
