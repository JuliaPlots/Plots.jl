module Axes

export Axis, Extrema, tickfont, guidefont, limits_modifiers, scale_inverse_scale_func
export sort_3d_axes, axes_letters, process_axis_arg!, has_ticks, get_axis, get_guide, axis_spans

import ..PlotsBase: PlotsBase, Subplot, DefaultsDict
using Latexify: latexify

using ..RecipesPipeline
using ..Commons
using ..Ticks
using ..Fonts
using ..Dates

const default_widen_factor = Ref(1.06)

"modifiers accepted by the `limits_modifiers` axis attribute"
const _limits_modifier_names = (:widen, :round, :symmetric)
const _widen_seriestypes = (
    :line,
    :path,
    :steppre,
    :stepmid,
    :steppost,
    :sticks,
    :scatter,
    :barbins,
    :barhist,
    :histogram,
    :scatterbins,
    :scatterhist,
    :stepbins,
    :stephist,
    :bins2d,
    :histogram2d,
    :bar,
    :shape,
    :path3d,
    :scatter3d,
)

"simple wrapper around a KW so we can hold all attributes pertaining to the axis in one place"
mutable struct Axis
    sps::Vector{Subplot}
    plotattributes::DefaultsDict
end

function Axis(sp::Subplot, letter::Symbol, args...; kw...)
    explicit = KW(
        :letter => letter,
        :extrema => Extrema(),
        :discrete_map => Dict(),   # map discrete values to discrete indices
        :continuous_values => zeros(0),
        :discrete_values => [],
        :formatted => nothing,  # the formatter and inverse of the type the data was given in
        :use_minor => false,
        :show => true,  # show or hide the axis? (useful for linked subplots)
    )

    attr = DefaultsDict(explicit, Commons._axis_defaults_byletter[letter])

    # update the defaults
    return PlotsBase.attr!(Axis([sp], attr), args...; kw...)
end

"properly retrieve from axis.attr, passing `:match` to the correct key"
Base.getindex(axis::Axis, k::Symbol) =
if (v = axis.plotattributes[k]) ≡ :match
    if haskey(Commons._match_map2, k)
        axis.sps[1][Commons._match_map2[k]]
    else
        axis[Commons._match_map[k]]
    end
else
    v
end
Base.setindex!(axis::Axis, v, k::Symbol) = (axis.plotattributes[k] = v)
Base.get(axis::Axis, k::Symbol, v) = get(axis.plotattributes, k, v)

mutable struct Extrema
    emin::Float64
    emax::Float64
end

Extrema() = Extrema(Inf, -Inf)

sort_3d_axes(x, y, z, letter) =
if letter ≡ :x
    x, y, z
elseif letter ≡ :y
    y, x, z
else
    z, y, x
end

axes_letters(sp, letter) =
if RecipesPipeline.is3d(sp)
    sort_3d_axes(:x, :y, :z, letter)
else
    letter ≡ :x ? (:x, :y) : (:y, :x)
end

scale_inverse_scale_func(scale::Symbol) = (
    RecipesPipeline.scale_func(scale),
    RecipesPipeline.inverse_scale_func(scale),
    scale ≡ :identity,
)
function get_axis(sp::Subplot, letter::Symbol)
    axissym = get_attr_symbol(letter, :axis)
    return if haskey(sp.attr, axissym)
        sp.attr[axissym]
    else
        sp.attr[axissym] = Axis(sp, letter)
    end::Axis
end

"""
Expand `(amin, amax)` so that the `n` ticks requested by `ticks = n::Int` fit: `get_ticks`
lays them out over the unexpanded limits, hence they are always within the span returned here.
"""
function expand_limits_to_ticks(amin, amax, n::Int, scale::Symbol)
    sf, invsf, _ = scale_inverse_scale_func(scale)
    smin, smax = sf(amin), sf(amax)
    (isfinite(smin) && isfinite(smax)) || return amin, amax
    _, viewmin, viewmax = optimize_int_ticks(smin, smax, n; scale)
    lmin, lmax = invsf(viewmin), invsf(viewmax)
    # only ever widen, so that no data can be hidden by the expansion
    return (
        isfinite(lmin) ? min(amin, lmin) : amin, isfinite(lmax) ? max(amax, lmax) : amax,
    )
end

