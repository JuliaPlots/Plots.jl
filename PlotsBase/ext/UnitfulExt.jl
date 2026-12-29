# previously https://github.com/jw3126/UnitfulRecipes.jl
# authors: Benoit Pasquier (@briochemc) - David Gustavsson (@gustaphe) - Jan Weidner (@jw3126)

module UnitfulExt

import Unitful:
    Unitful,
    Quantity,
    unit,
    ustrip,
    dimension,
    Units,
    NoUnits,
    LogScaled,
    logunit,
    MixedUnits,
    Level,
    Gain,
    uconvert
import PlotsBase: PlotsBase, @recipe, PlotText, Subplot, AVec, AMat, Axis
using Latexify: latexify
using LaTeXStrings
import PlotsBase.Axes: format_unit_label
import RecipesBase

__init__() = PlotsBase.register_extension(@__MODULE__)

const MissingOrQuantity = Union{Missing, <:Quantity, <:LogScaled}

#==========
Main recipe
==========#

@recipe function f(::Type{T}, x::T) where {T <: AbstractArray{<:MissingOrQuantity}}  # COV_EXCL_LINE
    axisletter = plotattributes[:letter]   # x, y, or z
    clims_types = (:contour, :contourf, :heatmap, :surface)
    if axisletter ≡ :z && get(plotattributes, :seriestype, :nothing) ∈ clims_types
        u = resolve_unit!(plotattributes, :z, _unit(eltype(x)))
        ustripattribute!(plotattributes, :clims, u)
        ustripattribute!(plotattributes, :levels, u)
        append_cbar_unit_if_needed!(plotattributes, u)
    end
    fixaxis!(plotattributes, x, axisletter)
end

# the unit to show the data of an axis in: that of the subplot, unless it has no series yet and
# the unit is given in this call, else the given one or that of the data
function resolve_unit!(attr, axisletter, datau)
    axisunit = Symbol(axisletter, :unit)   # xunit, yunit, zunit
    sp = get(attr, :subplot, 1)
    plt = attr[:plot_object]
    if sp ≤ length(plt) && (plt.n > 0 || !haskey(attr, axisunit))
        # the axis the data lands on, as `permute` swaps x and y after this recipe
        letter = PlotsBase._permuted(axisletter, get(attr, :permute, :none))
        spu = getaxisunit(plt[sp][Symbol(letter, :axis)])
        isnothing(spu) || return attr[axisunit] = spu
    end
    return get!(attr, axisunit, datau)
end

function fixaxis!(attr, x, axisletter)
    # Attribute keys
    err = Symbol(axisletter, :error)       # xerror, yerror, zerror
    u = resolve_unit!(attr, axisletter, _unit(eltype(x)))
    # fix the attributes: labels, lims, ticks, marker/line stuff, etc.
    ustripdifference!(attr, err, u)
    if axisletter ≡ :x
        ustripdifference!(attr, :bar_width, u)
    elseif axisletter ≡ :y
        ustripdifference!(attr, :ribbon, u)
        ustripattribute!(attr, :fillrange, u)
    end
    i = findfirst(==(axisletter), (:x, :y, :z))
    if (q = get(attr, :quiver, nothing)) isa Tuple && i ≤ length(q) && eltype(q[i]) <: Quantity
        attr[:quiver] = Base.setindex(q, _ustrip_difference.(u, q[i]), i)
    end
    # a tuple has the bins of x and of y, otherwise the first axis of the data takes them
    if (bins = get(attr, :bins, nothing)) isa Tuple && i ≤ 2 && eltype(bins[i]) <: Quantity
        attr[:bins] = Base.setindex(bins, _ustrip.(u, bins[i]), i)
    elseif bins isa AbstractArray
        ustripattribute!(attr, :bins, u)
    end
    fixaspectratio!(attr, u, axisletter)
    fixseriescolor!(attr, :marker_z)
    fixseriescolor!(attr, :line_z)
    fixseriescolor!(attr, :fill_z)
    fixmarkersize!(attr)
    return _ustrip.(u, x)  # strip the unit
