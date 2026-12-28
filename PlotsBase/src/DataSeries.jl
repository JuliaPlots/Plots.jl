module DataSeries

export Series,
    should_add_to_legend,
    get_colorgradient,
    iscontour,
    isfilledcontour,
    contour_levels,
    series_segments
export get_linestyle,
    get_linewidth,
    get_markerstrokealpha,
    get_markerstrokealpha,
    get_markerstrokecolor,
    get_markerstrokewidth,
    get_linecolor,
    get_linealpha,
    get_fillstyle,
    get_fillcolor,
    get_fillalpha,
    get_markercolor,
    get_markeralpha

import Base.show
import ..PlotsBase
import ..PlotUtils

using ..PlotsBase: DefaultsDict, RecipesPipeline, AKW, KW
using ..RecipesBase: RecipesBase, @recipe, CyclingAttribute
using ..Commons
using ..Dates

mutable struct Series <: AKW
    plotattributes::DefaultsDict
end

@recipe function f(s::Series)
    for (k, v) in s.plotattributes
        k in (:subplot, :yerror, :xerror, :zerror) && continue
        plotattributes[k] = v
    end
    ()
end

Base.iterate(series::Series) = Base.iterate(series.plotattributes)
Base.iterate(series::Series, state) = Base.iterate(series.plotattributes, state)
Base.length(series::Series) = Base.length(series.plotattributes)
Base.getindex(series::Series, k::Symbol) = series.plotattributes[k]
Base.setindex!(series::Series, v, k::Symbol) = (series.plotattributes[k] = v)
Base.get(series::Series, k::Symbol, v) = get(series.plotattributes, k, v)
Base.push!(series::Series, args...) = extend_series!(series, args...)
Base.push!(series::Series, p::Pair) = (push!(series.plotattributes, p); series)
Base.append!(series::Series, args...) = extend_series!(series, args...)
function Commons._getattr(series::Series, key::Symbol, i::Union{Nothing, Number} = nothing)
    attr = series[key]
    ret = if attr isa PlotUtils.ColorGradient && i !== nothing && all(isfinite, get_clims(series))
        clims = get_clims(series)
        get(attr, i, clims)
    elseif (attr isa AVec || attr isa PlotUtils.ColorPalette || attr isa CyclingAttribute) && i !== nothing
        attr[i]
    elseif attr isa AMat
        getindex(attr, :, i)
    else
        attr
    end
    return ret
end

should_add_to_legend(series::Series) =
    series.plotattributes[:primary] &&
    series.plotattributes[:label] |> !isempty &&
    !isfilledcontour(series) &&
    series.plotattributes[:seriestype] ∉ (
    :hexbin,
    :bins2d,
    :histogram2d,
    :hline,
    :vline,
    :contourf,
    :contour3d,
    :surface,
    :wireframe,
    :heatmap,
    :image,
)

PlotsBase.get_subplot(series::Series) = series.plotattributes[:subplot]
PlotsBase.RecipesPipeline.is3d(series::Series) = RecipesPipeline.is3d(series.plotattributes)
PlotsBase.ispolar(series::Series) = PlotsBase.ispolar(series.plotattributes[:subplot])
# -------------------------------------------------------
# operate on individual series

# the number of coordinates is checked first, else some of them are added and drawing fails
function check_coordinates(series::Series, n)
    if RecipesPipeline.is3d(series) && n < 3
        throw(ArgumentError("a 3d series takes `x`, `y` and `z`, got $n of them"))
    elseif n == 3 && series[:z] ≡ nothing
        throw(ArgumentError("a 2d series takes `x` and `y`, got `z` too"))
    end
    return nothing
end

function extend_series!(series::Series, yi)
    check_coordinates(series, 1)
    y = extend_series_data!(series, yi, :y)
    copy_series!(series, :x)
    x = series[:x] = extend_to_length!(series[:x], length(y))
    expand_extrema!(series[:subplot][:xaxis], x)
    return x, y
end

function extend_series!(series::Series, xi, yi)
    check_coordinates(series, 2)
    return extend_series_data!(series, xi, :x), extend_series_data!(series, yi, :y)
end

function extend_series!(series::Series, xi, yi, zi)
    check_coordinates(series, 3)
    return (
        extend_series_data!(series, xi, :x),
        extend_series_data!(series, yi, :y),
        extend_series_data!(series, zi, :z),
    )
end

