module Colorbars

export colorbar_style, update_clims, hascolorbar, colorbar_border, colorbar_tick_line
export get_colorbar_ticks, _update_subplot_colorbars

import ..Surfaces
import ..NaNMath
import ..Ticks

using ..Subplots: Subplot, series_list
using ..DataSeries
using ..Commons

Commons.get_clims(series::Series)::Tuple{Float64, Float64} =
    haskey(series.plotattributes, :clims_calculated) ?
    series[:clims_calculated]::Tuple{Float64, Float64} : update_clims(series)

Commons.get_clims(sp::Subplot)::Tuple{Float64, Float64} =
    haskey(sp.attr, :clims_calculated) ? sp[:clims_calculated] : update_clims(sp)

Commons.get_clims(sp::Subplot, series::Series)::Tuple{Float64, Float64} =
    series[:colorbar_entry] ? Commons.get_clims(sp) : Commons.get_clims(series)

# for the attributes of a series, as PGFPlotsX passes to `get_markercolor` and the like
function Commons.get_clims(sp::Subplot, plotattributes::AbstractDict)
    clims = Commons.get_clims(sp)  # which computes the range of each series
    return plotattributes[:colorbar_entry] ? clims : plotattributes[:clims_calculated]
end

# these functions return an operator for use in `update_clims`
process_clims(lims::Tuple{<:Number, <:Number}) =
    (zlims -> ifelse.(isfinite.(lims), lims, zlims)) ∘ Commons.ignorenan_extrema
process_clims(s::Union{Symbol, Nothing, Missing}) = Commons.ignorenan_extrema
# don't specialize on ::Function otherwise python functions won't work
process_clims(f) = f

function update_clims(sp::Subplot, op = process_clims(sp[:clims]))::Tuple{Float64, Float64}
    zmin, zmax = Inf, -Inf
    for series in series_list(sp)
        if series[:colorbar_entry]::Bool
            # Avoid calling the inner `update_clims` if at all possible; dynamic dispatch hell
            zmin, zmax = if (series[:seriestype] ∈ Commons._z_colored_series && series[:z] ≢ nothing) ||
                    series[:line_z] ≢ nothing ||
                    series[:marker_z] ≢ nothing ||
                    series[:fill_z] ≢ nothing
                _update_clims(zmin, zmax, update_clims(series, op)...)
            else
                _update_clims(zmin, zmax, NaN, NaN)
            end
        else
            update_clims(series)  # a series left out of the colorbar keeps its own range
        end
    end
    return sp[:clims_calculated] = _finish_clims(zmin, zmax)
end

function update_clims(
        sp::Subplot,
        series::Series,
        op = process_clims(sp[:clims]),
    )::Tuple{Float64, Float64}
    zmin, zmax = Commons.get_clims(sp)
    if series[:colorbar_entry]::Bool
        zmin, zmax = _update_clims(zmin, zmax, update_clims(series, op)...)
    else
        update_clims(series)
    end
    return sp[:clims_calculated] = _finish_clims(zmin, zmax)
end

"""
    update_clims(::Series, op=PlotsBase.ignorenan_extrema)
Finds the limits for the colorbar by taking the "z-values" for the series and passing them into `op`,
which must return the tuple `(zmin, zmax)`. The default op is the extrema of the finite
values of the input. The value is stored as a series property, which is retrieved by `get_clims`.
"""
function update_clims(series::Series, op = Commons.ignorenan_extrema)::Tuple{Float64, Float64}
    zmin, zmax = Inf, -Inf

    # keeping this unrolled has higher performance
    if series[:seriestype] ∈ Commons._z_colored_series && series[:z] ≢ nothing && !_colored_by_fill_z(series)
        zmin, zmax = update_clims(zmin, zmax, series[:z], op)
    end
    if series[:line_z] ≢ nothing
        zmin, zmax = update_clims(zmin, zmax, series[:line_z], op)
    end
    if series[:marker_z] ≢ nothing
        zmin, zmax = update_clims(zmin, zmax, series[:marker_z], op)
    end
    if series[:fill_z] ≢ nothing
        zmin, zmax = update_clims(zmin, zmax, series[:fill_z], op)
    end
    return series[:clims_calculated] = _finish_clims(zmin, zmax)
end

# whether `backend` colors a surface over a grid of size `zsize` by a `fill_z` of size `wsize`, instead of by `z`
colors_surface_by_fill_z(backend, zsize, wsize) = false  # COV_EXCL_LINE

function _colored_by_fill_z(series::Series)
    series[:seriestype] ≡ :surface && (w = series[:fill_z]) ≢ nothing || return false
    z = series[:z]
    return length(size(z)) == 2 && colors_surface_by_fill_z(series[:subplot].plt.backend, size(z), size(w))
end

update_clims(zmin, zmax, vals::Surfaces.AbstractSurface, op)::Tuple{Float64, Float64} =
    update_clims(zmin, zmax, vals.surf, op)
update_clims(zmin, zmax, vals::Any, op)::Tuple{Float64, Float64} =
    _update_clims(zmin, zmax, op(vals)...)
update_clims(zmin, zmax, ::Nothing, ::Any)::Tuple{Float64, Float64} = zmin, zmax

_update_clims(zmin, zmax, emin, emax) = NaNMath.min(zmin, emin), NaNMath.max(zmax, emax)

# values which only differ by rounding errors count as a single value
function _finish_clims(zmin, zmax)
    zmin ≤ zmax || return NaN, NaN
    z = abs(zmin) > abs(zmax) ? zmin : zmax
    return isfinite(z) && zmax - zmin ≤ 64eps(z) ? (z, z) : (zmin, zmax)
