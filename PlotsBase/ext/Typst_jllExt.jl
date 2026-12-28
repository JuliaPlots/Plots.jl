module Typst_jllExt

import PlotsBase: PlotsBase, PrecompileTools, is_2tuple, texmath2unicode
import Typst_jll
import Contour

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Subplots
using PlotsBase.Commons
using PlotsBase.Shapes
using PlotsBase.Arrows
using PlotsBase.Colors
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Ticks
using PlotsBase.Axes

struct TypstBackend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static TypstBackend typst

const _typst_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :annotation_font_color,
        :annotation_font_family,
        :annotation_font_halign,
        :annotation_font_rotation,
        :annotation_font_size,
        :annotation_font_valign,
        :arrow,
        :aspect_ratio,
        :background_color_inside,
        :background_color_outside,
        :bins,
        :bar_width,
        :clims,
        :colorbar,
        :colorbar_border_color,
        :colorbar_border_width,
        :colorbar_entry,
        :colorbar_extend,
        :colorbar_formatter,
        :colorbar_height,
        :colorbar_scale,
        :colorbar_tick_color,
        :colorbar_tick_font_color,
        :colorbar_tick_font_family,
        :colorbar_tick_font_rotation,
        :colorbar_tick_font_size,
        :colorbar_tick_line_width,
        :colorbar_ticks,
        :colorbar_title,
        :colorbar_title_font_color,
        :colorbar_title_font_family,
        :colorbar_title_font_rotation,
        :colorbar_title_font_size,
        :colorbar_width,
        :contour_labels,
        :dpi,
        :fill_z,
        :fillalpha,
        :fillcolor,
        :fillrange,
        :fillstyle,
        :flip,
        :foreground_color_axis,
        :foreground_color_border,
        :foreground_color_grid,
        :foreground_color_minor_grid,
        :foreground_color_text,
        :foreground_color_guide,
        :framestyle,
        :grid,
        :gridalpha,
        :gridlinewidth,
        :gridstyle,
        :guide,
        :guide_font_color,
        :guide_font_family,
        :guide_font_size,
        :inset_subplots,
        :label,
        :layout,
        :legend_background_color,
        :legend_column,
        :legend_font_color,
        :legend_font_family,
        :legend_font_size,
        :legend_foreground_color,
        :legend_position,
        :legend_title,
        :legend_title_font_color,
        :legend_title_font_family,
        :legend_title_font_size,
        :levels,
        :limits_modifiers,
        :lims,
        :line_z,
        :linealpha,
        :linecolor,
        :linestyle,
        :linewidth,
        :marker_z,
        :markeralpha,
        :markercolor,
        :markershape,
        :markersize,
        :markerstrokealpha,
        :markerstrokecolor,
        :markerstrokewidth,
        :minorgrid,
        :minorgridalpha,
        :minorgridlinewidth,
        :minorgridstyle,
        :minorticks,
        :mirror,
        :normalize,
        :orientation,
        :overwrite_figure,
        :plot_title,
        :plot_xlabel,
        :plot_ylabel,
        :quiver,
        :ribbon,
        :rotation,
        :scale,
        :series_annotations,
        :seriesalpha,
        :seriescolor,
        :showaxis,
        :size,
        :thickness_scaling,
        :tick_direction,
        :tick_font_color,
        :tick_font_family,
        :tick_font_size,
        :ticks,
        :title,
        :title_font_color,
        :title_font_family,
        :title_font_size,
        :titlelocation,
        :weights,
        :widen,
        :window_title,
    ]
)
const _typst_seriestypes = [:contour, :heatmap, :path, :scatter, :shape, :straightline]
const _typst_styles = [:auto, :solid, :dash, :dot, :dashdot, :dashdotdot]
const _typst_markers = vcat(PlotsBase.Commons._all_markers, :pixel)
const _typst_scales = [:identity, :ln, :log2, :log10]

PlotsBase.is_marker_supported(::TypstBackend, ::Shape) = true  # COV_EXCL_LINE

# ---------------------------------------------------------------------------------
# Typst source

const LILAQ_VERSION = v"0.7.0"
const TIPTOE_VERSION = v"0.4.0"  # the arrow heads, as Lilaq uses them

const PREAMBLE = """
#import "@preview/lilaq:$LILAQ_VERSION" as lq
#import "@preview/tiptoe:$TIPTOE_VERSION"

// a mark from the corners of a polygon, for a size of 1
#let shape-mark(corners, size, fill, stroke) = _ => std.place(
  std.polygon(fill: fill, stroke: stroke, ..corners.map(p => p.map(v => v * size))),
)
#let circle-mark(size, fill, stroke) = _ => std.place(
  dx: -size, dy: -size, std.circle(radius: size, fill: fill, stroke: stroke),
)
#let hatch(paint, lines) = std.tiling(size: (6pt, 6pt), for l in lines {
  std.place(std.line(start: l.at(0), end: l.at(1), stroke: 0.75pt + paint))
})
#let line-mark(lines, size, stroke) = _ => for l in lines {
  std.place(std.line(start: l.at(0).map(v => v * size), end: l.at(1).map(v => v * size), stroke: stroke))
}
"""

ty_num(v::Real) = isnan(v) ? "float.nan" : isinf(v) ? (v > 0 ? "float.inf" : "-float.inf") : string(Float64(v))
ty_pt(v) = "$(round(Float64(v); digits = 3))pt"
ty_mm(v) = "$(round(Float64(v); digits = 3))mm"
ty_mm(v::PlotsBase.Measures.AbsoluteLength) = ty_mm(v.value)
# the trailing comma makes an array of a single item
ty_array(items) = isempty(items) ? "()" : "($(join(items, ", ")),)"
ty_nums(v) = ty_array(map(ty_num, v))

ty_color(c) = (a = alpha(c)) == 1 ? "rgb(\"#$(hex(color(c), :rrggbb))\")" : "rgb(\"#$(hex(RGBA(c), :rrggbbaa))\")"

# Typst does not know all of the escapes of `escape_string`, and takes any other character as it is
function ty_string(s)
    valid = map(c -> isvalid(c) ? c : '\ufffd', s)
    return string('"', replace(valid, '\\' => "\\\\", '"' => "\\\""), '"')
end

"the Typst code of a text, where `10^3` or `10^{3}`, as in the labels of log ticks, gets a superscript"
function ty_text(s)
    code = map(split(texmath2unicode(string(s)), '\n')) do line
        parts, stop = String[], 1
        for m in eachmatch(r"(?<=\d|^e)\^(?:\{([^{}]*)\}|([-−]?\d+(?:\.\d+)?))", line)
            m.offset > stop && push!(parts, "#" * ty_string(line[stop:prevind(line, m.offset)]))
            push!(parts, "#super($(ty_string(something(m[1], m[2]))))")
            stop = m.offset + ncodeunits(m.match)
        end
        stop ≤ ncodeunits(line) && push!(parts, "#" * ty_string(line[stop:end]))
        join(parts)
    end
    return "[$(join(code, "\\ "))]"
end

