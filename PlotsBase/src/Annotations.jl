module Annotations

export SeriesAnnotations,
    EachAnn,
    series_annotations,
    assign_annotation_coord!,
    series_annotations_shapes!,
    process_annotation,
    locate_annotation,
    annotations,
    text_size

import ..PlotsBase: Series, Subplot, PlotOrSubplot, is3d, discrete_value!, plot!

using ..Commons
using ..RecipesBase: RecipesBase
using ..Shapes
using ..Dates
using ..Fonts

mutable struct SeriesAnnotations
    strs::AVec  # the labels/names
    font::Font
    baseshape::Union{Shape, AVec{Shape}, Nothing}
    scalefactor::Tuple
end

"Returns the (width, height) of a text label."
function text_size(lablen::Int, sz::Number, rot::Number = 0)
    # we need to compute the size of the ticks generically
    # this means computing the bounding box and then getting the width/height
    # note:
    ptsz = sz * pt
    width = 0.8lablen * ptsz

    # now compute the generalized "height" after rotation as the "opposite+adjacent" of 2 triangles
    height = abs(sind(rot)) * width + abs(cosd(rot)) * ptsz
    width = abs(sind(rot + 90)) * width + abs(cosd(rot + 90)) * ptsz
    return width, height
end
text_size(lab::AbstractString, sz::Number, rot::Number = 0) =
    text_size(length(lab), sz, rot)
text_size(lab::PlotText, sz::Number, rot::Number = 0) = text_size(length(lab.str), sz, rot)

_text_label(lab::Tuple, font) = text(lab[1], font, lab[2:end]...)
_text_label(lab::PlotText, font) = lab
_text_label(lab, font) = text(lab, font)

series_annotations(scalar) = series_annotations([scalar])
series_annotations(anns::SeriesAnnotations) = anns
series_annotations(::Nothing) = nothing

function series_annotations(anns::AMat{SeriesAnnotations})
    @assert size(anns, 1) == 1 "matrix of SeriesAnnotations must be a row vector"
    return anns
end

function series_annotations(anns::AMat, outer_attrs...)
    # Types that represent annotations for an entire series
    whole_series = Union{AVec, Tuple{AVec, Vararg{Any}}, SeriesAnnotations}

    # whole_series types can only be in a row vector
    if size(anns, 1) > 1
        for ann in Iterators.filter(ann -> ann isa whole_series, anns)
            "Given series annotation must be the only element in its column:\n$ann" |>
                ArgumentError |>
                throw
        end
    end

    ann_vec = map(eachcol(anns)) do col
        # a series without annotations, or with ones already converted
        all(isnothing, col) && return nothing
        ann = first(col) isa whole_series ? first(col) : col
        ann isa SeriesAnnotations && return ann

        # Override arguments from outer tuple with args from inner tuple
        strs, inner_attrs = Iterators.peel(wraptuple(ann))
        series_annotations(strs, outer_attrs..., inner_attrs...)
    end

    return permutedims(ann_vec)
end

function series_annotations(strs::AVec, args...)
    fnt = font()
    shp = nothing
    scalefactor = 1, 1
    for arg in args
        if isa(arg, Shape) || (isa(arg, AVec) && eltype(arg) == Shape)
            shp = arg
        elseif isa(arg, Font)
            fnt = arg
        elseif isa(arg, Symbol) && haskey(Shapes._shapes, arg)
            shp = Shapes._shapes[arg]
        elseif isa(arg, Number)
            scalefactor = arg, arg
        elseif is_2tuple(arg)
            scalefactor = arg
        elseif isa(arg, AVec)
            strs = collect(zip(strs, arg))
        else
            @maxlog_warn "Unused SeriesAnnotations arg: $arg ($(typeof(arg)))"
        end
    end
    return SeriesAnnotations(map(s -> _text_label(s, fnt), strs), fnt, shp, scalefactor)
end

