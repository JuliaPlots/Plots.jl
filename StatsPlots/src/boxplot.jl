# ---------------------------------------------------------------------------
# Box Plot

notch_width(q2, q4, N) = 1.58 * (q4 - q2) / sqrt(N)

# `0.0` and `-0.0` are one group, as they are equal
_group_key(v) = v
_group_key(v::AbstractFloat) = iszero(v) ? zero(v) : v

# the indices of each group of `x`, found in one pass over the data
function points_by_group(x, n)
    groups = Dict{x isa AbstractArray ? eltype(x) : typeof(x), Vector{Int}}()
    for i in 1:n
        push!(get!(() -> Int[], groups, _group_key(PlotsBase.Commons._getvalue(x, i))), i)
    end
    return groups
end

function group_points(groups, label)
    # a `NaN` equals nothing, not even itself
    if label == label
        return get(groups, _group_key(label), Int[])
    end
    return Int[]
end

@recipe function f(
        ::Type{Val{:boxplot}},
        x,
        y,
        z;
        notch = false,
        whisker_range = 1.5,
        outliers = true,
        whisker_width = :half,
        sort_labels_by = identity,
        xshift = 0.0,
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
    texts = String[]
    # a `missing` label among strings arrives as `NaN`
    glabels = sort(filter(!isequal(NaN), collect(unique(x))))
    warning = false
    outliers_x, outliers_y = zeros(0), zeros(0)
    bw = plotattributes[:bar_width]
    isnothing(bw) && (bw = 0.8)
    @assert whisker_width ≡ :match || whisker_width ≡ :half || whisker_width ≥ 0 "whisker_width must be :match, :half, or a positive number"
    ww = whisker_width ≡ :match ? bw : whisker_width ≡ :half ? bw / 2 : whisker_width
    if whisker_range isa Tuple
        length(whisker_range) == 2 && 0 ≤ first(whisker_range) ≤ last(whisker_range) ≤ 1 ||
            throw(ArgumentError("whisker_range as a tuple takes two quantiles between 0 and 1, as (0.05, 0.95)"))
    end
    wts = plotattributes[:weights]
    groups = points_by_group(x, length(y))
    for (i, glabel) in enumerate(sort(glabels; by = sort_labels_by))
        # filter y
        inds = filter(i -> isfinite(y[i]), group_points(groups, glabel))
        values = y[inds]
        isempty(values) && continue
        sample_quantile(p) = wts ≡ nothing ? quantile(values, p) : quantile(values, weights(wts[inds]), p)

        # compute quantiles
        q1, q2, q3, q4, q5 = sample_quantile(range(0, stop = 1, length = 5))

        # notch
        n = notch_width(q2, q4, length(values))

        # warn on inverted notches?
        if notch && !warning && ((q2 > (q3 - n)) || (q4 < (q3 + n)))
            @warn("Boxplot's notch went outside hinges. Set notch to false.")
            warning = true # Show the warning only one time
        end

        # make the shape
        center = PlotsBase.discrete_value!(plotattributes, :x, glabel)[1] + xshift
        hw = 0.5 * PlotsBase.Commons._getvalue(bw, i) # Box width
        HW = 0.5 * PlotsBase.Commons._getvalue(ww, i) # Whisker width
        l, m, r = center - hw, center, center + hw
        lw, rw = center - HW, center + HW

        # internal nodes for notches
        L, R = center - 0.5 * hw, center + 0.5 * hw

        # outliers
        if whisker_range isa Tuple
            lo, hi = sample_quantile(collect(whisker_range))
            q1, q5 = min(lo, q2), max(hi, q4) # whiskers cannot be inside the box
            if outliers
                outside = filter(v -> v < q1 || v > q5, values)
                append!(outliers_y, outside)
                append!(outliers_x, fill(center, length(outside)))
            end
        elseif Float64(whisker_range) != 0.0  # if the range is 0.0, the whiskers will extend to the data
            limit = whisker_range * (q4 - q2)
            inside = Float64[]
            for value in values
                if (value < (q2 - limit)) || (value > (q4 + limit))
                    if outliers
                        push!(outliers_y, value)
                        push!(outliers_x, center)
                    end
                else
                    push!(inside, value)
                end
            end
            # change q1 and q5 to show outliers
            # using maximum and minimum values inside the limits
            q1, q5 = PlotsBase.ignorenan_extrema(inside)
            q1, q5 = (min(q1, q2), max(q4, q5)) # whiskers cannot be inside the box
        end
        # Box
        push!(xsegs, m, lw, rw, m, m)       # lower T
        push!(ysegs, q1, q1, q1, q1, q2)    # lower T
        push!(
            texts,
            "Lower fence: $q1",
            "Lower fence: $q1",
            "Lower fence: $q1",
            "Lower fence: $q1",
            "Q1: $q2",
            "",
        )

        if notch
            push!(xsegs, r, r, R, L, l, l, r, r) # lower box
            push!(xsegs, r, r, l, l, L, R, r, r) # upper box

            push!(ysegs, q2, q3 - n, q3, q3, q3 - n, q2, q2, q3 - n) # lower box
            push!(
                texts,
                "Q1: $q2",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Q1: $q2",
                "Q1: $q2",
                "Median: $q3 ± $n",
                "",
            )

            push!(ysegs, q3 + n, q4, q4, q3 + n, q3, q3, q3 + n, q4) # upper box
            push!(
                texts,
                "Median: $q3 ± $n",
                "Q3: $q4",
                "Q3: $q4",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Median: $q3 ± $n",
                "Q3: $q4",
                "",
            )
        else
            push!(xsegs, r, r, l, l, r, r)         # lower box
            push!(xsegs, r, l, l, r, r, m)         # upper box
            push!(ysegs, q2, q3, q3, q2, q2, q3)   # lower box
            push!(
                texts,
                "Q1: $q2",
                "Median: $q3",
                "Median: $q3",
                "Q1: $q2",
                "Q1: $q2",
                "Median: $q3",
                "",
            )
            push!(ysegs, q4, q4, q3, q3, q4, q4)   # upper box
            push!(
                texts,
                "Q3: $q4",
                "Q3: $q4",
                "Median: $q3",
                "Median: $q3",
                "Q3: $q4",
                "Q3: $q4",
                "",
            )
        end

        push!(xsegs, m, lw, rw, m, m)             # upper T
        push!(ysegs, q5, q5, q5, q5, q4)          # upper T
        push!(
            texts,
            "Upper fence: $q5",
            "Upper fence: $q5",
            "Upper fence: $q5",
            "Upper fence: $q5",
            "Q3: $q4",
            "",
        )
    end

    @series begin
        # To prevent linecolor equal to fillcolor (It makes the median visible)
        if plotattributes[:linecolor] == plotattributes[:fillcolor]
            plotattributes[:linecolor] = plotattributes[:markerstrokecolor]
        end
        seriestype := :shape
        x := xsegs.pts
        y := ysegs.pts
        ()
    end

    # Outliers
    if outliers && !isempty(outliers)
        @series begin
            primary := false
            seriestype := :scatter
            if get!(plotattributes, :markershape, :circle) ≡ :none
                plotattributes[:markershape] = :circle
            end

            fillrange := nothing
            x := outliers_x
            y := outliers_y
            ()
        end
    end

    # Hover
    primary := false
    seriestype := :path
    marker := false
    if PlotsBase.is_attr_supported(PlotsBase.backend(), :hover)
        hover := texts
    end
    linewidth := 0
    x := xsegs.pts
    y := ysegs.pts
    ()
end

PlotsBase.@deps boxplot shape scatter

"""
    boxplot(x, y)
    boxplot!(x, y)

Make a box and whisker plot.

# Keyword arguments
- `notch`: Bool. Notch the box plot? (false)
- `whisker_range`: Real or Tuple. Whiskers extend `whisker_range`*IQR below the first quartile
           and above the third quartile. A tuple of two quantiles, as `(0.05, 0.95)`, ends the whiskers at those
           quantiles, or at the box if they lie inside it. Values outside the whiskers are shown as outliers (1.5)
- `outliers`: Bool. Show outliers? (true)
- `whisker_width`: Real or Symbol. Length of whiskers; the options are `:match` to match the box width, `:half`, or a number to indicate the total length. (:half)
- `weights`: weights of the observations, for the quartiles and the median, which are StatsBase's weighted `quantile`s,
  where the weight of the smallest value does not count. (nothing)

# Example
```julia-repl
julia> using Plots, StatsPlots
julia> boxplot(repeat([1,2,3],outer=100),randn(300))
```
"""
@shorthands boxplot

# ------------------------------------------------------------------------------
# Grouped Boxplot

"""
    groupedboxplot(x, y; kw...)
    groupedboxplot!(x, y; kw...)
    groupedboxplot(y; kw...)

Draw `boxplot`s for several groups side by side at each position of `x`. The groups are given by `group`, and `x` and `y` are given as for `groupedbar`.

# Keyword arguments
- `spacing = 0.1`: fraction of each group's slot left empty between boxes, between 0 and 1.
- `bar_width`: total width of the groups at one position; defaults to 0.8 times the spacing of `x` (0.8 for non-numeric `x`).
- other keywords are passed on to `boxplot`.

# Example
```julia
using Plots, StatsPlots
n = 60
groupedboxplot(repeat(["a", "b", "c"], outer = n), randn(3n), group = repeat(1:2, inner = 3, outer = n ÷ 2))
```
"""
@userplot GroupedBoxplot

recipetype(::Val{:groupedboxplot}, args...) = GroupedBoxplot(args)

@recipe function f(g::GroupedBoxplot; spacing = 0.1)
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

    seriestype := :boxplot
    x, y
end

PlotsBase.@deps groupedboxplot boxplot
