function _marginalkde_limits(v, clip)
    m = median(v)
    return m + clip[1] * (m - quantile(v, 0.16)), m + clip[2] * (quantile(v, 0.84) - m)
end

"""
    marginalkde(x, y; kw...)
    marginalkde!(x, y; kw...)

Draw the contours of a 2D kernel density estimate of `x` and `y`, with the 1D density of each variable along the top and right edges.

With `group`, each group gets its own contours and densities, in one color and with one legend entry.
Each density has its own bandwidth, and the axes cover all the groups.

# Keyword arguments
- `levels = 10`: number of contour levels
- `clip = ((-3.0, 3.0), (-3.0, 3.0))`: how far the x and y axes extend beyond the median, in units of the distance to the 16th and 84th percentiles

# Example
```julia
using Plots, StatsPlots
marginalkde(randn(1000), randn(1000))
marginalkde(randn(1000), randn(1000); group = rand(["a", "b"], 1000))
```
"""
@userplot MarginalKDE

@recipe function f(kc::MarginalKDE; levels = 10, clip = ((-3.0, 3.0), (-3.0, 3.0)))
    x, y = vec.(kc.args)

    # with `group`, this runs once per group with all the data and the group's indices
    idx = pop!(plotattributes, :idxfilter, nothing)
    grouped = idx ≢ nothing
    groups = if grouped
        RecipesPipeline._extract_group_attributes(plotattributes[:group], x).group_indices
    else
        [eachindex(x)]
    end

    xlimits = [_marginalkde_limits(x[g], clip[1]) for g in groups]
    ylimits = [_marginalkde_limits(y[g], clip[2]) for g in groups]
    xmin, xmax = minimum(first, xlimits), maximum(last, xlimits)
    ymin, ymax = minimum(first, ylimits), maximum(last, ylimits)

    # the limits fit the edge densities, so they take the same keywords, which can be rows with a value per group
    peak(v) = maximum(enumerate(groups)) do (i, g)
        keys = filter(k -> haskey(plotattributes, k), (:bandwidth, :kernel))
        kw = (; (k => PlotsBase.Commons._getvalue(plotattributes[k], i) for k in keys)...)
        maximum(KernelDensity.kde(v[g]; kw...).density)
    end
    xpeak, ypeak = peak(x), peak(y)

    if grouped
        i = findfirst(==(idx), groups)
        # a row such as `label = ["A" "B"]` has one value per group, not one per series
        for (key, val) in plotattributes
            val isa AbstractMatrix && size(val, 1) == 1 && (plotattributes[key] = PlotsBase.Commons._getvalue(val, i))
        end
        # a contour takes a gradient unless it is given a color
        plt = plotattributes[:plot_object]
        drawn = length(plt.subplots) > 1 ? length(plt.subplots[2].series_list) : 0
        seriescolor --> drawn + i
        x, y = x[idx], y[idx]
    end

    k = KernelDensity.kde((x, y))
    ps = pdf.(Ref(KernelDensity.InterpKDE(k)), x, y)

    ls = []
    for p in range(1.0 / levels, stop = 1 - 1.0 / levels, length = levels - 1)
        push!(ls, quantile(ps, p))
    end

    legend --> (grouped ? :best : false)
    layout := @layout [
        topdensity _
        contour{0.9w, 0.9h} rightdensity
    ]

    @series begin
        seriestype := :contour
        # these are for the edges, and here they would warn as unused
        delete!(plotattributes, :bandwidth)
        delete!(plotattributes, :kernel)
        levels := ls
        fill := false
        colorbar := false
        subplot := 2
        xlims := (xmin, xmax)
        ylims := (ymin, ymax)

        (collect(k.x), collect(k.y), k.density')
    end

    aspect_ratio := :auto
    ticks := nothing
    xguide := ""
    yguide := ""
    grouped && (label := "")

    @series begin
        seriestype := :density
        subplot := 1
        xlims := (xmin, xmax)
        ylims := (0, 1.1 * xpeak)

        x
    end

    @series begin
        seriestype := :density
        subplot := 3
        permute := (:x, :y)
        # `permute` swaps the limits along with the data
        xlims := (ymin, ymax)
        ylims := (0, 1.1 * ypeak)

        y
    end
end