# whether `axis_limits` expands the limits to the ticks of `ticks = n`
widens_to_ticks(axis) =
    !(process_limits(axis[:lims], axis) isa Tuple) && !ispolar(axis.sps[1]) &&
    (n = axis[:ticks]) isa Int && n > 0 && isempty(axis[:discrete_values])

function Commons.axis_limits(
        sp,
        letter,
        modifiers = limits_modifiers(get_axis(sp, letter)),
        consider_aspect = true;
        expand_int_ticks = true,
    )
    axis = get_axis(sp, letter)
    ex = fit_visible_extrema(sp, axis, letter)
    amin, amax = ex.emin, ex.emax
    lims = process_limits(axis[:lims], axis)
    lims ≡ nothing && warn_invalid_limits(axis[:lims], letter)

    if (has_user_lims = lims isa Tuple)
        lmin, lmax = lims
        if lmin isa Number && isfinite(lmin)
            amin = lmin
        elseif lmin isa Symbol
            lmin ≡ :auto || @maxlog_warn "Invalid min $(letter)limit" lmin
        end
        if lmax isa Number && isfinite(lmax)
            amax = lmax
        elseif lmax isa Symbol
            lmax ≡ :auto || @maxlog_warn "Invalid max $(letter)limit" lmax
        end
    end
    # a log axis can't reach 0, so from limits down there it starts at the data, as with `:auto` ones
    if axis[:scale] in _log_scales && amin ≤ 0 < amax
        amin = 0 < ex.emin < amax ? ex.emin : amax / 10
    end
    if amax ≤ amin && isfinite(amin)
        amax = amin + 1.0
    end
    if !isfinite(amin) && !isfinite(amax)
        # with no data, a range a log axis can show too
        amin, amax = axis[:scale] ≡ :identity ? (zero(amin), one(amax)) : (one(amin), 10one(amax))
    end
    chain = limits_modifiers(axis, modifiers)
    if ispolar(axis.sps[1])
        if axis[:letter] ≡ :x
            amin, amax = 0, 2π
        elseif lims ≡ :auto
            # widen max radius so ticks dont overlap with theta axis, a log radius starts at the data
            amin, amax = axis[:scale] in _log_scales ? amin : 0, amax + 0.1abs(amax - amin)
        end
    else
        for m in pairs(chain)  # applied left to right
            amin, amax = apply_limits_modifier(amin, amax, m, axis[:scale])
        end
    end

    if expand_int_ticks && widens_to_ticks(axis)
        amin, amax = expand_limits_to_ticks(amin, amax, axis[:ticks], axis[:scale])
    end

    if !has_user_lims && consider_aspect && letter in (:x, :y)
        # a linked axis takes the aspect ratio of each subplot it is shared by, a twin's that of its parent
        for s in axis.sps
            PlotsBase.istwin(s) && s.parent in axis.sps && continue
            # one with limits of its own keeps them, and narrows its plot area to the ratio instead. Not for
            # its twins, which share the plot area
            has_own_limits(s, letter) && !(PlotsBase.istwin(sp) && sp.parent ≡ s) && continue
            amin, amax = widen_to_aspect_ratio(s, letter, amin, amax)
        end
    end

    return amin, amax
end

# the window of the other axis, when it has numeric limits and this axis has an `:auto` one
function _visible_window(sp, axis, letter)
    letter in (:x, :y) && length(axis.sps) == 1 && !ispolar(sp) || return nothing
    lims = process_limits(axis[:lims], axis)
    (lims ≡ :auto || (lims isa Tuple && :auto in lims)) || return nothing
    oletter = letter ≡ :x ? :y : :x
    oaxis = get_axis(sp, oletter)
    olims = process_limits(oaxis[:lims], oaxis)
    olims isa Tuple || return nothing
    lo, hi = map(l -> l isa Real && isfinite(l) ? Float64(l) : NaN, olims)
    (isnan(lo) && isnan(hi)) && return nothing
    return oletter, isnan(lo) ? -Inf : lo, isnan(hi) ? Inf : hi
end

