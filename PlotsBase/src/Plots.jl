module Plots

export Plot,
    PlotOrSubplot,
    plottitlefont,
    _update_plot_attrs,
    _update_plot_object,
    InputWrapper,
    protect

import ..RecipesBase: AbstractLayout, AbstractBackend, AbstractPlot
import ..RecipesPipeline: RecipesPipeline, DefaultsDict
import ..Colorbars

using ..DataSeries
using ..PlotUtils
using ..Subplots
using ..Commons
using ..Fonts
using ..Ticks
using ..Axes

import ..Subplots: is_plot_text

const SubplotMap = Dict{Any, Subplot}

mutable struct Plot{T <: AbstractBackend} <: AbstractPlot{T}
    backend::T                   # the backend type
    n::Int                       # number of series
    attr::DefaultsDict           # arguments for the whole plot
    series_list::Vector{Series}  # arguments for each series
    o                            # the backend's plot object
    subplots::Vector{Subplot}
    spmap::SubplotMap            # provide any label as a map to a subplot
    layout::AbstractLayout
    inset_subplots::Vector{Subplot}  # list of inset subplots
    init::Bool

    function Plot()
        be = PlotsBase.backend()
        return new{typeof(be)}(
            be,
            0,
            # some backends do not warn on unsupported attributes, unless the plot asks
            DefaultsDict(
                KW(:warn_on_unsupported => PlotsBase.should_warn_on_unsupported(be)),
                PlotsBase._plot_defaults,
            ),
            Series[],
            nothing,
            Subplot[],
            SubplotMap(),
            EmptyLayout(),
            Subplot[],
            false,
        )
    end

    function Plot(osp::Subplot)
        plt = Plot()
        plt.layout = PlotsBase.GridLayout(1, 1)
        sp = deepcopy(osp)  # FIXME: fails `PlotlyJS` ?
        plt.layout.grid[1, 1] = sp
        # reset some attributes
        sp.minpad = DEFAULT_MINPAD[]
        sp.bbox = DEFAULT_BBOX[]
        sp.plotarea = DEFAULT_BBOX[]
        sp.plt = plt  # change the enclosing plot
        push!(plt.subplots, sp)
        return plt
    end
end

const PlotOrSubplot = Union{Plot, Subplot}
# -----------------------------------------------------------

struct InputWrapper{T}
    obj::T
end
"""
    protect(obj)

Wrap `obj`, given as an attribute, so that every series gets all of it instead of one of its elements.
"""
protect(obj::T) where {T} = InputWrapper{T}(obj)
Base.isempty(::InputWrapper) = false  # COV_EXCL_LINE
Commons._getvalue(wrapper::InputWrapper, ::Int) = wrapper.obj
Commons._getvalue(wrapper::InputWrapper, ::AVec{Int}) = wrapper.obj

# -----------------------------------------------------------

# -------------------------------------------------------
# push/append for one series

function _series(plt::Plot, i::Integer)
    if !checkbounds(Bool, plt.series_list, i)
        n = length(plt.series_list)
        throw(ArgumentError("no series $i in a plot with $n series, an `Int` given first is the series index"))
    end
    return plt.series_list[i]
end

# the indexed methods take at least one argument, else `push!(plt, 4)` would read the `4` as a
# series index and push nothing
Base.push!(plt::Plot, args::Real...) = push!(plt, 1, args...)
Base.push!(plt::Plot, i::Integer, arg::Real, args::Real...) =
    push!(_series(plt, i), arg, args...)
# the un-indexed `append!` also takes at least one argument, else the `Real` and the
# `AbstractVector` method would both match `append!(plt)` and be ambiguous
Base.append!(plt::Plot, arg::Real, args::Real...) = append!(plt, 1, arg, args...)
Base.append!(plt::Plot, i::Integer, arg::Real, args::Real...) =
    append!(_series(plt, i), arg, args...)

