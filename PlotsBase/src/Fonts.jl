module Fonts

using ..Commons
using ..Colors

export Font, PlotText, font, scalefontsizes, resetfontsizes, text, is_horizontal

mutable struct Font
    family::AbstractString
    pointsize::Int
    halign::Symbol
    valign::Symbol
    rotation::Float64
    color::Union{Colorant, Symbol}  # `:match` takes the color of the context the font is used in
    weight::Symbol  # `:match` when none is asked for, which draws as `:normal`
end
Font(family, pointsize, halign, valign, rotation, color) =
    Font(family, pointsize, halign, valign, rotation, color, :match)

"""
    font(args...)
Create a Font from a list of features. Values may be specified either as
arguments (which are distinguished by type/value) or as keyword arguments.
# Arguments
- `family`: AbstractString. "serif" or "sans-serif" or "monospace"
- `pointsize`: Integer. Size of font in points
- `halign`: Symbol. Horizontal alignment (:hcenter, :left, or :right)
- `valign`: Symbol. Vertical alignment (:vcenter, :top, or :bottom)
- `rotation`: Real. Angle of rotation for text in degrees (use a non-integer type)
- `color`: Colorant or Symbol
- `weight`: Symbol. `:normal` or `:bold`
# Examples
```julia-repl
julia> font(8)
julia> font(8, :bold)
julia> font(family="serif", halign=:center, rotation=45.0)
```
"""
function font(args...; kw...)
    # defaults
    family = "sans-serif"
    pointsize = 14
    halign = :hcenter
    valign = :vcenter
    rotation = 0
    color = :match
    weight = :match

    for arg in args
        T = typeof(arg)
        @assert arg ≢ :match

        if T == Font
            family = arg.family
            pointsize = arg.pointsize
            halign = arg.halign
            valign = arg.valign
            rotation = arg.rotation
            color = arg.color
            weight = arg.weight
        elseif arg ≡ :center
            halign = :hcenter
            valign = :vcenter
        elseif arg ∈ Commons._haligns
            halign = arg
        elseif arg ∈ Commons._valigns
            valign = arg
        elseif arg ∈ Commons._font_weights
            weight = arg
        elseif T <: Colorant
            color = arg
        elseif T <: Symbol || T <: AbstractString
            try
                color = parse(Colorant, string(arg))
            catch
                family = string(arg)
            end
        elseif T <: Integer
            pointsize = arg
        elseif T <: AbsoluteLength
            pointsize = round(Int, to_points(arg))
        elseif T <: Real
            rotation = convert(Float64, arg)
        else
            @maxlog_warn "Unused font arg: $arg ($T)"
        end
    end

    for sym in keys(kw)
        if sym ≡ :family
            family = string(kw[sym])
        elseif sym ≡ :pointsize
            pointsize = kw[sym] isa AbsoluteLength ? round(Int, to_points(kw[sym])) : kw[sym]
        elseif sym ≡ :halign
            halign = kw[sym]
            halign ≡ :center && (halign = :hcenter)
            @assert halign ∈ _haligns
        elseif sym ≡ :valign
            valign = kw[sym]
            valign ≡ :center && (valign = :vcenter)
            @assert valign ∈ _valigns
        elseif sym ≡ :rotation
            rotation = kw[sym]
        elseif sym ≡ :color
            col = kw[sym]
            color = col ≡ :match || col isa Colorant ? col : parse(Colorant, col)
        elseif sym ≡ :weight
            weight = kw[sym]
            Commons.check_font_weight(weight)
        else
            @maxlog_warn "Unused font kwarg: $sym"
        end
    end

    return Font(family, pointsize, halign, valign, rotation, color, weight)
end

function scalefontsize(k::Symbol, factor::Number)
    f = default(k)
    f = round(Int, factor * f)
    return default(k, f)
end

"""
    scalefontsizes(factor::Number)

Scales all **current** font sizes by `factor`. For example `scalefontsizes(1.1)` increases all current font sizes by 10%. To reset to initial sizes, use `scalefontsizes()`
"""
function scalefontsizes(factor::Number)
    for k in merge(Commons._initial_plt_fontsizes, Commons._initial_sp_fontsizes) |> keys
        scalefontsize(k, factor)
    end

    for letter in (:x, :y, :z)
        for k in keys(Commons._initial_ax_fontsizes)
            scalefontsize(get_attr_symbol(letter, k), factor)
        end
    end
    return
end

"""
    scalefontsizes()

Resets font sizes to initial default values.
"""
function scalefontsizes()
    for k in merge(Commons._initial_plt_fontsizes, Commons._initial_sp_fontsizes) |> keys
        f = default(k)
        if k in keys(Commons._initial_fontsizes)
            factor = f / Commons._initial_fontsizes[k]
            scalefontsize(k, 1.0 / factor)
        end
    end

    for letter in (:x, :y, :z)
        font_keysinitial_fontsizes = keys(Commons._initial_fontsizes)
        for k in keys(Commons._initial_ax_fontsizes)
            if k in font_keysinitial_fontsizes
                f = default(get_attr_symbol(letter, k))
                factor = f / Commons._initial_fontsizes[k]
                scalefontsize(get_attr_symbol(letter, k), 1.0 / factor)
            end
        end
    end
    return
end

"""
    resetfontsizes()

Reset the font sizes to their initial values, as `scalefontsizes()`.
"""
resetfontsizes() = scalefontsizes()

# `fontsize` is the size of the axis guides, with the other fonts in the same proportion to it as by default.
# A recipe may have a keyword of that name, as `graphplot`, so it is not an attribute: it is read once recipes have run
function _split_fontsize!(plotattributes)
    size = pop!(plotattributes, :fontsize, nothing)
    size ≡ nothing && return plotattributes
    sizes = map(x -> x isa Commons.AbsoluteLength ? Commons.to_points(x) : x, size isa AbstractArray ? size : [size])
    base = default(:xguide_font_size)
    font_keys = [
        collect(keys(Commons._initial_plt_fontsizes)); collect(keys(Commons._initial_sp_fontsizes))
        [get_attr_symbol(l, k) for l in (:x, :y, :z) for k in keys(Commons._initial_ax_fontsizes)]
    ]
    scaled = Dict(k => round.(Int, default(k) .* sizes ./ base) for k in font_keys)
    for (k, v) in scaled
        get!(plotattributes, k, size isa AbstractArray ? v : only(v))
    end
    return plotattributes
end

"Wrap a string with font info"
struct PlotText
    str::AbstractString
    font::Font
end
PlotText(str) = PlotText(string(str), font())

"The font with its color set to `color` if it has none of its own (`:match`)."
match_color(f::Font, color) =
    f.color ≡ :match ? Font(f.family, f.pointsize, f.halign, f.valign, f.rotation, color, f.weight) : f
match_color(x, color) = x
match_color(t::PlotText, color) =
    t.font.color ≡ :match ? PlotText(t.str, match_color(t.font, color)) : t

"""
    text(string, args...; kw...)

Create a PlotText object wrapping a string with font info, for plot annotations.
`args` and `kw` are passed to `font`.
"""
text(t::PlotText) = t
text(t::PlotText, font::Font) = PlotText(t.str, font)
text(str::AbstractString, f::Font) = PlotText(str, f)
text(str, args...; kw...) = PlotText(string(str), font(args...; kw...))

Base.length(t::PlotText) = length(t.str)

is_horizontal(t::PlotText) = abs(sind(t.font.rotation)) ≤ sind(45)

end
