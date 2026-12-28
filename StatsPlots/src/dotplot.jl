# ---------------------------------------------------------------------------
# Dot Plot (strip plot, beeswarm)

@recipe function f(::Type{Val{:dotplot}}, x, y, z; mode = :density, side = :both, xshift = 0.0)
    # if only y is provided, then x will be UnitRange 1:size(y, 2)
    if typeof(x) <: AbstractRange
        if step(x) == first(x) == 1
            x = plotattributes[:series_callindex]
        else
            x = x[plotattributes[:series_callindex]]
        end
    end
    # a single label goes for every value
    length(x) == 1 && (x = fill(only(x), length(y)))

    # a `missing` label among strings arrives as `NaN`
    grouplabels = sort(filter(!isequal(NaN), collect(unique(x))))
    barwidth = plotattributes[:bar_width]
    barwidth == nothing && (barwidth = 0.8)

    getoffsets(halfwidth, y) =
        mode ≡ :uniform ? (rand(length(y)) .* 2 .- 1) .* halfwidth :
        mode ≡ :density ? violinoffsets(halfwidth, y) : zeros(length(y))

    points_x, points_y = zeros(0), zeros(0)

    groups = points_by_group(x, length(y))
    for (i, grouplabel) in enumerate(grouplabels)
        # filter y
        groupy = y[group_points(groups, grouplabel)]
        groupy = filter(isfinite, collect(skipmissing(groupy)))

        center = PlotsBase.discrete_value!(plotattributes, :x, grouplabel)[1] + xshift
        halfwidth = 0.5PlotsBase.Commons._getvalue(barwidth, i)

        offsets = getoffsets(halfwidth, groupy)

        if side ≡ :left
            offsets = -abs.(offsets)
        elseif side ≡ :right
            offsets = abs.(offsets)
        end

        append!(points_y, groupy)
        append!(points_x, center .+ offsets)
    end

    seriestype := :scatter
    x := points_x
    y := points_y
    ()
end

PlotsBase.@deps dotplot scatter
"""
    dotplot(x, y; kw...)
    dotplot!(x, y; kw...)
    dotplot(y; kw...)

Draw a dot plot (strip plot) of the values `y`, one column of points per distinct value of `x`. The points are scattered horizontally within each column to reduce overlap.

# Keyword arguments
- `mode = :density`: how points are spread horizontally. `:density` follows the shape of the violin of each group, `:uniform` spreads them randomly across the width, any other value puts them on the center line.
- `side = :both`: `:left` or `:right` puts the points on one side of the center, any other value uses both sides.
- `bar_width`: width of the column of points (0.8 by default).
- `xshift = 0`: moves the columns along `x`.

# Example
```julia
using Plots, StatsPlots
dotplot(repeat(["a", "b", "c"], outer = 50), randn(150), side = :right)
```
"""
PlotsBase.@shorthands dotplot

function violinoffsets(maxwidth, y)
    if isempty(y)
        return zeros(0)
    end
    normalizewidths(maxwidth, widths) =
        maxwidth * widths / PlotsBase.ignorenan_maximum(widths)

    function getlocalwidths(widths, centers, y)
        # the centers are sorted, so those around each value are found by bisection
        lowerindexes = [searchsortedlast(centers, yval; lt = <) for yval in y]
        lowerbounds = centers[lowerindexes]
        upperbounds = centers[lowerindexes .+ 1]
        δs = (y .- lowerbounds) ./ (upperbounds .- lowerbounds)

        itp = interpolate(widths, BSpline(Quadratic(Reflect(OnCell()))))
        return localwidths = itp.(lowerindexes .+ δs)
    end

    violinwidths, violincenters = violin_coords(y)
    PlotsBase.ignorenan_maximum(violinwidths) > 0 || return zeros(length(y))
    violinwidths = normalizewidths(maxwidth, violinwidths)
    localwidths = getlocalwidths(violinwidths, violincenters, y)
    return offsets = (rand(length(y)) .* 2 .- 1) .* localwidths
end

# ------------------------------------------------------------------------------
# Grouped dotplot

"""
    groupeddotplot(x, y; kw...)
    groupeddotplot!(x, y; kw...)
    groupeddotplot(y; kw...)

Draw `dotplot`s for several groups side by side at each position of `x`. The groups are given by `group`, and `x` and `y` are given as for `groupedbar`.

# Keyword arguments
- `spacing = 0.1`: fraction of each group's slot left empty between groups, between 0 and 1.
- `bar_width`: total width of the groups at one position; defaults to 0.8 times the spacing of `x` (0.8 for non-numeric `x`).
- `mode`, `side`: as for `dotplot`.

# Example
```julia
using Plots, StatsPlots
n = 60
groupeddotplot(repeat(["a", "b", "c"], outer = n), randn(3n), group = repeat(1:2, inner = 3, outer = n ÷ 2))
```
"""
@userplot GroupedDotplot

recipetype(::Val{:groupeddotplot}, args...) = GroupedDotplot(args)

@recipe function f(g::GroupedDotplot; spacing = 0.1)
    x, y = grouped_xy(g.args...)

    # extract xnums and set default bar width.
    # might need to set xticks as well
    ux = unique(x)
    x = if eltype(x) <: Number
        bar_width --> (0.8 * mean(diff(sort(ux))))
        float.(x)
    else
        bar_width --> 0.8
        xnums = [findfirst(isequal(xi), ux) for xi in x] .- 0.5
        xticks --> (eachindex(ux) .- 0.5, ux)
        xnums
    end

    # shift x values for each group
    group = get(plotattributes, :group, nothing)
    if group != nothing
        gb = RecipesPipeline._extract_group_attributes(group)
        labels, idxs = getfield(gb, 1), getfield(gb, 2)
        n = length(labels)
        bws = plotattributes[:bar_width] / n
        bar_width := bws * clamp(1 - spacing, 0, 1)
        for i in 1:n
            groupinds = idxs[i]
            Δx = PlotsBase.Commons._getvalue(bws, i) * (i - (n + 1) / 2)
            x[groupinds] .+= Δx
        end
    end

    seriestype := :dotplot
    x, y
end

PlotsBase.@deps groupeddotplot dotplot