# the points inside `lo ≤ g ≤ hi`, and for a path the points where its segments cross the window edges
function _clip_to_window(g, a, lo, hi, path)
    gv, av = Float64[], Float64[]
    for i in eachindex(g, a)
        if lo ≤ g[i] ≤ hi
            push!(gv, g[i]), push!(av, a[i])
        end
        path && i < lastindex(g) || continue
        g1, g2 = g[i], g[i + 1]
        for b in (lo, hi)
            if min(g1, g2) < b < max(g1, g2)
                push!(gv, b), push!(av, a[i] + (a[i + 1] - a[i]) * (b - g1) / (g2 - g1))
            end
        end
    end
    return gv, av
end

# the extrema of the points of paths, steps and scatters inside the window of the other axis (and of the segments
# crossing it), the other series counting as a whole
function fit_visible_extrema(sp, axis, letter)
    win = _visible_window(sp, axis, letter)
    (win ≡ nothing || RecipesPipeline.is3d(sp)) && return axis[:extrema]
    oletter, lo, hi = win
    saved = map(l -> get_axis(sp, l)[:extrema], (:x, :y, :z))
    foreach(l -> get_axis(sp, l)[:extrema] = Extrema(), (:x, :y, :z))
    try
        for series in series_list(sp)
            pa = series.plotattributes
            st = pa[:seriestype]
            x, y = pa[:x], pa[:y]
            if st in (:path, :scatter, :steppre, :stepmid, :steppost) &&
                    x isa AVec{<:Number} && y isa AVec{<:Number} && length(x) == length(y)
                # a backend with native steps still has the given points
                st in (:path, :scatter) || ((x, y) = PlotsBase.step_points(st, x, y))
                g, a = letter ≡ :x ? (y, x) : (x, y)
                gv, av = _clip_to_window(g, a, lo, hi, st ≢ :scatter)
                pa = copy(pa)
                pa[oletter], pa[letter] = gv, av
            end
            PlotsBase._expand_subplot_extrema(sp, pa, st)
        end
        return deepcopy(axis[:extrema])
    finally
        foreach((l, e) -> get_axis(sp, l)[:extrema] = e, (:x, :y, :z), saved)
    end
end

function has_own_limits(sp, letter)
    axis = get_axis(sp, letter)
    return process_limits(axis[:lims], axis) isa Tuple
end

# the subplots in the same column (on x) or row (on y) as `sp`, linked to it, which narrow their plot area to the
# aspect ratio of their own limits, so that `sp`, with none of its own, has to narrow its own to match
function narrowed_links(sp, letter)
    (PlotsBase.istwin(sp) || PlotsBase.has_aspect(sp)) && return []
    f, g = letter ≡ :x ? (PlotsBase.left, PlotsBase.right) : (PlotsBase.top, PlotsBase.bottom)
    pa = PlotsBase.plotarea(sp)
    return filter(get_axis(sp, letter).sps) do s
        s ≢ sp && !PlotsBase.istwin(s) && PlotsBase.has_aspect(s) && has_own_limits(s, letter) &&
            f(PlotsBase.plotarea(s)) == f(pa) && g(PlotsBase.plotarea(s)) == g(pa)
    end
end

# the size an aspect ratio is fitted in, smaller than the plot area if a backend draws in less
aspect_ratio_area(sp) = (a = PlotsBase.plotarea(sp); (PlotsBase.width(a), PlotsBase.height(a)))

function widen_to_aspect_ratio(sp, letter, amin, amax)
    aspect_ratio = get_aspect_ratio(sp)
    (aspect_ratio ≡ :none || RecipesPipeline.is3d(sp)) && return amin, amax
    aspect_ratio = aspect_ratio isa Number ? aspect_ratio : 1
    w, h = aspect_ratio_area(sp)
    plot_ratio = h / w
    dist = amax - amin

    factor = if letter ≡ :x
        ydist, = axis_limits(sp, :y, limits_modifiers(sp[:yaxis]), false) |> collect |> diff
        axis_ratio = aspect_ratio * ydist / dist
        axis_ratio / plot_ratio
    else
        xdist, = axis_limits(sp, :x, limits_modifiers(sp[:xaxis]), false) |> collect |> diff
        axis_ratio = aspect_ratio * dist / xdist
        plot_ratio / axis_ratio
    end

    if factor > 1
        center = (amin + amax) / 2
        lower = center + factor * (amin - center)
        # a log axis cannot reach zero, so the backend narrows the box of the aspect ratio instead
        lower > 0 || get_axis(sp, letter)[:scale] ≡ :identity || return amin, amax
        amin, amax = lower, center + factor * (amax - center)
    end
    return amin, amax