const _ty_sans = "(\"Helvetica\", \"Arial\", \"Liberation Sans\", \"DejaVu Sans\")"
ty_family(f) = lowercase(f) in ("sans-serif", "helvetica") ? _ty_sans : ty_string(f)

ty_font(f::Font, scale) =
    "size: $(ty_pt(f.pointsize * scale)), fill: $(ty_color(f.color)), font: $(ty_family(f.family))"
ty_text(s, f::Font, scale) = "text($(ty_font(f, scale)), $(ty_text(s)))"
ty_rotate(code, angle) = iszero(angle) ? code : "rotate($(-Float64(angle))deg, reflow: true, $code)"

# the lengths of dashes and gaps in pt for lines of a width up to 1, where 0 is a dot
const _ty_dashes = Dict(
    :dash => (3, 3),
    :dot => (0, 2),
    :dashdot => (3, 2, 0, 2),
    :dashdotdot => (3, 2, 0.7, 2, 0.7, 2),
)

function ty_dash(style, width)
    lengths = get(_ty_dashes, style, nothing)
    if lengths ≡ nothing
        return "\"solid\""
    end
    return ty_array(map(l -> l == 0 ? "\"dot\"" : ty_pt(l * max(width, 1)), lengths))
end

# a line width of 1 is 0.75pt, a pixel at 96 dpi
ty_stroke(c, width, style = :solid) = if width > 0 && alpha(c) > 0
    "(paint: $(ty_color(c)), thickness: $(ty_pt(0.75width)), dash: $(ty_dash(style, width)))"
else
    "none"
end

ty_halign(a) = (left = "left", center = "center", hcenter = "center", right = "right")[a]
ty_valign(a) = (top = "top", center = "horizon", vcenter = "horizon", bottom = "bottom")[a]

"an image of the matrix `colors`, a pixel per element with the first row on top"
function ty_image(colors)
    bytes = IOBuffer()
    for row in eachrow(colors), c in row
        rgba = RGBA(c)
        for v in (red(rgba), green(rgba), blue(rgba), alpha(rgba))
            print(bytes, round(Int, 255clamp(v, 0, 1)), ',')
        end
    end
    h, w = size(colors)
    return "image(bytes(($(String(take!(bytes))))), format: (encoding: \"rgba8\", width: $w, height: $h), scaling: \"pixelated\", fit: \"stretch\")"
end

"place `code` in the box from `(x, y)` with the size `(w, h)`, in mm from the top left corner of the page"
ty_place(io, x, y, w, h, align, code) = println(
    io,
    "#place(top + left, dx: $(ty_mm(x)), dy: $(ty_mm(y)), box(width: $(ty_mm(w)), height: $(ty_mm(h)), align($align, $code)))",
)

# ---------------------------------------------------------------------------------
# drawing in data coordinates, all that depends on Lilaq (github.com/lilaq-project/lilaq):
# another package has to provide the same functions, and its imports in `PREAMBLE`

draw_line(io, x, y, stroke, tail, head) = println(
    io,
    "  lq.plot($(ty_nums(x)), $(ty_nums(y)), mark: none, stroke: $stroke",
    head ? ", tip: tiptoe.stealth" : "", tail ? ", toe: tiptoe.stealth" : "", "),",
)

draw_polygon(io, x, y, fill, stroke) = println(
    io,
    "  lq.path($(join(("($(ty_num(a)), $(ty_num(b)))" for (a, b) in zip(x, y)), ", ")), closed: true, fill: $fill, stroke: $stroke),",
)

draw_band(io, x, lo, hi, fill) =
    println(io, "  lq.fill-between($(ty_nums(x)), $(ty_nums(lo)), y2: $(ty_nums(hi)), fill: $fill),")

draw_markers(io, x, y, mark) =
    println(io, "  lq.plot($(ty_nums(x)), $(ty_nums(y)), stroke: none, mark: $mark, clip: false),")

# `align` is the side of the text which touches the point
draw_text(io, x, y, align, text) = println(io, "  lq.place($(ty_num(x)), $(ty_num(y)), align: $align, $text),")

"lines across the plot area at the values `vals` of an axis"
draw_rules(io, letter, vals, stroke) =
    println(io, "  lq.$(letter ≡ :x ? "vlines" : "hlines")($(join(map(ty_num, vals), ", ")), z-index: 0, stroke: $stroke),")

function draw_axis(io, letter, axis)
    println(io, "  $(letter)lim: ($(ty_num(axis.lims[1])), $(ty_num(axis.lims[2]))), $(letter)scale: \"$(axis.log ? "log" : "linear")\",")
    axis.visible || return println(io, "  $(letter)axis: none,")
    options = ["position: $(axis.position)", "stroke: $(axis.stroke)"]
    push!(options, "mirror: " * (axis.opposite ≡ :ticks ? "(ticks: true)" : axis.opposite ≡ :line ? "(ticks: false)" : "false"))
    if isempty(axis.ticks)
        push!(options, "ticks: none", "subticks: none")
    else
        list = ty_array("($(ty_num(v)), $label)" for (v, label) in axis.ticks)
        push!(options, "ticks: $list.map(t => (t.at(0), $(axis.ticklabel)))")
        push!(options, isempty(axis.minorticks) ? "subticks: none" : "locate-subticks: (..) => (ticks: $(ty_nums(axis.minorticks)))")
    end
    axis.guide ≡ nothing || push!(options, "label: lq.label(kind: \"$letter\", pad: 0.4em, $(axis.guide))")
    return println(io, "  $(letter)axis: ($(join(options, ", "))),")
end

"""
an image of `colors`, a row for each y and a column for each x, spread evenly over the scaled axes from the first
corner `(x0, y0)` to the other one
"""
draw_image(io, (x0, x1), (y0, y1), colors) =
    println(io, "  lq.colormesh(($(ty_num(x0)), $(ty_num(x1))), ($(ty_num(y0)), $(ty_num(y1))), $(ty_image(colors))),")

"one polygon around all of `loops`, filled where it is inside an odd number of them"
function draw_region(io, loops, fill)
    x, y = Float64[], Float64[]
    for (lx, ly) in loops
        append!(x, lx, first(lx))
        append!(y, ly, first(ly))
    end
    # back along the same way, so the bridges between the loops enclose nothing
    for (lx, ly) in Iterators.reverse(loops)
        push!(x, first(lx))
        push!(y, first(ly))
    end
    return draw_polygon(io, x, y, fill, "none")
end

"draw the axes with the plot area `(x, y, w, h)` in mm, and what `f` draws in them"
function draw_axes(f, io, (x, y, w, h), fill, tick_direction, evenodd, xaxis, yaxis)
    println(io, "#place(top + left, dx: $(ty_mm(x)), dy: $(ty_mm(y)), {")
    inset, outset = (in = (4, 0), out = (0, 4), none = (0, 0))[tick_direction]
    println(io, "  show: lq.set-tick(inset: $(inset)pt, outset: $(outset)pt)")
    evenodd && println(io, "  set std.curve(fill-rule: \"even-odd\")")
    println(io, "  lq.diagram(")
    println(io, "  width: $(ty_mm(w)), height: $(ty_mm(h)), bounds: \"data-area\", margin: 0%, grid: none, legend: none, fill: $fill,")
    draw_axis(io, :x, xaxis)
    draw_axis(io, :y, yaxis)
    f()
    return println(io, "  )\n})")