end

@enum ColorbarStyle cbar_gradient cbar_fill cbar_lines

function colorbar_style(series::Series)
    colorbar_entry = series[:colorbar_entry]
    if !(colorbar_entry isa Bool)
        @maxlog_warn "Non-boolean colorbar_entry ignored."
        colorbar_entry = true
    end

    return if !colorbar_entry
        nothing
    elseif isfilledcontour(series)
        cbar_fill
    elseif iscontour(series)
        cbar_lines
    elseif series[:seriestype] ∈ (:heatmap, :surface) ||
            any(series[z] ≢ nothing for z in (:marker_z, :line_z, :fill_z))
        cbar_gradient
    else
        nothing
    end
end

"""
    colorbar_border(sp::Subplot)

Resolve the border (frame) drawn around the colorbar of `sp` into a `(color, width)` tuple.

`width` is `:auto` whenever the backend should keep its own default: this is the case when
neither `colorbar_border_width` nor `colorbar_border_color` were set. Setting the color alone
is enough to request a border, which then defaults to a width of `1`.
"""
function colorbar_border(sp::Subplot)
    width = sp[:colorbar_border_width]
    width ≡ :auto && sp.attr[:colorbar_border_color] ≢ :match && (width = 1)
    return sp[:colorbar_border_color], width
end

"""
    colorbar_extends(sp::Subplot)

Whether the colorbar has a pointed end below and above, as `(lower, upper)`. With `colorbar_extend = :auto` these are the
ends which colored values go beyond.
"""
function colorbar_extends(sp::Subplot)
    extend = sp[:colorbar_extend]
    extend in (:auto, :neither, :min, :max, :both) || throw(
        ArgumentError("`colorbar_extend` takes `:auto`, `:neither`, `:min`, `:max` or `:both`, not $(repr(extend))"),
    )
    if extend ≡ :auto
        sp[:clims] isa Union{Symbol, Nothing, Missing} && return false, false  # the limits are those of the values
        lo, hi = Commons.get_clims(sp)
        zmin, zmax = Inf, -Inf
        for vals in _colored_values(filter(s -> s[:colorbar_entry], series_list(sp)))
            zmin, zmax = update_clims(zmin, zmax, vals, Commons.ignorenan_extrema)
        end
        return zmin < lo, zmax > hi
    end
    return extend in (:min, :both), extend in (:max, :both)
end

"""
    colorbar_tick_line(sp::Subplot)

Resolve the tick marks of the colorbar of `sp` into a `(color, width)` tuple.

`width` is `:auto` whenever the backend should keep its own default, which is the case when neither
`colorbar_tick_line_width` nor `colorbar_tick_color` were set. Setting the color alone is enough to
request styled tick marks, which then default to a width of `1`.
"""
function colorbar_tick_line(sp::Subplot)
    width = sp[:colorbar_tick_line_width]
    width ≡ :auto && sp.attr[:colorbar_tick_color] ≢ :match && (width = 1)
    return sp[:colorbar_tick_color], width
end

hascolorbar(series::Series) = colorbar_style(series) ≢ nothing
hascolorbar(sp::Subplot) =
    sp[:colorbar] ≢ :none && any(hascolorbar(s) for s in series_list(sp))

# the values which color `series`
_colored_values(series) = [
    s[attr] for s in series for attr in (:z, :line_z, :marker_z, :fill_z) if
        s[attr] ≢ nothing && (attr ≢ :z || s[:seriestype] ∈ Commons._z_colored_series && !_colored_by_fill_z(s))
]

# `clims` with the smallest or largest positive colored value in place of a limit at or below zero, for a log color scale
function positive_clims(sp::Subplot, (lo, hi), series::Series...)
    colored = if !isempty(series) && !only(series)[:colorbar_entry]
        series
    else
        filter(s -> s[:colorbar_entry], series_list(sp))
    end
    values = _colored_values(colored)
    isempty(values) && return lo, hi  # nothing to color
    zmin, zmax = Inf, -Inf
    for vals in values, v in (vals isa Surfaces.AbstractSurface ? vals.surf : vals)
        isfinite(v) && v > 0 && ((zmin, zmax) = (min(zmin, v), max(zmax, v)))
    end
    zmin ≤ zmax || throw(
        DomainError((lo, hi), "Non-finite value in colorbar limits. Please provide explicit limits via `clims`."),
    )
    lo > 0 || (lo = zmin)
    hi > 0 || (hi = zmax)
    return lo < hi ? (lo, hi) : (lo / 2, 2lo)
end

function get_colorbar_ticks(
        sp::Subplot;
        update = true, formatter = sp[:colorbar_formatter], clims = Commons.get_clims(sp),
    )
    # the colorbar has nowhere to write an offset
    formatter ≡ :offset && (formatter = :auto)
    if update || !haskey(sp.attr, :colorbar_optimized_ticks)
        ticks = Ticks._transform_ticks(sp[:colorbar_ticks], sp[:colorbar_title])
        cvals = sp[:colorbar_continuous_values]
        dvals = sp[:colorbar_discrete_values]
        scale = sp[:colorbar_scale]
        sp.attr[:colorbar_optimized_ticks] = Base.ScopedValues.@with PlotsBase.TICK_LABEL_BACKEND => sp.plt.backend Commons.get_ticks(
            ticks, cvals, dvals, clims, scale, formatter,
        )
    end
    return sp.attr[:colorbar_optimized_ticks]
end

# dynamic callback from the pipeline if needed
_update_subplot_colorbars(sp::Subplot) = update_clims(sp)
_update_subplot_colorbars(sp::Subplot, series::Series) = update_clims(sp, series)

end
