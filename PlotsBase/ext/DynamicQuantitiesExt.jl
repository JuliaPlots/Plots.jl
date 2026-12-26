module DynamicQuantitiesExt

import DynamicQuantities: UnionAbstractQuantity, AbstractDimensions, Quantity, dimension, ustrip
import PlotsBase: PlotsBase, @recipe, AVec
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
    unit = Quantity(1.0, u)
    for k in (letter ≡ :y ? (:yerror, :ribbon, :fillrange) : (Symbol(letter, :error),))
        v = get(plotattributes, k, nothing)
        v isa Union{UnionAbstractQuantity, AbstractArray{<:UnionAbstractQuantity}} && (plotattributes[k] = ustrip.(unit, v))
    end
    ustrip.(unit, x)
end

strip_axis(axis, v) = ustrip.(Quantity(1.0, axis[:unit]), v)
PlotsBase._transform_ticks(ticks::AbstractArray{<:UnionAbstractQuantity}, axis) = strip_axis(axis, ticks)
PlotsBase.Axes.process_limits(lims::Tuple{<:UnionAbstractQuantity, <:UnionAbstractQuantity}, axis) = strip_axis(axis, lims)

@recipe f(f::Function, x::T) where {T <: AVec{<:UnionAbstractQuantity}} = x, f.(x)
@recipe f(x::T, f::Function) where {T <: AVec{<:UnionAbstractQuantity}} = x, f.(x)

end