# a collection per coordinate: `append!(plt, ys)` or `append!(plt, xs, ys)`
Base.append!(plt::Plot, arg::AbstractVector, args::AbstractVector...) =
    append!(plt, 1, arg, args...)
Base.append!(plt::Plot, i::Integer, arg::AbstractVector, args::AbstractVector...) =
    append!(_series(plt, i), arg, args...)

# tuples
Base.push!(plt::Plot, t::Tuple) = push!(plt, 1, t...)
Base.push!(plt::Plot, i::Integer, t::Tuple) = push!(plt, i, t...)
Base.append!(plt::Plot, t::Tuple) = append!(plt, 1, t...)
Base.append!(plt::Plot, i::Integer, t::Tuple) = append!(plt, i, t...)

# -------------------------------------------------------
# push/append for all series

# push y[i] to the ith series
function Base.push!(plt::Plot, y::AVec)
    ny = length(y)
    for i in 1:(plt.n)
        push!(plt, i, y[mod1(i, ny)])
    end
    return plt
end

"push y[i] to the ith series, same x for each series"
Base.push!(plt::Plot, x::Real, y::AVec) = push!(plt, [x], y)

# push (x[i], y[i]) to the ith series
function Base.push!(plt::Plot, x::AVec, y::AVec)
    nx = length(x)
    ny = length(y)
    for i in 1:(plt.n)
        push!(plt, i, x[mod1(i, nx)], y[mod1(i, ny)])
    end
    return plt
end

"push (x[i], y[i], z[i]) to the ith series"
function Base.push!(plt::Plot, x::AVec, y::AVec, z::AVec)
    nx = length(x)
    ny = length(y)
    nz = length(z)
    for i in 1:(plt.n)
        push!(plt, i, x[mod1(i, nx)], y[mod1(i, ny)], z[mod1(i, nz)])
    end
    return plt
end

# ---------------------------------------------------------------

"smallest x in plot"
xmin(plt::Plot) =
    ignorenan_minimum([ignorenan_minimum(series.plotattributes[:x]) for series in plt.series_list])

"largest x in plot"
xmax(plt::Plot) =
    ignorenan_maximum([ignorenan_maximum(series.plotattributes[:x]) for series in plt.series_list])


"extrema of x-values in plot"
Commons.ignorenan_extrema(plt::Plot) = (xmin(plt), xmax(plt))

# ---------------------------------------------------------------
# indexing notation
# properly retrieve from plt.attr, passing `:match` to the correct key

Base.getindex(plt::Plot, k::Symbol) =
if (v = plt.attr[k]) ≡ :match
    plt[Commons._match_map[k]]
else
    v
end
Base.getindex(plt::Plot, i::Union{Vector{<:Integer}, Integer}) = plt.subplots[i]
Base.getindex(plt::Plot, r::Integer, c::Integer) = plt.layout[r, c]
Base.setindex!(plt::Plot, xy::NTuple{2}, i::Integer) = (setxy!(plt, xy, i); plt)
Base.setindex!(plt::Plot, xyz::Tuple{3}, i::Integer) = (setxyz!(plt, xyz, i); plt)
Base.setindex!(plt::Plot, v, k::Symbol) = (plt.attr[k] = v)
Base.iterate(plt::Plot, i = 1) = iterate(data_subplots(plt), i)
# the subplots that hold data, not the ones that display a plot title or label
data_subplots(plt::Plot) = filter(!is_plot_text, plt.subplots)
Base.length(plt::Plot) = count(!is_plot_text, plt.subplots)
Base.lastindex(plt::Plot) = something(findlast(!is_plot_text, plt.subplots), 0)
Base.get(plt::Plot, k::Symbol, v) = get(plt.attr, k, v)

Base.size(plt::Plot) = size(plt.layout)
Base.size(plt::Plot, i::Integer) = size(plt.layout)[i]
Base.ndims(::Plot) = 2  # COV_EXCL_LINE