function extend_series_data!(series::Series, v, letter)
    copy_series!(series, letter)
    # `extend_by_data!` can only extend in place when the data is mutable, a range has to
    # be replaced by the vector it returns
    series[letter] = d = extend_by_data!(series[letter], v)
    expand_extrema!(series[:subplot][Commons.get_attr_symbol(letter, :axis)], d)
    return d
end

function copy_series!(series, letter)
    plt = series[:plot_object]
    for s in plt.series_list, l in (:x, :y, :z)
        if (s ≢ series || l ≢ letter) && s[l] ≡ series[letter]
            series[letter] = copy(series[letter])
        end
    end
    return
end

extend_to_length!(v::AbstractRange, n) = range(first(v), step = step(v), length = n)
function extend_to_length!(v::AbstractVector, n)
    vmax = isempty(v) ? 0 : ignorenan_maximum(v)
    return extend_by_data!(v, vmax .+ (1:(n - length(v))))
end
extend_by_data!(v::AbstractVector, x) = isimmutable(v) ? vcat(v, x) : push!(v, x)
extend_by_data!(v::AbstractVector, x::AbstractVector) =
    isimmutable(v) ? vcat(v, x) : append!(v, x)

for comp in (:line, :fill, :marker)
    compcolor = string(comp, :color)
    get_compcolor = Symbol(:get_, compcolor)
    comp_z = string(comp, :_z)

    compalpha = string(comp, :alpha)
    get_compalpha = Symbol(:get_, compalpha)

    @eval begin
        # defines `get_linecolor`, `get_fillcolor` and `get_markercolor` <- for grep
        function $get_compcolor(
                series,
                cmin::Real,
                cmax::Real,
                i::Integer = 1,
                s::Symbol = :identity,
            )
            c = series[$Symbol($compcolor)]  # series[:linecolor], series[:fillcolor], series[:markercolor]
            # series[:line_z], series[:fill_z], series[:marker_z]
            z, j = $(comp ≡ :fill) ? shape_fill_z(series, i) : (series[$Symbol($comp_z)], i)
            # an empty series has no value to take its color from
            z ≢ nothing && length(z) == 0 && isempty(series[:y]) && return get(Commons.get_gradient(c), 0)
            return if z ≡ nothing
                isa(c, PlotUtils.ColorGradient) ? c : PlotUtils.plot_color(_getattr(series, $Symbol($compcolor), i))
            else
                grad = Commons.get_gradient(c)
                if z isa AbstractArray && !checkbounds(Bool, z, j)
                    ArgumentError(
                        "`$($(QuoteNode(comp_z)))` has $(length(z)) values, too few to color segment $i"
                    ) |> throw
                end
                if s ≡ :identity
                    get(grad, z[j], (cmin, cmax))
                else
                    base = _log_scale_bases[s]
                    get(grad, log(base, z[j]), (log(base, cmin), log(base, cmax)))
                end
            end
        end

        function $get_compcolor(series, i::Integer = 1, s::Symbol = :identity)
            return if series[$Symbol($comp_z)] ≡ nothing
                $get_compcolor(series, 0, 1, i, s)
            else
                $get_compcolor(series, get_clims(series[:subplot]), i, s)
            end
        end

        $get_compcolor(series, clims::NTuple{2, <:Number}, args...) =
            $get_compcolor(series, clims[1], clims[2], args...)

        $get_compalpha(series, i::Integer = 1) = _getattr(series, $Symbol($compalpha), i)
    end
end

# the range and the values of each shape whose `fill_z` has one value per corner, else `nothing`
function shape_corners(series)
    series[:seriestype] ≡ :shape && (z = series[:fill_z]) isa AVec || return nothing
    2length(z) > length(series[:y]) || return nothing  # cheap, as one value per shape is far fewer
    ranges = collect(iter_segments(series[:x], series[:y]))
    length(z) == sum(length, ranges; init = 0) != length(ranges) || return nothing
    return [(r, z[(k - length(r) + 1):k]) for (r, k) in zip(ranges, cumsum(length.(ranges)))]
end

# the value coloring all of shape `i`, as values and an index into them: the mean of its corners if it has one for each
function shape_fill_z(series, i)
    z = series[:fill_z]
    series[:seriestype] ≡ :shape && z isa AVec && 2length(z) > length(series[:y]) || return z, i
    m = _corner_mean(series[:x], series[:y], z, i)
    return m ≡ nothing ? (z, i) : ((m,), 1)
