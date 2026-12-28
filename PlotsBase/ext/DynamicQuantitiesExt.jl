module DynamicQuantitiesExt

import DynamicQuantities: UnionAbstractQuantity, AbstractDimensions, Quantity, dimension, uexpand, ustrip
import PlotsBase: PlotsBase, @recipe, AVec, PlotText, Subplot
using LaTeXStrings: latexstring

__init__() = PlotsBase.register_extension(@__MODULE__)

# an axis holds the dimensions of its quantities as its unit, which print as `m` or `km h⁻¹`
axis_unit(u::AbstractDimensions) = u
function axis_unit(u::UnionAbstractQuantity)
    isone(ustrip(u)) || throw(ArgumentError("an axis unit takes a unit such as `us\"km\"`, got $u"))
    return dimension(u)
end

const superscripts = Dict(zip("⁻⁰¹²³⁴⁵⁶⁷⁸⁹ᐟ", "-0123456789/"))
PlotsBase.Axes.latex_unit(u::AbstractDimensions) = latexstring(
    "\\mathrm{",
    replace(string(u), r"[⁻⁰¹²³⁴⁵⁶⁷⁸⁹ᐟ]+" => s -> "^{" * map(c -> superscripts[c], s) * "}", " " => "\\,"),
    "}",
)

@recipe function f(::Type{T}, x::T) where {T <: AbstractArray{<:UnionAbstractQuantity}}  # COV_EXCL_LINE
    letter = plotattributes[:letter]
    key = Symbol(letter, :unit)
    plt, sp = plotattributes[:plot_object], get(plotattributes, :subplot, 1)
    # the axis the data lands on, as `permute` swaps x and y after this recipe
    axis = Symbol(PlotsBase._permuted(letter, get(plotattributes, :permute, :none)), :axis)
    u = if sp ≤ length(plt) && plt.n > 0 && plt[sp][axis][:unit] isa AbstractDimensions
        plt[sp][axis][:unit]
    else
        axis_unit(get(plotattributes, key, dimension(first(x))))
    end
    plotattributes[key] = u
    for k in (letter ≡ :y ? (:yerror, :ribbon, :fillrange) : (Symbol(letter, :error),))
        v = get(plotattributes, k, nothing)
        if v isa Tuple
            plotattributes[k] = map(vi -> strip_quantities(u, vi), v)
        elseif v !== nothing
            plotattributes[k] = strip_quantities(u, v)
        end
    end
    strip_unit(u, x)
end

# expanded, so that `us"m"` data converts to an axis in `us"km"`
strip_unit(u, x) = ustrip.(Quantity(1.0, u), uexpand.(x))
strip_quantities(u, v) = v isa Union{UnionAbstractQuantity, AbstractArray{<:UnionAbstractQuantity}} ? strip_unit(u, v) : v
strip_axis(axis, v) = strip_unit(axis[:unit], v)

PlotsBase._transform_ticks(ticks::AbstractArray{<:UnionAbstractQuantity}, axis) = strip_axis(axis, ticks)
PlotsBase.Axes.process_limits(lims::AbstractVector{<:UnionAbstractQuantity}, axis) =
    length(lims) == 2 ? PlotsBase.Axes.process_limits(Tuple(lims), axis) : nothing
PlotsBase.Axes.process_limits(
    lims::Union{Tuple{UnionAbstractQuantity, Union{UnionAbstractQuantity, Symbol}}, Tuple{Symbol, UnionAbstractQuantity}},
    axis,
) = map(l -> l isa Symbol ? l : strip_axis(axis, l), lims)

PlotsBase.locate_annotation(sp::Subplot, x::UnionAbstractQuantity, y::UnionAbstractQuantity, label::PlotText) =
    (strip_axis(sp[:xaxis], x), strip_axis(sp[:yaxis], y), label)

@recipe f(f::Function, x::T) where {T <: AVec{<:UnionAbstractQuantity}} = x, f.(x)
@recipe f(x::T, f::Function) where {T <: AVec{<:UnionAbstractQuantity}} = x, f.(x)

end
