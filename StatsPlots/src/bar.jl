"""
    groupedbar(x, y; kw...)
    groupedbar!(x, y; kw...)
    groupedbar(y; kw...)

Draw grouped bars. Each row of the matrix `y` is one position on the x axis (given by `x`, or `1:size(y, 1)` if omitted) and each column is one group (series), drawn side by side or stacked.
A vector `y` is a single group. With `group`, the values in `y` are split into one column per group.

# Keyword arguments
- `bar_position = :dodge`: `:dodge` draws the groups side by side, `:stack` stacks them.
- `spacing = 0`: fraction of each group's slot left empty between the bars of a group (for `:dodge`), between 0 and 1.
- `bar_width`: total width of a group of bars; defaults to 0.8 times the spacing of `x` (0.8 for non-numeric `x`).

# Example
```julia
using Plots, StatsPlots
groupedbar(rand(5, 3), bar_position = :stack)
groupedbar(["a", "b", "c"], rand(3, 2), spacing = 0.1)
```
"""
@userplot GroupedBar

recipetype(::Val{:groupedbar}, args...) = GroupedBar(args)

PlotsBase.group_as_matrix(g::GroupedBar) = true  # COV_EXCL_LINE

grouped_xy(x::AbstractVector, y::AbstractArray) = x, y
grouped_xy(y::AbstractArray) = 1:size(y, 1), y

# the subplot of each of the `n` series of a call, as they are assigned once the recipe is done
function series_subplots(plotattributes, n)
    sps = get(plotattributes, :subplot, :auto)
    if sps ≡ :auto
        plt = plotattributes[:plot_object]
        layout = get(plotattributes, :layout, plt[:layout])
        # a `:` in the layout makes a subplot for each series
        sps = 1:(plt.init ? length(plt) : layout isa Tuple && any(==(:), layout) ? n : PlotsBase.layout_attrs(layout)[2])
    end
    return [sps isa AbstractArray ? PlotsBase.RecipesBase.cycle(vec(sps))[i] : sps for i in 1:n]
end

@recipe function f(g::GroupedBar; spacing = 0)
    x, y = grouped_xy(g.args...)
    if y isa AbstractVector
        y = reshape(y, :, 1)
    end

    nr, nc = size(y)
    isstack = pop!(plotattributes, :bar_position, :dodge) ≡ :stack
    isylog = pop!(plotattributes, :yscale, :identity) ∈ (:log10, :log)
    the_ylims = get(plotattributes, :ylims, (-Inf, Inf))

    # extract xnums and set default bar width.
    # might need to set xticks as well
    xnums = if eltype(x) <: Number
        xdiff = length(x) > 1 ? mean(diff(x)) : 1
        bar_width --> 0.8 * xdiff
        x
    else
        bar_width --> 0.8
        ux = unique(x)
        xnums = (1:length(ux)) .- 0.5
        fmt = get(plotattributes, :xformatter, nothing)
        xticks --> (xnums, fmt isa Function ? map(fmt, ux) : ux)
        xnums
    end
    @assert length(xnums) == nr

    # compute the x centers.  for dodge, make a matrix for each column
    sps = series_subplots(plotattributes, nc)
    x = if isstack
        xnums
    else
        # each subplot shares the width among its own columns
        nslots = [count(==(sps[c]), sps) for c in 1:nc]
        slot = [count(==(sps[c]), sps[1:c]) for c in 1:nc]
        bws = [PlotsBase.Commons._getvalue(plotattributes[:bar_width], r) / nslots[c] for r in 1:nr, c in 1:nc]
        bar_width := bws .* clamp(1 - spacing, 0, 1)
        xnums .+ bws .* (slot' .- 0.5 .- nslots' ./ 2)
    end

    fill_bottom = if isylog
        heights = [v for v in skipmissing(y) if isfinite(v)]
        bottom = isempty(heights) ? 0.01 : minimum(heights) / 100
        if isfinite(the_ylims[1])
            min(bottom, the_ylims[1])
        else
            bottom
        end
    else
        0
    end
    # compute fillrange
    y, fr =
        isstack ? groupedbar_fillrange(y, sps) :
        (y, get(plotattributes, :fillrange, fill_bottom))
    if isylog
        if fr isa AbstractArray
            replace!(fr, 0 => fill_bottom)
        elseif fr == 0
            fr = fill_bottom
        end
    end
    fillrange := fr

    seriestype := :bar
    x, y
end

# stacks the columns of each subplot apart from those of the others
function groupedbar_fillrange(y, sps)
    top, fr = zeros(size(y, 1), size(y, 2)), zeros(size(y, 1), size(y, 2))
    for sp in unique(sps)
        cols = findall(==(sp), sps)
        top[:, cols], fr[:, cols] = groupedbar_fillrange(y[:, cols])
    end
    return top, fr
end

function groupedbar_fillrange(y)
    nr, nc = size(y)
    # bar series fills from y[nr, nc] to fr[nr, nc], y .≥ fr
    fr = zeros(nr, nc)
    y = coalesce.(y, 0)
    y[.!isfinite.(y)] .= 0
    for r in 1:nr
        y_neg = 0
        # upper & lower bounds for positive bar
        y_pos = sum([e for e in y[r, :] if e > 0])
        # division subtract towards 0
        for c in 1:nc
            el = y[r, c]
            if el ≥ 0
                y[r, c] = y_pos
                y_pos -= el
                fr[r, c] = y_pos
            else
                fr[r, c] = y_neg
                y_neg += el
                y[r, c] = y_neg
            end
        end
    end
    return y, fr
end