end

"the extent of each axis of a 3D subplot, in the scale it is drawn in"
function axis_spans(sp)
    return map((:x, :y, :z)) do letter
        f, = scale_inverse_scale_func(get_axis(sp, letter)[:scale])
        amin, amax = axis_limits(sp, letter)
        f(amax) - f(amin)
    end
end

warn_invalid_modifier(letter, m) = @maxlog_warn """
Invalid $(letter)limits modifier `$m`, ignored.
Choose from $(_limits_modifier_names), a named tuple such as `(symmetric = true, widen = 1.2)`,
`:auto` or `:none`.
"""

valid_limits_modifier(letter, m::Symbol) =
    m in _limits_modifier_names || (warn_invalid_modifier(letter, m); false)
valid_limits_modifier(letter, m) = (warn_invalid_modifier(letter, m); false)

"""
the chain implied by `limits_modifiers = :auto`: widen, unless limits were given explicitly
or rounded, and only for series types that would otherwise clip at the border
"""
function auto_limits_modifiers(axis::Axis)
    lims = process_limits(axis[:lims], axis)
    lims isa Tuple && return (;)
    for sp in axis.sps, series in series_list(sp)
        series.plotattributes[:seriestype] in _widen_seriestypes && return (widen = true,)
    end
    return (;)
end

"""
    normalize_limits_modifiers(letter, spec)

Validate `spec` and put it in the canonical form: a named tuple of the modifiers that are
switched on, in the order they should be applied, or `:auto`. Warns about, and drops,
anything invalid. `preprocess_attributes!` runs this once so `axis_limits` does not have to.
"""
# `(symmetric = true, widen = 1.2)`: named tuples keep their order, so the chain reads left
# to right, and a modifier that takes a setting carries it as its value
function normalize_limits_modifiers(letter, spec::NamedTuple)
    keep = filter(keys(spec)) do m
        valid_limits_modifier(letter, m) &&
            valid_limits_setting(letter, m, spec[m]) &&
            spec[m] ≢ false
    end
    return NamedTuple{keep}(spec)
end
# a bare modifier name is shorthand for switching it on
normalize_limits_modifiers(letter, spec::Tuple{Vararg{Symbol}}) =
    normalize_limits_modifiers(letter, NamedTuple{spec}(ntuple(_ -> true, length(spec))))
normalize_limits_modifiers(letter, spec::Symbol) =
if spec ≡ :auto
    :auto  # resolved per axis, it depends on the limits and the series types
elseif spec ≡ :none
    (;)
else
    normalize_limits_modifiers(letter, (spec,))
end
normalize_limits_modifiers(::Any, ::Nothing) = (;)
# a row gives each subplot its own, as for the other axis attributes
normalize_limits_modifiers(letter, spec::AbstractMatrix) =
    map(s -> normalize_limits_modifiers(letter, s), spec)
normalize_limits_modifiers(letter, spec) = (warn_invalid_modifier(letter, spec); (;))

"""
    limits_modifiers(axis)
    limits_modifiers(axis, spec)

The named tuple of modifiers `axis_limits` folds over, left to right. Only `:auto` needs
resolving here, everything else was normalized by `preprocess_attributes!`.
"""
limits_modifiers(axis::Axis) = limits_modifiers(axis, axis[:limits_modifiers])
# already normalized, which is the usual case
limits_modifiers(::Axis, spec::NamedTuple) = spec
limits_modifiers(axis::Axis, spec::Symbol) =
    spec ≡ :auto ? auto_limits_modifiers(axis) :
    limits_modifiers(axis, normalize_limits_modifiers(axis[:letter], spec))
# set straight into the defaults, by a theme or `default`, so never preprocessed
limits_modifiers(axis::Axis, spec) =
    limits_modifiers(axis, normalize_limits_modifiers(axis[:letter], spec))

"`:widen` takes a factor, the others are on or off"
valid_limits_setting(letter, m::Symbol, v) =
    (v isa Bool || (m ≡ :widen && v isa Real)) ||
    (@maxlog_warn("Invalid setting `$v` for $(letter)limits modifier `$m`, ignored"); false)