# clear out series list, but retain subplots
Base.empty!(plt::Plot) = foreach(sp -> empty!(sp.series_list), plt.subplots)
Commons.get_subplot(::Plot, sp::Subplot) = sp
Commons.get_subplot(plt::Plot, i::Integer) = plt.subplots[i]
Commons.get_subplot(plt::Plot, k) = plt.spmap[k]

# the subplot in row `i` and column `j` of the layout, next to the plot title and labels if there are any
function Commons.get_subplot(plt::Plot, (i, j)::NTuple{2, Integer})
    layout = plt.layout
    while layout isa GridLayout && any(is_plot_text, layout.grid)
        layout = layout.grid[findfirst(!is_plot_text, layout.grid)]
    end
    checkbounds(Bool, layout.grid, i, j) || throw(
        ArgumentError("the layout is $(join(size(layout), '×')), it has no cell in row $i and column $j"),
    )
    sp = PlotsBase.unwrap_cell(layout[i, j])
    sp isa Subplot || throw(ArgumentError("the layout has no single subplot in row $i and column $j"))
    return sp
end
Commons.series_list(plt::Plot) = plt.series_list

Commons.get_ticks(plt::Plot, s::Symbol) = map(sp -> get_ticks(sp, s), plt.subplots)

get_subplot_index(plt::Plot, sp::Subplot) = findfirst(x -> x ≡ sp, plt.subplots)
RecipesPipeline.preprocess_attributes!(::Plot, plotattributes::AKW) =
    Commons.preprocess_attributes!(plotattributes; recipe = true)

plottitlefont(plt::Plot) = font(;
    family = plt[:plot_title_font_family],
    pointsize = plt[:plot_title_font_size],
    valign = plt[:plot_title_font_valign],
    halign = plt[:plot_title_font_halign],
    rotation = plt[:plot_title_font_rotation],
    color = plt[:plot_title_font_color],
    weight = plt[:plot_title_font_weight],
)

_update_plot_object(plt::Plot) = nothing

# update attr from an input dictionary
function _update_plot_attrs(plt::Plot, plotattributes_in::AKW)
    size_in = haskey(plotattributes_in, :size)
    size_given = size_in || get(plt.attr, :size_given, false)
    for (k, v) in PlotsBase._plot_defaults
        PlotsBase.slice_arg!(plotattributes_in, plt.attr, k, 1, true)
    end

    Commons.check_scaling(plt[:scaling])

    # a size in lengths, as `(7cm, 4cm)`, is turned into pixels
    topixels(s) = s isa Number ? s : round(Int, Commons.to_pixels(s))
    spec = plt[:size] ≡ :auto ? (:auto, :auto) : plt[:size]
    if PlotsBase.is_auto_size(spec)
        # `:size` stays two numbers for its readers, the `:auto` sides are fitted before each output
        plt.attr[:auto_size] = map(s -> s ≡ :auto ? s : topixels(s), spec)
        plt[:size] = PlotsBase._provisional_size(plt.attr[:auto_size])
    else
        size_in && delete!(plt.attr.explicit, :auto_size)
        plt[:size] = map(topixels, spec)
    end
    # the plot keeps its size when the default changes, only a given one sizes a grid of plots
    plt.attr[:size_given] = size_given

    # handle colors
    plt[:background_color] = plot_color(plt.attr[:background_color])
    plt[:foreground_color] = fg_color(plt.attr)
    return color_or_nothing!(plt.attr, :background_color_outside)
end

function _update_axis_links(plt::Plot, axis::Axis, letter::Symbol)
    # handle linking here.  if we're passed a list of
    # other subplots to link to, link them together
    (link = axis[:link]) |> isempty && return
    for other_sp in link
        PlotsBase.link_axes!(axis, get_axis(get_subplot(plt, other_sp), letter))
    end
    axis.plotattributes[:link] = []
    return nothing
end