end

# ---------------------------------------------------------------------------------
# series

"`get_clims`, with limits a color can be taken from, as GR"
function color_limits(sp, series...)
    lo, hi = get_clims(sp, series...)
    if sp[:colorbar_scale] in PlotsBase.Commons._log_scales && !(lo > 0 && hi > 0 && lo != hi)
        lo, hi = PlotsBase.Colorbars.positive_clims(sp, (lo, hi), series...)
    end
    lo == hi && ((lo, hi) = lo == 0 ? (lo, one(lo)) : lo < 0 ? (lo, zero(lo)) : (zero(lo), hi))
    return lo, hi
end

"where the value `v` lies along the colorbar, from 0 to 1, or `NaN` if it has no place there"
function color_position(sp, v, (lo, hi))
    f = v -> v
    if (scale = sp[:colorbar_scale]) in PlotsBase.Commons._log_scales
        v > 0 || return NaN
        f = scale_inverse_scale_func(scale)[1]
    end
    return isfinite(v) ? clamp((f(v) - f(lo)) / (f(hi) - f(lo)), 0, 1) : NaN
end

line_stroke(sp, series, i, clims) = ty_stroke(
    plot_color(get_linecolor(series, clims, i, sp[:colorbar_scale]), get_linealpha(series, i)),
    get_linewidth(series, i) * get_scaling(sp, :lines),
    get_linestyle(series, i),
)

fill_color(sp, series, i, clims) =
    plot_color(get_fillcolor(series, clims, i, sp[:colorbar_scale]), get_fillalpha(series, i))

# the lines of a hatched cell, the diagonal ones with the corners which the next cells continue
const _rising = "((0pt, 6pt), (6pt, 0pt)), ((-1pt, 1pt), (1pt, -1pt)), ((5pt, 7pt), (7pt, 5pt))"
const _falling = "((0pt, 0pt), (6pt, 6pt)), ((5pt, -1pt), (7pt, 1pt)), ((-1pt, 5pt), (1pt, 7pt))"
const _across = "((0pt, 3pt), (6pt, 3pt))"
const _upright = "((3pt, 0pt), (3pt, 6pt))"
const _ty_hatches = Dict(
    :/ => _rising,
    :\ => _falling,
    :x => "$_rising, $_falling",
    :- => _across,
    :| => _upright,
    :+ => "$_across, $_upright",
)

function fill_code(sp, series, i, clims)
    color = ty_color(fill_color(sp, series, i, clims))
    style = get_fillstyle(series, i)
    if style ≡ nothing
        return color
    end
    return "hatch($color, ($(get(_ty_hatches, style, _rising)),))"
end

const _line_marks = Dict(
    :+ => "(((-1, 0), (1, 0)), ((0, -1), (0, 1)))",
    :x => "(((-0.7, -0.7), (0.7, 0.7)), ((-0.7, 0.7), (0.7, -0.7)))",
    :hline => "(((-1, 0), (1, 0)),)",
    :vline => "(((0, -1), (0, 1)),)",
)

function marker_code(sp, series, i, clims, size = _getvalue(series[:markersize], i))
    size isa Tuple && (size = sqrt(prod(size)))
    # as `bar`, whose markers only carry the hover labels
    size > 0 || return
    shape = _getvalue(series[:markershape], i)
    scale = get_scaling(sp, :markers)
    fill = plot_color(get_markercolor(series, clims, i, sp[:colorbar_scale]), get_markeralpha(series, i))
    stroke = ty_stroke(
        plot_color(get_markerstrokecolor(series, i), get_markerstrokealpha(series, i)),
        get_markerstrokewidth(series, i) * get_scaling(sp, :lines),
    )
    radius = ty_pt(0.75size * scale)
    return if haskey(_line_marks, shape)
        "line-mark($(_line_marks[shape]), $radius, $(ty_stroke(fill, 1.5get_scaling(sp, :lines))))"
    elseif shape ≡ :circle
        "circle-mark($radius, $(ty_color(fill)), $stroke)"
    elseif shape ≡ :pixel
        "circle-mark(0.4pt, $(ty_color(fill)), none)"
    else
        xs, ys = coords(shape isa Shape ? shape : Shape(shape))
        corners = ("($(round(x; digits = 3)), $(round(-y; digits = 3)))" for (x, y) in zip(xs, ys))
        "shape-mark($(ty_array(corners)), $radius, $(ty_color(fill)), $stroke)"
    end
end

# ---------------------------------------------------------------------------------
# heatmaps and contours

is_even(v, scale) = PlotsBase.is_uniformly_spaced(map(scale_inverse_scale_func(scale)[1], v))

# the cell between `edges` which each of `n` even steps along the scaled axis falls into
function pixel_cells(edges, scale, n = 500)
    v = map(scale_inverse_scale_func(scale)[1], edges)
    return [clamp(searchsortedlast(v, t), 1, length(v) - 1) for t in range(first(v), last(v), 2n + 1)[2:2:end]]
end

function add_heatmap!(io, sp, series, clims)
    z = series[:z].surf
    xscale, yscale = sp[:xaxis][:scale], sp[:yaxis][:scale]
    # matrices for `x` and `y` come wrapped like `z`
    x, y = map(v -> v isa PlotsBase.Surfaces.AbstractSurface ? v.surf : v, (series[:x], series[:y]))
    xe, ye = PlotsBase.heatmap_edges(x, xscale, y, yscale, size(z))
    grad = PlotsBase.Commons.get_gradient(series[:fillcolor])
    alphas = PlotsBase.heatmap_alpha(series, z)
    colors = map(CartesianIndices(z)) do I
        v = z[I]
        α = alphas isa AbstractMatrix ? alphas[I] : alphas
        v isa Colorant && return RGBA(plot_color(v, α))
        t = color_position(sp, v, clims)
        isnan(t) ? RGBA(0, 0, 0, 0) : RGBA(plot_color(get(grad, t), α))
    end
    isempty(colors) && return
    if xe isa AbstractVector
        even = is_even(xe, xscale) && is_even(ye, yscale)
        # a polygon for each of many cells takes long to compile, so they are sampled onto an image
        if even || length(colors) > 1000
            even || (colors = colors[pixel_cells(ye, yscale), pixel_cells(xe, xscale)])
            return draw_image(io, (first(xe), last(xe)), (first(ye), last(ye)), colors)
        end
    end
    for I in CartesianIndices(colors)
        c = colors[I]
        alpha(c) > 0 || continue
        j, i = Tuple(I)
        x, y = if xe isa AbstractVector
            (xe[i], xe[i + 1], xe[i + 1], xe[i]), (ye[j], ye[j], ye[j + 1], ye[j + 1])
        else
            map(v -> (v[j, i], v[j, i + 1], v[j + 1, i + 1], v[j + 1, i]), (xe, ye))
        end
        # an outline hides the seams between cells, which would show twice through a translucent one
        stroke = alpha(c) == 1 ? "0.5pt + $(ty_color(c))" : "none"
        draw_polygon(io, x, y, ty_color(c), stroke)
    end
    return
