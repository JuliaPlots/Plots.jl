# ---------------------------------------------------------------------------
# Violin Plot

const _violin_warned = [false]

function violin_coords(
        y;
        wts = nothing,
        trim::Bool = false,
        bandwidth = nothing,
        kernel = Normal,
    )
    ok = isfinite.(y)
    if !all(ok)
        y = y[ok]
        if wts ≢ nothing
            wts = wts[ok]
        end
    end
    if isempty(y)
        return Float64[], Float64[]
    end
    if bandwidth ≡ nothing
        bandwidth = KernelDensity.default_bandwidth(y)
    end
    # 200 points over values far apart would be too coarse to show the density of each bunch
    lo, hi = PlotsBase.ignorenan_extrema(y)
    fine = 4(hi - lo) / bandwidth
    npoints = fine > 200 ? ceil(Int, min(fine, 2^16)) : 200
    kd =
        wts ≡ nothing ? KernelDensity.kde(y; npoints, bandwidth, kernel) :
        KernelDensity.kde(y; weights = weights(wts), npoints, bandwidth, kernel)
    inside = trim ? Bool[lo ≤ x ≤ hi for x in kd.x] : trues(length(kd.x))
    density, x = kd.density[inside], kd.x[inside]
    if npoints > 200 && !isempty(density)  # leave out the inside of the empty stretches
        full = density .> 1.0e-6 * maximum(density)
        keep = [i == 1 || i == length(full) || any(view(full, (i - 1):(i + 1))) for i in eachindex(full)]
        density, x = density[keep], x[keep]
    end
    return density, x
end

get_quantiles(quantiles::AbstractVector) = quantiles
get_quantiles(x::Real) = [x]
get_quantiles(b::Bool) = b ? [0.5] : Float64[]
get_quantiles(n::Int) = range(0, 1, length = n + 2)[2:(end - 1)]

@recipe function f(
        ::Type{Val{:violin}},
        x,
        y,
        z;
        trim = true,
        side = :both,
        show_mean = false,
        show_median = false,
        quantiles = Float64[],
        bandwidth = KernelDensity.default_bandwidth(filter(isfinite, y)),
        kernel = Normal,
    )
    # if only y is provided, then x will be UnitRange 1:size(y,2)
    if typeof(x) <: AbstractRange
        x = if step(x) == first(x) == 1
            plotattributes[:series_callindex]
        else
            x[plotattributes[:series_callindex]]
        end
    end
    # a single label goes for every value
    length(x) == 1 && (x = fill(only(x), length(y)))
    xsegs, ysegs = PlotsBase.Segments(), PlotsBase.Segments()
    qxsegs, qysegs = PlotsBase.Segments(), PlotsBase.Segments()
    mxsegs, mysegs = PlotsBase.Segments(), PlotsBase.Segments()
    glabels = sort(collect(unique(x)))
    bw = plotattributes[:bar_width]
    bw == nothing && (bw = 0.8)
    msc = plotattributes[:markerstrokecolor]
    groups = points_by_group(x, length(y))
    for (i, glabel) in enumerate(glabels)
        inds = filter(i -> isfinite(y[i]), group_points(groups, glabel))
        isempty(inds) && continue
        fy = y[inds]
        wts = plotattributes[:weights]
        widths, centers = violin_coords(
            fy,
            trim = trim,
            wts = wts ≡ nothing ? nothing : wts[inds],
            bandwidth = bandwidth,
            kernel = kernel,
        )
        isempty(widths) && continue

        # normalize
        hw = 0.5PlotsBase.Commons._getvalue(bw, i)
        widths = hw * widths / PlotsBase.ignorenan_maximum(widths)

        # make the violin
        xcenter = PlotsBase.discrete_value!(plotattributes, :x, glabel)[1]
        xcoords = if (side ≡ :right)
            vcat(widths, zeros(length(widths))) .+ xcenter
        elseif (side ≡ :left)
            vcat(zeros(length(widths)), -reverse(widths)) .+ xcenter
        else
            vcat(widths, -reverse(widths)) .+ xcenter
        end
        ycoords = vcat(centers, reverse(centers))

        push!(xsegs, xcoords)
        push!(ysegs, ycoords)

        if show_mean
            mea = StatsBase.mean(fy)
            mw = maximum(widths)
            mx = xcenter .+ [-mw, mw] * 0.75
            my = [mea, mea]
            if side ≡ :right
                mx[1] = xcenter
            elseif side ≡ :left
                mx[2] = xcenter
            end

            push!(mxsegs, mx)
            push!(mysegs, my)
        end

        if show_median
            med = StatsBase.median(fy)
            mw = maximum(widths)
            mx = xcenter .+ [-mw, mw] / 2
            my = [med, med]
            if side ≡ :right
                mx[1] = xcenter
            elseif side ≡ :left
                mx[2] = xcenter
            end

            push!(qxsegs, mx)
            push!(qysegs, my)
        end

        quantiles = get_quantiles(quantiles)
        if !isempty(quantiles)
            qy = quantile(fy, quantiles)
            maxw = maximum(widths)

            for i in eachindex(qy)
                qxi = xcenter .+ [-maxw, maxw] * (0.5 - abs(0.5 - quantiles[i]))
                qyi = [qy[i], qy[i]]
                if side ≡ :right
                    qxi[1] = xcenter
                elseif side ≡ :left
                    qxi[2] = xcenter
                end

                push!(qxsegs, qxi)
                push!(qysegs, qyi)
            end

            push!(qxsegs, [xcenter, xcenter])
            push!(qysegs, [extrema(qy)...])
        end
    end

    @series begin
        seriestype := :shape
        x := xsegs.pts
        y := ysegs.pts
        ()
    end

    if !isempty(mxsegs.pts)
        @series begin
            primary := false
            seriestype := :shape
            linestyle := :dot
            x := mxsegs.pts
            y := mysegs.pts
            ()
        end
    end

    if !isempty(qxsegs.pts)
        @series begin
            primary := false
            seriestype := :shape
            x := qxsegs.pts
            y := qysegs.pts
            ()
        end
    end

    seriestype := :shape
    primary := false
    x := []
    y := []
    ()
end
PlotsBase.@deps violin shape

"""
    violin(x,y,z)
    violin!(x,y,z)

Make a violin plot.

# Example
```julia-repl
julia> violin(repeat([1,2,3],outer=100),randn(300))
```
"""
@shorthands violin

# ------------------------------------------------------------------------------
# Grouped Violin

"""
    groupedviolin(x, y; kw...)
    groupedviolin!(x, y; kw...)

Draw violin plots of `y` for each value of `x`, with the violins of each `group` placed side by side within an `x` position. If only `y` is given, `x` is `1:size(y, 1)`. Takes the same keyword arguments as `violin`.

# Keyword arguments
- `spacing = 0.1`: fraction of each group's slot left empty between violins
- `group`: grouping vector, one violin per group at each `x`

# Example
```julia
using Plots, StatsPlots
groupedviolin(repeat(["a", "b"], outer = 100), randn(200), group = repeat(["g1", "g2"], inner = 100))
```
"""
@userplot GroupedViolin

recipetype(::Val{:groupedviolin}, args...) = GroupedViolin(args)

@recipe function f(g::GroupedViolin; spacing = 0.1)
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

    seriestype := :violin
    x, y
end

PlotsBase.@deps groupedviolin violin