end

# a single pass without allocations, as this runs for every shape of a series
function _corner_mean(x, y, z, i)
    corners = shapes = found = 0
    total, gap = 0.0, true
    for (a, b) in zip(x, y)
        if isfinite(a) && isfinite(b)
            gap && (shapes += 1)
            gap = false
            (corners += 1) ≤ length(z) || return nothing
            shapes == i && (total += z[corners]; found += 1)
        else
            gap = true
        end
    end
    return corners == length(z) != shapes && found > 0 ? total / found : nothing
end

get_linewidth(series, i::Integer = 1) = _getattr(series, :linewidth, i)
get_linestyle(series, i::Integer = 1) = _getattr(series, :linestyle, i)
get_fillstyle(series, i::Integer = 1) = _getattr(series, :fillstyle, i)

function get_markerstrokecolor(series, i::Integer = 1)
    return _getattr(series, :markerstrokecolor, i)
end

get_markerstrokealpha(series, i::Integer = 1) = _getattr(series, :markerstrokealpha, i)
get_markerstrokewidth(series, i::Integer = 1) = _getattr(series, :markerstrokewidth, i)

function get_colorgradient(series::Series)
    return if (st = series[:seriestype]) in (:surface, :heatmap) || isfilledcontour(series)
        series[:fillcolor]
    elseif st in (:contour, :wireframe, :contour3d)
        series[:linecolor]
    elseif series[:marker_z] ≢ nothing
        series[:markercolor]
    elseif series[:line_z] ≢ nothing
        series[:linecolor]
    elseif series[:fill_z] ≢ nothing
        series[:fillcolor]
    end
end

iscontour(series::Series) = series[:seriestype] in (:contour, :contour3d)
isfilledcontour(series::Series) = iscontour(series) && series[:fillrange] ≢ nothing

function contour_levels(series::Series, clims)
    iscontour(series) || error("Not a contour series")
    zmin, zmax = clims
    levels = series[:levels]
    if levels isa Integer
        # data with no finite value has no range to spread them over
        isfinite(zmin) && isfinite(zmax) || ((zmin, zmax) = (0.0, 1.0))
        levels = range(zmin, stop = zmax, length = levels + 2)
        isfilledcontour(series) || (levels = levels[2:(end - 1)])
    end
    return levels
end

function has_contour_labels(series::Series)
    labels = series[:contour_labels]
    return labels isa Union{Function, AbstractVector} || labels == true || series[:contour_label_positions] ≢ nothing
end

# a position given like the data, as the number its axis has it at
coordinate_value(axis, x) = x
coordinate_value(axis, x::Union{Dates.TimeType, Dates.Period}) = Dates.value(x)

# the texts `contour_labels` gives for `levels`, or `nothing` to label them with their values
function contour_label_texts(series::Series, levels)
    labels = series[:contour_labels]
    labels isa Function && return map(labels, levels)
    labels isa AbstractVector || return nothing
    length(labels) == length(levels) && return labels
    @maxlog_warn "`contour_labels` has $(length(labels)) texts for $(length(levels)) levels, labelling them with their values"
    return nothing
end

# for the backends which can only write the values of the levels
function contour_value_labels(series::Series, backend)
    series[:contour_labels] isa Union{Function, AbstractVector} &&
        @maxlog_warn "$backend cannot draw the texts of `contour_labels`, it labels the levels with their values"
    return has_contour_labels(series)
end
# -------------------------------------------------------
Commons.get_size(series::Series) = Commons.get_size(series.plotattributes[:subplot])
Commons.get_thickness_scaling(series::Series) =
    Commons.get_thickness_scaling(series.plotattributes[:subplot])
# shapes sized to hold their annotations follow the fonts
function Commons.get_category_scaling(series::Series, category::Symbol)
    anns = series.plotattributes[:series_annotations]
    category ≡ :markers && anns ≢ nothing && anns.baseshape ≢ nothing && (category = :fonts)
    return Commons.get_category_scaling(series.plotattributes[:subplot], category)
end

# -------------------------------------------------------
struct SeriesSegment
    # indexes of this segment in series data vectors
    range::UnitRange
    # index into vector-valued attributes corresponding to this segment
    attr_index::Int
end

# helper to manage NaN-separated segments
struct NaNSegmentsIterator
    args::Tuple
    n1::Int
    n2::Int
end