function Axes._update_axis(
        plt::Plot,
        sp::Subplot,
        plotattributes_in::AKW,
        letter::Symbol,
        subplot_index::Int,
    )
    # get (maybe initialize) the axis
    axis = get_axis(sp, letter)

    Axes._update_axis(axis, plotattributes_in, letter, subplot_index)

    # convert a bool into auto or nothing
    if isa(axis[:ticks], Bool)
        axis[:ticks] = axis[:ticks] ? :auto : nothing
    end

    Axes._update_axis_colors(axis)
    _update_axis_links(plt, axis, letter)
    return nothing
end

# a row holds a value for each subplot, insets and twins aside
function _check_subplot_columns(plt::Plot, sp::Subplot, plotattributes_in, subplot_index::Int)
    # a row can only fail from the third subplot on, and this runs for every series
    (subplot_index < 3 || is_plot_text(sp) || sp in plt.inset_subplots) && return nothing
    n = count(s -> !(is_plot_text(s) || s in plt.inset_subplots), plt.subplots)
    check(k, v) = PlotsBase._check_columns(k, v, n, "subplots", subplot_index)
    for (k, v) in pairs(plotattributes_in)
        (Commons.is_subplot_attrs(k) || Commons.is_axis_attrs(k) || Commons.is_axis_attr_noletter(k)) && check(k, v)
    end
    # and rows given to `default`
    for k in keys(Commons._subplot_defaults)
        haskey(plotattributes_in, k) || check(k, sp.attr[k])
    end
    for letter in (:x, :y, :z), k in Commons._all_axis_attrs
        check(get_attr_symbol(letter, k), get(get_axis(sp, letter).plotattributes, k, nothing))
    end
    return nothing
end

# update a subplots args and axes
function _update_subplot_attrs(
        plt::Plot,
        sp::Subplot,
        plotattributes_in,
        subplot_index::Int,
        remove_pair::Bool,
    )
    _check_subplot_columns(plt, sp, plotattributes_in, subplot_index)
    anns = RecipesPipeline.pop_kw!(sp.attr, :annotations)

    # grab those args which apply to this subplot
    for k in keys(Commons._subplot_defaults)
        # We don't apply annotations to the subplots of the plot title and labels
        if k ≡ :annotations && is_plot_text(sp)
            continue
        end
        k ≡ :extra_kwargs && continue  # the default of a series would wipe the ones collected
        PlotsBase.slice_arg!(plotattributes_in, sp.attr, k, subplot_index, remove_pair)
    end

    Subplots._update_subplot_colors(sp)
    Subplots._update_margins(sp)
    Subplots._update_padding!(sp)
    Subplots._warn_colorbar_extend(sp)
    # new series update the colorbar as they are added, but new `clims` apply to those already there
    haskey(plotattributes_in, :clims) && Colorbars._update_subplot_colorbars(sp)

    lims_warned = false
    for letter in (:x, :y, :z)
        Axes._update_axis(plt, sp, plotattributes_in, letter, subplot_index)
        lk = get_attr_symbol(letter, :lims)

        # warn against using `Range` in x,y,z lims
        if !lims_warned &&
                haskey(plotattributes_in, lk) &&
                plotattributes_in[lk] isa AbstractRange
            @maxlog_warn "lims should be a Tuple, not $(typeof(plotattributes_in[lk]))."
            lims_warned = true
        end
    end

    return Subplots._update_subplot_periphery(sp, anns)
end

function Commons.scale_lims!(plt::Plot, letter, factor)
    foreach(sp -> scale_lims!(sp, letter, factor), plt.subplots)
    return plt
end
function Commons.scale_lims!(plt::Union{Plot, Subplot}, factor)
    foreach(letter -> scale_lims!(plt, letter, factor), (:x, :y, :z))
    return plt
end
Commons.get_size(plt::Plot) = get_size(plt.attr)
Commons.get_thickness_scaling(plt::Plot) = get_thickness_scaling(plt.attr)
Commons._scaling(plt::Plot) = Commons._scaling(plt.attr)

end