function series_annotations_shapes!(series::Series, scaletype::Symbol = :pixels)
    anns = series[:series_annotations]

    if anns ≢ nothing && anns.baseshape ≢ nothing
        # we use baseshape to overwrite the markershape attribute
        # with a list of custom shapes for each
        msw, msh = anns.scalefactor
        msize = Float64[]
        shapes = Vector{Shape}(undef, length(anns.strs))
        for i in eachindex(anns.strs)
            str = _getvalue(anns.strs, i)

            # get the width and height of the string (in mm)
            sw, sh = text_size(str, anns.font.pointsize)

            # a shape filling the unit box [-1, -1, 1, 1] spans the marker size, here that of the text
            xscale = to_pixels(sw)
            yscale = to_pixels(sh)

            # we save the size of the larger direction to the markersize list,
            # and then re-scale a copy of baseshape to match the w/h ratio
            maxscale = max(xscale, yscale)
            push!(msize, maxscale)
            baseshape = _getvalue(anns.baseshape, i)
            shapes[i] =
                scale(baseshape, msw * xscale / maxscale, msh * yscale / maxscale, (0, 0))
        end
        series[:markershape] = shapes
        series[:markersize] = msize
    end
    return nothing
end

mutable struct EachAnn
    anns
    x
    y
end

function Base.iterate(ea::EachAnn, i = 1)
    (ea.anns ≡ nothing || isempty(ea.anns.strs) || i > length(ea.y)) && return

    tmp = _getvalue(ea.anns.strs, i)
    str, fnt = if isa(tmp, PlotText)
        tmp.str, tmp.font
    else
        tmp, ea.anns.font
    end
    return (_getvalue(ea.x, i), _getvalue(ea.y, i), str, fnt), i + 1
end

# -----------------------------------------------------------------------
annotations(anns::AMat) = map(annotations, anns)
annotations(sa::SeriesAnnotations) = sa
annotations(anns::AVec) = anns
annotations(anns) = Any[anns]
annotations(::Nothing) = []

_annotationfont(sp::Subplot) = font(;
    family = sp[:annotation_font_family],
    pointsize = sp[:annotation_font_size],
    halign = sp[:annotation_font_halign],
    valign = sp[:annotation_font_valign],
    rotation = sp[:annotation_font_rotation],
    color = sp[:annotation_font_color],
    weight = sp[:annotation_font_weight],
)

_annotation(sp::Subplot, font, lab, pos...; alphabet = "abcdefghijklmnopqrstuvwxyz") = (
    pos...,
    Fonts.match_color(
        lab ≡ :auto ? text("($(alphabet[sp[:subplot_index]]))", font) : _text_label(lab, font),
        sp[:annotation_font_color],
    ),
)

match_color(sa::SeriesAnnotations, color) = SeriesAnnotations(
    Fonts.match_color.(sa.strs, color),
    Fonts.match_color(sa.font, color),
    sa.baseshape,
    sa.scalefactor,
)

assign_annotation_coord!(axis, x) = discrete_value!(axis, x)[1]
assign_annotation_coord!(axis, x::Dates.TimeType) =
    assign_annotation_coord!(axis, Dates.value(x))

_annotation_coords(pos::Symbol) = get(Commons._position_aliases, pos, pos)
_annotation_coords(pos) = pos

function _process_annotation_2d(sp::Subplot, x, y, lab, font = _annotationfont(sp))
    x = assign_annotation_coord!(sp[:xaxis], x)
    y = assign_annotation_coord!(sp[:yaxis], y)
    return _annotation(sp, font, lab, x, y)
end

_process_annotation_2d(
    sp::Subplot,
    pos::Union{Tuple, Symbol},
    lab,
    font = _annotationfont(sp),
) = _annotation(sp, font, lab, _annotation_coords(pos))

function _process_annotation_3d(sp::Subplot, x, y, z, lab, font = _annotationfont(sp))
    x = assign_annotation_coord!(sp[:xaxis], x)
    y = assign_annotation_coord!(sp[:yaxis], y)
    z = assign_annotation_coord!(sp[:zaxis], z)
    return _annotation(sp, font, lab, x, y, z)
end

_process_annotation_3d(
    sp::Subplot,
    pos::Union{Tuple, Symbol},
    lab,
    font = _annotationfont(sp),
) = _annotation(sp, font, lab, _annotation_coords(pos))

# a single value goes to all the annotations
_annotation_values(v::Union{AVec, AMat}) = makevec(v)
_annotation_values(v::RecipesBase.CyclingAttribute) = v
_annotation_values(v) = RecipesBase.cycle([v])

function _process_annotation(sp::Subplot, ann, annotation_processor::Function)
    ann = _annotation_values.(ann)
    return [annotation_processor(sp, _getvalue.(ann, i)...) for i in 1:maximum(length.(ann))]
end

# Expand arrays of coordinates, positions and labels into individual annotations
# and make sure labels are of type PlotText
# the subplot is not known to be 3d until its series are added, a numeric third element
# followed by a label (not a font) tells
process_annotation(sp::Subplot, ann) = _process_annotation(
    sp,
    ann,
    is3d(sp) || _is_3d_annotation(ann) ? _process_annotation_3d : _process_annotation_2d,
)