end

"the grid of a contour as `Contour` takes it, or `nothing` for points which are not on one"
function contour_grid(series)
    x, y, z = map(PlotsBase.Commons.handle_surface, (series[:x], series[:y], series[:z]))
    if x isa AbstractVector
        size(z) == (length(x), length(y)) || return
    end
    return x, y, z
end

"the lines of `level` as `(x, y)`"
contour_lines(x, y, z, level) = [
    Contour.coordinates(line) for cl in Contour.levels(Contour.contours(x, y, z, [level]))
        for line in Contour.lines(cl)
]

# the edges of the bands of a filled contour: its levels, and `clims` where they reach beyond them
function band_edges(series, clims)
    edges = float(vec(collect(contour_levels(series, clims))))
    lo, hi = clims
    lo < first(edges) && pushfirst!(edges, lo)
    hi > last(edges) && push!(edges, hi)
    return edges
end

# as `GR`, which spreads the colors evenly over the bands, whatever their levels
function band_colors(series, n)
    grad = PlotsBase.Commons.get_gradient(series[:fillcolor])
    α = PlotsBase.uniform_fillalpha(series)
    return [RGBA(plot_color(get(grad, n > 1 ? (k - 1) / (n - 1) : 0.0), α)) for k in 1:n]
end

"the color of the contour line at `level`"
function level_color(sp, series, level, clims)
    c = series[:linecolor]
    c isa PlotsBase.PlotUtils.ColorGradient && (c = get(c, color_position(sp, level, clims)))
    return plot_color(c, get_linealpha(series))
end

function level_stroke(sp, series, level, clims)
    # the lines of a filled contour in the colors of its fill would not show, `GR` draws them black
    color = isfilledcontour(series) && series[:linecolor] == series[:fillcolor] ?
        plot_color(:black, get_linealpha(series)) : level_color(sp, series, level, clims)
    return ty_stroke(color, get_linewidth(series) * get_scaling(sp, :lines), get_linestyle(series))
end

# the grid with a border of no width and a value below any other, which closes the lines around the values above a level
function padded_grid(x, y, z, low)
    pad(v::AbstractVector) = [first(v); v; last(v)]
    pad(v::AbstractMatrix) = v[[1; axes(v, 1); end], [1; axes(v, 2); end]]
    zp = fill(low, size(z) .+ 2)
    zp[2:(end - 1), 2:(end - 1)] .= map(v -> isfinite(v) ? float(v) : low, z)
    return pad(x), pad(y), zp
end

function add_bands!(io, sp, series, (x, y, z), clims)
    zmin, zmax = PlotsBase.Commons.ignorenan_extrema(z)
    isfinite(zmin) || return
    span = zmax > zmin ? zmax - zmin : one(zmin)
    edges = band_edges(series, clims)
    length(edges) > 1 || return
    colors = band_colors(series, length(edges) - 1)
    grid = padded_grid(x, y, z, float(zmin) - 1.0e6span)
    # the lowest band takes the values below it as well
    bounds = [min(first(edges), zmin) - 1.0e-6span; edges[2:(end - 1)]]
    loops = [contour_lines(grid..., level) for level in bounds]
    for (k, c) in enumerate(colors)
        isempty(loops[k]) && continue
        # an opaque band goes under the ones above it, which leaves no seam, a translucent one stops at the next
        region = alpha(c) == 1 || k == length(colors) ? loops[k] : [loops[k]; loops[k + 1]]
        draw_region(io, region, ty_color(c))
    end
    return
end

function add_contour_label!(io, sp, lines, str)
    isempty(lines) && return
    x, y = argmax(line -> length(first(line)), lines)
    mid = cld(length(x), 2)
    font = tickfont(sp[:xaxis])
    text = ty_text(str, font, get_scaling(sp, :fonts))
    bg = ty_color(plot_color(sp[:background_color_inside]))
    return draw_text(io, x[mid], y[mid], "center + horizon", "box(fill: $bg, inset: 1pt, $text)")
end

function add_contour!(io, sp, series, clims)
    if (grid = contour_grid(series)) ≡ nothing
        @maxlog_warn "PlotsBase(Typst): contours of points which are not on a grid are not implemented"
        return
    end
    filled = isfilledcontour(series)
    filled && add_bands!(io, sp, series, grid, clims)
    # as `GR`, which draws no line at the upper edge of the last band
    top = filled ? last(band_edges(series, clims)) : Inf
    levels = collect(contour_levels(series, clims))
    texts = DataSeries.contour_label_texts(series, levels)
    for (k, level) in enumerate(levels)
        lines = contour_lines(grid..., level)
        if level < top && (stroke = level_stroke(sp, series, level, clims)) ≢ "none"
            foreach(((x, y),) -> draw_line(io, x, y, stroke, false, false), lines)
        end
        DataSeries.has_contour_labels(series) &&
            add_contour_label!(io, sp, lines, texts ≡ nothing ? string(round(level; sigdigits = 3)) : texts[k])
    end
    return
end

# ---------------------------------------------------------------------------------

# whether a log axis has no place for `v`
off_log_axis(sp, letter, v) =
    sp[get_attr_symbol(letter, :axis)][:scale] in PlotsBase.Commons._log_scales && v isa Real && v <= 0

# lines and shapes leave the plot area towards such values, as with Matplotlib
function on_axis(sp, letter, v)
    below = first(axis_limits(sp, letter)) / 1000
    return map(t -> off_log_axis(sp, letter, t) ? below : t, v)
end

function add_series!(io, sp, series)
    st = series[:seriestype]
    clims = color_limits(sp, series)
    st ≡ :heatmap && return add_heatmap!(io, sp, series, clims)
    st ≡ :contour && return add_contour!(io, sp, series, clims)
    x, y = if st ≡ :straightline
        PlotsBase.straightline_data(series)
    elseif st ≡ :shape
        PlotsBase.shape_data(series)
    else
        series[:x], series[:y]
    end
    (x ≡ nothing || isempty(x)) && return

    xl, yl = on_axis(sp, :x, x), on_axis(sp, :y, y)
    if st ≡ :shape
        for segment in series_segments(series, st)
            i, rng = segment.attr_index, segment.range
            draw_polygon(io, xl[rng], yl[rng], fill_code(sp, series, i, clims), line_stroke(sp, series, i, clims))
        end
    elseif st in (:path, :straightline)
        add_path!(io, sp, series, xl, yl, clims)
    end
    st ≢ :shape && series[:markershape] ≢ :none && add_markers!(io, sp, series, x, y, clims)
    return add_series_annotations!(io, sp, series, x, y)
end

