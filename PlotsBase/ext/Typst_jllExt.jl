module Typst_jllExt

import PlotsBase: PlotsBase, PrecompileTools, _cycle, is_2tuple, texmath2unicode
import Typst_jll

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
        :dpi,
        :fill_z,
        :fillalpha,
        :fillcolor,
        :fillrange,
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
const _typst_seriestypes = [:path, :scatter, :shape, :straightline]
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

ty_string(s) = string('"', escape_string(s), '"')

"the Typst code of a text, where `10^3` or `10^{3}`, as in the labels of log ticks, gets a superscript"
function ty_text(s)
    code = map(split(texmath2unicode(string(s)), '\n')) do line
        parts, stop = String[], 1
        for m in eachmatch(r"(?<=\d)\^(?:\{([^{}]*)\}|([-−]?\d+))", line)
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

const _ty_dashes = Dict(
    :solid => "\"solid\"",
    :auto => "\"solid\"",
    :dash => "\"dashed\"",
    :dot => "\"dotted\"",
    :dashdot => "\"dash-dotted\"",
    :dashdotdot => "(3pt, 2pt, 0.7pt, 2pt, 0.7pt, 2pt)",
)

# a line width of 1 is 0.75pt, a pixel at 96 dpi
ty_stroke(c, width, style = :solid) = if width > 0 && alpha(c) > 0
    dash = get(_ty_dashes, style, "\"solid\"")
    "(paint: $(ty_color(c)), thickness: $(ty_pt(0.75width)), dash: $dash)"
else
    "none"
end

ty_halign(a) = (left = "left", center = "center", hcenter = "center", right = "right")[a]
ty_valign(a) = (top = "top", center = "horizon", vcenter = "horizon", bottom = "bottom")[a]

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

"draw the axes with the plot area `(x, y, w, h)` in mm, and what `f` draws in them"
function draw_axes(f, io, (x, y, w, h), fill, tick_direction, xaxis, yaxis)
    println(io, "#place(top + left, dx: $(ty_mm(x)), dy: $(ty_mm(y)), {")
    inset, outset = (in = (4, 0), out = (0, 4), none = (0, 0))[tick_direction]
    println(io, "  show: lq.set-tick(inset: $(inset)pt, outset: $(outset)pt)")
    println(io, "  lq.diagram(")
    println(io, "  width: $(ty_mm(w)), height: $(ty_mm(h)), bounds: \"data-area\", margin: 0%, grid: none, legend: none, fill: $fill,")
    draw_axis(io, :x, xaxis)
    draw_axis(io, :y, yaxis)
    f()
    return println(io, "  )\n})")
end

# ---------------------------------------------------------------------------------
# series

line_stroke(sp, series, i, clims) = ty_stroke(
    plot_color(get_linecolor(series, clims, i), get_linealpha(series, i)),
    get_linewidth(series, i) * get_scaling(sp, :lines),
    get_linestyle(series, i),
)

fill_color(series, i, clims) = plot_color(get_fillcolor(series, clims, i), get_fillalpha(series, i))

const _line_marks = Dict(
    :+ => "(((-1, 0), (1, 0)), ((0, -1), (0, 1)))",
    :x => "(((-0.7, -0.7), (0.7, 0.7)), ((-0.7, 0.7), (0.7, -0.7)))",
    :hline => "(((-1, 0), (1, 0)),)",
    :vline => "(((0, -1), (0, 1)),)",
)

function marker_code(sp, series, i, clims, size = _cycle(series[:markersize], i))
    size isa Tuple && (size = sqrt(prod(size)))
    # as `bar`, whose markers only carry the hover labels
    size > 0 || return
    shape = _cycle(series[:markershape], i)
    scale = get_scaling(sp, :markers)
    fill = plot_color(get_markercolor(series, clims, i), get_markeralpha(series, i))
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

function add_series!(io, sp, series)
    st = series[:seriestype]
    clims = get_clims(sp, series)
    x, y = if st ≡ :straightline
        PlotsBase.straightline_data(series)
    elseif st ≡ :shape
        PlotsBase.shape_data(series)
    else
        series[:x], series[:y]
    end
    (x ≡ nothing || isempty(x)) && return

    if st ≡ :shape
        for segment in series_segments(series, st)
            i, rng = segment.attr_index, segment.range
            draw_polygon(io, x[rng], y[rng], ty_color(fill_color(series, i, clims)), line_stroke(sp, series, i, clims))
        end
    elseif st in (:path, :straightline)
        add_path!(io, sp, series, x, y, clims)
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
            bound(v) = [clamp(_cycle(v, j), ymin, ymax) for j in rng]
            draw_band(io, x[rng], bound(lo), bound(hi), ty_color(fill_color(series, i, clims)))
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

add_annotation!(io, sp, x, y, str, font) = draw_text(
    io, x, y, "$(ty_halign(font.halign)) + $(ty_valign(font.valign))",
    ty_rotate(ty_text(str, font, get_category_scaling(sp, :fonts)), font.rotation),
)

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
    frame, fonts = sp[:framestyle], get_category_scaling(sp, :fonts)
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
    return draw_axes(io, area, fill, sp[:xaxis][:tick_direction], axis_info(sp, :x), axis_info(sp, :y)) do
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
    clims = get_clims(sp, series)
    st = series[:seriestype]
    size = sp[:legend_font_size] * get_category_scaling(sp, :fonts)
    parts = String[]
    if st ≡ :shape || series[:fillrange] ≢ nothing
        stroke = st ≡ :shape ? line_stroke(sp, series, 1, clims) : "none"
        push!(parts, "std.place(horizon, rect(width: 100%, height: 80%, fill: $(ty_color(fill_color(series, 1, clims))), stroke: $stroke))")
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
    size = sp[:legend_font_size] * get_category_scaling(sp, :fonts)
    title = sp[:legend_title] ≡ nothing ? "" : string(sp[:legend_title])
    title_size = isempty(title) ? 0 : sp[:legend_title_font_size] * get_category_scaling(sp, :fonts)
    w = max(ncols * (_key_width + 10 + 0.55size * maximum(length, labels)), 0.6title_size * length(title)) + 10
    h = cld(length(labels), ncols) * 1.5size + 1.5title_size + 6
    return w * 25.4 / 72, h * 25.4 / 72
end

function add_legend!(io, sp, (x, y, w, h))
    shows_legend(sp) || return
    scale = get_category_scaling(sp, :fonts)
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
# the page

function add_title!(io, sp, (x, _, w, _))
    isempty(sp[:title]) && return
    scale = get_category_scaling(sp, :fonts)
    bb = PlotsBase.bbox(sp)
    halign = get((left = "left", right = "right"), sp[:titlelocation], "center")
    top = PlotsBase.top(bb).value + sp[:top_margin].value
    return ty_place(io, x, top, w, PlotsBase.title_padding(sp).value, "$halign + top", ty_text(sp[:title], PlotsBase.titlefont(sp), scale))
end

# a title or label of the whole plot, a subplot of its own
function add_plot_text!(io, sp)
    bb = PlotsBase.bbox(sp)
    area = map(f -> f(bb).value, (PlotsBase.left, PlotsBase.top, PlotsBase.width, PlotsBase.height))
    scale = get_category_scaling(sp, :fonts)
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
        add_legend!(io, sp, area)
    end
    return
end

function PlotsBase._update_min_padding!(sp::Subplot{TypstBackend})
    invoke(PlotsBase._update_min_padding!, Tuple{Subplot}, sp)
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