function apply_limits_modifier(amin, amax, (m, v)::Pair{Symbol}, scale)
    return if m ≡ :widen
        scale_lims(amin, amax, v isa Bool ? default_widen_factor[] : v, scale)
    elseif m ≡ :round
        round_limits(amin, amax, scale)
    else  # `:symmetric`
        a = max(abs(amin), abs(amax))
        (-a, a)
    end
end

function round_limits(amin, amax, scale)
    if scale in _log_scales && amin > 0
        # out to the powers of the base, where a log axis has its ticks
        f, invf, _ = scale_inverse_scale_func(scale)
        return invf(floor(f(amin))), invf(ceil(f(amax)))
    end
    base = get(_log_scale_bases, scale, 10.0)
    factor = base^(1 - round(log(base, amax - amin)))
    amin = floor(amin * factor) / factor
    amax = ceil(amax * factor) / factor
    return amin, amax
end

# date and time limits as the numbers their axis has for them
date_values(lims::Union{Tuple, AbstractVector}) = map(l -> l isa Dates.TimeType ? Dates.value(l) : l, lims)
date_values(lims) = lims

# NOTE: cannot use `NTuple` here ↓
process_limits(lims::Tuple{<:Union{Symbol, Real}, <:Union{Symbol, Real}}, axis) = lims
process_limits(lims::Symbol, axis) = lims ≡ :auto ? lims : nothing
process_limits(lims::AVec, axis) =
    length(lims) == 2 && all(map(x -> x isa Union{Symbol, Real}, lims)) ? Tuple(lims) :
    nothing
process_limits(lims, axis) = nothing

warn_invalid_limits(lims, letter) = @maxlog_warn """
Invalid limits for $letter axis. Limits should be `:auto`, or a two-element tuple or vector of numbers.
Use `$(letter)limits_modifiers` to round or symmetrize them.
$(letter)lims = $lims
"""
function scale_lims(from, to, factor)
    mid, span = (from + to) / 2, (to - from) / 2
    return mid .+ (-span, span) .* factor
end

_scale_lims(::Val{true}, ::Function, ::Function, from, to, factor) =
    scale_lims(from, to, factor)
_scale_lims(::Val{false}, f::Function, invf::Function, from, to, factor) =
    invf.(scale_lims(f(from), f(to), factor))

function scale_lims(from, to, factor, scale)
    f, invf, noop = scale_inverse_scale_func(scale)
    return _scale_lims(Val(noop), f, invf, from, to, factor)
end

"""
    scale_lims!([plt], [letter], factor)

Scale the limits of the axis specified by `letter` (one of `:x`, `:y`, `:z`) by the
given `factor` around the limits' middle point.
If `letter` is omitted, all axes are affected.
"""
function Commons.scale_lims!(sp::Subplot, letter, factor)
    axis = get_axis(sp, letter)
    from, to = PlotsBase.get_sp_lims(sp, letter)
    return axis[:lims] = scale_lims(from, to, factor, axis[:scale])
end
Commons.scale_lims!(factor::Number) = scale_lims!(PlotsBase.current(), factor)
Commons.scale_lims!(letter::Symbol, factor) =
    scale_lims!(PlotsBase.current(), letter, factor)

