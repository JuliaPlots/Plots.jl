@add_attributes subplot struct Legend
    background_color = :match
    foreground_color = :match
    position = :best
    title = nothing
    font::Font = font(8)
    title_font::Font = font(11)
    column = 1
    order = :normal
    markersize = :auto
    linewidth = :auto
    rotation = 0
end :match = (
    :legend_font_family,
    :legend_font_color,
    :legend_font_weight,
    :legend_title_font_family,
    :legend_title_font_color,
    :legend_title_font_weight,
)

"""
```julia
legend_pos_from_angle(theta, xmin, xcenter, xmax, ymin, ycenter, ymax)
```

Return `(x,y)` at an angle `theta` degrees from
`(xcenter,ycenter)` on a rectangle defined by (`xmin`, `xmax`, `ymin`, `ymax`).
"""
function legend_pos_from_angle(theta, xmin, xcenter, xmax, ymin, ycenter, ymax)
    (s, c) = sincosd(theta)
    x = c < 0 ? (xmin - xcenter) / c : (xmax - xcenter) / c
    y = s < 0 ? (ymin - ycenter) / s : (ymax - ycenter) / s
    A = min(x, y)
    return (xcenter + A * c, ycenter + A * s)
end

"Split continuous range `[-1,1]` evenly into an integer `[1,2,3]`."
function legend_anchor_index(x)
    x < -1 // 3 && return 1
    x < 1 // 3 && return 2
    return 3
end

"""
Turn legend argument into a (theta, :inner) or (theta, :outer) tuple.
For backends where legend position is given in normal coordinates (0,0) -- (1,1),
so :topleft exactly corresponds to (45, :inner) etc.

If `leg` is a (::Real,::Real) tuple, keep it as is.
"""
# the size of the marker in the legend key of a series: from the legend font, that of the series, or the one given
legend_markersize(sp, series) = if (s = sp[:legend_markersize]) ≡ :auto
    0.8sp[:legend_font_size]
else
    s ≡ :series ? first(Commons._getvalue(series[:markersize])) : s
end

# the width of the line in the legend key of a series, `auto` being that of the backend. A series without a line gets none
legend_linewidth(sp, series, auto) = if (w = sp[:legend_linewidth]) ≡ :auto
    auto
else
    lw = get_linewidth(series)
    w ≡ :series ? lw : lw > 0 ? w : 0
end

legend_angle(leg::Real) = (leg, :inner)
legend_angle(leg::Tuple{S, T}) where {S <: Real, T <: Real} = leg
legend_angle(leg::Tuple{S, Symbol}) where {S <: Real} = leg
legend_angle(::NamedTuple) = (45, :inner)
legend_angle(leg::Symbol) = get(
    (
        topleft = (135, :inner),
        top = (90, :inner),
        topright = (45, :inner),
        left = (180, :inner),
        right = (0, :inner),
        bottomleft = (225, :inner),
        bottom = (270, :inner),
        bottomright = (315, :inner),
        outertopleft = (135, :outer),
        outertop = (90, :outer),
        outertopright = (45, :outer),
        outerleft = (180, :outer),
        outerright = (0, :outer),
        outerbottomleft = (225, :outer),
        outerbottom = (270, :outer),
        outerbottomright = (315, :outer),
    ),
    leg,
    (45, :inner),
)

"""
    legend_ncols(sp, n)

The number of columns of a legend with `n` entries, from `sp[:legend_column]`: `-1` puts every
entry in one row, more columns than entries is one row, and `0` or below `-1` is one column.
"""
function legend_ncols(sp, n)
    (c = sp[:legend_column]) == -1 && return max(n, 1)
    return if c > n > 0
        @maxlog_warn "n° of legend_column=$c is larger than n° of series=$n"
        n
    elseif c < 1
        @maxlog_warn "n° of legend_column=$c has undefined behaviour. Assuming vertical layout."
        1
    else
        c
    end
end

# a subplot and its twins asking for the same legend position share one legend, drawn with the last of them
legend_group(sp) = filter(s -> s[:legend_position] == sp[:legend_position], twins(sp))

"""
    legend_series_list(sp)

The series in the legend of `sp`, in the order of `sp[:legend_order]`: `:normal`, `:reversed`,
or a permutation of the entries such as `[3, 1, 2]`. A subplot and its twins at the same `legend_position` share
one legend, which lists the series of all of them and is drawn with the last twin.
"""
function legend_series_list(sp)
    group = legend_group(sp)
    sp ≡ last(group) || return Series[]
    series = filter(should_add_to_legend, mapreduce(series_list, vcat, group))
    (order = sp[:legend_order]) ≡ :normal && return series
    order ≡ :reversed && return reverse(series)
    order isa AVec{<:Integer} && length(order) == length(series) && isperm(order) &&
        return series[order]
    @maxlog_warn "legend_order=$order is not a permutation of the $(length(series)) legend entries. Assuming `:normal`."
    return series
end

Commons._initial_sp_fontsizes[:legend_font_size] =
    _subplot_defaults[:legend_font_size]
Commons._initial_sp_fontsizes[:legend_title_font_size] =
    _subplot_defaults[:legend_title_font_size]
Commons._initial_fontsizes[:legend_font_size] =
    _subplot_defaults[:legend_font_size]
Commons._initial_fontsizes[:legend_title_font_size] =
    _subplot_defaults[:legend_title_font_size]

# the color of the legend key of contour lines colored by their levels: that of their mean level, or of the middle of
# the color limits when the levels are a count
function contour_key_color(series, clims)
    lc = series[:linecolor]
    lc isa PlotUtils.ColorGradient || return lc
    lv = series[:levels]
    return get(lc, lv isa AbstractVector ? Statistics.mean(lv) : sum(clims) / 2, clims)
end

# the error bars added for the `xerror` and `yerror` of a series, which cross its legend key
errorbar_series(series) = filter(series_list(series[:subplot])) do s
    !s[:primary] && s[:series_plotindex] == series[:series_plotindex] && s[:markershape] in (:hline, :vline)
end