function Base.iterate(itr::NaNSegmentsIterator, nextidx::Int = itr.n1)
    (i = findfirst(!PlotsBase.Commons.anynan(itr.args), nextidx:(itr.n2))) ≡ nothing &&
        return
    nextval = nextidx + i - 1

    j = findfirst(PlotsBase.Commons.anynan(itr.args), nextval:(itr.n2))
    nextnan = j ≡ nothing ? itr.n2 + 1 : nextval + j - 1

    return nextval:(nextnan - 1), nextnan
end

Base.IteratorSize(::NaNSegmentsIterator) = Base.SizeUnknown()  # COV_EXCL_LINE

function iter_segments(args...)
    tup = PlotsBase.wraptuple(args)
    n1 = minimum(map(firstindex, tup))
    n2 = maximum(map(lastindex, tup))
    return NaNSegmentsIterator(tup, n1, n2)
end

# we want to check if a series needs to be split into segments just because
# of its attributes
# check relevant attributes if they have multiple inputs
_is_segmenting_vector(v) = v isa AbstractVector && length(v) > 1
_is_segmenting_vector(v::RecipesBase.CyclingAttribute) = length(v) > 1

has_attribute_segments(series::Series) =
    any(
    _is_segmenting_vector(series[attr]) for
        attr in PlotsBase.Commons._segmenting_vector_attributes
) || any(
    series[attr] isa AbstractArray for
        attr in PlotsBase.Commons._segmenting_array_attributes
)

function series_segments(series::Series, seriestype::Symbol = :path; check = false)
    x, y, z = series[:x], series[:y], series[:z]
    (x ≡ nothing || isempty(x)) && return UnitRange{Int}[]

    args = RecipesPipeline.is3d(series) ? (x, y, z) : (x, y)
    nan_segments = collect(iter_segments(args...))

    if check
        scales = :xscale, :yscale, :zscale
        for (n, s) in enumerate(args)
            (scale = get(series, scales[n], :identity)) ∈ PlotsBase.Commons._log_scales ||
                continue
            for (i, v) in enumerate(s)
                if v ≤ 0
                    @maxlog_warn "Invalid negative or zero value $v found at series index $i for $scale based $(scales[n])"
                    @debug "" exception = (DomainError(v), stacktrace())
                    break
                end
            end
        end
    end

    segments = if has_attribute_segments(series)
        (
            if seriestype ≡ :shape
                (SeriesSegment(segment, j),)
            elseif seriestype in (:scatter, :scatter3d)
                (SeriesSegment(i:i, i) for i in segment)
            else
                (SeriesSegment(i:(i + 1), i) for i in first(segment):(last(segment) - 1))
            end for (j, segment) in enumerate(nan_segments)
        ) |> Iterators.flatten
    else
        (SeriesSegment(r, 1) for r in nan_segments)
    end

    return segments
end

# backends start the dashes anew at each path, so dashed neighbors drawn alike are joined into one
function join_segments(series::Series, segments, clims, cbar_scale = :identity; filled = false)
    look(i) = (
        get_linestyle(series, i),
        get_linewidth(series, i),
        get_linecolor(series, clims, i, cbar_scale),
        get_linealpha(series, i),
        filled ? (get_fillcolor(series, clims, i, cbar_scale), get_fillstyle(series, i), get_fillalpha(series, i)) : nothing,
    )
    joined = SeriesSegment[]
    for segment in segments
        i, rng = segment.attr_index, segment.range
        prev = isempty(joined) ? nothing : last(joined)
        if prev ≢ nothing && last(prev.range) == first(rng) && get_linestyle(series, i) ≢ :solid && look(prev.attr_index) == look(i)
            joined[end] = SeriesSegment(first(prev.range):last(rng), prev.attr_index)
        else
            push!(joined, segment)
        end
    end
    return joined
end

PlotsBase.attr(series::Series, k::Symbol) = series.plotattributes[k]
PlotsBase.attr!(series::Series, v, k::Symbol) = (series.plotattributes[k] = v)
function PlotsBase.attr!(series::Series; kw...)
    plotattributes = KW(kw)
    Commons.preprocess_attributes!(plotattributes)
    for (k, v) in plotattributes
        if haskey(Commons._series_defaults, k)
            series[k] = v
        else
            @maxlog_warn "unused key $k in series attr"
        end
    end
    PlotsBase._series_updated(series[:subplot].plt, series)
    return series
end

end