#----------------------------------------------------------------------
function process_axis_arg!(plotattributes::AKW, arg, letter = "")
    T = typeof(arg)
    arg = get(_scale_aliases, arg, arg)
    return if typeof(arg) <: Font
        plotattributes[get_attr_symbol(letter, :tick_font)] = arg
        plotattributes[get_attr_symbol(letter, :guide_font)] = arg

    elseif arg in _all_scales
        plotattributes[get_attr_symbol(letter, :scale)] = arg

    elseif arg in (:flip, :invert, :inverted)
        plotattributes[get_attr_symbol(letter, :flip)] = true

    elseif T <: AbstractString
        plotattributes[get_attr_symbol(letter, :guide)] = arg

        # xlims/ylims
    elseif (T <: Tuple || T <: AVec) && length(arg) == 2
        sym = typeof(arg[1]) <: Number ? :lims : :ticks
        plotattributes[get_attr_symbol(letter, sym)] = arg

        # a range sets the ticks and, unless given, the limits
    elseif T <: AbstractRange{<:Number}
        lk = get_attr_symbol(letter, :lims)
        get(plotattributes, lk, :auto) ≡ :auto && (plotattributes[lk] = extrema(arg))
        plotattributes[get_attr_symbol(letter, :ticks)] = arg

        # xticks/yticks
    elseif T <: AVec
        plotattributes[get_attr_symbol(letter, :ticks)] = arg

    elseif arg ≡ nothing
        plotattributes[get_attr_symbol(letter, :ticks)] = []

    elseif T <: Bool || arg in Commons._all_showaxis_attrs
        plotattributes[get_attr_symbol(letter, :showaxis)] = Commons.showaxis(arg, letter)

    elseif typeof(arg) <: Number
        plotattributes[get_attr_symbol(letter, :rotation)] = arg

    elseif typeof(arg) <: Function
        plotattributes[get_attr_symbol(letter, :formatter)] = arg

    elseif !Commons.handle_colors!(
            plotattributes,
            arg,
            get_attr_symbol(letter, :foreground_color_axis),
        )
        @maxlog_warn "Skipped $(letter)axis arg $arg"
    end
end

has_ticks(axis::Axis) = _has_ticks(get(axis, :ticks, nothing))

# update an Axis object with magic args and keywords
function PlotsBase.attr!(axis::Axis, args...; kw...)
    # first process args
    plotattributes = axis.plotattributes
    foreach(arg -> process_axis_arg!(plotattributes, arg), args)

    # then preprocess keyword arguments, only to warn and throw about them
    isempty(kw) || PlotsBase.Commons.preprocess_attributes!(KW(kw))

    # then override for any keywords... only those keywords that already exists in plotattributes
    for (k, v) in kw
        haskey(plotattributes, k) || continue
        if k ≡ :discrete_values
            foreach(x -> PlotsBase.discrete_value!(axis, x), v)  # add these discrete values to the axis
        elseif k ≡ :lims
            plotattributes[k] = date_values(v)
        elseif k ≡ :guide && v isa AbstractString && isempty(v)
            plotattributes[:unitformat] = :nounit
            plotattributes[k] = v
        elseif k ≡ :unit
            if !isnothing(plotattributes[k]) && plotattributes[k] != v
                @maxlog_warn "Overriding unit for $(axis[:letter]) axis: $(plotattributes[k]) -> $v.  This will produce a plot, but series plotted before the override cannot update and will therefore be incorrectly treated as if they had the new units."
            end
            plotattributes[k] = v
        else
            plotattributes[k] = v
        end
    end

    # replace scale aliases‚
    if haskey(_scale_aliases, plotattributes[:scale])
        plotattributes[:scale] = _scale_aliases[plotattributes[:scale]]
    end

    return axis
end

function get_guide(axis::Axis)
    guide = unit_guide(axis)
    axis[:formatter] ≡ :offset || return guide
    sp = first(axis.sps)
    # UnicodePlots writes the limits and no tick labels
    PlotsBase.backend_name(sp.plt.backend) ≡ :unicodeplots && return guide
    note = PlotsBase.tick_offset_note(sp, axis)
    isempty(note) && return guide
    return isempty(string(guide)) ? note : "$guide ($note)"
end

unit_guide(axis::Axis) = if isnothing(axis[:guide])
    ""
elseif isnothing(axis[:unit]) || axis[:unitformat] ≡ :nounit || isempty(string(axis[:unit]))
    axis[:guide]
else
    unit = PlotsBase.backend_name(first(axis.sps).plt.backend) ≡ :pgfplotsx ? latex_unit(axis[:unit]) : string(axis[:unit])
    isempty(string(axis[:guide])) && return unit
    format_unit_label(axis[:guide], axis[:unitformat] isa Function ? axis[:unit] : unit, axis[:unitformat])
end

latex_unit(u) = latexify(u)

# Keyword options for unit formats
const UNIT_FORMATS = Dict(
    :round => ('(', ')'),
    :square => ('[', ']'),
    :curly => ('{', '}'),
    :angle => ('<', '>'),
    :slash => '/',
    :space => " ",
    :slashround => (" / (", ")"),
    :slashsquare => (" / [", "]"),
    :slashcurly => (" / {", "}"),
    :slashangle => (" / <", ">"),
    :verbose => " in units of ",
    :none => nothing,
    :nounit => (l, u) -> l, # no unit, just label
)