_is_3d_annotation(ann::Tuple) =
    length(ann) == 4 &&
    ann[3] isa Union{Number, AbstractVector{<:Number}} &&
    !(ann[4] isa Union{Real, Symbol, Font})
_is_3d_annotation(ann) = false  # COV_EXCL_LINE

# one annotation with a font of its own, as those of earlier calls, which every series and call processes again
process_annotation(sp::Subplot, (x, y, lab)::Tuple{Real, Real, PlotText}) =
    (_process_annotation_2d(sp, x, y, lab, nothing),)
process_annotation(sp::Subplot, (x, y, z, lab)::Tuple{Real, Real, Real, PlotText}) =
    (_process_annotation_3d(sp, x, y, z, lab, nothing),)

function _relative_position(xmin, xmax, pos::Length{:pct}, scale::Symbol)
    # !TODO Add more scales in the future (asinh, sqrt) ?
    return if scale ≡ :log || scale ≡ :ln
        exp(log(xmin) + pos.value * log(xmax / xmin))
    elseif scale ≡ :log10
        exp10(log10(xmin) + pos.value * log10(xmax / xmin))
    elseif scale ≡ :log2
        exp2(log2(xmin) + pos.value * log2(xmax / xmin))
    else  # :identity (linear scale)
        xmin + pos.value * (xmax - xmin)
    end
end

# annotation coordinates in pct
const position_multiplier = Dict(
    :N => (0.5, 0.9),
    :NE => (0.9, 0.9),
    :E => (0.9, 0.5),
    :SE => (0.9, 0.1),
    :S => (0.5, 0.1),
    :SW => (0.1, 0.1),
    :W => (0.1, 0.5),
    :NW => (0.1, 0.9),
    :topleft => (0.1, 0.9),
    :topcenter => (0.5, 0.9),
    :topright => (0.9, 0.9),
    :bottomleft => (0.1, 0.1),
    :bottomcenter => (0.5, 0.1),
    :bottomright => (0.9, 0.1),
)

# Give each annotation coordinates based on specified position
locate_annotation(sp::Subplot, rel::Tuple, label::PlotText) = (
    map(1:length(rel), (:x, :y, :z)) do i, letter
        _relative_position(
            axis_limits(sp, letter)...,
            rel[i] * pct,
            sp[get_attr_symbol(letter, :axis)][:scale],
        )
    end...,
    label,
)

locate_annotation(sp::Subplot, x, y, label::PlotText) = (x, y, label)
locate_annotation(sp::Subplot, x, y, z, label::PlotText) = (x, y, z, label)
locate_annotation(sp::Subplot, pos::Symbol, label::PlotText) =
    locate_annotation(sp, position_multiplier[pos], label)


"""
    annotate!(anns)
    annotate!(anns::Tuple...)
    annotate!(x, y, txt)

Add annotations to an existing plot.
Annotations are specified either as a vector of tuples, each of the form `(x,y,txt)`,
or as three vectors, `x, y, txt`.
Each `txt` can be a `String`, `PlotText` PlotText (created with `text(args...)`),
or a tuple of arguments to `text` (e.g., `("Label", 8, :red, :top)`).

# Example
```julia-repl
julia> plot(1:10)
julia> annotate!([(7,3,"(7,3)"),(3,7,text("hey", 14, :left, :top, :green))])
julia> annotate!([(4, 4, ("More text", 8, 45.0, :bottom, :red))])
julia> annotate!([2,5], [6,3], ["text at (2,6)", "text at (5,3)"])
```
"""
PlotsBase.annotate!(anns...; kw...) = plot!(; annotation = anns, kw...)
PlotsBase.annotate!(anns::Tuple...; kw...) = plot!(; annotation = collect(anns), kw...)
PlotsBase.annotate!(anns::AVec{<:Tuple}; kw...) = plot!(; annotation = anns, kw...)
PlotsBase.annotate!(plt::PlotOrSubplot, anns...; kw...) = plot!(plt; annotations = anns, kw...)
PlotsBase.annotate!(plt::PlotOrSubplot, anns::Tuple...; kw...) = plot!(plt; annotations = collect(anns), kw...)
PlotsBase.annotate!(plt::PlotOrSubplot, anns::AVec{<:Tuple}; kw...) = plot!(plt; annotations = anns, kw...)

end