end

# Recipe for (x::AVec, y::AVec, z::Surface) types
@recipe function f(x::AVec, y::AVec, z::AMat{T}) where {T <: Quantity}  # COV_EXCL_LINE
    u = resolve_unit!(plotattributes, :z, _unit(eltype(z)))
    ustripattribute!(plotattributes, :clims, u)
    ustripattribute!(plotattributes, :levels, u)
    z = fixaxis!(plotattributes, z, :z)
    append_cbar_unit_if_needed!(plotattributes, u)
    x, y, z
end

# Recipe for vectors of vectors
@recipe function f(::Type{T}, x::T) where {T <: AVec{<:AVec{<:MissingOrQuantity}}}  # COV_EXCL_LINE
    axisletter = plotattributes[:letter]   # x, y, or z
    resolve_unit!(plotattributes, axisletter, _unit(eltype(first(x))))
    map(x -> fixaxis!(plotattributes, x, axisletter), x)
end

# Recipe for bare units
@recipe function f(::Type{T}, x::T) where {T <: Units}  # COV_EXCL_LINE
    primary := false
    Float64[] * x
end

# Recipes for functions
@recipe f(f::Function, x::T) where {T <: AVec{<:MissingOrQuantity}} = x, f.(x)
@recipe f(x::T, f::Function) where {T <: AVec{<:MissingOrQuantity}} = x, f.(x)
@recipe f(x::T, y::AVec, f::Function) where {T <: AVec{<:MissingOrQuantity}} = x, y, f.(x', y)
@recipe f(x::AVec, y::T, f::Function) where {T <: AVec{<:MissingOrQuantity}} = x, y, f.(x', y)
@recipe function f(  # COV_EXCL_LINE
        x::T1,
        y::T2,
        f::Function,
    ) where {T1 <: AVec{<:MissingOrQuantity}, T2 <: AVec{<:MissingOrQuantity}}
    x, y, f.(x', y)
end
@recipe function f(f::Function, u::Units)  # COV_EXCL_LINE
    uf = UnitFunction(f, [u])
    recipedata = RecipesBase.apply_recipe(plotattributes, uf)
    _, xmin, xmax = recipedata[1].args
    f, xmin * u, xmax * u
end

"""
```julia
UnitFunction
```
A function, bundled with the assumed units of each of its inputs.

```julia
f(x, y) = x^2 + y
uf = UnitFunction(f, u"m", u"m^2")
uf(3, 2) == f(3u"m", 2u"m"^2) == 7u"m^2"
```
"""
struct UnitFunction <: Function
    f::Function
    u::Vector{Units}
end
(f::UnitFunction)(args...) = f.f((args .* f.u)...)

#===============
Attribute fixing
===============#
# Aspect ratio
function fixaspectratio!(attr, u, axisletter)
    aspect_ratio = get(attr, :aspect_ratio, :auto)
    if aspect_ratio in (:auto, :none)
        # Keep the default behavior (let PlotsBase figure it out)
        return
    end
    if aspect_ratio ≡ :equal
        aspect_ratio = 1
    end
    #=======================================================================================
    Implementation example:

    Consider an x axis in `u"m"` and a y axis in `u"s"`, and an `aspect_ratio` in `u"m/s"`.
    On the first pass, `axisletter` is `:x`, so `aspect_ratio` is converted to `u"m/s"/u"m"
    = u"s^-1"`. On the second pass, `axisletter` is `:y`, so `aspect_ratio` becomes
    `u"s^-1"*u"s" = 1`. If at this point `aspect_ratio` is *not* unitless, an error has been
    made, and the default aspect ratio fixing of PlotsBase throws a `DimensionError` as it tries
    to compare `0 < 1u"m"`.
    =======================================================================================#
    if axisletter ≡ :y
        attr[:aspect_ratio] = aspect_ratio * u
    elseif axisletter ≡ :x
        attr[:aspect_ratio] = aspect_ratio / u
    end
    return nothing
end

# Markers / lines
function fixseriescolor!(attr, key)
    sp = get(attr, :subplot, 1)
    if haskey(attr, :zunit)
        # Precedence to user-passed zunit
        u = attr[:zunit]
        ustripattribute!(attr, key, u)
    elseif sp ≤ length(attr[:plot_object]) && attr[:plot_object].n > 0
        # Then to an existing subplot's colorbar title
        cbar_title = get(attr[:plot_object][sp], :colorbar_title, nothing)
        spu = (cbar_title isa UnitfulString ? cbar_title.unit : nothing)
        if !isnothing(spu)
            u = spu
            ustripattribute!(attr, key, u)
        else
            u = ustripattribute!(attr, key)
        end
    elseif sp ≤ length(attr[:plot_object]) && haskey(attr, key) && eltype(attr[key]) <: Quantity &&
            !isnothing(getaxisunit(attr[:plot_object][sp][:zaxis]))
        # a subplot without series can have a unit already
        u = getaxisunit(attr[:plot_object][sp][:zaxis])
        ustripattribute!(attr, key, u)
    else
        # Otherwise, get from the attribute
        u = ustripattribute!(attr, key)
    end
    ustripattribute!(attr, :clims, u)
    # fixmarkercolor! is called for each axis, so after the first pass,
    # u will be NoUnits and we don't want to append unit again
    return u == NoUnits || append_cbar_unit_if_needed!(attr, u)
end
fixmarkersize!(attr) = ustripattribute!(attr, :markersize)

# strip unit from attribute[key]
ustripattribute!(attr, key) =
if haskey(attr, key)
    v = attr[key]
    u = _unit(eltype(v))
    attr[key] = _ustrip.(u, v)
    u
else
    NoUnits
end

# if supplied, use the unit (optional 3rd argument)
function ustripattribute!(attr, key, u)
    if haskey(attr, key)
        v = attr[key]
        if eltype(v) <: Quantity
            attr[key] = _ustrip.(u, v)
        elseif v isa Tuple
            attr[key] = Tuple([(eltype(vi) <: Quantity ? _ustrip.(u, vi) : vi) for vi in v])
        end
    end
    return u
end

# errors, ribbons, arrows and bar widths are differences, so 1 K of them is 1 °C and not -272.15 °C
function ustripdifference!(attr, key, u)
    haskey(attr, key) || return nothing
    strip_values(v) = eltype(v) <: Quantity ? _ustrip_difference.(u, v) : v
    v = attr[key]
    attr[key] = if v isa Tuple
        map(strip_values, v)
    elseif v isa Function
        x -> strip_values(v(x))
    else
        strip_values(v)
    end
    return nothing
end

#=======================================
Label string containing unit information
Used only for colorbars, etc., which don't
have a better place for storing units
=======================================#

struct UnitfulString{S, U} <: AbstractString
    content::S
    unit::U
end
# Minimum required AbstractString interface to work with PlotsBase
Base.iterate(n::UnitfulString) = iterate(n.content)
Base.iterate(n::UnitfulString, i::Integer) = iterate(n.content, i)
Base.codeunit(n::UnitfulString) = codeunit(n.content)
Base.ncodeunits(n::UnitfulString) = ncodeunits(n.content)
Base.isvalid(n::UnitfulString, i::Integer) = isvalid(n.content, i)
Base.pointer(n::UnitfulString) = pointer(n.content)
Base.pointer(n::UnitfulString, i::Integer) = pointer(n.content, i)

#=====================================
Append unit to labels when appropriate
This is needed for colorbars, etc., since axes have
distinct unit handling
=====================================#

append_cbar_unit_if_needed!(attr, u) =
    append_cbar_unit_if_needed!(attr, get(attr, :colorbar_title, nothing), u)
# dispatch on the type of `label`
append_cbar_unit_if_needed!(attr, label::UnitfulString, u) = nothing
function append_cbar_unit_if_needed!(attr, label::Nothing, u)
    unitformat = get(attr, Symbol(:z, :unitformat), :round)
    if unitformat ∈ [:nounit, :none, false, nothing]
        return attr[:colorbar_title] = UnitfulString("", u)
    end
    return attr[:colorbar_title] = if PlotsBase.backend_name() ≡ :pgfplotsx
        UnitfulString(LaTeXString(latexify(u)), u)
    else
        UnitfulString(string(u), u)
    end
end
function append_cbar_unit_if_needed!(attr, label::S, u) where {S <: AbstractString}
    isempty(label) && return attr[:colorbar_title] = UnitfulString(label, u)
    return attr[:colorbar_title] = if PlotsBase.backend_name() ≡ :pgfplotsx
        UnitfulString(
            LaTeXString(
                format_unit_label(
                    label,
                    latexify(u),
                    get(attr, :zunitformat, :round),
                ),
            ),
            u,
        )
    else
        UnitfulString(S(format_unit_label(label, u, get(attr, :zunitformat, :round))), u)
    end
end

#=============================================
Surround unit string with specified delimiters
=============================================#

getaxisunit(::Nothing) = nothing
getaxisunit(u) = u
# the colorbar title carries the unit of the colorbar
getaxisunit(label::UnitfulString) = label.unit
getaxisunit(a::Axis) = getaxisunit(a[:unit])

#==============
Fix annotations
===============#
function PlotsBase.locate_annotation(
        sp::Subplot,
        x::MissingOrQuantity,
        y::MissingOrQuantity,
        label::PlotText,
    )
    xunit = getaxisunit(sp.attr[:xaxis])
    yunit = getaxisunit(sp.attr[:yaxis])
    return (_ustrip(xunit, x), _ustrip(yunit, y), label)
end
function PlotsBase.locate_annotation(
        sp::Subplot,
        x::MissingOrQuantity,
        y::MissingOrQuantity,
        z::MissingOrQuantity,
        label::PlotText,
    )
    xunit = getaxisunit(sp.attr[:xaxis])
    yunit = getaxisunit(sp.attr[:yaxis])
    zunit = getaxisunit(sp.attr[:zaxis])
    return (_ustrip(xunit, x), _ustrip(yunit, y), _ustrip(zunit, z), label)
end
function PlotsBase.locate_annotation(
        sp::Subplot,
        rel::NTuple{N, <:MissingOrQuantity},
        label,
    ) where {N}
    units = getaxisunit(sp.attr[:xaxis]),
        getaxisunit(sp.attr[:yaxis]),
        getaxisunit(sp.attr[:zaxis])
    return PlotsBase.locate_annotation(sp, _ustrip.(zip(units, rel)), label)
end

# ticks and limits

PlotsBase._transform_ticks(ticks::AbstractArray{T}, axis) where {T <: Quantity} =
    _ustrip.(getaxisunit(axis), ticks)
PlotsBase.Axes.process_limits(lims::AbstractVector{<:Quantity}, axis) =
    length(lims) == 2 ? PlotsBase.Axes.process_limits(Tuple(lims), axis) : nothing
PlotsBase.Axes.process_limits(
    lims::Union{Tuple{Quantity, Union{Quantity, Symbol}}, Tuple{Symbol, Quantity}},
    axis,
) = map(l -> l isa Symbol ? l : _ustrip(getaxisunit(axis), l), lims)

PlotsBase.DataSeries.coordinate_value(axis::Axis, x::Quantity) = _ustrip(getaxisunit(axis), x)

function _ustrip(u, x)
    u isa MixedUnits && return ustrip(uconvert(u, x))
    return ustrip(u, x)
end

function _ustrip_difference(u, x)
    u isa MixedUnits && return _ustrip(u, x)
    return ustrip(Unitful.absoluteunit(u), ustrip(x) * Unitful.absoluteunit(unit(x)))
end

function _unit(x)
    (t = eltype(x)) <: LogScaled && return logunit(t)
    return unit(x)
end

PlotsBase.pgfx_sanitize_string(s::UnitfulString) =
    UnitfulString(PlotsBase.pgfx_sanitize_string(s.content), s.unit)

end