function add_path!(io, sp, series, x, y, clims)
    segments = collect(series_segments(series, series[:seriestype]; check = true))
    fillrange = series[:fillrange]
    if fillrange ≢ nothing
        lo, hi = is_2tuple(fillrange) ? fillrange : (fillrange, y)
        ymin, ymax = axis_limits(sp, :y)
        for segment in segments
            i, rng = segment.attr_index, segment.range
            length(rng) > 1 || continue
            # a log axis has no place for a bound of zero
            bound(v) = [clamp(_getvalue(v, j), ymin, ymax) for j in rng]
            draw_band(io, x[rng], bound(lo), bound(hi), fill_code(sp, series, i, clims))
        end
    end
    for segment in PlotsBase.DataSeries.join_segments(series, segments, clims)
        i, rng = segment.attr_index, segment.range
        length(rng) > 1 || continue
        (stroke = line_stroke(sp, series, i, clims)) == "none" && continue
        draw_line(io, x[rng], y[rng], stroke, arrow_ends(series, x, y, rng)...)
    end
    return
end

# whether the line has a head at its start and at its end, not at those of each of the segments with a color of their own
function arrow_ends(series, x, y, rng)
    (arrow = series[:arrow]) isa Arrow || return false, false
    breaks(j) = !checkbounds(Bool, x, j) || isnan(x[j]) || isnan(y[j])
    return arrow.side in (:tail, :both) && breaks(first(rng) - 1), arrow.side in (:head, :both) && breaks(last(rng) + 1)
end

function add_markers!(io, sp, series, x, y, clims)
    # neighbors which look alike share a call
    mark, js = nothing, Int[]
    function flush()
        mark ≡ nothing || isempty(js) || draw_markers(io, x[js], y[js], mark)
        return empty!(js)
    end
    (xmin, xmax), (ymin, ymax) = axis_limits(sp, :x), axis_limits(sp, :y)
    for segment in series_segments(series, :scatter)
        code = marker_code(sp, series, segment.attr_index, clims)
        code == mark || flush()
        mark = code
        append!(js, filter(j -> xmin ≤ x[j] ≤ xmax && ymin ≤ y[j] ≤ ymax, segment.range))
    end
    return flush()
end

function add_annotation!(io, sp, x, y, str, font)
    if off_log_axis(sp, :x, x) || off_log_axis(sp, :y, y)
        return
    end
    align = "$(ty_halign(font.halign)) + $(ty_valign(font.valign))"
    return draw_text(io, x, y, align, ty_rotate(ty_text(str, font, get_scaling(sp, :fonts)), font.rotation))
end

add_series_annotations!(io, sp, series, x, y) =
    for (xi, yi, str, font) in EachAnn(series[:series_annotations], x, y)
    add_annotation!(io, sp, xi, yi, str, font)
end

# ---------------------------------------------------------------------------------
# axes

const _bare_frames = :none, :grid, :zerolines