# All options for unit formats
format_unit_label(l, u, f::Nothing) = l
format_unit_label(l, u, f::Function) = f(l, u)
format_unit_label(l, u, f::AbstractString) = string(l, f, u)
format_unit_label(l, u, f::NTuple{2, <:AbstractString}) = string(l, f[1], u, f[2])
format_unit_label(l, u, f::NTuple{3, <:AbstractString}) = string(f[1], l, f[2], u, f[3])
format_unit_label(l, u, f::Char) = string(l, ' ', f, ' ', u)
format_unit_label(l, u, f::NTuple{2, Char}) = string(l, ' ', f[1], u, f[2])
format_unit_label(l, u, f::NTuple{3, Char}) = string(f[1], l, ' ', f[2], u, f[3])
format_unit_label(l, u, f::Bool) = f ? format_unit_label(l, u, :round) : format_unit_label(l, u, nothing)
format_unit_label(l, u, f::Symbol) = format_unit_label(l, u, UNIT_FORMATS[f])

# -----------------------------------------------------------------------------

Base.show(io::IO, axis::Axis) = Commons.dumpdict(io, axis.plotattributes, "Axis")
ignorenan_extrema(axis::Axis) = (ex = axis[:extrema]; (ex.emin, ex.emax))

tickfont(ax::Axis) = font(;
    family = ax[:tick_font_family],
    pointsize = ax[:tick_font_size],
    valign = ax[:tick_font_valign],
    halign = ax[:tick_font_halign],
    rotation = ax[:tick_font_rotation],
    color = ax[:tick_font_color],
    weight = ax[:tick_font_weight],
)

guidefont(ax::Axis) = font(;
    family = ax[:guide_font_family],
    pointsize = ax[:guide_font_size],
    valign = ax[:guide_font_valign],
    halign = ax[:guide_font_halign],
    rotation = ax[:guide_font_rotation],
    color = ax[:guide_font_color],
    weight = ax[:guide_font_weight],
)

# named, so that `isa` does not build the type on every call
const _RealLimits = Union{NTuple{2, Real}, AbstractVector{<:Real}}

function _update_axis(
        axis::Axis,
        plotattributes_in::AKW,
        letter::Symbol,
        subplot_index::Int,
    )
    # build the KW of arguments from the letter version (i.e. xticks --> ticks)
    kw = KW()
    for k in Commons._all_axis_attrs
        # first get the args without the letter: `tick_font = font(10)`
        # note: we don't pop because we want this to apply to all axes! (delete after all have finished)
        if haskey(plotattributes_in, k)
            kw[k] = PlotsBase.slice_arg(plotattributes_in[k], subplot_index)
        end

        # then get those args that were passed with a leading letter: `xlabel = "X"`
        lk = get_attr_symbol(letter, k)

        if haskey(plotattributes_in, lk)
            kw[k] = PlotsBase.slice_arg(plotattributes_in[lk], subplot_index)
        end
        # and a row given to `default`
        v = get(axis.plotattributes, k, nothing)
        haskey(kw, k) || PlotsBase._is_row(v) &&
            (kw[k] = PlotsBase.slice_arg(v, subplot_index))
    end

    if haskey(kw, :lims)
        kw[:lims] = date_values(kw[:lims])
    end
    lims = get(kw, :lims, nothing)
    if lims isa _RealLimits && length(lims) == 2 && all(isfinite, lims) && >(lims...)
        kw[:lims] = (lims[2], lims[1])
        kw[:flip] = true
    end

    # update the axis
    scale = axis[:scale]
    PlotsBase.attr!(axis; kw...)
    # which values count depends on the scale
    axis[:scale] ≡ scale || foreach(sp -> isempty(sp.series_list) || reset_extrema!(sp), axis.sps)
    if (f = get(plotattributes_in, get_attr_symbol(letter, :(_formatted)), nothing)) ≢ nothing
        axis[:formatted] = f
        # the formatter of the type is the default
        PlotsBase.is_explicit(axis.plotattributes, :formatter) && axis[:formatter] ≢ :auto ||
            (axis[:formatter] = f.formatter)
    end
    return nothing
end