# what `draw_axis` needs to know of an axis
function axis_info(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    frame, fonts = sp[:framestyle], get_scaling(sp, :fonts)
    lims = axis_limits(sp, letter)
    sides = letter ≡ :x ? ("bottom", "top") : ("left", "right")
    ticks = PlotsBase.get_ticks(sp, axis)
    vals, labels = ticks isa Tuple ? ticks : ([], [])
    minor = isempty(vals) ? nothing : get_minor_ticks(sp, axis, ticks)
    guide = PlotsBase.get_guide(axis)
    return (;
        lims = axis[:flip] ? reverse(lims) : lims,
        # the ticks are given, so the base of a logarithm makes no difference
        log = axis[:scale] in PlotsBase.Commons._log_scales,
        visible = frame ≢ :none && axis[:showaxis],
        position = frame ≡ :origin ? "0.0" : sides[axis[:mirror] ? 2 : 1],
        stroke = frame in _bare_frames ? "none" : ty_stroke(plot_color(axis[:foreground_color_axis]), get_scaling(sp, :lines)),
        opposite = frame ≡ :box ? :ticks : frame ≡ :semi ? :line : :none,
        ticks = [(v, ty_text(label)) for (v, label) in zip(vals, labels) if !(frame ≡ :origin && iszero(v))],
        ticklabel = ty_rotate("text($(ty_font(tickfont(axis), fonts)), t.at(1))", axis[:rotation]),
        minorticks = something(minor, []),
        guide = isempty(guide) ? nothing : ty_text(guide, guidefont(axis), fonts),
    )
end

function add_grid!(io, sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    sp[:framestyle] ≡ :none && return
    ticks = PlotsBase.get_ticks(sp, axis)
    ticks isa Tuple || return
    scale = get_scaling(sp, :lines)
    draw(vals, c, α, w, style) =
        isempty(vals) || draw_rules(io, letter, vals, ty_stroke(plot_color(c, α), w * scale, style))
    if axis[:minorgrid] && (minor = get_minor_ticks(sp, axis, ticks)) ≢ nothing
        draw(minor, axis[:foreground_color_minor_grid], axis[:minorgridalpha], axis[:minorgridlinewidth], axis[:minorgridstyle])
    end
    axis[:grid] &&
        draw(first(ticks), axis[:foreground_color_grid], axis[:gridalpha], axis[:gridlinewidth], axis[:gridstyle])
    if sp[:framestyle] ≡ :zerolines
        lo, hi = axis_limits(sp, letter)
        lo ≤ 0 ≤ hi && draw([0], axis[:foreground_color_axis], nothing, 1, :solid)
    end
    return
end

# the plot area in mm as `(x, y, width, height)`, shrunk about its center to keep the aspect ratio
function data_area(sp)
    pa = PlotsBase.plotarea(sp)
    x, y, w, h = map(f -> f(pa).value, (PlotsBase.left, PlotsBase.top, PlotsBase.width, PlotsBase.height))
    ratio = get_aspect_ratio(sp)
    ratio ≡ :none && return x, y, w, h
    ratio in (:equal, :auto) && (ratio = 1)
    spans = map((:x, :y)) do letter
        f = scale_inverse_scale_func(sp[get_attr_symbol(letter, :axis)][:scale])[1]
        lo, hi = axis_limits(sp, letter)
        f(hi) - f(lo)
    end
    target = spans[1] / spans[2] / ratio
    w2, h2 = min(w, h * target), min(h, w / target)
    return x + (w - w2) / 2, y + (h - h2) / 2, w2, h2
end

function add_axes!(io, sp, area)
    bg = plot_color(sp[:background_color_inside])
    fill = alpha(bg) == 0 ? "none" : ty_color(bg)
    evenodd = any(isfilledcontour, series_list(sp))
    return draw_axes(io, area, fill, sp[:xaxis][:tick_direction], evenodd, axis_info(sp, :x), axis_info(sp, :y)) do
        foreach(letter -> add_grid!(io, sp, letter), (:x, :y))
        foreach(series -> add_series!(io, sp, series), series_list(sp))
        for ann in sp[:annotations]
            xi, yi, val = locate_annotation(sp, ann...)
            add_annotation!(io, sp, xi, yi, val.str, val.font)
        end
    end
end

# ---------------------------------------------------------------------------------
# legend

const _key_width = 20  # pt, of the line next to a label

function legend_key(sp, series)
    clims = color_limits(sp, series)
    st = series[:seriestype]
    size = sp[:legend_font_size] * get_scaling(sp, :fonts)
    parts = String[]
    if st ≡ :shape || series[:fillrange] ≢ nothing
        stroke = st ≡ :shape ? line_stroke(sp, series, 1, clims) : "none"
        push!(parts, "std.place(horizon, rect(width: 100%, height: 80%, fill: $(fill_code(sp, series, 1, clims)), stroke: $stroke))")
    end
    if st ≡ :contour
        level = PlotsBase.Commons.ignorenan_mean(collect(contour_levels(series, clims)))
        push!(parts, "std.place(horizon, line(length: 100%, stroke: $(level_stroke(sp, series, level, clims))))")
    end
    st in (:path, :straightline) && get_linewidth(series) > 0 &&
        push!(parts, "std.place(horizon, line(length: 100%, stroke: $(line_stroke(sp, series, 1, clims))))")
    if st ≢ :shape && series[:markershape] ≢ :none &&
            (mark = marker_code(sp, series, 1, clims, PlotsBase.legend_markersize(sp, series) / 2)) ≢ nothing
        push!(parts, "std.place(dx: 50%, dy: 50%, $mark(none))")
    end
    return "box(width: $(_key_width)pt, height: $(ty_pt(size)), {$(join(parts, "; "))})"
end

shows_legend(sp) = sp[:legend_position] ∉ (:none, false, nothing) && !isempty(PlotsBase.legend_series_list(sp))

"where the legend goes: the angle from the center, and whether it is `:inner` or `:outer`"
function legend_angle(sp)
    pos = sp[:legend_position]
    pos ≡ :best && (pos = PlotsBase._guess_best_legend_position(pos, sp))
    return PlotsBase.legend_angle(pos)
end

# the size of the legend in mm, which has to be estimated since Typst measures the text
function legend_size(sp)
    labels = [string(s[:label]) for s in PlotsBase.legend_series_list(sp)]
    ncols = PlotsBase.legend_ncols(sp, length(labels))
    size = sp[:legend_font_size] * get_scaling(sp, :fonts)
    title = sp[:legend_title] ≡ nothing ? "" : string(sp[:legend_title])
    title_size = isempty(title) ? 0 : sp[:legend_title_font_size] * get_scaling(sp, :fonts)
    w = max(ncols * (_key_width + 10 + 0.55size * maximum(length, labels)), 0.6title_size * length(title)) + 10
    h = cld(length(labels), ncols) * 1.5size + 1.5title_size + 6
    return w * 25.4 / 72, h * 25.4 / 72
end

function add_legend!(io, sp, (x, y, w, h))
    shows_legend(sp) || return
    scale = get_scaling(sp, :fonts)
    series = PlotsBase.legend_series_list(sp)
    ncols = PlotsBase.legend_ncols(sp, length(series))
    cells = String[]
    if (title = sp[:legend_title]) ≢ nothing && !isempty(string(title))
        push!(cells, "grid.cell(colspan: $(2ncols), align: center, $(ty_text(title, PlotsBase.legendtitlefont(sp), scale)))")
    end
    for s in series
        push!(cells, legend_key(sp, s), ty_text(s[:label], legendfont(sp), scale))
    end
    code = string(
        "box(fill: $(ty_color(plot_color(sp[:legend_background_color]))), ",
        "stroke: $(ty_stroke(plot_color(sp[:legend_foreground_color]), get_scaling(sp, :lines))), inset: 3pt, ",
        "grid(columns: $(2ncols), align: horizon + left, column-gutter: 5pt, row-gutter: 4pt, $(join(cells, ", "))))",
    )
    pad = 1.5
    pos = sp[:legend_position]
    if is_2tuple(pos) && all(p -> p isa Real, pos)
        # the top left corner, in fractions of the plot area from its bottom left corner
        return println(io, "#place(top + left, dx: $(ty_mm(x + pos[1] * w)), dy: $(ty_mm(y + (1 - pos[2]) * h)), $code)")
    end
    θ, where = legend_angle(sp)
    col, row = map(PlotsBase.legend_anchor_index, (cosd(θ), sind(θ)))
    align = "$(("left", "center", "right")[col]) + $(("bottom", "horizon", "top")[row])"
    if where ≡ :outer
        bb = PlotsBase.bbox(sp)
        l, t = PlotsBase.left(bb).value, PlotsBase.top(bb).value
        if col == 2
            t += PlotsBase.title_padding(sp).value
            y, h = t, PlotsBase.bottom(bb).value - t - pad
        else
            x, w = l + pad, PlotsBase.width(bb).value - 2pad
        end
        return ty_place(io, x, y, w, h, align, code)
    end
    return ty_place(io, x + pad, y + pad, w - 2pad, h - 2pad, align, code)
end

# ---------------------------------------------------------------------------------
# colorbar, drawn without Lilaq

# mm
const _cbar_gap, _cbar_width, _cbar_tick, _cbar_space = 2.0, 4.0, 1.0, 1.0

"the side of the plot area the colorbar is on"
colorbar_side(sp) = (side = sp[:colorbar]) in (:left, :top, :bottom) ? side : :right

"the subplot whose colorbar is drawn for `sp` and its twins, or `nothing`"
function colorbar_subplot(sp)
    twins = PlotsBase.twins(sp)
    i = findfirst(hascolorbar, twins)
    return i ≡ nothing ? nothing : twins[i]
end

# the room the axes of `sp` and its twins take on a side of the plot area
function axes_padding(sp, side)
    letter = side in (:left, :right) ? :y : :x
    return maximum(PlotsBase.twins(sp)) do s
        axis = s[get_attr_symbol(letter, :axis)]
        (side ≡ (axis[:mirror] ? (letter ≡ :y ? :right : :top) : (letter ≡ :y ? :left : :bottom))) || return 0.0
        # Lilaq puts the guide of a horizontal axis further out than `guide_padding` reckons
        spare = letter ≡ :x && !isempty(PlotsBase.get_guide(axis)) ? 2.0 : 0.0
        get_thickness_scaling(s) * (PlotsBase.tick_padding(s, axis) + PlotsBase.guide_padding(axis)).value + spare
    end
end

function colorbar_ticks(sp)
    PlotsBase.Ticks._has_ticks(sp[:colorbar_ticks]) || return []
    clims = color_limits(sp)
    ticks = get_colorbar_ticks(sp; clims)
    ticks isa Tuple || return []
    lo, hi = minmax(clims...)
    return [(color_position(sp, v, clims), string(label)) for (v, label) in zip(ticks...) if lo ≤ v ≤ hi]
end

colorbar_title(sp) = (title = sp[:colorbar_title]) isa PlotsBase.PlotText ? (title.str, title.font) :
    (string(title), PlotsBase.colorbartitlefont(sp))

# estimated, since Typst measures the text: the width and height of a label in mm
function label_size(sp, str, font, angle)
    size = font.pointsize * get_scaling(sp, :fonts) * 25.4 / 72
    w = 0.55size * length(replace(str, r"[\^{}$]" => ""))
    s, c = abs.(sincosd(angle))
    return w * c + 1.2size * s, w * s + 1.2size * c
end

# across the colorbar: the room for the tick labels and for the title
function colorbar_text_sizes(sp)
    horizontal = colorbar_side(sp) in (:top, :bottom)
    font = PlotsBase.colorbartickfont(sp)
    ticks = colorbar_ticks(sp)
    across = horizontal ? last : first
    labels = maximum(t -> across(label_size(sp, last(t), font, font.rotation)), ticks; init = 0.0)
    str, tfont = colorbar_title(sp)
    title = isempty(str) ? 0.0 : 1.2tfont.pointsize * get_scaling(sp, :fonts) * 25.4 / 72
    return labels, title
end

"the thickness of the colorbar in mm, `colorbar_width` being a fraction of the plot area, as is its height"
function colorbar_thickness(sp, across)
    f = sp[colorbar_side(sp) in (:top, :bottom) ? :colorbar_height : :colorbar_width]
    return f ≡ :auto ? _cbar_width : f * across
end

# from the axes to the far end of the title of the colorbar
function colorbar_extent(sp, across)
    labels, title = colorbar_text_sizes(sp)
    return _cbar_gap + colorbar_thickness(sp, across) + _cbar_tick + _cbar_space + labels +
        (title > 0 ? _cbar_space + title : 0.0)
end

# the colors of a smooth bar, from the first to the last value
function colorbar_gradient(sp, series)
    grad = PlotsBase.Commons.get_gradient(get_colorgradient(series))
    st = series[:seriestype]
    key = st ≡ :heatmap ? :fillalpha : series[:marker_z] ≢ nothing ? :markeralpha :
        series[:line_z] ≢ nothing ? :linealpha : :fillalpha
    α = series[key]
    (α isa AbstractArray || α == 0) && (α = nothing)
    return [RGBA(plot_color(get(grad, t), α)) for t in range(0, 1, length = 256)]
end

function add_colorbar!(io, sp, (x, y, w, h))
    colorbar_subplot(sp) ≡ sp || return
    clims = color_limits(sp)
    all(isfinite, clims) || return
    side = colorbar_side(sp)
    horizontal = side in (:top, :bottom)
    along, across = horizontal ? (w, h) : (h, w)
    f = sp[horizontal ? :colorbar_width : :colorbar_height]
    len = f ≡ :auto ? along : f * along
    thick = colorbar_thickness(sp, across)
    offset = axes_padding(sp, side) + _cbar_gap
    start = (horizontal ? x : y) + (along - len) / 2
    colored = Dict{Any, Series}()
    for s in mapreduce(series_list, vcat, PlotsBase.twins(sp))
        (style = colorbar_style(s)) ≡ nothing || (colored[style] = s)
    end
    lower, upper = Colorbars.colorbar_extends(sp)
    # the lines of a contour have no end colors to extend
    if !haskey(colored, Colorbars.cbar_gradient) && !haskey(colored, Colorbars.cbar_fill)
        lower = upper = false
    end
    # the pointed ends take part of the length, the bar between them the rest
    tip = 0.05len
    start += (horizontal ? lower : upper) * tip
    len -= (lower + upper) * tip
    # the side of the bar next to the plot area, and the direction away from it
    near, out = side ≡ :right ? (x + w + offset, 1) : side ≡ :left ? (x - offset, -1) :
        side ≡ :bottom ? (y + h + offset, 1) : (y - offset, -1)
    far = near + out * thick
    # a point of the page at the fraction `t` of the length and the position `p` across
    point(t, p) = horizontal ? (start + t * len, p) : (p, start + (1 - t) * len)
    # the box between two such points
    function box(t1, p1, t2, p2)
        (x1, y1), (x2, y2) = point(t1, p1), point(t2, p2)
        return min(x1, x2), min(y1, y2), abs(x2 - x1), abs(y2 - y1)
    end
    place(code, x, y) = println(io, "#place(top + left, dx: $(ty_mm(x)), dy: $(ty_mm(y)), $code)")
    function rectangle(b, args)
        bx, by, bw, bh = b
        return place("rect(width: $(ty_mm(bw)), height: $(ty_mm(bh)), $args)", bx, by)
    end
    function segment(t1, p1, t2, p2, stroke)
        (x1, y1), (x2, y2) = point(t1, p1), point(t2, p2)
        return place("line(start: (0mm, 0mm), end: ($(ty_mm(x2 - x1)), $(ty_mm(y2 - y1))), stroke: $stroke)", x1, y1)
    end

    function polygon(corners, args)
        points = ("($(ty_mm(px)), $(ty_mm(py)))" for (px, py) in (point(t, p) for (t, p) in corners))
        return place("polygon($args, $(join(points, ", ")))", 0, 0)
    end
    middle = (near + far) / 2
    function pointed_ends(low_color, high_color)
        if lower
            polygon(((0, near), (-tip / len, middle), (0, far)), "fill: $(ty_color(low_color))")
        end
        if upper
            polygon(((1, near), (1 + tip / len, middle), (1, far)), "fill: $(ty_color(high_color))")
        end
        return
    end

    println(io)
    if (series = get(colored, Colorbars.cbar_gradient, nothing)) ≢ nothing
        colors = colorbar_gradient(sp, series)
        pointed_ends(first(colors), last(colors))
        colors = horizontal ? permutedims(colors) : reshape(reverse(colors), :, 1)
        bx, by, bw, bh = box(0, near, 1, far)
        image = ty_image(colors)
        place("box(width: $(ty_mm(bw)), height: $(ty_mm(bh)), $(chopsuffix(image, ")")), width: 100%, height: 100%))", bx, by)
    end
    if (series = get(colored, Colorbars.cbar_fill, nothing)) ≢ nothing
        edges = band_edges(series, clims)
        t = [color_position(sp, v, clims) for v in edges]
        colors = band_colors(series, length(edges) - 1)
        pointed_ends(first(colors), last(colors))
        for (k, c) in enumerate(colors)
            # as the bands of the plot, an opaque one goes under the next ones
            to = alpha(c) == 1 ? t[end] : t[k + 1]
            rectangle(box(t[k], near, to, far), "fill: $(ty_color(c))")
        end
    end
    if (series = get(colored, Colorbars.cbar_lines, nothing)) ≢ nothing
        for level in contour_levels(series, clims)
            t = color_position(sp, level, clims)
            isnan(t) || segment(t, near, t, far, level_stroke(sp, series, level, clims))
        end
    end

    border_color, border_width = colorbar_border(sp)
    border_width ≡ :auto && ((border_color, border_width) = (sp[:foreground_color_subplot], 1))
    stroke = ty_stroke(plot_color(border_color), border_width * get_scaling(sp, :lines))
    if stroke != "none"
        if lower || upper
            corners = [(0.0, near)]
            if lower
                push!(corners, (-tip / len, middle))
            end
            push!(corners, (0, far), (1, far))
            if upper
                push!(corners, (1 + tip / len, middle))
            end
            push!(corners, (1, near))
            polygon(corners, "stroke: $stroke")
        else
            rectangle(box(0, near, 1, far), "stroke: $stroke")
        end
    end

    tick_width = (lw = sp[:colorbar_tick_line_width]) ≡ :auto ? 1 : lw
    tick_stroke = ty_stroke(plot_color(sp[:colorbar_tick_color]), tick_width * get_scaling(sp, :lines))
    font = PlotsBase.colorbartickfont(sp)
    scale = get_scaling(sp, :fonts)
    labels, title = colorbar_text_sizes(sp)
    text_at = far + out * (_cbar_tick + _cbar_space)
    for (t, label) in colorbar_ticks(sp)
        tick_stroke == "none" || segment(t, far, t, far + out * _cbar_tick, tick_stroke)
        lw, lh = label_size(sp, label, font, font.rotation)
        lx, ly = point(t, text_at)
        code = ty_rotate(ty_text(label, font, scale), font.rotation)
        if horizontal
            ty_place(io, lx - lw, out > 0 ? ly : ly - lh, 2lw, lh, "center + $(out > 0 ? "top" : "bottom")", code)
        else
            ty_place(io, out > 0 ? lx : lx - 2lw, ly - lh / 2, 2lw, lh, "$(out > 0 ? "left" : "right") + horizon", code)
        end
    end
    title > 0 || return
    str, tfont = colorbar_title(sp)
    code = ty_rotate(ty_text(str, tfont, scale), tfont.rotation + (horizontal ? 0 : 90))
    center = text_at + out * (labels + _cbar_space + title / 2)
    tx, ty = point(0.5, center)
    return horizontal ? ty_place(io, tx - along / 2, ty - title / 2, along, title, "center + horizon", code) :
        ty_place(io, tx - title / 2, ty - along / 2, title, along, "center + horizon", code)
end

function add_colorbar_padding!(sp)
    (cbar = colorbar_subplot(sp)) ≡ nothing && return
    side = colorbar_side(cbar)
    # the subplot has no size yet, so a thickness given as a fraction is taken of its share of the layout
    k = side in (:top, :bottom) ? 2 : 1
    across = (sp.plt[:size][k] * PlotsBase.px).value / size(sp.plt.layout.grid, 3 - k)
    extent = colorbar_extent(cbar, across) * PlotsBase.mm
    l, t, r, b = sp.minpad
    return sp.minpad = side ≡ :left ? (l + extent, t, r, b) : side ≡ :top ? (l, t + extent, r, b) :
        side ≡ :right ? (l, t, r + extent, b) : (l, t, r, b + extent)
end

# ---------------------------------------------------------------------------------
# the page

function add_title!(io, sp, (x, _, w, _))
    isempty(sp[:title]) && return
    scale = get_scaling(sp, :fonts)
    bb = PlotsBase.bbox(sp)
    halign = get((left = "left", right = "right"), sp[:titlelocation], "center")
    top = PlotsBase.top(bb).value + sp[:top_margin].value
    return ty_place(io, x, top, w, PlotsBase.title_padding(sp).value, "$halign + top", ty_text(sp[:title], PlotsBase.titlefont(sp), scale))
end

# a title or label of the whole plot, a subplot of its own
function add_plot_text!(io, sp)
    bb = PlotsBase.bbox(sp)
    area = map(f -> f(bb).value, (PlotsBase.left, PlotsBase.top, PlotsBase.width, PlotsBase.height))
    scale = get_scaling(sp, :fonts)
    isempty(sp[:title]) || ty_place(io, area..., "center + horizon", ty_rotate(ty_text(sp[:title], PlotsBase.titlefont(sp), scale), sp[:title_font_rotation]))
    for (letter, angle) in ((:x, 0), (:y, 90))
        axis = sp[get_attr_symbol(letter, :axis)]
        guide = PlotsBase.get_guide(axis)
        isempty(guide) && continue
        ty_place(io, area..., "center + horizon", ty_rotate(ty_text(guide, guidefont(axis), scale), angle))
    end
    return
end

function typst_source(io::IO, plt::Plot{TypstBackend})
    print(io, PREAMBLE)
    w, h = (v * PlotsBase.px for v in plt[:size])
    bg = plot_color(plt[:background_color_outside])
    println(io, "\n#set page(width: $(ty_mm(w)), height: $(ty_mm(h)), margin: 0pt, fill: $(alpha(bg) == 0 ? "none" : ty_color(bg)))")
    for sp in plt.subplots
        if PlotsBase.is_plot_text(sp)
            add_plot_text!(io, sp)
            continue
        end
        ispolar(sp) && @maxlog_warn "PlotsBase(Typst): polar plots are not implemented, drawing on straight axes"
        area = data_area(sp)
        println(io)
        add_axes!(io, sp, area)
        add_title!(io, sp, area)
        add_colorbar!(io, sp, area)
        add_legend!(io, sp, area)
    end
    return
end

function PlotsBase._update_min_padding!(sp::Subplot{TypstBackend})
    invoke(PlotsBase._update_min_padding!, Tuple{Subplot}, sp)
    # which does not know that `thickness_scaling` enlarges the texts
    margins = (sp[:left_margin], sp[:top_margin], sp[:right_margin], sp[:bottom_margin])
    sp.minpad = map((p, m) -> m + get_thickness_scaling(sp) * (p - m), sp.minpad, margins)
    add_colorbar_padding!(sp)
    pos = sp[:legend_position]
    (shows_legend(sp) && !(is_2tuple(pos) && pos[2] isa Real) && legend_angle(sp)[2] ≡ :outer) || return sp.minpad
    θ = legend_angle(sp)[1]
    col, row = map(PlotsBase.legend_anchor_index, (cosd(θ), sind(θ)))
    w, h = legend_size(sp) .* PlotsBase.mm
    l, t, r, b = sp.minpad
    return sp.minpad = if col == 2
        row == 3 ? (l, t + h, r, b) : (l, t, r, b + h)
    else
        col == 1 ? (l + w, t, r, b) : (l, t, r + w, b)
    end
end

function compile(io::IO, plt::Plot{TypstBackend}, format)
    out, err = IOBuffer(), IOBuffer()
    source = IOBuffer(sprint(typst_source, plt))
    cmd = `$(Typst_jll.typst()) compile --format $format --ppi $(plt[:dpi]) - -`
    success(pipeline(cmd; stdin = source, stdout = out, stderr = err)) ||
        error("Typst could not compile the plot:\n$(String(take!(err)))")
    write(io, take!(out))
    return
end

for (mime, format) in ("application/pdf" => "pdf", "image/svg+xml" => "svg", "image/png" => "png")
    @eval PlotsBase._show(io::IO, ::MIME{Symbol($mime)}, plt::Plot{TypstBackend}) = compile(io, plt, $format)
end
PlotsBase._show(io::IO, ::MIME"text/vnd.typst", plt::Plot{TypstBackend}) = typst_source(io, plt)

function PlotsBase._display(plt::Plot{TypstBackend})
    PlotsBase.open_browser_window(PlotsBase.pdf(plt, tempname(PlotsBase.tmpdir_name())))
    return
end

PlotsBase.@precompile_backend Typst

end