function _update_axis_colors(axis::Axis)
    # # update the axis colors
    color_or_nothing!(axis.plotattributes, :foreground_color_axis)
    color_or_nothing!(axis.plotattributes, :foreground_color_border)
    color_or_nothing!(axis.plotattributes, :foreground_color_guide)
    color_or_nothing!(axis.plotattributes, :foreground_color_text)
    color_or_nothing!(axis.plotattributes, :foreground_color_grid)
    color_or_nothing!(axis.plotattributes, :foreground_color_minor_grid)
    return nothing
end

# on a categorical axis, ticks given as its categories go at their positions, labelled with them
function Ticks._transform_ticks(ticks::AbstractVector{<:AbstractString}, axis::Axis)
    dmap = axis[:discrete_map]
    isempty(dmap) && return ticks
    positions = map(ticks) do t
        haskey(dmap, t) || throw(ArgumentError("$(axis[:letter])ticks: $(repr(t)) is not a category of the axis"))
        axis[:continuous_values][dmap[t]]
    end
    return positions, ticks
end

"""
returns (continuous_values, discrete_values) for the ticks on this axis
"""
function Commons.get_ticks(
        sp::Subplot,
        axis::Axis;
        update = true,
        formatter = axis[:formatter],
    )
    if update || !haskey(axis.plotattributes, :optimized_ticks)
        dvals = axis[:discrete_values]
        ticks = _transform_ticks(axis[:ticks], axis)
        axis.plotattributes[:optimized_ticks] =
        if axis[:letter] ≡ :x && ispolar(sp) && _has_ticks(ticks)
            PlotsBase.polar_angle_ticks(ticks, formatter)
        else
            cvals = axis[:continuous_values]
            # NOTE: unexpanded, see `expand_limits_to_ticks`
            alims = axis_limits(sp, axis[:letter]; expand_int_ticks = false)
            formatter = PlotsBase.typed_formatter(formatter, axis[:formatted])
            widen = ticks isa Int ? (widens_to_ticks(axis),) : ()
            Base.ScopedValues.@with PlotsBase.TICK_LABEL_BACKEND => sp.plt.backend Commons.get_ticks(
                ticks, cvals, dvals, alims, axis[:scale], formatter, widen...,
            )
        end
    end
    return axis.plotattributes[:optimized_ticks]
end

function reset_extrema!(sp::Subplot)
    for asym in (:x, :y, :z)
        sp[get_attr_symbol(asym, :axis)][:extrema] = Extrema()
    end
    for series in sp.series_list
        expand_extrema!(sp, series.plotattributes)
    end
    return
end

function PlotsBase.expand_extrema!(ex::Extrema, v::Number)
    ex.emin = isfinite(v) ? min(v, ex.emin) : ex.emin
    ex.emax = isfinite(v) ? max(v, ex.emax) : ex.emax
    return ex
end

# a log axis cannot show a value ≤ 0, so it does not widen one
_shown(axis::Axis) = axis[:scale] in _log_scales ? >(0) : _ -> true

PlotsBase.expand_extrema!(axis::Axis, v::Number) =
    _shown(axis)(v) ? expand_extrema!(axis[:extrema], v) : axis[:extrema]

# these shouldn't impact the extrema
PlotsBase.expand_extrema!(axis::Axis, ::Nothing) = axis[:extrema]
PlotsBase.expand_extrema!(axis::Axis, ::Bool) = axis[:extrema]
PlotsBase.expand_extrema!(axis::Axis, v::PlotsBase.RecipesBase.CyclingAttribute) = expand_extrema!(axis, v.value)

function PlotsBase.expand_extrema!(
        axis::Axis,
        v::Tuple{MIN, MAX},
    ) where {MIN <: Number, MAX <: Number}
    ex = axis[:extrema]::Extrema
    shown = _shown(axis)
    ex.emin = isfinite(v[1]) && shown(v[1]) ? min(v[1], ex.emin) : ex.emin
    ex.emax = isfinite(v[2]) && shown(v[2]) ? max(v[2], ex.emax) : ex.emax
    return ex
end
function PlotsBase.expand_extrema!(axis::Axis, v::AbstractArray{N}) where {N <: Number}
    ex = axis[:extrema]::Extrema
    shown = _shown(axis)
    foreach(vi -> shown(vi) && expand_extrema!(ex, vi), v)
    return ex
end

end
