module GRExt

import PlotsBase: PlotsBase, PrecompileTools, RecipesPipeline, _cycle

import NaNMath
import Contour
import Base64
import GR

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Subplots
using PlotsBase.Commons
using PlotsBase.Arrows
using PlotsBase.Shapes
using PlotsBase.Colors
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Fonts
using PlotsBase.Ticks
using PlotsBase.Axes

struct GRBackend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static GRBackend gr

const _gr_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :padding,
        :annotation_font_rotation,
        :annotation_font_halign,
        :annotation_font_size,
        :annotation_font_family,
        :annotation_font_color,
        :annotation_font_valign,
        :legend_background_color,
        :background_color_inside,
        :background_color_outside,
        :legend_foreground_color,
        :foreground_color_grid,
        :foreground_color_axis,
        :foreground_color_text,
        :foreground_color_border,
        :foreground_color_title,
        :label,
        :seriescolor,
        :seriesalpha,
        :linecolor,
        :linestyle,
        :linewidth,
        :linealpha,
        :markershape,
        :markercolor,
        :markersize,
        :markeralpha,
        :markerstrokewidth,
        :markerstrokecolor,
        :markerstrokealpha,
        :markerstrokestyle,
        :fillrange,
        :fillcolor,
        :fillalpha,
        :fillstyle,
        :bins,
        :layout,
        :title,
        :window_title,
        :guide,
        :guide_position,
        :limits_modifiers,
        :lims,
        :ticks,
        :scale,
        :flip,
        :title_font_family,
        :title_font_size,
        :title_font_halign,
        :title_font_valign,
        :title_font_rotation,
        :title_font_color,
        :legend_font_family,
        :legend_font_size,
        :legend_font_halign,
        :legend_font_valign,
        :legend_font_rotation,
        :legend_font_color,
        :tick_font_family,
        :tick_font_size,
        :tick_font_halign,
        :tick_font_valign,
        :tick_font_rotation,
        :tick_font_color,
        :guide_font_family,
        :guide_font_size,
        :guide_font_halign,
        :guide_font_valign,
        :guide_font_rotation,
        :guide_font_color,
        :grid,
        :gridalpha,
        :gridstyle,
        :gridlinewidth,
        :border_width,
        :tick_line_width,
        :legend_position,
        :legend_title,
        :colorbar,
        :colorbar_title,
        :colorbar_title_font,
        :colorbar_title_font_size,
        :colorbar_title_font_rotation,
        :colorbar_title_font_color,
        :colorbar_entry,
        :colorbar_extend,
        :colorbar_scale,
        :colorbar_ticks,
        :colorbar_formatter,
        :colorbar_tick_color,
        :colorbar_tick_line_width,
        :colorbar_tick_font,
        :colorbar_tick_font_family,
        :colorbar_tick_font_size,
        :colorbar_tick_font_halign,
        :colorbar_tick_font_valign,
        :colorbar_tick_font_rotation,
        :colorbar_tick_font_color,
        :colorbar_border_color,
        :colorbar_border_width,
        :colorbar_width,
        :colorbar_height,
        :clims,
        :fill,
        :fill_z,
        :font_family,
        :font_family_subplot,
        Commons._font_weight_attrs...,
        :line_z,
        :marker_z,
        :legend_column,
        :legend_order,
        :legend_markersize,
        :legend_linewidth,
        :legend_rotation,
        :legend_font,
        :legend_title,
        :legend_title_font_color,
        :legend_title_font_family,
        :legend_title_font_rotation,
        :legend_title_font_size,
        :legend_title_font_halign,
        :legend_title_font_valign,
        :levels,
        :line,
        :ribbon,
        :quiver,
        :overwrite_figure,
        :plot_title,
        :plot_title_font_color,
        :plot_title_font_family,
        :plot_title_font_rotation,
        :plot_title_font_size,
        :plot_titlelocation,
        :plot_titlevspan,
        :plot_xlabel,
        :plot_xlabel_font_color,
        :plot_xlabel_font_family,
        :plot_xlabel_font_rotation,
        :plot_xlabel_font_size,
        :plot_xlabelvspan,
        :plot_ylabel,
        :plot_ylabel_font_color,
        :plot_ylabel_font_family,
        :plot_ylabel_font_rotation,
        :plot_ylabel_font_size,
        :plot_ylabelhspan,
        :theta_offset,
        :aspect_ratio,
        :normalize,
        :weights,
        :inset_subplots,
        :bar_width,
        :arrow,
        :framestyle,
        :tick_direction,
        :camera,
        :contour_labels,
        :interpolate,
        :connections,
        :axis,
        :thickness_scaling,
        :scaling,
        :minorgrid,
        :minorgridalpha,
        :minorgridlinewidth,
        :minorgridstyle,
        :minorticks,
        :mirror,
        :rotation,
        :showaxis,
        :tick_font_halign,
        :formatter,
        :mirror,
        :guide_font,
    ]
)
const _gr_seriestypes = [
    :path,
    :scatter,
    :straightline,
    :heatmap,
    :image,
    :contour,
    :path3d,
    :scatter3d,
    :surface,
    :wireframe,
    :mesh3d,
    :volume,
    :shape,
]
const _gr_styles = [:auto, :solid, :dash, :dot, :dashdot, :dashdotdot]
const _gr_markers = vcat(Commons._all_markers, :pixel)
const _gr_scales = [:identity, :ln, :log2, :log10]

PlotsBase.is_marker_supported(::GRBackend, shape::Shape) = true  # COV_EXCL_LINE
PlotsBase.is_extra_kwarg_supported(::GRBackend, k) =
    k in (
    :legend_hfactor, :legend_wfactor, :nx, :ny, :display_option,
    :guide_distance, :xguide_distance, :yguide_distance, :colorbar_title_distance,
)

# https://github.com/jheinen/GR.jl - significant contributions by @jheinen

const gr_projections = (auto = 1, ortho = 1, orthographic = 1, persp = 2, perspective = 2)
const gr_linetypes = (auto = 1, solid = 1, dash = 2, dot = 3, dashdot = 4, dashdotdot = -1)
const gr_fill_styles = ((/) = 9, (\) = 10, (|) = 7, (-) = 8, (+) = 11, (x) = 6)
const gr_x_log_scales =
    (ln = GR.OPTION_X_LN, log2 = GR.OPTION_X_LOG2, log10 = GR.OPTION_X_LOG)
const gr_y_log_scales =
    (ln = GR.OPTION_Y_LN, log2 = GR.OPTION_Y_LOG2, log10 = GR.OPTION_Y_LOG)
const gr_z_log_scales =
    (ln = GR.OPTION_Z_LN, log2 = GR.OPTION_Z_LOG2, log10 = GR.OPTION_Z_LOG)

const gr_arrowstyles = (
    simple = 1,
    hollow = 3,
    filled = 4,
    triangle = 5,
    filledtriangle = 6,
    closed = 6,
    open = 5,
)
const gr_markertypes = (
    auto = 1,
    pixel = 1,
    none = -1,
    circle = -1,
    rect = -7,
    diamond = -13,
    utriangle = -3,
    dtriangle = -5,
    ltriangle = -18,
    rtriangle = -17,
    pentagon = -21,
    hexagon = -22,
    heptagon = -23,
    octagon = -24,
    cross = 2,
    xcross = 5,
    (+) = 2,
    x = 5,
    star4 = -25,
    star5 = -26,
    star6 = -27,
    star7 = -28,
    star8 = -29,
    vline = -30,
    hline = -31,
)
const gr_marker_keys = keys(gr_markertypes)
const gr_haligns = (
    left = GR.TEXT_HALIGN_LEFT,
    hcenter = GR.TEXT_HALIGN_CENTER,
    center = GR.TEXT_HALIGN_CENTER,
    right = GR.TEXT_HALIGN_RIGHT,
)
const gr_valigns = (
    top = GR.TEXT_VALIGN_TOP,
    vcenter = GR.TEXT_VALIGN_HALF,
    center = GR.TEXT_VALIGN_HALF,
    bottom = GR.TEXT_VALIGN_BOTTOM,
)
const gr_font_family = Dict(
    # compat
    "times" => 101,
    "helvetica" => 105,
    "courier" => 109,
    "bookman" => 114,
    "newcenturyschlbk" => 118,
    "avantgarde" => 122,
    "palatino" => 126,
    "serif-roman" => 232,
    "sans-serif" => 233,
    # https://gr-framework.org/fonts.html
    "times roman" => 101,
    "times italic" => 102,
    "times bold" => 103,
    "times bold italic" => 104,
    "helvetica" => 105,
    "helvetica oblique" => 106,
    "helvetica bold" => 107,
    "helvetica bold oblique" => 108,
    "courier" => 109,
    "courier oblique" => 110,
    "courier bold" => 111,
    "courier bold oblique" => 112,
    "symbol" => 113,
    "bookman light" => 114,
    "bookman light italic" => 115,
    "bookman demi" => 116,
    "bookman demi italic" => 117,
    "new century schoolbook roman" => 118,
    "new century schoolbook italic" => 119,
    "new century schoolbook bold" => 120,
    "new century schoolbook bold italic" => 121,
    "avantgarde book" => 122,
    "avantgarde book oblique" => 123,
    "avantgarde demi" => 124,
    "avantgarde demi oblique" => 125,
    "palatino roman" => 126,
    "palatino italic" => 127,
    "palatino bold" => 128,
    "palatino bold italic" => 129,
    "zapf chancery medium italic" => 130,
    "zapf dingbats" => 131,
    "computer modern" => 232,
    "dejavu sans" => 233,
)

const gr_bold_font = Dict(
    101 => 103, 102 => 104, 105 => 107, 106 => 108, 109 => 111, 110 => 112, 114 => 116,
    115 => 117, 118 => 120, 119 => 121, 122 => 124, 123 => 125, 126 => 128, 127 => 129,
)

mutable struct GRViewport{T}
    xmin::T
    xmax::T
    ymin::T
    ymax::T
end

width(vp::GRViewport) = vp.xmax - vp.xmin
height(vp::GRViewport) = vp.ymax - vp.ymin

xcenter(vp::GRViewport) = 0.5(vp.xmin + vp.xmax)
ycenter(vp::GRViewport) = 0.5(vp.ymin + vp.ymax)

xposition(vp::GRViewport, pos) = vp.xmin + pos * width(vp)
yposition(vp::GRViewport, pos) = vp.ymin + pos * height(vp)

# --------------------------------------------------------------------------------------
gr_is3d(st) = PlotsBase.is3d(st)

gr_color(c, ::Type) = gr_color(RGBA(c), RGB)
gr_color(c) = gr_color(c, color_type(c))
gr_color(c, ::Type{<:AbstractRGB}) = UInt32(
    round(UInt, clamp(255alpha(c), 0, 255)) << 24 +
        round(UInt, clamp(255blue(c), 0, 255)) << 16 +
        round(UInt, clamp(255green(c), 0, 255)) << 8 +
        round(UInt, clamp(255red(c), 0, 255)),
)
gr_color(c, ::Type{<:AbstractGray}) =
let g = round(UInt, clamp(255gray(c), 0, 255)),
        α = round(UInt, clamp(255alpha(c), 0, 255))

    UInt32(α << 24 + g << 16 + g << 8 + g)
end

set_RGBA_alpha(alpha, c::RGBA) = RGBA(red(c), green(c), blue(c), alpha)
set_RGBA_alpha(alpha::Nothing, c::RGBA) = c

# GR hands out its 900 color indices (80 to 979) once per session and answers with its nearest
# color after that, so a color it lacks then takes an index the current plot does not draw with
const gr_plot_colors = BitSet()
const gr_recycled_color = Ref(979)

gr_byte(x) = clamp(floor(Int, 255float(x) + 0.5), 0, 255)
gr_rgb(c) = gr_byte(red(c)) | gr_byte(green(c)) << 8 | gr_byte(blue(c)) << 16

function gr_getcolorind(c)
    gr_set_transparency(float(alpha(c)))
    ind = convert(Int, GR.inqcolorfromrgb(red(c), green(c), blue(c)))
    if GR.inqcolor(ind) != gr_rgb(c)
        ind = gr_recycle_color()
        GR.setcolorrep(ind, red(c), green(c), blue(c))
    end
    80 ≤ ind ≤ 979 && push!(gr_plot_colors, ind)
    return ind
end

function gr_recycle_color()
    issubset(80:979, gr_plot_colors) && empty!(gr_plot_colors)
    ind = gr_recycled_color[]
    while true
        ind = ind == 979 ? 80 : ind + 1
        ind in gr_plot_colors || break
    end
    return gr_recycled_color[] = ind
end

gr_set_linecolor(c) = GR.setlinecolorind(gr_getcolorind(_cycle(c, 1)))
gr_set_fillcolor(c) = GR.setfillcolorind(gr_getcolorind(_cycle(c, 1)))
gr_set_markercolor(c) = GR.setmarkercolorind(gr_getcolorind(_cycle(c, 1)))
gr_set_bordercolor(c) = GR.setbordercolorind(gr_getcolorind(_cycle(c, 1)))
gr_set_textcolor(c) = GR.settextcolorind(gr_getcolorind(_cycle(c, 1)))
gr_set_transparency(α::Real) = GR.settransparency(clamp(α, 0, 1))
gr_set_transparency(::Nothing) = GR.settransparency(1)
gr_set_transparency(c, α) = gr_set_transparency(α)
gr_set_transparency(c::Colorant, ::Nothing) = gr_set_transparency(c)
gr_set_transparency(c::Colorant) = GR.settransparency(alpha(c))

gr_set_arrowstyle(style::Symbol) = GR.setarrowstyle(get(gr_arrowstyles, style, 1))

gr_set_fillstyle(::Nothing) = GR.setfillintstyle(GR.INTSTYLE_SOLID)
function gr_set_fillstyle(s::Symbol)
    GR.setfillintstyle(GR.INTSTYLE_HATCH)
    GR.setfillstyle(get(gr_fill_styles, s, 9))
    return nothing
end

# https://gr-framework.org/python-gr.html?highlight=setprojectiontype#gr.setprojectiontype
# PROJECTION_DEFAULT      0 default
# PROJECTION_ORTHOGRAPHIC 1 orthographic
# PROJECTION_PERSPECTIVE  2 perspective
# we choose to unify backends by using a default `orthographic` proj when `:auto`
gr_set_projectiontype(sp) = GR.setprojectiontype(gr_projections[sp[:projection_type]])

# --------------------------------------------------------------------------------------

# `GR.drawarrow` draws without the flip and the log of the axes, so it is given the
# coordinates with them applied and the scale turned off
function gr_drawarrow(x1, y1, x2, y2)
    scale = Int(GR.inqscale())
    (x1, y1), (x2, y2) = GR.wctondc(x1, y1), GR.wctondc(x2, y2)
    # `drawarrow` also draws the shaft, which would cover the line drawn already with its own dashes,
    # and sizes the head apart from it, so the head gets the shortest shaft that keeps its direction
    d = hypot(x2 - x1, y2 - y1)
    d > 0 && ((x1, y1) = (x2, y2) .- sqrt(eps(d)) .* (x2 - x1, y2 - y1) ./ d)
    GR.setscale(0)
    GR.drawarrow(GR.ndctowc(x1, y1)..., GR.ndctowc(x2, y2)...)
    GR.setscale(scale)
    return
end

# draw line segments, splitting x/y into contiguous/finite segments
# note: this can be used for shapes by passing func `GR.fillarea`
function gr_polyline(
        x,
        y,
        func = GR.polyline;
        arrowside = :none,
        arrowstyle = :simple,
        arrowsize = 1,
    )
    draw_head = arrowside in (:head, :both)
    draw_tail = arrowside in (:tail, :both)
    n = length(x)
    iend = 0
    GR.setarrowsize(arrowsize)
    while iend < n - 1
        istart = -1  # set istart to the first index that is finite
        for j in (iend + 1):n
            if ok(x[j], y[j])
                istart = j
                break
            end
        end
        if istart > 0
            iend = -1  # iend is the last finite index
            for j in (istart + 1):n
                if ok(x[j], y[j])
                    iend = j
                else
                    break
                end
            end
        end
        # if we found a start and end, draw the line segment, otherwise we're done
        if istart > 0 && iend > 0
            func(x[istart:iend], y[istart:iend])
            if draw_head
                gr_set_arrowstyle(arrowstyle)
                gr_drawarrow(x[iend - 1], y[iend - 1], x[iend], y[iend])
            end
            if draw_tail
                gr_set_arrowstyle(arrowstyle)
                gr_drawarrow(x[istart + 1], y[istart + 1], x[istart], y[istart])
            end
        else
            break
        end
    end
    return
end

function gr_polyline3d(x, y, z, func = GR.polyline3d)
    iend = 0
    n = length(x)
    while iend < n - 1
        istart = -1  # set istart to the first index that is finite
        for j in (iend + 1):n
            if ok(x[j], y[j], z[j])
                istart = j
                break
            end
        end
        if istart > 0
            iend = -1  # iend is the last finite index
            for j in (istart + 1):n
                if ok(x[j], y[j], z[j])
                    iend = j
                else
                    break
                end
            end
        end
        # if we found a start and end, draw the line segment, otherwise we're done
        if istart > 0 && iend > 0
            func(x[istart:iend], y[istart:iend], z[istart:iend])
        else
            break
        end
    end
    return
end

const gr_font_prec = Ref((232, 3))
const gr_printing_pdf = Ref(false)

# in a font of string precision GR draws a formula as a small raster image, and in pdf or ps has no glyph
# for a character beyond latin-1 such as the minus `−`, so such text takes the outline
gr_needs_outline(s, prec = last(gr_font_prec[])) =
    prec ≠ 3 && (occursin(r"\$[^\$]+?\$", s) || (gr_printing_pdf[] && any(>('\u00ff'), s)))

# the current font is Helvetica Bold in place of sans-serif, which has no bold
const gr_bold_substitute = Ref(false)

# Helvetica has few glyphs beyond Latin, such as no `α`
gr_lacks_glyph(s) = any(c -> c > 'ſ' && c ∉ "−–\u2014‘’“”…•€™μΔ≤∞√", s)

function gr_formula_outline(f, s; textext = false)
    id, prec = gr_font_prec[]
    # `textext` draws nothing of a command such as `\alpha` in Helvetica
    regular = gr_bold_substitute[] && (gr_lacks_glyph(s) || (textext && '\\' in s))
    (switch = regular || (!textext && gr_needs_outline(s, prec))) && GR.settextfontprec(regular ? GR.FONT_DEJAVUSANS : id, 3)
    ret = f()
    switch && GR.settextfontprec(id, prec)
    return ret
end

gr_is_textext(s) =
    (occursin('\\', s) || occursin(r"10\^{|2\^{|e\^{", s)) && match(r".*\$[^\$]+?\$.*", String(s)) ≡ nothing

# GR.textext rejects a second script that is not in braces ("duplicate expression")
gr_brace_scripts(s) = replace(s, r"(?<!\\)([_^])(\\[A-Za-z]+|[^{\\\s])" => s"\1{\2}")

# GKS draws nothing of a line of 500 bytes or more
gr_cut_lines(s) = join((ncodeunits(l) < 500 ? l : l[1:prevind(l, thisind(l, 500))] for l in split(s, '\n')), '\n')

gr_inqtext(x, y, s) = gr_inqtext(x, y, string(s))
gr_inqtext(x, y, s::AbstractString) =
    begin
    s = gr_cut_lines(PlotsBase.tex_rows(s))
    coords =
    if gr_is_textext(s)
        gr_formula_outline(() -> GR.inqtextext(x, y, gr_brace_scripts(s)), s; textext = true)
    else
        gr_formula_outline(() -> GR.inqtext(x, y, s), s)
    end
    xs, ys = coords
    if any(v -> !(v isa Real && isfinite(v)), xs) || any(v -> !(v isa Real && isfinite(v)), ys)
        return map(_ -> 0.0, xs), map(_ -> 0.0, ys)
    end
    return coords
end

gr_text(x, y, s) = gr_text(x, y, string(s))
gr_text(x, y, s::AbstractString) =
if x isa Real && y isa Real && isfinite(x) && isfinite(y)
    s = gr_cut_lines(PlotsBase.tex_rows(s))
    if gr_is_textext(s)
        gr_formula_outline(() -> GR.textext(x, y, gr_brace_scripts(s)), s; textext = true)
    else
        gr_formula_outline(() -> GR.text(x, y, s), s)
    end
end

# a polar heatmap fills the circle, so its grid and ticks are drawn after it
gr_polar_heatmap(sp) = ispolar(sp) && any(s -> s[:seriestype] ≡ :heatmap, series_list(sp))

# the angle at which a polar subplot draws `θ`, counterclockwise from the right
gr_polar_theta(sp, θ) = sp[:xaxis][:flip] ? sp[:theta_offset] .- θ : θ .+ sp[:theta_offset]

# radii are placed by their log on a log axis, which has no place for 0 and below
gr_polar_scale(scale) = return if scale ∈ _log_scales
    f = RecipesPipeline.scale_func(scale)
    v -> v > 0 ? f(v) : NaN
else
    identity
end

# the radii at the center and at the outer circle of a polar plot
gr_polar_rlims(sp) = sp[:yaxis][:flip] ? reverse(gr_y_axislims(sp)) : gr_y_axislims(sp)

# GR applies a clip region only when clipping is switched on
function gr_set_clip_region(region)
    GR.setclip(0)
    GR.setclipregion(region)
    return GR.setclip(1)
end

# as on PythonPlot, a negative radius turns the point around, and one below the lower limit becomes `below`, so that
# it is left out, or lies at the center with `below` set to that limit
function gr_convert_to_polar(θ, r, lims, below = NaN; scale = :identity)
    center, outer = lims
    if min(center, outer) ≥ 0
        θ = @. ifelse(r < 0, θ + π, θ)
        r = abs.(r)
    end
    f = gr_polar_scale(scale)
    r = ifelse.(center < outer ? r .< center : r .> center, below, r)
    return PlotsBase.convert_to_polar(θ, f.(r), f.(lims))
end

function gr_polar_angle_ticks(sp)
    xaxis = sp[:xaxis]
    θ, labels = get_ticks(sp, xaxis, update = false)
    # GR draws the degree sign as a superscript
    return if xaxis[:ticks] isa Tuple || xaxis[:formatter] isa Function
        θ, labels, gr_text
    else
        θ, replace.(labels, "°" => "^o"), GR.textext
    end
end

# where PythonPlot has them: the x guide below the circle and the y guide, turned, left of it
function gr_label_polar_axis(sp, letter, circle, box)
    ax = sp[get_attr_symbol(letter, :axis)]
    isempty(PlotsBase.get_guide(ax)) && return
    gap = 9px / gr_unit(sp)
    rotation = float(ax[:guide_font_rotation])
    if letter ≡ :x
        top = mirrored(ax, :top)
        xpos = xposition(circle, position(ax[:guide_font_halign]))
        ypos = top ? box.ymax + gap : box.ymin - gap
        halign, valign = alignment(ax[:guide_font_halign]), top ? :bottom : :top
    else
        rotation += 90
        right = mirrored(ax, :right)
        xpos = right ? box.xmax + gap : box.xmin - gap
        ypos = yposition(circle, position(ax[:guide_font_valign]))
        halign, valign = alignment(ax[:guide_font_valign]), right ? :top : :bottom
    end
    gr_set_font(guidefont(ax), sp; rotation, halign, valign)
    return gr_text(xpos, ypos, PlotsBase.get_guide(ax))
end

function gr_polaraxes(rmin::Real, rmax::Real, sp::Subplot)
    GR.savestate()
    xaxis = sp[:xaxis]
    yaxis = sp[:yaxis]

    θ, θlabels, θtext = gr_polar_angle_ticks(sp)
    a = 90 .- rad2deg.(gr_polar_theta.(Ref(sp), θ))
    sinf = sind.(a)
    cosf = cosd.(a)
    rtick_values, rtick_labels = get_ticks(sp, yaxis, update = false)
    f = gr_polar_scale(yaxis[:scale])
    rmin, rmax, rtick_values = f(rmin), f(rmax), f.(rtick_values)

    color(axis) = PlotsBase.grid_color(sp, axis[:foreground_color_grid], axis[:gridalpha])

    # draw angular grid
    if xaxis[:grid]
        c = color(xaxis)
        gr_set_line(xaxis[:gridlinewidth], xaxis[:gridstyle], c, sp)
        gr_set_transparency(c)
        for i in eachindex(θ)
            GR.polyline([sinf[i], 0], [cosf[i], 0])
        end
    end

    # draw radial grid
    if yaxis[:grid]
        c = color(yaxis)
        gr_set_line(yaxis[:gridlinewidth], yaxis[:gridstyle], c, sp)
        gr_set_transparency(c)
        for i in eachindex(rtick_values)
            r = (rtick_values[i] - rmin) / (rmax - rmin)
            (r ≤ 1 && r ≥ 0) && GR.drawarc(-r, r, -r, r, 0, 359)
        end
        GR.drawarc(-1, 1, -1, 1, 0, 359)
    end

    # prepare to draw ticks
    gr_set_transparency(1)
    # by color, as the one GR keeps at an index is replaced once a plot takes many colors
    gr_set_linecolor(RGB(14 / 15, 14 / 15, 14 / 15))
    GR.settextalign(GR.TEXT_HALIGN_CENTER, GR.TEXT_VALIGN_HALF)

    # draw angular ticks
    if xaxis[:showaxis]
        GR.drawarc(-1, 1, -1, 1, 0, 359)
        xaxis[:formatter] ≡ :none || for i in eachindex(θ)
            θtext(GR.wctondc(1.1sinf[i], 1.1cosf[i])..., θlabels[i])
        end
    end

    # draw radial ticks
    yaxis[:showaxis] && for i in eachindex(rtick_values)
        r = (rtick_values[i] - rmin) / (rmax - rmin)
        (r ≤ 1 && r ≥ 0) && gr_text(GR.wctondc(0.05, r)..., _cycle(rtick_labels, i))
    end

    # the guides stand clear of the circle and of its angle labels
    circle = GRViewport(first.(GR.wctondc.((-1, 1), 0))..., last.(GR.wctondc.(0, (-1, 1)))...)
    box = GRViewport(circle.xmin, circle.xmax, circle.ymin, circle.ymax)
    if xaxis[:showaxis] && xaxis[:formatter] ≢ :none
        gr_set_font(tickfont(xaxis), sp)
        for i in eachindex(θ)
            x, y = GR.wctondc(1.1sinf[i], 1.1cosf[i])
            w, h = gr_text_size(θlabels[i]) ./ 2
            box.xmin, box.xmax = min(box.xmin, x - w), max(box.xmax, x + w)
            box.ymin, box.ymax = min(box.ymin, y - h), max(box.ymax, y + h)
        end
    end
    foreach(letter -> gr_label_polar_axis(sp, letter, circle, box), (:x, :y))
    GR.restorestate()
    return nothing
end

# using the axis extrema and limit overrides, return the min/max value for this axis
gr_x_axislims(sp::Subplot) = axis_limits(sp, :x)
gr_y_axislims(sp::Subplot) = axis_limits(sp, :y)
gr_z_axislims(sp::Subplot) = axis_limits(sp, :z)
gr_xy_axislims(sp::Subplot) = gr_x_axislims(sp)..., gr_y_axislims(sp)...

function gr_fill_viewport(vp::GRViewport, c)
    if alpha(c) == 0
        return nothing
    end
    GR.savestate()
    GR.selntran(0)
    GR.setscale(0)
    GR.setfillintstyle(GR.INTSTYLE_SOLID)
    gr_set_fillcolor(c)
    GR.fillrect(vp.xmin, vp.xmax, vp.ymin, vp.ymax)
    GR.selntran(1)
    GR.restorestate()
    return nothing
end

gr_fill_plotarea(sp, vp::GRViewport) =
    gr_is3d(sp) || ispolar(sp) || gr_fill_viewport(vp, plot_color(sp[:background_color_inside]))

function gr_fill_polararea(sp)
    c = plot_color(sp[:background_color_inside])
    alpha(c) == 0 && return nothing
    GR.savestate()
    GR.setfillintstyle(GR.INTSTYLE_SOLID)
    gr_set_fillcolor(c)
    GR.fillarc(-1, 1, -1, 1, 0, 360)
    GR.restorestate()
    return nothing
end

# ---------------------------------------------------------

gr_nominal_size(s) = minimum(get_size(s)) / 500

# draw ONE Shape
function gr_draw_marker(series, xi, yi, zi, clims, i, msize, strokewidth, shape::Shape)
    # convert to ndc coords (percentages of window) ...
    xi, yi = if zi ≡ nothing
        GR.wctondc(xi, yi)
    else
        # a 3d point is projected onto this window, where the shape is drawn too
        GR.savestate()
        GR.setwindow(-1, 1, -1, 1)
        GR.setscale(0)
        gr_w3tondc(gr_point3d(series[:subplot], xi, yi, zi)...)
    end
    f = msize / sum(get_size(series))

    # ... convert back to world coordinates
    sx, sy = coords(shape)
    xs_ys = GR.ndctowc.(xi .+ sx .* f, yi .+ sy .* f)
    xs, ys = getindex.(xs_ys, 1), getindex.(xs_ys, 2)

    # draw the interior
    mc = get_markercolor(series, clims, i, gr_colorbar_scale(series))
    gr_set_fill(mc)
    gr_set_transparency(mc, get_markeralpha(series, i))
    GR.fillarea(xs, ys)

    # draw the shapes
    msc = get_markerstrokecolor(series, i)
    # `strokewidth` comes scaled already
    gr_set_line(strokewidth / get_scaling(series, :lines), _cycle(series[:markerstrokestyle], i), msc, series)
    gr_set_transparency(msc, get_markerstrokealpha(series, i))
    (first(xs), first(ys)) == (last(xs), last(ys)) || (push!(xs, first(xs)); push!(ys, first(ys)))
    strokewidth > 0 && GR.polyline(xs, ys)
    zi ≡ nothing || GR.restorestate()
    return nothing
end

# draw ONE Shape at each of the points `rng`
gr_draw_marker(series, x, y, z, rng, clims, i, msize, strokewidth, shape::Shape) = foreach(rng) do j
    gr_draw_marker(series, _cycle(x, j), _cycle(y, j), _cycle(z, j), clims, i, msize, strokewidth, shape)
end

# draw the symbol markers at the points `rng`, which look alike
function gr_draw_marker(series, x, y, z, rng, clims, i, msize, strokewidth, shape::Symbol)
    msc = get_markerstrokecolor(series, i)
    mc = get_markercolor(series, clims, i, gr_colorbar_scale(series))
    # native markers have one transparency and a solid stroke, so differing fill and stroke alphas, as of
    # `markercolor = :transparent`, or another stroke style, are drawn as shapes
    ma = something(get_markeralpha(series, i), mc isa Colorant ? alpha(mc) : 1)
    msa = something(get_markerstrokealpha(series, i), msc isa Colorant ? alpha(msc) : 1)
    styled = _cycle(series[:markerstrokestyle], i) ≢ :solid
    if z ≡ nothing && (ma != msa || styled) && msa > 0 && gr_markertypes[shape] < 0 && haskey(Shapes._shapes, shape)
        k = 0.9sum(get_size(series)) / maximum(get_size(series))  # match the size of native markers
        s = Shape(shape)
        if shape in (:rect, :utriangle, :dtriangle)  # GR fills a square with these, the shapes fit in a circle
            (x0, x1), (y0, y1) = extrema(s.x), extrema(s.y)
            s = Shape(@.(2(s.x - x0) / (x1 - x0) - 1), @.(2(s.y - y0) / (y1 - y0) - 1))
        end
        return gr_draw_marker(series, x, y, z, rng, clims, i, k * msize, strokewidth, s)
    end
    # GR has one transparency for the whole marker, so only a fully transparent stroke can be left out,
    # and the shapes drawn as lines take their width from it
    GR.setborderwidth(msa > 0 || shape in (:+, :x, :cross, :xcross, :vline, :hline) ? strokewidth / gr_nominal_size(series) : 0)
    gr_set_bordercolor(msc)
    gr_set_markercolor(mc)
    gr_set_transparency(mc, get_markeralpha(series, i))
    GR.setmarkertype(gr_markertypes[shape])
    GR.setmarkersize(0.3msize / gr_nominal_size(series))
    for j in rng
        if z ≡ nothing
            GR.polymarker([_cycle(x, j)], [_cycle(y, j)])
        else
            GR.polymarker3d([_cycle(x, j)], [_cycle(y, j)], [_cycle(z, j)])
        end
    end
    return nothing
end

# ---------------------------------------------------------

# GR draws its thinnest line for a width of 0, so the callers leave such a line out
function gr_set_line(lw, style, c, s)  # s can be Subplot or Series
    GR.setlinetype(gr_linetypes[style])
    GR.setlinewidth(get_scaling(s, :lines) * max(0, lw / gr_nominal_size(s)))
    gr_set_linecolor(c)
    return nothing
end

gr_set_fill(c) = (gr_set_fillcolor(c); GR.setfillintstyle(GR.INTSTYLE_SOLID); nothing)

# this stores the conversion from a font pointsize to "percentage of the larger window side"
# (which is what GR uses). `s` can be a Series, Subplot or Plot
gr_point_mult(s) = 1.5get_scaling(s, :fonts) * px / pt / maximum(get_size(s))

# the length of one GR normalized unit, along either side
gr_unit(s) = maximum(get_size(s)) * px

# set the font attributes.
function gr_set_font(
        f::Font,
        s;
        halign = f.halign,
        valign = f.valign,
        color = f.color,
        rotation = f.rotation,
    )
    family = lowercase(f.family)
    GR.setcharheight(gr_point_mult(s) * f.pointsize)
    GR.setcharup(sincosd(-rotation)...)
    if !haskey(gr_font_family, family)
        file = endswith(family, r"\.(ttf|ttc|otf)") ? f.family : string(f.family, ".ttf")
        gr_font_family[family] = GR.loadfont(file)
    end
    if haskey(gr_font_family, family)
        id = gr_font_family[family]
        prec = id ≥ 200 ? 3 : GR.TEXT_PRECISION_STRING
        gr_bold_substitute[] = f.weight ≡ :bold && id == GR.FONT_DEJAVUSANS
        if f.weight ≡ :bold
            if gr_bold_substitute[]
                id, prec = gr_font_family["helvetica bold"], 3
            elseif haskey(gr_bold_font, id)
                id = gr_bold_font[id]
            elseif id ∉ values(gr_bold_font)
                @maxlog_warn "GR has no bold of the font family \"$(f.family)\""
            end
        end
        gr_font_prec[] = (id, prec)
        GR.settextfontprec(gr_font_prec[]...)
    end
    gr_set_textcolor(plot_color(color))
    GR.settextalign(gr_haligns[halign], gr_valigns[valign])
    return nothing
end

function gr_w3tondc(x, y, z)
    xw, yw, _ = GR.wc3towc(x, y, z)
    return GR.wctondc(xw, yw)  # x, y
end

# `polyline3d` applies the log and the flips of the axes, `wc3towc` does neither. On a log axis the log of a value is
# mapped onto the axis limits, as `polyline3d` does
gr_w3tondc(sp::Subplot, x, y, z) = gr_w3tondc(gr_log_mapped(sp, x, y, z)...)

gr_log_mapped(sp, x, y, z) = map((:x, :y, :z), (x, y, z)) do letter, v
    sp[get_attr_symbol(letter, :axis)][:scale] ∈ _log_scales || return v
    amin, amax = lims = axis_limits(sp, letter)
    lmin, lmax = gr_log_scaled(sp, letter, lims)
    return amin + (gr_log_scaled(sp, letter, v) - lmin) * (amax - amin) / (lmax - lmin)
end

# mirrors coordinates within the limits `lims` on the flipped axes
gr_mirrored(sp, x, y, z, lims = map(l -> axis_limits(sp, l), (:x, :y, :z))) =
    map((:x, :y, :z), (x, y, z), lims) do letter, v, (lo, hi)
    sp[get_attr_symbol(letter, :axis)][:flip] ? (lo + hi) .- v : v
end

# where `wc3towc` and `gr_w3tondc` find a point of the data. The ticks place themselves on flipped axes
gr_point3d(sp, x, y, z) = gr_mirrored(sp, gr_log_mapped(sp, x, y, z)...)

# --------------------------------------------------------------------------------------
# viewport plot area

function gr_viewport_from_bbox(sp::Subplot{GRBackend}, bb::BoundingBox, w, h, vp_canvas)
    viewport = GRViewport(
        vp_canvas.xmax * (left(bb) / w),
        vp_canvas.xmax * (right(bb) / w),
        vp_canvas.ymax * (1 - bottom(bb) / h),
        vp_canvas.ymax * (1 - top(bb) / h),
    )
    return viewport
end

# the side of the plot area the colorbar is on, `:right` for `:best` and the other positions
gr_cbar_side(sp) = (side = sp[:colorbar]) in (:left, :top, :bottom) ? side : :right
gr_cbar_horizontal(sp) = gr_cbar_side(sp) in (:top, :bottom)

function gr_update_viewport_cbar!(vp, sp; right_axes = true)
    twins = PlotsBase.twins(sp)
    (i = findfirst(hascolorbar, twins)) ≡ nothing && return vp
    side = gr_cbar_side(twins[i])
    # on the left, top and bottom the axes before the colorbar have room in the padding already
    if side ≡ :right
        vp.xmax -= gr_cbar_reserved_width(twins[i], width(vp))
        right_axes && (vp.xmax -= gr_right_axes_width(sp))
    elseif side ≡ :left
        vp.xmin += gr_cbar_reserved_width(twins[i], width(vp))
    elseif side ≡ :top
        vp.ymax -= gr_cbar_reserved_width(twins[i], height(vp))
    else
        vp.ymin += gr_cbar_reserved_width(twins[i], height(vp))
    end
    return vp
end

PlotsBase.Colorbars.colors_surface_by_fill_z(::GRBackend, zsize, wsize) = wsize == zsize || wsize == zsize .- 1

function PlotsBase.Axes.aspect_ratio_area(sp::Subplot{GRBackend})
    pa = plotarea(sp)
    size = PlotsBase.width(pa), PlotsBase.height(pa)
    # an inset in data coordinates takes its place in the drawn plot area of its parent
    PlotsBase.isdatainset(sp) && return size
    # in normalized device coordinates, as the viewport
    unit = maximum(get_size(sp.plt)) * px
    w, h = size ./ unit
    # not the axes beside a right colorbar: measuring their ticks needs the limits
    vp = gr_update_viewport_cbar!(GRViewport(0.0, w, 0.0, h), sp; right_axes = false)
    return width(vp) > 0 && height(vp) > 0 ? (width(vp), height(vp)) : (w, h)
end

# the axes on the side of the plot area the colorbar is on come before it
gr_side_axes_width(sp, side) = maximum(PlotsBase.twins(sp)) do s
    vertical = side in (:left, :right)
    ax = s[vertical ? :yaxis : :xaxis]
    positive = vertical ? :right : :top
    ticks = ax[:mirror] == (side ≡ positive)
    guide = mirrored(ax, positive) == (side ≡ positive) && !isempty(get_guide(ax))
    ticks || guide || return 0.0
    return 12px / gr_unit(s) + gr_axis_extent(s, ax, vertical ? first : last, ticks, guide)
end
gr_right_axes_width(sp) = gr_side_axes_width(sp, :right)

# change so we're focused on the viewport area

# in case someone wants to modify these hardcoded factors
const gr_cbar_width = Ref(0.03)
const gr_cbar_offsets = Ref((0.02, 0.07))
gr_cbar_offset(sp) = gr_cbar_offsets[][gr_is3d(sp) ? 2 : 1]
# space kept on the right of the colorbar for its tick labels and title, in normalized
# device coordinates (the `0..1` square `GR` maps the canvas onto)
const gr_cbar_label_space = Ref(0.05)

# thickness of the colorbar, in normalized device coordinates: `colorbar_width` is given
# as a fraction of the plot area width, `colorbar_height` for a horizontal colorbar
gr_cbar_thickness_attr(sp::Subplot) = gr_cbar_horizontal(sp) ? :colorbar_height : :colorbar_width
gr_cbar_thickness(sp::Subplot, plotarea_width) =
    (w = sp[gr_cbar_thickness_attr(sp)]) ≡ :auto ? gr_cbar_width[] : w * plotarea_width

# space taken away from the subplot, across the colorbar, to make room for it,
# its tick labels and its title
function gr_cbar_reserved_width(sp::Subplot, subplot_width)
    reserved = 0.1(1 + 0.5gr_is3d(sp))
    sp[gr_cbar_thickness_attr(sp)] ≡ :auto && return reserved
    offset = gr_cbar_offset(sp)
    # `subplot_width` overestimates the plot area width (which is only known once the
    # colorbar has been accounted for), hence the reserved space is never too small
    return max(
        reserved,
        offset + gr_cbar_thickness(sp, subplot_width) + gr_cbar_label_space[],
    )
end

function gr_set_viewport_cmap(sp::Subplot, vp::GRViewport)
    offset = gr_cbar_offset(sp)
    side, horizontal = gr_cbar_side(sp), gr_cbar_horizontal(sp)
    lo, hi, center, len = horizontal ? (vp.xmin, vp.xmax, xcenter(vp), width(vp)) : (vp.ymin, vp.ymax, ycenter(vp), height(vp))
    # the length is a fraction of the plot area along the colorbar, centered on it
    if (f = sp[horizontal ? :colorbar_width : :colorbar_height]) ≢ :auto
        half = 0.5f * len
        lo, hi = center - half, center + half
    end
    thickness = gr_cbar_thickness(sp, horizontal ? height(vp) : width(vp))
    axes = gr_side_axes_width(sp, side)
    args = if side ≡ :right
        x_min = vp.xmax + offset + axes
        x_min, x_min + thickness, lo, hi
    elseif side ≡ :left
        x_max = vp.xmin - offset - axes
        x_max - thickness, x_max, lo, hi
    elseif side ≡ :top
        y_min = vp.ymax + offset + axes
        lo, hi, y_min, y_min + thickness
    else
        y_max = vp.ymin - offset - axes
        lo, hi, y_max - thickness, y_max
    end
    GR.setviewport(args...)
    return GRViewport(args...)
end

function gr_set_viewport_polar(sp, vp)
    x_ctr = xcenter(vp)
    dist = vp.ymax - 0.05width(vp)
    y_ctr = 0.5(vp.ymin + dist)
    r = 0.5NaNMath.min(width(vp), dist - vp.ymin)
    # the angle labels sit at 1.1r, a guide goes beyond them
    all(l -> isempty(PlotsBase.get_guide(sp[l])), (:xaxis, :yaxis)) || (r /= 1.1)
    GR.setviewport(x_ctr - r, x_ctr + r, y_ctr - r, y_ctr + r)
    GR.setwindow(-1, 1, -1, 1)
    GR.setscale(0)
    return r
end

# a colorbar shortened for its pointed ends, and the outline of its two ends, in normalized device coordinates
function gr_cbar_ends(vp::GRViewport, horizontal, lower, upper)
    lo, hi, a, b = horizontal ? (vp.xmin, vp.xmax, vp.ymin, vp.ymax) : (vp.ymin, vp.ymax, vp.xmin, vp.xmax)
    # an end is 5% as long as the colors, as matplotlib draws it
    len = 0.05(hi - lo) / (1 + 0.05(lower + upper))
    from, to = lo + lower * len, hi - upper * len
    point(u, v) = horizontal ? (u, v) : (v, u)
    low = lower ? [point(from, a), point(lo, (a + b) / 2), point(from, b)] : [point(lo, a), point(lo, b)]
    high = upper ? [point(to, b), point(hi, (a + b) / 2), point(to, a)] : [point(hi, b), point(hi, a)]
    body = horizontal ? GRViewport(from, to, a, b) : GRViewport(a, b, from, to)
    return body, low, high
end

# the triangle of a pointed end, if there is one
function gr_fill_cbar_end(points, color, overlap)
    length(points) == 3 || return nothing
    base1, tip, base2 = points
    # reaching into the colors, as two shapes which only touch leave a light seam
    into = (base1 .+ base2) ./ 2 .- tip
    step = into .* (overlap / hypot(into...))
    points = [base1, tip, base2, base2 .+ step, base1 .+ step]
    GR.savestate()
    GR.selntran(0)
    GR.setscale(0)
    GR.setfillintstyle(GR.INTSTYLE_SOLID)
    GR.setfillcolorind(color)
    GR.fillarea(first.(points), last.(points))
    GR.selntran(1)
    GR.restorestate()
    return nothing
end

struct GRColorbar
    gradients
    fills
    lines
    GRColorbar() = new([], [], [])
end

function gr_update_colorbar!(cbar::GRColorbar, series::Series)
    (style = colorbar_style(series)) ≡ nothing && return
    list =
        style == Colorbars.cbar_gradient ? cbar.gradients :
        style == Colorbars.cbar_fill ? cbar.fills :
        style == Colorbars.cbar_lines ? cbar.lines :
        error("Unknown colorbar style: $style.")
    return push!(list, series)
end

function gr_contour_levels(series::Series, clims)
    levels = collect(contour_levels(series, clims))
    # GR implicitly uses the maximal z value as the highest level
    isfilledcontour(series) && pop!(levels)
    return levels
end

# the edges of the bands of a filled contour: its levels, and `clims` where they reach beyond them
function gr_band_edges(series::Series, clims)
    edges = float(vec(collect(contour_levels(series, clims))))
    lo, hi = clims
    lo < first(edges) && pushfirst!(edges, lo)
    hi > last(edges) && push!(edges, hi)
    return edges
end

function gr_colorbar_colors(series::Series, clims)
    colors = if isfilledcontour(series)
        # GR.contourf spreads the colors evenly over the bands, whatever their levels
        n = length(gr_band_edges(series, clims)) - 1
        step = n > 1 ? 255 / (n - 1) : 0.0
        [1_000 + floor(Int, step * i) for i in 0:(n - 1)]
    elseif iscontour(series)
        levels = gr_contour_levels(series, clims)
        @. 1_000 + 255 * (levels - clims[1]) / (clims[2] - clims[1])  # GR.contour uses a color range according to data range
    else
        1_000:1_255  # 256 values
    end
    return round.(Int, colors)
end

function _cbar_unique(values, propname)
    out = last(values)
    if any(x != out for x in values)
        @maxlog_warn """
        Multiple series with different $propname share a colorbar.
        Colorbar may not reflect all series correctly.
        """
    end
    return out
end

const gr_colorbar_tick_size = Ref(0.005)

function gr_colorbar_title(sp::Subplot)
    title = sp[:colorbar_title]
    fnt = colorbartitlefont(sp)
    return title isa PlotText ? PlotsBase.Fonts.match_color(title, fnt.color) : text(title, fnt)
end

function gr_colorbar_info(sp::Subplot)
    clims = gr_clims(sp)
    return maximum(first.(gr_text_size.(clims))), clims
end

# whether `GR.axes` picks and labels the ticks of the colorbar
gr_cbar_native_ticks(sp) = sp[:colorbar_ticks] ≡ :native ||
    (sp[:colorbar_ticks] isa Union{Symbol, Bool} && sp[:colorbar_formatter] ≡ :auto)

gr_cbar_native_step(clims) = 0.5GR.tick(clims...)

# the ticks which are drawn, to measure their labels
function gr_cbar_drawn_ticks(sp)
    ticks = gr_colorbar_ticks(sp)
    lo, hi = clims = gr_clims(sp)
    if !gr_cbar_native_ticks(sp) || sp[:colorbar_scale] ∈ _log_scales || !all(isfinite, clims)
        return ticks
    end
    step = gr_cbar_native_step(clims)
    digits = findfirst(d -> round(step; digits = d) ≈ step, 0:4)
    if digits ≡ nothing || max(abs(lo), abs(hi)) ≥ 1.0e5  # GR writes these as powers of ten
        return ticks
    end
    vals = step .* (ceil(Int, lo / step):floor(Int, hi / step))
    return vals, [Base.Ryu.writefixed(float(v), digits - 1) for v in vals]
end

# from the far side of a colorbar to the far end of its tick labels
function gr_cbar_labels_extent(sp)
    _has_ticks(sp[:colorbar_ticks]) || return 0.0
    ticks = gr_cbar_drawn_ticks(sp)  # may throw, which would leave a saved state behind
    GR.savestate()
    gr_set_font(colorbartickfont(sp), sp)
    l = (gr_cbar_horizontal(sp) ? last : first)(gr_get_ticks_size(ticks, sp[:colorbar_tick_font_rotation]))
    GR.restorestate()
    return 0.01 + l
end

# `colorbar_title_distance = :auto` keeps the title at this distance unless the tick labels reach it
gr_cbar_default_title_offset() = 0.1 - gr_cbar_width[]

function gr_cbar_title_offset(sp, title)
    distance = isempty(title.str) ? :auto : gr_extra_distance(sp, :colorbar_title_distance)
    distance ≡ :auto || return gr_cbar_offset(sp) + distance / gr_unit(sp)
    return max(gr_cbar_default_title_offset(), gr_cbar_offset(sp) + gr_cbar_labels_extent(sp) + 0.005)
end

# from the plot area to the colorbar title, shifted by the extra thickness requested
# through `colorbar_width` or `colorbar_height`
function gr_cbar_title_dist(sp, vp, title)
    offset = gr_cbar_title_offset(sp, title)
    thickness = gr_cbar_thickness(sp, gr_cbar_horizontal(sp) ? height(vp) : width(vp))
    return offset + thickness + gr_side_axes_width(sp, gr_cbar_side(sp))
end

# the alpha of what a gradient colorbar stands for, opaque where it varies along the series, or hides it as `graphplot`
# does with the markers under its nodes
function gr_colorbar_alpha(series)
    # in the order in which `get_colorgradient` picks the gradient
    key = if (st = series[:seriestype]) in (:heatmap, :surface)
        :fillalpha
    elseif st ≡ :wireframe
        :linealpha
    elseif series[:marker_z] ≢ nothing
        :markeralpha
    elseif series[:line_z] ≢ nothing
        :linealpha
    else
        :fillalpha
    end
    α = series[key]
    return α isa AbstractArray || α == 0 ? nothing : α
end

# from the axes before the colorbar to the far end of its tick labels and title
function gr_cbar_extent(sp, vp)
    horizontal = gr_cbar_horizontal(sp)
    across = horizontal ? height(vp) : width(vp)
    extent = gr_cbar_reserved_width(sp, across)
    GR.savestate()
    if _has_ticks(sp[:colorbar_ticks])
        extent = max(extent, gr_cbar_offset(sp) + gr_cbar_thickness(sp, across) + gr_cbar_labels_extent(sp))
    end
    title = gr_colorbar_title(sp)
    if !isempty(title.str)
        gr_set_font(title.font, sp)
        dist = gr_cbar_title_dist(sp, vp, title) - gr_side_axes_width(sp, gr_cbar_side(sp))
        extent = max(extent, dist + last(gr_text_size(title.str, title.font.rotation)))
    end
    GR.restorestate()
    return extent
end

# what an outer legend on a side of the plot area goes beyond: the axes, and the colorbar there
function gr_legend_clearance(sp, vp, letter, side)
    twins = PlotsBase.twins(sp)
    i = findfirst(hascolorbar, twins)
    (i ≡ nothing || gr_cbar_side(twins[i]) ≢ side) && return gr_axes_side_extent(sp, letter, side)
    return gr_side_axes_width(twins[i], side) + gr_cbar_extent(twins[i], vp)
end

# add the colorbar
function gr_draw_colorbar(cbar::GRColorbar, sp::Subplot, vp::GRViewport)
    all(isfinite, gr_clims(sp)) || return nothing  # no finite value, so no range to show
    lower, upper = Colorbars.colorbar_extends(sp)
    # the lines of a contour have no end colors to extend
    isempty(cbar.gradients) && isempty(cbar.fills) && (lower = upper = false)
    GR.savestate()
    side, horizontal = gr_cbar_side(sp), gr_cbar_horizontal(sp)
    # across the colorbar the window spans the axis limits of the plot, and the ticks go on its outer edge
    x_min, x_max = horizontal ? gr_y_axislims(sp) : gr_x_axislims(sp)
    x_out = side in (:right, :top) ? x_max : x_min
    tick_max_width, clims = gr_colorbar_info(sp)
    z_min, z_max = clims
    vp_cmap = gr_set_viewport_cmap(sp, vp)
    vp_body, low_end, high_end = gr_cbar_ends(vp_cmap, horizontal, lower, upper)
    lower | upper && GR.setviewport(vp_body.xmin, vp_body.xmax, vp_body.ymin, vp_body.ymax)
    overlap = 1px / gr_unit(sp)
    GR.setscale(0)
    if !isempty(cbar.gradients)
        series = cbar.gradients
        gr_set_gradient(_cbar_unique(get_colorgradient.(series), "color"))
        gr_set_transparency(_cbar_unique(gr_colorbar_alpha.(series), "alpha"))
        # from 0 to 1, as GKS draws no cells when the limits are close to each other
        if horizontal
            GR.setwindow(0, 1, x_min, x_max)
            GR.cellarray(0, 1, x_min, x_max, 256, 1, 1_000:1_255)
        else
            GR.setwindow(x_min, x_max, 0, 1)
            GR.cellarray(x_min, x_max, 1, 0, 1, 256, 1_000:1_255)
        end
        gr_fill_cbar_end(low_end, 1_000, overlap)
        gr_fill_cbar_end(high_end, 1_255, overlap)
    end

    horizontal ? GR.setwindow(z_min, z_max, x_min, x_max) : GR.setwindow(x_min, x_max, z_min, z_max)
    if !isempty(cbar.fills)
        series = cbar.fills
        GR.setfillintstyle(GR.INTSTYLE_SOLID)
        gr_set_gradient(_cbar_unique(get_colorgradient.(series), "color"))
        gr_set_transparency(_cbar_unique(get_fillalpha.(series), "fill alpha"))
        levels = _cbar_unique(gr_band_edges.(series, Ref(clims)), "levels")
        colors = gr_colorbar_colors(last(series), clims)
        for (from, to, color) in zip(levels[1:(end - 1)], levels[2:end], colors)
            GR.setfillcolorind(color)
            horizontal ? GR.fillrect(from, to, x_min, x_max) : GR.fillrect(x_min, x_max, from, to)
        end
        gr_fill_cbar_end(low_end, first(colors), overlap)
        gr_fill_cbar_end(high_end, last(colors), overlap)
    end

    if !isempty(cbar.lines)
        series = cbar.lines
        gr_set_gradient(_cbar_unique(get_colorgradient.(series), "color"))
        gr_set_line(
            _cbar_unique(get_linewidth.(series), "line width"),
            _cbar_unique(get_linestyle.(series), "line style"),
            _cbar_unique(get_linecolor.(series, Ref(clims)), "line color"),
            sp,
        )
        gr_set_transparency(_cbar_unique(get_linealpha.(series), "line alpha"))
        levels = _cbar_unique(contour_levels.(series, Ref(clims)), "levels")
        colors = gr_colorbar_colors(last(series), clims)
        for (line, color) in zip(levels, colors)
            GR.setlinecolorind(color)
            horizontal ? GR.polyline([line, line], [x_min, x_max]) : GR.polyline([x_min, x_max], [line, line])
        end
    end

    if _has_ticks(sp[:colorbar_ticks])
        gr_set_line(
            (tick_lw = sp[:colorbar_tick_line_width]) ≡ :auto ? 1 : tick_lw,
            :solid,
            plot_color(sp[:colorbar_tick_color]),
            sp,
        )
        (zscale = sp[:colorbar_scale]) ∈ _log_scales &&
            GR.setscale((horizontal ? gr_x_log_scales : gr_y_log_scales)[zscale])

        rot, native = sp[:colorbar_tick_font_rotation], gr_cbar_native_ticks(sp)
        if native && iszero(rot)
            # Preserve GR's native auto-tick appearance for the default path: `GR.axes` labels
            # the ticks itself, which is why a custom `colorbar_formatter` needs the path below.
            z_tick = gr_cbar_native_step(clims)
            GR.savestate()
            gr_set_font(colorbartickfont(sp), sp)
            # signature: gr.axes(x_tick, y_tick, x_org, y_org, major_x, major_y, tick_size)
            if horizontal
                GR.axes(z_tick, 0, z_min, x_out, 1, 0, gr_colorbar_tick_size[])
            else
                GR.axes(0, z_tick, x_out, z_min, 0, 1, gr_colorbar_tick_size[])
            end
            GR.restorestate()
        else
            ticks_vals, ticks_labels = gr_cbar_drawn_ticks(sp)
            if !isempty(ticks_vals)
                ticks = [GR.GRTick(cv, 1) for cv in ticks_vals]
                # `GR.drawaxis` draws the dollars of math text and fails on its commands
                mathtext = any(l -> occursin('\\', l) || occursin(r"\$[^\$]+\$", l), ticks_labels) ||
                    (colorbartickfont(sp).weight ≡ :bold && any(gr_lacks_glyph, ticks_labels))  # `gr_text` keeps them
                by_hand = mathtext || !iszero(rot)  # and it doesn't rotate the labels
                tick_labels = [
                    GR.GRTickLabel(cv, by_hand ? "" : string(dv), 0) for
                        (cv, dv) in zip(ticks_vals, ticks_labels)
                ]

                GR.savestate()
                gr_set_font(colorbartickfont(sp), sp)
                axis = if horizontal
                    GR.axis(
                        "X";
                        min = z_min,
                        max = z_max,
                        org = z_min,
                        position = x_out,
                        ticks = ticks,
                        tick_size = gr_colorbar_tick_size[],
                        tick_labels = tick_labels,
                        draw_axis_line = Int(native),  # as `GR.axes` does
                    )
                else
                    GR.axis(
                        "Y";
                        min = z_min,
                        max = z_max,
                        org = z_min,
                        position = x_out,
                        ticks = ticks,
                        tick_size = gr_colorbar_tick_size[],
                        tick_labels = tick_labels,
                        draw_axis_line = Int(native),  # as `GR.axes` does
                    )
                end
                GR.drawaxis(axis)  # the axis carries its own `X` / `Y` spec
                if by_hand
                    outward = sign(axis.label_orientation)
                    GR.settextalign(GR.TEXT_HALIGN_CENTER, GR.TEXT_VALIGN_HALF)
                    for (cv, dv) in zip(ticks_vals, ticks_labels)
                        x, y = GR.wctondc(reverse_if((axis.label_position, cv), horizontal)...)
                        w, h = gr_text_size(dv, rot)
                        if horizontal
                            y += outward * h / 2
                        else
                            x += outward * w / 2
                        end
                        gr_text(x, y, dv)
                    end
                end
                GR.restorestate()
            end
        end
    end

    border_color, border_width = colorbar_border(sp)
    if border_width ≢ :auto && border_width > 0
        gr_set_transparency(1)
        if lower | upper
            outline = [low_end; high_end; low_end[1:1]]
            GR.savestate()
            GR.selntran(0)
            GR.setscale(0)
            gr_set_line(border_width, :solid, plot_color(border_color), sp)
            GR.polyline(first.(outline), last.(outline))
            GR.selntran(1)
            GR.restorestate()
        else
            gr_viewport_bbox(vp_cmap, sp, border_color, border_width)
        end
    end

    title = gr_colorbar_title(sp)
    rotation = title.font.rotation + (horizontal ? 0 : 90)
    gr_set_font(title.font, sp; halign = :center, valign = side in (:right, :bottom) ? :top : :bottom, rotation)
    dist = gr_cbar_title_dist(sp, vp, title)
    if side ≡ :right
        gr_text(vp.xmax + dist, ycenter(vp), title.str)
    elseif side ≡ :left
        gr_text(vp.xmin - dist, ycenter(vp), title.str)
    elseif side ≡ :top
        gr_text(xcenter(vp), vp.ymax + dist, title.str)
    else
        gr_text(xcenter(vp), vp.ymin - dist, title.str)
    end

    GR.restorestate()
    return nothing
end

position(symb) =
if symb ≡ :top || symb ≡ :right
    0.95
elseif symb ≡ :left || symb ≡ :bottom
    0.05
else
    0.5
end

alignment(symb) =
if symb ≡ :top || symb ≡ :right
    :right
elseif symb ≡ :left || symb ≡ :bottom
    :left
else
    :center
end

# --------------------------------------------------------------------------------------
gr_get_markershape(s::Symbol) = s in gr_marker_keys ? s : Shape(s)

function gr_set_gradient(c)
    grad = _as_gradient(c)
    for (i, z) in enumerate(range(0, 1; length = 256))
        c = grad[z]
        GR.setcolorrep(999 + i, red(c), green(c), blue(c))
    end
    return grad
end

gr_set_gradient(series::Series) =
    (color = get_colorgradient(series)) ≢ nothing && gr_set_gradient(color)

# where the values `z` lie along the colorbar, from 0 to 1
function gr_colorbar_fractions(sp, z, clims)
    scale = sp[:colorbar_scale]
    sf = scale_inverse_scale_func(scale)[1]
    f(v) = scale ≡ :identity || v > 0 ? sf(v) : NaN
    fz = f.(z)
    finite = filter(isfinite, fz)
    isempty(finite) && return zero(fz)
    lo, hi = map((c, g) -> isfinite(f(c)) ? f(c) : g(finite), clims, (minimum, maximum))
    return map(v -> isfinite(v) && lo < hi ? clamp((v - lo) / (hi - lo), 0, 1) : 0.0, fz)
end

# GR colors a surface by where its z lies on the z axis, flipped or not, so pass that through the colorbar
function gr_set_surface_gradient(series::Series, clims)
    sp = series[:subplot]
    lo, hi = gr_z_axislims(sp)
    grad = get_colorgradient(series)
    zscale, flip = sp[:zaxis][:scale], sp[:zaxis][:flip]
    (grad ≡ nothing || !(clims[1] < clims[2]) || (!flip && (lo, hi) == clims && zscale ≡ sp[:colorbar_scale])) && return
    zf, zi = scale_inverse_scale_func(zscale)[1:2]
    flip && ((lo, hi) = (hi, lo))
    z = zi.(range(zf(lo), zf(hi); length = 256))
    for (i, t) in enumerate(gr_colorbar_fractions(sp, z, clims))
        c = grad[t]
        GR.setcolorrep(999 + i, red(c), green(c), blue(c))
    end
    return
end

# this is our new display func... set up the viewport_canvas, compute bounding boxes, and display each subplot
function gr_display(plt::Plot, dpi_factor = 1, display = true)
    display && (GR.clearws(); empty!(gr_plot_colors))

    # collect some monitor/display sizes in meters and pixels
    dsp_width_meters, dsp_height_meters, dsp_width_px, dsp_height_px = GR.inqdspsize()
    dsp_width_ratio = dsp_width_meters / dsp_width_px
    dsp_height_ratio = dsp_height_meters / dsp_height_px

    # compute the viewport_canvas, normalized to the larger dimension
    vp_canvas = GRViewport(0.0, 1.0, 0.0, 1.0)
    w, h = get_size(plt)
    # GKS truncates the size to whole pixels, 0.1 keeps rounding error from losing one
    if w > h
        ratio = float(h) / w
        msize = dsp_width_ratio * (w * dpi_factor + 0.1)
        GR.setwsviewport(0, msize, 0, msize * ratio)
        GR.setwswindow(0, 1, 0, ratio)
        vp_canvas.ymin *= ratio
        vp_canvas.ymax *= ratio
    else
        ratio = float(w) / h
        msize = dsp_height_ratio * (h * dpi_factor + 0.1)
        GR.setwsviewport(0, msize * ratio, 0, msize)
        GR.setwswindow(0, ratio, 0, 1)
        vp_canvas.xmin *= ratio
        vp_canvas.xmax *= ratio
    end

    if display
        gr_fill_viewport(vp_canvas, plt[:background_color_outside])  # fill in the viewport_canvas background
        foreach(sp -> gr_display(sp, w * px, h * px, vp_canvas), plt.subplots)  # display subplots
        GR.updatews()
    end
    return nothing
end

gr_set_tickfont(sp, ax::Axis; kw...) = gr_set_font(
    tickfont(ax),
    sp;
    rotation = ax[:rotation],
    color = ax[:tick_font_color],
    kw...,
)

function gr_set_tickfont(sp, letter::Symbol; kw...)
    axis = sp[get_attr_symbol(letter, :axis)]
    return gr_set_font(
        tickfont(axis),
        sp;
        rotation = axis[:rotation],
        color = axis[:tick_font_color],
        kw...,
    )
end

# size of the text with no rotation
function gr_text_size(str)
    GR.savestate()
    GR.selntran(0)
    GR.setcharup(0, 1)
    (l, r), (b, t) = extrema.(gr_inqtext(0, 0, string(str)))
    GR.restorestate()
    return r - l, t - b  # w, h
end

# size of the text with rotation applied
function gr_text_size(str, rot)
    GR.savestate()
    GR.selntran(0)
    GR.setcharup(0, 1)
    (l, r), (b, t) = extrema.(gr_inqtext(0, 0, string(str)))
    GR.restorestate()
    return text_box_width(r - l, t - b, rot), text_box_height(r - l, t - b, rot)  # w, h
end

text_box_width(w, h, rot) = abs(cosd(rot)) * w + abs(cosd(rot + 90)) * h
text_box_height(w, h, rot) = abs(sind(rot)) * w + abs(sind(rot + 90)) * h

function gr_get_3d_axis_angle(cvs, nt, ft, letter)
    length(cvs) < 2 && return 0
    tickpoints = map(cv -> gr_w3tondc(sort_3d_axes(cv, nt, ft, letter)...), cvs)
    dx = tickpoints[2][1] - tickpoints[1][1]
    dy = tickpoints[2][2] - tickpoints[1][2]
    return atand(dy, dx)
end

function gr_get_ticks_size(ticks, rot)
    w, h = 0.0, 0.0
    for (cv, dv) in zip(ticks...)
        wi, hi = gr_text_size(dv, rot)
        w = NaNMath.max(w, wi)
        h = NaNMath.max(h, hi)
    end
    return w, h
end

# half the size along the axis of the tick labels at its two ends
function gr_tick_overhang(ax, ticks, lims)
    lo = hi = 0.0
    for (cv, dv) in zip(ticks...)
        w, h = gr_text_size(dv)
        half = (ax[:letter] ≡ :y ? h : w) / 2
        isapprox(cv, lims[1]) && (lo = max(lo, half))
        isapprox(cv, lims[2]) && (hi = max(hi, half))
    end
    return lo, hi
end

function gr_extra_distance(sp, key, fallback_key = key)
    kwargs = sp[:extra_kwargs]
    selected = haskey(kwargs, key) ? key : fallback_key
    distance = get(kwargs, selected, :auto)
    distance ≡ :auto && return :auto
    distance isa AbsoluteLength && isfinite(distance.value) && distance ≥ 0mm ||
        throw(ArgumentError("$selected requires :auto or a finite nonnegative length, such as 8mm"))
    return distance
end

function gr_guide_distance(sp, ax)
    (gr_is3d(sp) || ispolar(sp)) && return :auto
    key = ax[:letter] ≡ :x ? :xguide_distance : :yguide_distance
    return gr_extra_distance(sp, key, :guide_distance)
end

gr_guide_extent(sp, ax, guide, distance) =
    distance / gr_unit(sp) + last(gr_text_size(guide, ax[:guide_font_rotation]))

function gr_axis_extent(sp, axis, dimension, include_ticks = true, include_guide = true)
    distance = gr_guide_distance(sp, axis)
    GR.savestate()
    ticks = get_ticks(sp, axis, update = false)
    gr_set_font(tickfont(axis), sp)
    extent = if include_ticks && !(ticks in (nothing, false, :none))
        dimension(gr_get_ticks_size(ticks, axis[:rotation]))
    else
        0.0
    end
    guide = PlotsBase.get_guide(axis)
    if include_guide && !isempty(guide)
        gr_set_font(guidefont(axis), sp)
        extent = if distance ≢ :auto
            max(extent, gr_guide_extent(sp, axis, guide, distance))
        else
            extent + last(gr_text_size(guide))
        end
    end
    GR.restorestate()
    return extent
end

gr_axis_height(sp, axis) = gr_axis_extent(sp, axis, last)
gr_axis_width(sp, axis) = gr_axis_extent(sp, axis, first)

function PlotsBase.labelfunc(scale::Symbol, backend::GRBackend)
    texfunc = PlotsBase.labelfunc_tex(scale)
    # replace dash with \minus (U+2212)
    return label -> replace(texfunc(label), "-" => "−")
end

function PlotsBase._update_min_padding!(sp::Subplot{GRBackend}; update_ticks = true)
    unit = gr_unit(sp)

    # the margin given by the user, nothing else, so `0mm` leaves no border
    padding = (
        left = Ref(sp[:left_margin]),
        top = Ref(sp[:top_margin]),
        right = Ref(sp[:right_margin]),
        bottom = Ref(sp[:bottom_margin]),
    )

    # add margin for title
    if (title = sp[:title]) |> !isempty
        gr_set_font(titlefont(sp), sp)
        l = last(gr_text_size(title))
        padding.top[] += sp[:title_gap] + l * unit
    end

    xaxis, yaxis, zaxis = sp[:xaxis], sp[:yaxis], sp[:zaxis]
    xticks, yticks = get_ticks.(Ref(sp), (xaxis, yaxis); update = update_ticks)
    zticks = gr_is3d(sp) ? get_ticks(sp, zaxis; update = update_ticks) : nothing

    if gr_is3d(sp)
        # add margin for x and y ticks
        m = 0mm
        for (ax, tc) in ((xaxis, xticks), (yaxis, yticks))
            isempty(first(tc)) && continue
            rot = ax[:rotation]
            gr_set_tickfont(
                sp,
                ax;
                halign = (:left, :hcenter, :right)[sign(rot) + 2],
                valign = ax[:mirror] ? :bottom : :top,
            )
            l = 0.01 + last(gr_get_ticks_size(tc, rot))
            m = max(m, 1mm + l * unit)
        end
        if m > 0mm
            (xaxis[:mirror] || yaxis[:mirror]) && (padding.top[] += m)
            (!xaxis[:mirror] || !yaxis[:mirror]) && (padding.bottom[] += m)
        end

        if !isempty(first(zticks))
            rot = zaxis[:rotation]
            gr_set_tickfont(
                sp,
                zaxis;
                halign = zaxis[:mirror] ? :left : :right,
                valign = (:top, :vcenter, :bottom)[sign(rot) + 2],
            )
            l = 0.01 + first(gr_get_ticks_size(zticks, rot))
            padding[zaxis[:mirror] ? :right : :left][] += 1mm + l * unit
        end

        # add margin for x or y label
        m = 0mm
        for ax in (xaxis, yaxis)
            (guide = PlotsBase.get_guide(ax)) |> isempty && continue
            gr_set_font(guidefont(ax), sp)
            l = last(gr_text_size(guide))
            m = max(m, 1mm + l * unit)
        end
        if m > 0mm
            # NOTE: `xaxis` arbitrary here ?
            padding[mirrored(xaxis, :top) ? :top : :bottom][] += m
        end
        # add margin for z label
        if (guide = PlotsBase.get_guide(zaxis)) |> !isempty
            gr_set_font(guidefont(zaxis), sp)
            l = last(gr_text_size(guide))
            padding[mirrored(zaxis, :right) ? :right : :left][] += 1mm + l * unit
        end
    else
        # Add margin for x/y ticks & labels
        for (ax, tc, (a, b)) in
            ((xaxis, xticks, (:top, :bottom)), (yaxis, yticks, (:right, :left)))
            distance = gr_guide_distance(sp, ax)
            tick_padding = 0mm
            if ax[:showaxis] && !isempty(first(tc))
                isy = ax[:letter] ≡ :y
                gr_set_tickfont(sp, ax)
                ts = gr_get_ticks_size(tc, ax[:rotation])
                l = 6px / unit + (isy ? first(ts) : last(ts))
                tick_padding = 1mm + l * unit
                padding[ax[:mirror] ? a : b][] += tick_padding
            end
            if (guide = PlotsBase.get_guide(ax)) |> !isempty
                gr_set_font(guidefont(ax), sp)
                guide_side = mirrored(ax, a) ? a : b
                if distance ≢ :auto
                    # Tick labels and a guide measured from the edge occupy the same strip.
                    shared = mirrored(ax, a) == ax[:mirror] ? tick_padding : 0mm
                    padding[guide_side][] += max(0mm, gr_guide_extent(sp, ax, guide, distance) * unit - shared)
                else
                    padding[guide_side][] += 1mm + last(gr_text_size(guide)) * unit
                end
                # half of an angle label reaches past the circle, on the side of the y guide too
                if ispolar(sp) && ax[:letter] ≡ :y && xaxis[:showaxis] && xaxis[:formatter] ≢ :none
                    gr_set_tickfont(sp, xaxis)
                    widths = first.(gr_text_size.(gr_polar_angle_ticks(sp)[2]))
                    padding[guide_side][] += maximum(widths, init = 0.0) / 2 * unit
                end
            end
            # the outermost tick labels overhang the ends of the axis (#3223)
            if ax[:showaxis] && ax[:rotation] == 0 && !isempty(first(tc))
                gr_set_tickfont(sp, ax)
                lo, hi = gr_tick_overhang(ax, tc, axis_limits(sp, ax[:letter]))
                lo_side, hi_side = ax[:letter] ≡ :y ? (:bottom, :top) : (:left, :right)
                padding[lo_side][] = max(padding[lo_side][], lo * unit)
                padding[hi_side][] = max(padding[hi_side][], hi * unit)
            end
        end
    end
    cbar_padding = padding[gr_cbar_side(sp)]
    colorbar_space = 0.0
    distance = gr_extra_distance(sp, :colorbar_title_distance)
    title = gr_colorbar_title(sp)
    if !isempty(title.str)
        if distance ≡ :auto
            cbar_padding[] += 4mm
            if hascolorbar(sp) && gr_cbar_title_offset(sp, title) > gr_cbar_default_title_offset()
                gr_set_font(title.font, sp)
                h = last(gr_text_size(title.str, title.font.rotation))
                colorbar_space = gr_cbar_labels_extent(sp) + 0.005 + h - 4mm / unit
            end
        elseif hascolorbar(sp)
            gr_set_font(title.font, sp)
            colorbar_space = distance / unit + last(gr_text_size(title.str, title.font.rotation))
        end
    end
    hascolorbar(sp) && (colorbar_space = max(colorbar_space, gr_cbar_labels_extent(sp)))
    cbar_padding[] += max(0, colorbar_space - gr_cbar_label_space[]) * unit

    return sp.minpad = (padding.left[], padding.top[], padding.right[], padding.bottom[])
end

remap(x, lo, hi) = (x - lo) / (hi - lo)
# `line_z`, `fill_z` and `marker_z` take their colors on the scale of the colorbar
gr_colorbar_scale(series) = series[:subplot][:colorbar_scale]

get_z_normalized(z, clims...) = isnan(z) ? 256 / 255 : remap(clamp(z, clims...), clims...)

function gr_colorbar_ticks(sp)
    clims = sp[:colorbar_scale] ∈ _log_scales ? gr_clims(sp) : get_clims(sp)
    return get_colorbar_ticks(sp; clims)
end

function gr_clims(sp, args...)
    lo, hi = get_clims(sp, args...)
    if sp[:colorbar_scale] ∈ _log_scales && !(lo > 0 && hi > 0 && lo != hi)
        lo, hi = PlotsBase.Colorbars.positive_clims(sp, (lo, hi), args...)
    end
    if lo == hi
        if lo == 0
            hi = one(hi)
        elseif lo < 0
            hi = zero(hi)
        else
            lo = zero(lo)
        end
    end
    return lo, hi
end

function gr_viewport_bbox(vp, sp, color, lw = 1)
    GR.savestate()
    GR.selntran(0)
    GR.setscale(0)
    gr_set_line(lw, :solid, plot_color(color), sp)
    GR.drawrect(vp.xmin, vp.xmax, vp.ymin, vp.ymax)
    GR.selntran(1)
    GR.restorestate()
    return nothing
end

# the plot area as drawn, narrowed by the colorbar, the legend and the aspect ratio, and for
# a twin that of the subplot it overlays
function gr_plotarea_viewport(sp, w, h, vp_canvas; align = true)
    if PlotsBase.istwin(sp)
        vp = first(gr_plotarea_viewport(sp.parent, w, h, vp_canvas))
        return vp, gr_get_legend_geometry(vp, sp)
    end
    # an inset in data coordinates takes its place in the plot area of its parent as drawn
    if PlotsBase.isdatainset(sp)
        p = first(gr_plotarea_viewport(sp.parent, w, h, vp_canvas))
        r = PlotsBase.inset_rect(sp)
        x(v) = p.xmin + v.value * (p.xmax - p.xmin)
        y(v) = p.ymax - v.value * (p.ymax - p.ymin)
        vp = GRViewport(x(left(r)), x(right(r)), y(bottom(r)), y(top(r)))
        return vp, gr_get_legend_geometry(vp, sp)
    end
    vp = gr_update_viewport_cbar!(gr_viewport_from_bbox(sp, plotarea(sp), w, h, vp_canvas), sp)
    leg = gr_get_legend_geometry(vp, sp)
    # the legend of a twin, or one it shares, takes room from the plot area they share
    foreach(s -> gr_update_viewport_legend!(vp, s, s ≡ sp ? leg : gr_get_legend_geometry(vp, s)), PlotsBase.twins(sp))
    gr_update_viewport_ratio!(vp, sp)
    align && gr_align_linked!(vp, sp, w, h, vp_canvas)
    return vp, leg
end

function PlotsBase._side_room(sp::Subplot{GRBackend}, side)
    unit = gr_unit(sp)
    legend = cbar = (0.0, 0.0)
    # legend keys and a given colorbar thickness scale with the plot area, so measure again with the room added
    for _ in 1:3
        w, h = PlotsBase._min_plotarea ./ unit .+ legend
        vp = GRViewport(0.0, w, 0.0, h)
        foreach(s -> gr_update_viewport_legend!(vp, s, gr_get_legend_geometry(vp, s)), PlotsBase.twins(sp))
        legend = (w - width(vp), h - height(vp))
        # GR reserves the colorbar in fractions of the longer side of the figure
        w, h = PlotsBase._min_plotarea ./ side .+ cbar
        vp = gr_update_viewport_cbar!(GRViewport(0.0, w, 0.0, h), sp; right_axes = false)
        cbar = (w - width(vp), h - height(vp))
    end
    return legend .* unit .+ cbar .* side
end

# subplots linked on x in the same column, or on y in the same row, share the extent of their plot areas
function gr_align_linked!(vp, sp, args...)
    pa = plotarea(sp)
    aligned(s, f, g) = s ≢ sp && !PlotsBase.istwin(s) && f(plotarea(s)) == f(pa) && g(plotarea(s)) == g(pa)
    for s in sp[:xaxis].sps
        aligned(s, left, right) || continue
        v = first(gr_plotarea_viewport(s, args...; align = false))
        vp.xmin, vp.xmax = max(vp.xmin, v.xmin), min(vp.xmax, v.xmax)
    end
    for s in sp[:yaxis].sps
        aligned(s, top, bottom) || continue
        v = first(gr_plotarea_viewport(s, args...; align = false))
        vp.ymin, vp.ymax = max(vp.ymin, v.ymin), min(vp.ymax, v.ymax)
    end
    return vp
end

function gr_display(sp::Subplot{GRBackend}, w, h, vp_canvas::GRViewport)
    # measured again for the output drawn now, but the ticks of `prepare_output` hold, except with an aspect ratio,
    # which fits the limits to the plot area, and for insets, not all of which it measures
    update_ticks = sp ∈ sp.plt.inset_subplots || any(s -> get_aspect_ratio(s) ≢ :none, sp.plt.subplots)
    PlotsBase._update_min_padding!(sp; update_ticks)

    # the viewports for this subplot and the whole plot
    vp_sp = gr_viewport_from_bbox(sp, bbox(sp), w, h, vp_canvas)
    vp_plt, leg = gr_plotarea_viewport(sp, w, h, vp_canvas)

    # GR keeps the last viewport when given one outside its unit square, and draws over that subplot
    edges = (vp_plt.xmin, vp_plt.xmax, vp_plt.ymin, vp_plt.ymax)
    if sp ∈ sp.plt.inset_subplots && !all(v -> -1.0e-6 ≤ v ≤ 1 + 1.0e-6, edges)
        @maxlog_warn "GR cannot draw an inset which reaches outside the figure, it is left out"
        return nothing
    end

    # fill in the plot area background
    gr_fill_plotarea(sp, vp_plt)

    # set our plot area view
    GR.setviewport(vp_plt.xmin, vp_plt.xmax, vp_plt.ymin, vp_plt.ymax)

    # set the scale flags and window
    gr_set_window(sp, vp_plt)

    # draw the axes
    gr_draw_axes(sp, vp_plt)
    gr_add_title(sp, vp_plt, vp_sp, leg)

    _debug[] && gr_viewport_bbox(vp_sp, sp, :red)
    _debug[] && gr_viewport_bbox(vp_plt, sp, :green)

    # this needs to be here to point the colormap to the right indices
    GR.setcolormap(1_000 + GR.COLORMAP_COOLWARM)

    # init the colorbar
    cbar = GRColorbar()

    for series in series_list(sp)
        gr_add_series(sp, series)
        gr_update_colorbar!(cbar, series)
    end

    if gr_polar_heatmap(sp)
        gr_set_viewport_polar(sp, vp_plt)
        gr_polaraxes(gr_polar_rlims(sp)..., sp)
    end

    # draw the colorbar
    hascolorbar(sp) && gr_draw_colorbar(cbar, sp, vp_plt)

    # add the legend
    gr_add_legend(sp, leg, vp_plt)

    # add annotations
    for ann in sp[:annotations]
        x, y = if PlotsBase.is3d(sp)
            x, y, z, val = locate_annotation(sp, ann...)
            GR.setwindow(-1, 1, -1, 1)
            GR.setscale(0)  # else `wctondc` flips the point once more
            gr_w3tondc(gr_point3d(sp, x, y, z)...)
        else
            x, y, val = locate_annotation(sp, ann...)
            # a position given relative to the limits is left as it is
            if ispolar(sp) && length(ann) == 3
                x, y = gr_convert_to_polar(gr_polar_theta(sp, x), y, gr_polar_rlims(sp); scale = sp[:yaxis][:scale])
                isfinite(x) || continue
            end
            GR.wctondc(x, y)
        end
        gr_set_font(val.font, sp)
        gr_text(x, y, val.str)
    end
    return
end

## Legend

gr_legend_bbox(xpos, ypos, leg) = GR.drawrect(  # COV_EXCL_LINE, drawn for debugging only
    xpos - leg.space - leg.span,  # see ref(1)
    xpos + leg.textw,
    ypos - 0.5leg.dy,
    ypos + 0.5leg.dy,
)

const gr_lw_clamp_factor = Ref(5)

# the points at `u` along and `v` across the line of a legend key centered at `(x, y)`, turned by `θ` degrees
function gr_legend_key_points(x, y, θ, u, v)
    s, c = sincosd(θ)
    return x .+ c .* u .- s .* v, y .+ s .* u .+ c .* v
end

function gr_add_legend(sp, leg, viewport_area)
    sp[:legend_position] ∈ (:none, :inline) && return
    GR.savestate()
    GR.selntran(0)
    GR.setscale(0)
    vertical = leg.vertical
    legend_rows, legend_cols = leg.column_layout
    if leg.entries > 0
        xpos, ypos = gr_legend_pos(sp, leg, viewport_area)  # position between the legend line and text (see ref(1))
        GR.setfillintstyle(GR.INTSTYLE_SOLID)
        gr_set_fillcolor(sp[:legend_background_color])
        # ymax
        # |
        # |
        # o ----- xmax
        xs = xpos - leg.pad - leg.span, xpos + leg.w + leg.pad
        ys = ypos - leg.bottom, ypos + leg.top
        # xmin, xmax, ymin, ymax
        GR.fillrect(xs..., ys...)  # allocating white space for actual legend width here
        gr_set_line(1, :solid, sp[:legend_foreground_color], sp)
        GR.drawrect(xs..., ys...)  # drawing actual legend width here
        if (ttl = sp[:legend_title]) ≢ nothing
            font = legendtitlefont(sp)
            gr_set_font(font, sp)
            _debug[] && gr_legend_bbox(xpos, ypos, leg)
            l, r = xpos - leg.span, xpos + (vertical || legend_rows != 1 ? leg.w : leg.textw)
            gr_text(font.halign ≡ :left ? l : font.halign ≡ :right ? r : (l + r) / 2, ypos, string(ttl))
            if vertical || legend_rows != 1
                legend_rows -= 1
                ypos -= leg.dy
            else
                xpos += leg.dx
            end
        end
        # a rotated label is centered in the room measured for it
        rotated = !iszero(sp[:legend_font_rotation])
        gr_set_font(legendfont(sp), sp; halign = rotated ? :hcenter : :left, valign = :center)

        hl, ht = 0.5leg.keylen, 0.4leg.pady  # half the length and thickness of a key
        lfps = sp[:legend_font_size]

        min_lw = DEFAULT_LINEWIDTH[] / gr_lw_clamp_factor[]
        max_lw = DEFAULT_LINEWIDTH[] * gr_lw_clamp_factor[]

        nentry = 1

        for series in PlotsBase.legend_series_list(sp)
            st = series[:seriestype]
            clims = gr_clims(series[:subplot], series)
            lc = st ≡ :contour ? PlotsBase.contour_key_color(series, clims) :
                get_linecolor(series, clims, 1, gr_colorbar_scale(series))
            lw = get_linewidth(series)
            ls = get_linestyle(series)
            la = get_linealpha(series)
            # GR scales the dashes with the width and rounds their ends, so a thicker key of a dashed line looks solid
            auto_lw = (lfps / 8) * clamp(lw, min_lw, ls ≡ :solid ? max_lw : min(max_lw, 2))
            clamped_lw = PlotsBase.legend_linewidth(sp, series, auto_lw)
            gr_set_line(clamped_lw, ls, lc, sp)  # see github.com/JuliaPlots/Plots.jl/issues/3003
            _debug[] && gr_legend_bbox(xpos, ypos, leg)
            kx = xpos - leg.space - 0.5leg.span
            key(u, v) = gr_legend_key_points(kx, ypos, sp[:legend_rotation], u, v)

            # a ribbon gets the line alone, unless the line can't be seen
            if (st ≡ :shape || series[:fillrange] ≢ nothing) && (series[:ribbon] ≡ nothing || la == 0 || lw == 0)
                (fc = get_fillcolor(series, clims, 1, gr_colorbar_scale(series))) |> gr_set_fill
                gr_set_fillstyle(get_fillstyle(series, 0))
                x, y = key([-hl, hl, hl, -hl, -hl], [-ht, -ht, ht, ht, -ht])
                gr_set_transparency(fc, get_fillalpha(series))
                gr_polyline(x, y, GR.fillarea)
                gr_set_transparency(lc, la)
                gr_set_line(clamped_lw, ls, lc, sp)
                st ≡ :shape && lw > 0 && clamped_lw > 0 && gr_polyline(x, y)
            end

            max_markersize = Inf
            if st in (:path, :straightline, :path3d, :contour)
                max_markersize = leg.base_markersize
                gr_set_transparency(lc, la)
                filled = series[:fillrange] ≢ nothing && series[:ribbon] ≡ nothing
                lw > 0 && clamped_lw > 0 && GR.polyline(key([-hl, hl], filled ? [ht, ht] : [0, 0])...)
            end

            # the error bars cross the key under the marker, with caps as on the plot
            for es in PlotsBase.errorbar_series(series)
                gr_set_line((lfps / 8) * clamp(get_linewidth(es), min_lw, max_lw), :solid, get_linecolor(es), sp)
                gr_set_transparency(get_linecolor(es), get_linealpha(es))
                c, caps = 0.5leg.base_factor, first(es[:markersize]) > 0
                if es[:markershape] ≡ :hline
                    GR.polyline(key([0, 0], [-ht, ht])...)
                    caps && foreach(v -> GR.polyline(key([-c, c], [v, v])...), (-ht, ht))
                else
                    GR.polyline(key([-3c, 3c], [0, 0])...)
                    caps && foreach(u -> GR.polyline(key([u, u], [-0.5ht, 0.5ht])...), (-3c, 3c))
                end
            end

            if (msh = get(series, :legend_markershape, series[:markershape])) ≢ :none
                msz = max(first(series[:markersize]), 0)
                msh = _cycle(msh, 1)
                msh isa Shape || (msh = gr_get_markershape(msh))
                msw = max(first(series[:markerstrokewidth]), 0)
                if sp[:legend_markersize] ≡ :auto
                    mfac = PlotsBase.legend_markersize(sp, series) / (msz + 0.5 * msw + 1.0e-20)
                    msz, msw = min(max_markersize, mfac * msz), min(max_markersize, mfac * msw)
                else
                    msz = PlotsBase.legend_markersize(sp, series)  # not capped and keeps the stroke of the series
                end
                # a key sized from the legend font follows the fonts
                msz *= get_category_scaling(series, sp[:legend_markersize] ≡ :auto ? :fonts : :markers)
                msw *= get_category_scaling(sp, :lines)
                gr_draw_marker(series, kx, ypos, nothing, 1:1, clims, 1, msz, msw, msh)
            end

            gr_set_textcolor(plot_color(sp[:legend_font_color]))
            gr_text(xpos + rotated * 0.5leg.textw, ypos, string(series[:label]))
            if vertical
                ypos -= leg.dy
            else
                # println(string(series[:label]), " ", nentry, " ", nentry % legend_cols)
                xpos += nentry % legend_cols == 0 ? -(legend_cols - 1) * leg.dx : leg.dx
                ypos -= nentry % legend_cols == 0 ? leg.dy : 0
                nentry += 1
            end
        end
    end
    GR.selntran(1)
    GR.restorestate()
    return nothing
end

mirrored(ax::Axis, sym::Symbol) =
    ax[:guide_position] ≡ sym || (ax[:guide_position] ≡ :auto && ax[:mirror])

# An explicitly positioned guide can be on the opposite side from the tick labels.
function gr_axis_side_extent(sp, axis, side)
    isx = axis[:letter] ≡ :x
    positive = isx ? :top : :right
    guide = mirrored(axis, positive) == (side ≡ positive)
    ticks = axis[:mirror] == (side ≡ positive)
    guide || ticks || return 0.0
    return gr_axis_extent(sp, axis, isx ? last : first, ticks, guide)
end

# the extent of the axes on a side of the plot area, those of the twins included
gr_axes_side_extent(sp, letter, side) =
    maximum(s -> gr_axis_side_extent(s, s[get_attr_symbol(letter, :axis)], side), PlotsBase.twins(sp))

function gr_legend_pos(sp::Subplot, leg, vp)
    xaxis, yaxis = sp[:xaxis], sp[:yaxis]
    if (lp = sp[:legend_position]) isa NamedTuple
        lp = :topright  # pgfplots' own `at` and `anchor`
    end
    if lp isa Real
        return gr_legend_pos(lp, leg, vp)
    elseif lp isa Tuple{<:Real, Symbol}
        axisclearance = if lp[2] ≡ :outer
            [
                gr_legend_clearance(sp, vp, :y, :left),
                gr_legend_clearance(sp, vp, :y, :right),
                gr_legend_clearance(sp, vp, :x, :bottom),
                gr_legend_clearance(sp, vp, :x, :top),
            ]
        else
            nothing
        end
        return gr_legend_pos(lp[1], leg, vp; axisclearance)
    elseif !(lp isa Symbol)
        return gr_legend_pos(lp, vp)
    end

    leg_str = string(PlotsBase._guess_best_legend_position(lp, sp))

    xpos = if occursin("left", leg_str)
        vp.xmin + if occursin("outer", leg_str)
            -leg.pad - leg.w - leg.xoffset - gr_legend_clearance(sp, vp, :y, :left)
        else
            leg.pad + leg.span + leg.xoffset
        end
    elseif occursin("right", leg_str)  # default / best
        vp.xmax + if occursin("outer", leg_str)  # per github.com/jheinen/GR.jl/blob/master/src/jlgr.jl#L525
            leg.pad + leg.span + leg.xoffset + gr_legend_clearance(sp, vp, :y, :right)
        else
            -leg.pad - leg.w - leg.xoffset
        end
    else
        vp.xmin + 0.5width(vp) - 0.5leg.w + leg.xoffset
    end
    ypos = if occursin("bottom", leg_str)
        vp.ymin + if lp ≡ :outerbottom
            -leg.yoffset - leg.top - gr_legend_clearance(sp, vp, :x, :bottom)
        else
            leg.yoffset + leg.bottom
        end
    elseif occursin("top", leg_str)  # default / best
        vp.ymax + if lp ≡ :outertop
            leg.yoffset + leg.bottom + gr_legend_clearance(sp, vp, :x, :top)
        else
            -leg.yoffset - leg.top
        end
    else
        # adding min y to shift legend pos to correct graph (#2377)
        vp.ymin + 0.5height(vp) + 0.5(leg.bottom - leg.top + leg.pady) - leg.yoffset
    end
    return xpos, ypos
end

gr_legend_pos(v::NTuple{2, Real}, vp) =
    (vp.xmin + v[1] * (vp.xmax - vp.xmin), vp.ymin + v[2] * (vp.ymax - vp.ymin))

function gr_legend_pos(theta::Real, leg, vp; axisclearance = nothing)
    if isnothing(axisclearance)  # inner
        # rectangle where the anchor can legally be
        xmin = vp.xmin + leg.xoffset + leg.pad + leg.span
        xmax = vp.xmax - leg.xoffset - leg.pad - leg.textw
        ymin = vp.ymin + leg.yoffset + leg.bottom
        ymax = vp.ymax - leg.yoffset - leg.top
    else  # outer
        xmin = vp.xmin - leg.xoffset - leg.pad - leg.textw - axisclearance[1]
        xmax = vp.xmax + leg.xoffset + leg.pad + leg.span + axisclearance[2]
        ymin = vp.ymin - leg.yoffset - leg.top - axisclearance[3]
        ymax = vp.ymax + leg.yoffset + leg.bottom + axisclearance[4]
    end
    return PlotsBase.legend_pos_from_angle(theta, xmin, xcenter(vp), xmax, ymin, ycenter(vp), ymax)
end

const gr_legend_marker_to_line_factor = Ref(2.0)

function gr_get_legend_geometry(vp, sp)
    vertical = (legend_column = sp[:legend_column]) == 1
    textw = texth = titlew = lineh = 0.0
    has_title = false
    nseries = 0
    if sp[:legend_position] ≢ :none
        GR.savestate()
        GR.selntran(0)
        GR.setcharup(0, 1)
        GR.setscale(0)
        ttl = sp[:legend_title]
        if (has_title = ttl ≢ nothing)
            gr_set_font(legendtitlefont(sp), sp)
            (l, r), (b, t) = extrema.(gr_inqtext(0, 0, string(ttl)))
            texth = t - b
            titlew = r - l
        end
        gr_set_font(legendfont(sp), sp)
        for series in PlotsBase.legend_series_list(sp)
            label = string(series[:label])
            (l, r), (b, t) = extrema.(gr_inqtext(0, 0, label))
            # the box of a math text fits its ink, with no room between the lines as in plain text
            texth = max(texth, (t - b) * (occursin(r"\$[^\$]+?\$", label) ? 1.25 : 1))
            textw = max(textw, r - l)  # holds text width right now
            nseries += 1
        end
        # rotated labels make the rows as high as they are long, the box pads them by a line of the font
        gr_set_font(legendfont(sp), sp; rotation = 0)
        _, (b, t) = extrema.(gr_inqtext(0, 0, "Ag"))
        lineh = t - b
        GR.setscale(GR.OPTION_X_LOG)
        GR.selntran(1)
        GR.restorestate()
    end
    # deal with layout
    column_layout = if legend_column == -1
        (1, has_title + nseries)
    else
        ncols = PlotsBase.legend_ncols(sp, nseries)
        vertical |= legend_column < 1  # `0` and below `-1` fall back to one column
        (ceil(Int64, nseries / ncols) + has_title, ncols)
    end
    # a title in the row of the entries takes a cell, else it spans the box
    (inline_title = !vertical && column_layout[1] == 1) && (textw = max(textw, titlew))

    # scales with the plot area, up to what suits the legend font
    base_factor = min(width(vp) / 45, 1.4gr_point_mult(sp) * sp[:legend_font_size])

    # legend box conventions ref(1)
    #  ______________________________
    # |<pad><span><space><text> <pad>|
    # |     ---o--       ⋅ y1        |
    # |__________________↑___________|
    #               (xpos,ypos)

    pad = 1base_factor  # legend padding
    keylen = span = 3base_factor  # length and horizontal span of the legend line: line x marker x line = 3base_factor
    space = 0.5base_factor  # white space between text and legend / markers

    # increment between each legend entry
    ekw = sp[:extra_kwargs]
    dy = texth * get(ekw, :legend_hfactor, 1)
    pady = iszero(sp[:legend_font_rotation]) ? dy : lineh * get(ekw, :legend_hfactor, 1)
    # a turned key, 0.8pady thick when filled, takes the room of its bounding box, and of a line for its marker
    if !iszero(sp[:legend_rotation])
        s, c = abs.(sincosd(sp[:legend_rotation]))
        span = max(keylen * c + 0.8pady * s, pady)
        dy = max(dy, keylen * s + 0.8pady * c)
    end
    span_hspace = span + pad  # part of the horizontal increment
    dx = (textw + (vertical ? 0 : span_hspace)) * get(ekw, :legend_wfactor, 1)

    # This is to prevent that linestyle is obscured by large markers.
    # We are trying to get markers to not be larger than half the line length.
    # 1 / leg.dy translates base_factor to line length units (important in the context of size kwarg)
    # gr_legend_marker_to_line_factor is an empirical constant to translate between line length unit and marker size unit
    base_markersize = gr_legend_marker_to_line_factor[] * keylen / pady  # NOTE: arbitrarily based on horizontal measures !

    entries = has_title + nseries  # number of legend entries

    # NOTE: subtract `span_hspace`, since it joins labels in horizontal mode
    w = dx * column_layout[2] - space - !vertical * span_hspace
    inline_title || (w = max(w, titlew - span))
    h = dy * column_layout[1]
    # the box spans from `bottom` below the first row to `top` above it
    top, bottom = 0.5(dy + pady), h - 0.5(dy - pady)

    return (
        yoffset = height(vp) / 30,
        xoffset = width(vp) / 30,
        base_markersize,
        base_factor,
        has_title,
        vertical,
        entries,
        column_layout,
        space,
        texth,
        textw,
        keylen,
        span,
        pad,
        dy,
        pady,
        dx,
        w,
        h,
        top,
        bottom,
    )
end

## Viewport, window and scale

function gr_update_viewport_legend!(vp, sp, leg)
    leg.entries > 0 || return nothing
    xaxis, yaxis = sp[:xaxis], sp[:yaxis]
    leg_str = if (lp = sp[:legend_position]) isa Tuple{<:Real, Symbol} && lp[2] ≡ :outer
        x, y = gr_legend_pos(sp, leg, vp)  # dry run, to figure out
        horz = x < vp.xmin ? "left" : (x > vp.xmax ? "right" : "")
        vert = y < vp.ymin ? "bot" : (y > vp.ymax ? "top" : "")
        "outer" * vert * horz
    else
        string(lp)
    end
    if occursin("outer", leg_str)
        xoff = leg.xoffset + leg.w + leg.pad + leg.span + leg.pad
        yoff = leg.yoffset + leg.bottom + leg.top
        if occursin("right", leg_str)
            vp.xmax -= xoff
        elseif occursin("left", leg_str)
            vp.xmin += xoff + gr_axes_side_extent(sp, :y, :left)
        elseif occursin("top", leg_str)
            vp.ymax -= yoff
        elseif occursin("bot", leg_str)  # NOTE: matches `bottom` or `bot`
            vp.ymin += yoff + gr_axes_side_extent(sp, :x, :bottom)
        end
    end
    if lp ≡ :inline
        if yaxis[:mirror]
            vp.xmin += leg.textw
        else
            vp.xmax -= leg.textw
        end
    end
    return nothing
end

gr_update_viewport_ratio!(vp, sp) =
if (ratio = get_aspect_ratio(sp)) ≢ :none && !gr_is3d(sp)
    ratio ≡ :equal && (ratio = 1)
    x_min, x_max, y_min, y_max = gr_xy_axislims(sp)
    viewport_ratio = width(vp) / height(vp)
    window_ratio = (x_max - x_min) / (y_max - y_min) / ratio
    if window_ratio < viewport_ratio
        viewport_center = xcenter(vp)
        viewport_size = width(vp) * window_ratio / viewport_ratio
        vp.xmin = viewport_center - 0.5viewport_size
        vp.xmax = viewport_center + 0.5viewport_size
    elseif window_ratio > viewport_ratio
        viewport_center = ycenter(vp)
        viewport_size = height(vp) * viewport_ratio / window_ratio
        vp.ymin = viewport_center - 0.5viewport_size
        vp.ymax = viewport_center + 0.5viewport_size
    end
end

gr_set_window(sp, vp) =
if ispolar(sp)
    gr_set_viewport_polar(sp, vp)
else
    x_min, x_max, y_min, y_max = gr_xy_axislims(sp)
    zok = if (needs_3d = needs_any_3d_axes(sp))
        z_min, z_max = gr_z_axislims(sp)
        z_max > z_min
    else
        true
    end
    if x_max > x_min && y_max > y_min && zok
        scaleop = 0
        if (xscale = sp[:xaxis][:scale]) ∈ _log_scales
            scaleop |= gr_x_log_scales[xscale]
        end
        if (yscale = sp[:yaxis][:scale]) ∈ _log_scales
            scaleop |= gr_y_log_scales[yscale]
        end
        if needs_3d && (zscale = sp[:zaxis][:scale]) ∈ _log_scales
            scaleop |= gr_z_log_scales[zscale]
        end
        sp[:xaxis][:flip] && (scaleop |= GR.OPTION_FLIP_X)
        sp[:yaxis][:flip] && (scaleop |= GR.OPTION_FLIP_Y)
        (needs_3d && sp[:zaxis][:flip]) && (scaleop |= GR.OPTION_FLIP_Z)
        # NOTE: setwindow sets the "data coordinate" limits of the current "viewport"
        GR.setwindow(x_min, x_max, y_min, y_max)
        # GR takes the z limits of a log z axis from the 3d window
        needs_3d && GR.setwindow3d(x_min, x_max, y_min, y_max, z_min, z_max)
        GR.setscale(scaleop)
    end
end

## Axes

function gr_log_scaled(sp, letter, v)
    scale = sp[get_attr_symbol(letter, :axis)][:scale]
    scale ∈ _log_scales || return v
    sf = RecipesPipeline.scale_func(scale)
    return map(t -> t > 0 ? sf(t) : NaN, v)
end

function gr_set_space3d(sp, log = false)
    x_min, x_max, y_min, y_max = gr_xy_axislims(sp)
    z_min, z_max = gr_z_axislims(sp)
    if log
        (x_min, x_max), (y_min, y_max), (z_min, z_max) = map(
            (lims, letter) -> gr_log_scaled(sp, letter, collect(lims)),
            ((x_min, x_max), (y_min, y_max), (z_min, z_max)),
            (:x, :y, :z),
        )
    end
    azimuth, elevation = sp[:camera]
    GR.setwindow3d(x_min, x_max, y_min, y_max, z_min, z_max)
    fov = (PlotsBase.isortho(sp) || PlotsBase.isautop(sp)) ? NaN : 30
    cam = (PlotsBase.isortho(sp) || PlotsBase.isautop(sp)) ? 0 : NaN
    GR.setspace3d(-90 + azimuth, 90 - elevation, fov, cam)
    gr_set_aspect3d(sp, -90 + azimuth, 90 - elevation, fov, ((x_min, x_max), (y_min, y_max), (z_min, z_max)))
    return gr_set_projectiontype(sp)
end

# `GR.setspace3d` fits the axes box to a cube, so an aspect ratio sizes the box by the axis spans, as
# PythonPlot and Plotly do, through the scale factors and the camera that `GR.setspace3d` derives from them
function gr_set_aspect3d(sp, ϕ, θ, fov, lims)
    (ratio = get_aspect_ratio(sp)) ∈ (:none, :auto) && return
    box = axis_spans(sp) .* (1, ratio ≡ :equal ? 1 : ratio, 1)
    s = map((b, (lo, hi)) -> 2b / maximum(box) / (hi - lo), box, lims)
    f = map(((lo, hi), sᵢ) -> (lo + hi) / 2 * sᵢ, lims, s)
    d = isnan(fov) ? √3 : abs(√3 / sind(fov / 2))
    GR.settransformationparameters(
        f[1] + d * sind(θ) * cosd(ϕ), f[2] + d * sind(θ) * sind(ϕ), f[3] + d * cosd(θ),
        -cosd(ϕ) * cosd(θ), -sind(ϕ) * cosd(θ), sind(θ),
        f...,
    )
    setscalefactors3d = Libc.Libdl.dlsym(GR.libGR_handle[], :gr_setscalefactors3d)  # not wrapped by GR.jl
    return ccall(setscalefactors3d, Nothing, (Float64, Float64, Float64), s[1], s[2], s[3])
end

function gr_draw_axes(sp, vp)
    GR.setlinewidth(get_scaling(sp, :lines))
    if gr_is3d(sp)
        # set space
        x_min, x_max, y_min, y_max = gr_xy_axislims(sp)
        z_min, z_max = gr_z_axislims(sp)

        gr_set_space3d(sp)

        # fill the plot area
        gr_set_fill(plot_color(sp[:background_color_inside]))
        xmax_side, ymax_side = PlotsBase.viewer_sides_3d(sp)
        x_far, x_near = xmax_side ? (x_min, x_max) : (x_max, x_min)
        y_far, y_near = ymax_side ? (y_max, y_min) : (y_min, y_max)
        area_x = [x_far, x_far, x_far, x_near, x_near, x_near, x_far]
        area_y = [y_near, y_near, y_far, y_far, y_far, y_near, y_near]
        area_z = [z_min, z_max, z_max, z_max, z_min, z_min, z_min]
        x_bg, y_bg = RecipesPipeline.unzip(GR.wc3towc.(area_x, area_y, area_z))
        GR.fillarea(x_bg, y_bg)

        foreach(letter -> gr_draw_axis_minorgrid_3d(sp, letter, vp), (:x, :y, :z))
        foreach(letter -> gr_draw_axis_grid_3d(sp, letter, vp), (:x, :y, :z))
        foreach(letter -> gr_draw_axis_3d(sp, letter, vp), (:x, :y, :z))
    elseif ispolar(sp)
        r = gr_set_viewport_polar(sp, vp)
        gr_fill_polararea(sp)
        # rmin, rmax = GR.adjustrange(ignorenan_minimum(r), ignorenan_maximum(r))
        rmin, rmax = gr_polar_rlims(sp)
        gr_polar_heatmap(sp) || gr_polaraxes(rmin, rmax, sp)
    elseif sp[:framestyle] ≢ :none
        foreach(letter -> gr_draw_axis_minorgrid(sp, letter, vp), (:x, :y))
        foreach(letter -> gr_draw_axis_grid(sp, letter, vp), (:x, :y))
        foreach(letter -> gr_draw_axis(sp, letter, vp), (:x, :y))
    end
    GR.settransparency(1.0)
    return nothing
end

function gr_draw_axis_minorgrid_3d(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info_3d(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    return gr_draw_minorgrid(sp, axis, ax.minorgrid_segments, gr_polyline3d)
end

function gr_draw_axis_grid_3d(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info_3d(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    return gr_draw_grid(sp, axis, ax.grid_segments, gr_polyline3d)
end

function gr_draw_axis_minorgrid(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    return gr_draw_minorgrid(sp, axis, ax.minorgrid_segments)
end

function gr_draw_axis_grid(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    return gr_draw_grid(sp, axis, ax.grid_segments)
end

function gr_draw_axis(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]

    # draw segments
    gr_draw_spine(sp, axis, ax.segments)
    gr_draw_border(sp, axis, ax.border_segments)
    gr_draw_ticks(sp, axis, ax.tick_segments)

    # labels
    gr_label_ticks(sp, letter, ax.ticks)
    gr_label_axis(sp, letter, vp)
    return nothing
end

function gr_draw_axis_3d(sp, letter, vp)
    ax = PlotsBase.axis_drawing_info_3d(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]

    # draw segments
    gr_draw_spine(sp, axis, ax.segments, gr_polyline3d)
    gr_draw_border(sp, axis, ax.border_segments, gr_polyline3d)
    gr_draw_ticks(sp, axis, ax.tick_segments, gr_polyline3d)

    # labels
    GR.setscale(0)
    gr_label_ticks_3d(sp, letter, ax.ticks)
    gr_label_axis_3d(sp, letter)
    gr_set_window(sp, vp)
    return nothing
end

gr_draw_grid(sp, axis, segments, func = gr_polyline) =
if axis[:grid]
    c = PlotsBase.grid_color(sp, axis[:foreground_color_grid], axis[:gridalpha])
    gr_set_line(axis[:gridlinewidth], axis[:gridstyle], c, sp)
    gr_set_transparency(c)
    func(coords(segments)...)
end

gr_draw_minorgrid(sp, axis, segments, func = gr_polyline) =
if axis[:minorgrid]
    c = PlotsBase.grid_color(sp, axis[:foreground_color_minor_grid], axis[:minorgridalpha])
    gr_set_line(axis[:minorgridlinewidth], axis[:minorgridstyle], c, sp)
    gr_set_transparency(c)
    func(coords(segments)...)
end

gr_axis_line_width(axis, k) = (w = axis[k]) ≡ :auto ? 1 : w

gr_draw_spine(sp, axis, segments, func = gr_polyline) =
if axis[:showaxis]
    gr_set_line(gr_axis_line_width(axis, :border_width), :solid, axis[:foreground_color_border], sp)
    gr_set_transparency(1.0)
    GR.setclip(0)
    func(coords(segments)...)
    GR.setclip(1)
end

gr_draw_border(sp, axis, segments, func = gr_polyline) =
if sp[:framestyle] in (:box, :semi)
    intensity = sp[:framestyle] ≡ :semi ? 0.5 : 1
    GR.setclip(0)
    gr_set_line(intensity * gr_axis_line_width(axis, :border_width), :solid, axis[:foreground_color_border], sp)
    gr_set_transparency(axis[:foreground_color_border], intensity)
    func(coords(segments)...)
    GR.setclip(1)
end

gr_draw_ticks(sp, axis, segments, func = gr_polyline) =
if axis[:showaxis]
    w = gr_axis_line_width(axis, :tick_line_width)
    if sp[:framestyle] in (:zerolines, :grid)
        α = axis[:tick_direction] ≡ :out ? axis[:gridalpha] : 0
        c = PlotsBase.grid_color(sp, axis[:foreground_color_grid], α)
        gr_set_line(w, :solid, c, sp)
        gr_set_transparency(c)
    else
        gr_set_line(w, :solid, axis[:foreground_color_axis], sp)
    end
    GR.setclip(0)
    func(coords(segments)...)
    GR.setclip(1)
end

function gr_label_ticks(sp, letter, ticks)
    letters = axes_letters(sp, letter)
    ax, oax = map(l -> sp[get_attr_symbol(l, :axis)], letters)
    ax[:showaxis] || return
    _, (oamin, oamax) = map(l -> axis_limits(sp, l), letters)

    gr_set_tickfont(sp, letter)
    out_factor = ifelse(ax[:tick_direction] ≡ :out, 1.5, 1) * px / gr_unit(sp)

    isy = letter ≡ :y
    x_offset = isy ? -9out_factor : 0
    y_offset = isy ? 0 : -4.8out_factor

    rot = ax[:rotation] % 360
    ov = sp[:framestyle] ≡ :origin ? clamp(0, oamin, oamax) : xor(oax[:flip], ax[:mirror]) ? oamax : oamin
    sgn = ax[:mirror] ? -1 : 1
    sgn2 = iseven(Int(floor(rot / 90))) ? -1 : 1
    sgn3 = if isy
        -360 < rot < -180 || 0 < rot < 180 ? 1 : -1
    else
        rot < -270 || -90 < rot < 90 || rot > 270 ? 1 : -1
    end
    w, h = get_size(sp.plt)
    right = min(1, w / h)  # the right edge of the figure
    for (cv, dv) in zip(ticks...)
        x, y = GR.wctondc(reverse_if((cv, ov), isy)...)
        sz_rot, sz = gr_text_size(dv, rot), gr_text_size(dv)
        x_off, y_off = x_offset, y_offset
        if isy
            x_off += -first(sz_rot) / 2
            if rot % 90 != 0
                y_off += 0.5(sgn2 * last(sz_rot) + sgn3 * last(sz) * cosd(rot))
            end
        else
            if rot % 90 != 0
                x_off += 0.5(sgn2 * first(sz_rot) + sgn3 * last(sz) * sind(rot))
            end
            y_off += -last(sz_rot) / 2
        end
        xt = x + sgn * x_off
        # a long label next to the edge of the figure is pushed inwards rather than cut off
        if !isy && rot == 0
            half = first(sz) / 2
            pushed = clamp(xt, half, right - half)
            # unless it would run into another label there
            hits((c, d)) = c != cv && abs(first(GR.wctondc(c, ov)) - pushed) < half + first(gr_text_size(d)) / 2
            pushed == xt || any(hits, zip(ticks...)) || (xt = pushed)
        end
        gr_text(xt, y + sgn * y_off, dv)
    end
    return
end

gr_label_ticks(sp, letter, ticks::Nothing) = nothing  # COV_EXCL_LINE

function gr_label_ticks_3d(sp, letter, ticks)
    letters = axes_letters(sp, letter)
    _, (namin, namax), (famin, famax) = map(l -> axis_limits(sp, l), letters)
    ax = sp[get_attr_symbol(letter, :axis)]
    ax[:showaxis] || return

    isy, isz = letter .≡ (:y, :z)
    n0, n1 = isy ? (namax, namin) : (namin, namax)
    swap_n, swap_f = PlotsBase.axis_swap_3d(sp, letter)

    gr_set_tickfont(sp, letter)
    nt = sp[:framestyle] ≡ :origin ? 0 : xor(ax[:mirror], swap_n) ? n1 : n0
    ft = sp[:framestyle] ≡ :origin ? 0 : xor(ax[:mirror], swap_f) ? famax : famin

    rot = mod(ax[:rotation], 360)
    sgn = xor(ax[:mirror], swap_n && !isz) ? -1 : 1

    cvs, dvs = ticks

    GR.setwindow(-1, 1, -1, 1)
    axisθ = isz ? 270 : mod(gr_get_3d_axis_angle(cvs, nt, ft, letter), 360)  # issue: doesn't work with 1 tick
    axisϕ = mod(axisθ - 90, 360)

    out_factor = ifelse(ax[:tick_direction] ≡ :out, 1.5, 1)
    axis_offset = 0.012out_factor
    y_offset, x_offset = axis_offset .* sincosd(axisϕ)

    sgn2a = sgn2b = sgn3 = 0
    if axisθ != 0 || rot % 90 != 0
        sgn2a =
            (axisθ != 90) && (axisθ == 0 && (rot < 90 || 180 ≤ rot < 270)) ||
            (axisθ == 270) ||
            (axisθ < 90 && (axisθ < rot < 90 || axisθ + 180 < rot < 270)) ||
            (axisθ > 270 && (rot < 90 || axisθ - 180 < rot < 270 || rot > axisθ)) ? -1 : 1
    end

    if (axisθ - 90) % 180 != 0 || (rot - 90) % 180 != 0
        sgn2b =
            axisθ == 0 ||
            (axisθ == 90 && (90 ≤ rot < 180 || 270 ≤ rot < 360)) ||
            (axisθ == 270 && (rot < 90 || 180 ≤ rot < 270)) ||
            (axisθ < 90 && (axisθ < rot < 180 || axisθ + 180 < rot)) ||
            (axisθ > 270 && (rot < axisθ - 180 || 180 ≤ rot < axisθ)) ? -1 : 1
    end

    if !(axisθ == 0 && rot % 180 == 0) && (rot - 90) % 180 != 0
        sgn3 =
            (axisθ == 0 && 90 < rot < 270) ||
            (axisθ == 90 && rot < 180) ||
            (axisθ == 270 && rot > 180) ||
            (axisθ < 90 && (rot < axisθ || 90 ≤ rot < 180 || axisθ + 180 < rot < 270)) ||
            (axisθ > 270 && (90 ≤ rot < axisθ - 180 || 180 ≤ rot < 270 || rot > axisθ)) ?
            -1 : 1
    end

    for (cv, dv) in zip((ax[:flip] ? reverse(cvs) : cvs, dvs)...)
        xi, yi = gr_w3tondc(sp, sort_3d_axes(cv, nt, ft, letter)...)
        sz_rot, sz = gr_text_size(dv, rot), gr_text_size(dv)
        x_off = x_offset + 0.5(sgn2a * first(sz_rot) + sgn3 * last(sz) * sind(rot))
        y_off = y_offset + 0.5(sgn2b * last(sz_rot) + sgn3 * last(sz) * cosd(rot))
        gr_text(xi + sgn * x_off, yi + sgn * y_off, dv)
    end
    return
end

function gr_label_axis(sp, letter, vp)
    ax = sp[get_attr_symbol(letter, :axis)]
    return if PlotsBase.get_guide(ax) |> !isempty
        mirror = ax[:mirror]
        distance = gr_guide_distance(sp, ax)
        GR.savestate()
        rotation = float(ax[:guide_font_rotation])  # github.com/JuliaPlots/Plots.jl/issues/3089
        k = px / gr_unit(sp)
        if letter ≡ :x
            # default rotation = 0. should yield GR.setcharup(0, 1) i.e. 90°
            xpos = xposition(vp, position(ax[:guide_font_halign]))
            halign = alignment(ax[:guide_font_halign])
            top = mirrored(ax, :top)
            ypos, valign = if distance ≢ :auto
                d = distance / gr_unit(sp)
                top ? (vp.ymax + d, :bottom) : (vp.ymin - d, :top)
            elseif top
                vp.ymax + 9k + (mirror ? gr_axis_height(sp, ax) : 9k), :top
            else
                vp.ymin - 9k - (mirror ? 9k : gr_axis_height(sp, ax)), :bottom
            end
        else
            rotation += 90  # default rotation = 0. should yield GR.setcharup(-1, 0) i.e. 180°
            ypos = yposition(vp, position(ax[:guide_font_valign]))
            halign = alignment(ax[:guide_font_valign])
            right = mirrored(ax, :right)
            xpos, valign = if distance ≢ :auto
                d = distance / gr_unit(sp)
                right ? (vp.xmax + d, :top) : (vp.xmin - d, :bottom)
            elseif right
                vp.xmax + 18k + mirror * gr_axis_width(sp, ax), :bottom
            else
                vp.xmin - 18k - !mirror * gr_axis_width(sp, ax), :top
            end
        end
        gr_set_font(guidefont(ax), sp; rotation, halign, valign)
        gr_text(xpos, ypos, PlotsBase.get_guide(ax))
        GR.restorestate()
    end
end

function gr_label_axis_3d(sp, letter)
    ax = sp[get_attr_symbol(letter, :axis)]
    return if PlotsBase.get_guide(ax) |> !isempty
        letters = axes_letters(sp, letter)
        (amin, amax), (namin, namax), (famin, famax) = map(l -> axis_limits(sp, l), letters)
        n0, n1 = letter ≡ :y ? (namax, namin) : (namin, namax)
        swap_n, swap_f = PlotsBase.axis_swap_3d(sp, letter)
        side_flipped = xor(ax[:mirror], swap_n && letter ≢ :z)

        GR.savestate()
        rotation = float(ax[:guide_font_rotation])
        ag = 0.5(amin + amax)
        ng = xor(ax[:mirror], swap_n) ? n1 : n0
        fg = xor(ax[:mirror], swap_f) ? famax : famin
        x, y = gr_w3tondc(sort_3d_axes(ag, ng, fg, letter)...)
        angle = letter ≡ :z ? 90 : 0
        if letter in (:x, :y)
            h = gr_axis_height(sp, ax)
            x_offset = letter ≡ :x ? -h : h
            y_offset = -h
            (x0, y0), (x1, y1) = map(a -> gr_w3tondc(sort_3d_axes(a, ng, fg, letter)...), (amin, amax))
            θ = atand(y1 - y0, x1 - x0)
            # the guide runs along its axis as projected, upright, but for an axis seen nearly end on
            upright = mod(θ + 90, 180) - 90
            if abs(upright) < 60
                angle = upright
            end
            if swap_n
                y_offset, x_offset = 2.2h .* sincosd(θ - 90)
            end
        else
            x_offset = -0.03 - gr_axis_width(sp, ax)
            y_offset = 0
        end
        gr_set_font(
            guidefont(ax),
            sp,
            halign = (:left, :hcenter, :right)[Int(sign(rotation)) + 2],
            valign = side_flipped ? :bottom : :top,
            rotation = rotation + angle,
        )
        sgn = side_flipped ? -1 : 1
        gr_text(x + sgn * x_offset, y + sgn * y_offset, PlotsBase.get_guide(ax))
        GR.restorestate()
    end
end

gr_add_title(sp, vp_plt, vp_sp, leg) =
if (title = sp[:title]) |> !isempty
    GR.savestate()
    title_gap_ndc = sp[:title_gap] / gr_unit(sp)
    # an outer top legend sits between the plot area and the title, also one its twins share
    (s = last(PlotsBase.legend_group(sp))) ≢ sp && (leg = gr_get_legend_geometry(vp_plt, s))
    if sp[:legend_position] ≡ :outertop && leg.entries > 0
        title_gap_ndc += leg.yoffset + leg.bottom + leg.top
    end
    # and so does a top colorbar, with its title
    if hascolorbar(sp) && gr_cbar_side(sp) ≡ :top
        cbar_title = gr_colorbar_title(sp)
        gr_set_font(cbar_title.font, sp)
        title_gap_ndc += gr_cbar_title_dist(sp, vp_plt, cbar_title) + last(gr_text_size(cbar_title.str))
    end
    # anchor above a top x-axis (own mirror, or a twin overlaid on this subplot) to avoid overlapping its ticks,
    # and where the plot area leaves no room above it, as for the subplot of `plot_title`
    top_axis =
        mirrored(sp[:xaxis], :top) ||
        any(isp -> parent(isp) === sp && mirrored(isp[:xaxis], :top), sp.plt.inset_subplots)
    title_y, title_valign = if top_axis || vp_plt.ymax + title_gap_ndc ≥ vp_sp.ymax
        vp_sp.ymax, :top
    else
        vp_plt.ymax + title_gap_ndc, :bottom
    end
    xpos, ypos, halign, valign = if (loc = sp[:titlelocation]) ≡ :left
        vp_plt.xmin, title_y, :left, title_valign
    elseif loc ≡ :center
        xcenter(vp_plt), title_y, :center, title_valign
    elseif loc ≡ :right
        vp_plt.xmax, title_y, :right, title_valign
    else
        xposition(vp_plt, loc[1]),
            yposition(vp_plt, loc[2]),
            sp[:title_font_halign],
            sp[:title_font_valign]
    end
    gr_set_font(titlefont(sp), sp; halign, valign)
    gr_text(xpos, ypos, title)
    GR.restorestate()
end

## Series

function gr_add_series(sp, series)
    # update the current stored gradient
    gr_set_gradient(series)

    GR.savestate()

    x, y, z = map(letter -> handle_surface(series[letter]), (:x, :y, :z))
    xscale, yscale = sp[:xaxis][:scale], sp[:yaxis][:scale]
    frng = series[:fillrange]
    fillx = nothing

    # recompute data
    if ispolar(sp) && z ≡ nothing
        extrema_r = gr_polar_rlims(sp)
        x = gr_polar_theta(sp, x)
        scale = sp[:yaxis][:scale]
        if frng ≢ nothing
            fills = is_2tuple(frng) ? frng : (y, frng)
            (fx1, fy1), (fx2, fy2) = map(f -> gr_convert_to_polar(x, f, extrema_r, first(extrema_r); scale), fills)
            frng, fillx = (fy1, fy2), (fx1, fx2)
        end
        x, y = gr_convert_to_polar(x, y, extrema_r; scale)
    end
    # cut off at the outer circle
    ispolar(sp) && z ≡ nothing && gr_set_clip_region(GR.REGION_ELLIPSE)

    # add custom frame shapes to markershape?
    series_annotations_shapes!(series)
    # -------------------------------------------------------

    gr_is3d(sp) && gr_set_projectiontype(sp)

    # draw the series
    clims = gr_clims(sp, series)
    if (st = series[:seriestype]) in (:path, :scatter, :straightline)
        if st ≡ :straightline
            x, y = PlotsBase.straightline_data(series)
        end
        gr_draw_segments(series, x, y, nothing, frng, clims, fillx)
        if series[:markershape] ≢ :none
            gr_draw_markers(series, x, y, nothing, clims)
        end
    elseif st ≡ :shape
        gr_draw_shapes(series, clims)
    elseif st in (:path3d, :scatter3d)
        gr_draw_segments(series, x, y, z, nothing, clims)
        if st ≡ :scatter3d || series[:markershape] ≢ :none
            gr_draw_markers(series, x, y, z, clims)
        end
    elseif st ≡ :contour
        gr_draw_contour(series, x, y, z, clims)
    elseif st in (:surface, :wireframe, :mesh3d)
        GR.setwindow(-1, 1, -1, 1)
        if (log3d = any(l -> sp[get_attr_symbol(l, :axis)][:scale] ∈ _log_scales, (:x, :y, :z)))
            # GR draws meshes without the log of the axes, so draw in log coordinates, keeping the flips
            scaleop = Int(GR.inqscale())
            GR.setscale(scaleop & (GR.OPTION_FLIP_X | GR.OPTION_FLIP_Y | GR.OPTION_FLIP_Z))
            x, y, z = map((l, v) -> gr_log_scaled(sp, l, v), (:x, :y, :z), (x, y, z))
            gr_set_space3d(sp, true)
        end
        gr_draw_surface(series, x, y, z, clims)
        if log3d
            gr_set_space3d(sp)
            GR.setscale(scaleop)
        end
    elseif st ≡ :volume
        sp[:legend_position] = :none
        GR.gr3.clear()
        GR.gr3.volume(convert(Array{Float64, 3}, y.v), 0)
    elseif st ≡ :heatmap
        alpha = PlotsBase.heatmap_alpha(series, z; transposed = true)
        if series[:interpolate] && !ispolar(series) && x isa AVec
            alpha isa AbstractMatrix && (alpha = last(gr_interpolated_heatmap(x, xscale, y, yscale, alpha)))
            x, y, z = gr_interpolated_heatmap(x, xscale, y, yscale, z)
        else
            # `z` is already transposed, so we need to reverse before passing its size.
            x, y =
                PlotsBase.heatmap_edges(x, xscale, y, yscale, reverse(size(z)), ispolar(series))
        end
        gr_draw_heatmap(series, x, y, z, clims, alpha)
    elseif st ≡ :image
        gr_draw_image(series, x, y, z, clims)
    end

    ispolar(sp) && z ≡ nothing && gr_set_clip_region(GR.REGION_RECTANGLE)

    # this is all we need to add the series_annotations text
    for (i, (xi, yi, str, fnt)) in enumerate(EachAnn(series[:series_annotations], x, y))
        gr_set_font(fnt, sp)
        xy = if RecipesPipeline.is3d(sp) && z isa AVec
            # a 3d point is projected onto the window of the canvas, as for the markers
            GR.savestate()
            GR.setwindow(-1, 1, -1, 1)
            GR.setscale(0)
            p = gr_w3tondc(gr_point3d(sp, xi, yi, _cycle(z, i))...)
            GR.restorestate()
            p
        else
            GR.wctondc(xi, yi)
        end
        gr_text(xy..., str)
    end

    if sp[:legend_position] ≡ :inline && should_add_to_legend(series)
        gr_set_textcolor(plot_color(sp[:legend_font_color]))
        offset, halign, valign = if sp[:yaxis][:mirror]
            _, i = sp[:xaxis][:flip] ? findmax(x) : findmin(x)
            -0.01, :right, :center
        else
            _, i = sp[:xaxis][:flip] ? findmin(x) : findmax(x)
            +0.01, :left, :center
        end
        gr_set_font(legendfont(sp), sp; halign, valign)
        x_l, y_l = GR.wctondc(x[i], y[i])
        gr_text(x_l + offset, y_l, series[:label])
    end
    GR.restorestate()
    return nothing
end

# GR ends a polyline with round caps, which add up their alpha where the short segments of a path of varying
# attributes meet, so such a segment is drawn as a quad of the line width, ending flat
function gr_draw_butt_segment(series, x, y, lw)
    (x1, y1), (x2, y2) = GR.wctondc(x[1], y[1]), GR.wctondc(x[2], y[2])
    len = hypot(x2 - x1, y2 - y1)
    len > 0 || return
    h = get_scaling(series, :lines) * lw / maximum(get_size(series)) / 2
    dx, dy = h * (y1 - y2) / len, h * (x2 - x1) / len
    corners = [GR.ndctowc(x1 + dx, y1 + dy), GR.ndctowc(x2 + dx, y2 + dy), GR.ndctowc(x2 - dx, y2 - dy), GR.ndctowc(x1 - dx, y1 - dy)]
    GR.setfillintstyle(GR.INTSTYLE_SOLID)
    GR.fillarea(first.(corners), last.(corners))
    return
end

function gr_draw_segments(series, x, y, z, fillrange, clims, fillx = nothing)
    (x ≡ nothing || length(x) ≤ 1) && return
    if fillrange ≢ nothing  # prepare fill-in
        GR.setfillintstyle(GR.INTSTYLE_SOLID)
        fr_from, fr_to = is_2tuple(fillrange) ? fillrange : (y, fillrange)
    end

    # draw the line(s)
    st = series[:seriestype]
    segments = series_segments(series, st; check = true)
    # a scatter has no line and no fill, so only the warnings of the check above are needed
    if st in (:scatter, :scatter3d)
        return
    end
    cbar_scale, filled = gr_colorbar_scale(series), fillrange ≢ nothing
    for segment in DataSeries.join_segments(series, segments, clims, cbar_scale; filled)
        i, rng = segment.attr_index, segment.range
        isempty(rng) && continue
        is3d = st ≡ :path3d && z ≢ nothing
        is2d = st ≡ :path || st ≡ :straightline
        if is2d && fillrange ≢ nothing
            (fc = get_fillcolor(series, clims, i, gr_colorbar_scale(series))) |> gr_set_fillcolor
            gr_set_fillstyle(get_fillstyle(series, i))
            gr_set_transparency(fc, get_fillalpha(series, i))
            # one polygon for each run where the fill is finite, else the gaps get joined across
            xlo, xhi = fillx ≡ nothing ? (_cycle(x, rng), _cycle(x, rng)) : (_cycle(fillx[1], rng), _cycle(fillx[2], rng))
            # an infinite fill goes to the edge of the plot area, where GR leaves out an infinite top
            sp = series[:subplot]
            edge = ispolar(sp) ? identity : PlotsBase.fill_edge(sp, :y, gr_y_axislims(sp))
            lo, hi = edge.(_cycle(fr_from, rng)), edge.(_cycle(fr_to, rng))
            for r in DataSeries.iter_segments(xlo, xhi, lo, hi)
                length(r) > 1 || continue  # a lone point has no area
                GR.fillarea(vcat(xlo[r], reverse(xhi[r])), vcat(lo[r], reverse(hi[r])))
            end
        end
        (lc = get_linecolor(series, clims, i, gr_colorbar_scale(series))) |> gr_set_fillcolor
        lw = get_linewidth(series, i)
        gr_set_line(lw, get_linestyle(series, i), lc, series)
        gr_set_transparency(lc, get_linealpha(series, i))
        lw > 0 || continue
        arrow = series[:arrow] isa Arrow ? series[:arrow] : Arrow(:none, :simple, 1.0, 1.0)
        arrowstyle, arrowsize = arrow.style, (arrow.headlength + arrow.headwidth) / 2
        # a path split for its attributes draws its arrows at its ends only
        goes_on(k) = checkbounds(Bool, x, k) && ok(x[k], y[k], is3d ? z[k] : 0)
        head = arrow.side in (:head, :both) && !goes_on(last(rng) + 1)
        tail = arrow.side in (:tail, :both) && !goes_on(first(rng) - 1)
        arrowside = head && tail ? :both : head ? :head : tail ? :tail : :none
        if is3d
            GR.polyline3d(x[rng], y[rng], z[rng])
            # `GR.drawarrow` is 2d, so it takes the path as projected onto the canvas, where
            # the window is `-1..1` as for the labels of the axes
            if arrowside ≢ :none
                w = map((p...) -> GR.wc3towc(gr_point3d(series[:subplot], p...)...), x[rng], y[rng], z[rng])
                window, scale = GR.inqwindow(), Int(GR.inqscale())
                GR.setwindow(-1, 1, -1, 1)
                GR.setscale(0)
                gr_polyline(first.(w), getindex.(w, 2), (_, _) -> nothing; arrowside, arrowstyle, arrowsize)
                GR.setwindow(window...)
                GR.setscale(scale)
            end
        elseif is2d && DataSeries.has_attribute_segments(series) && arrowside ≡ :none &&
                get_linestyle(series, i) ≡ :solid && something(get_linealpha(series, i), alpha(lc)) < 1
            gr_draw_butt_segment(series, x[rng], y[rng], lw)
        elseif is2d
            gr_polyline(x[rng], y[rng]; arrowside, arrowstyle, arrowsize)
        end
    end
    return
end

function gr_draw_markers(
        series::Series,
        x,
        y,
        z,
        clims,
        msize = series[:markersize],
        strokewidth = series[:markerstrokewidth],
    )
    isempty(x) && return
    GR.setfillintstyle(GR.INTSTYLE_SOLID)
    (shapes = series[:markershape]) ≡ :none && return
    for segment in series_segments(series, :scatter)
        rng = intersect(eachindex(IndexLinear(), x), segment.range)
        isempty(rng) && continue
        i = segment.attr_index
        ms = get_scaling(series, :markers) * _cycle(msize, i)
        msw = get_scaling(series, :lines) * _cycle(strokewidth, i)
        iszero(ms) && continue
        shape = _cycle(shapes, i)
        if !(shape isa Shape)
            shape = gr_get_markershape.(shape)
        end
        gr_draw_marker(series, x, y, z, rng, clims, i, ms, msw, shape)
    end
    return
end

# GR draws a polygon reaching far out of the plot area wrongly, so it is cut down to the limits widened by their
# span, where the edges added are out of sight. On a log axis it is cut in log space, where a value the axis can't
# show lies below the limits, as GR drops such a point and the polygon loses its corner
function gr_clip_limits(sp)
    # a polar shape is already turned into cartesian coordinates on the unit disk
    scales = ispolar(sp) ? (:identity, :identity) : (sp[:xaxis][:scale], sp[:yaxis][:scale])
    lims = map((:x, :y), scales) do l, s
        a = ispolar(sp) ? (-1.0, 1.0) : RecipesPipeline.scale_func(s).(axis_limits(sp, l))
        a .+ (-1, 1) .* (a[2] - a[1])
    end
    return scales, lims
end

# the limits are passed in, as `axis_limits` is slow to call for every shape
function gr_clip_polygon(x, y, sp, (scales, ((xlo, xhi), (ylo, yhi))) = gr_clip_limits(sp))
    scaled(v, s, lo) = s ∉ _log_scales ? v : v > 0 ? RecipesPipeline.scale_func(s)(v) : lo - 1
    xs, ys = scaled.(x, scales[1], xlo), scaled.(y, scales[2], ylo)
    all(xlo ≤ xi ≤ xhi for xi in xs) && all(ylo ≤ yi ≤ yhi for yi in ys) && return x, y
    pts = collect(zip(float.(xs), float.(ys)))
    for (k, lim, keep) in ((1, xlo, ≥), (1, xhi, ≤), (2, ylo, ≥), (2, yhi, ≤))
        clipped = empty(pts)
        for (i, p) in enumerate(pts)
            q = pts[mod1(i - 1, length(pts))]
            if keep(p[k], lim) ≠ keep(q[k], lim)
                t = (lim - q[k]) / (p[k] - q[k])
                push!(clipped, q .+ t .* (p .- q))
            end
            keep(p[k], lim) && push!(clipped, p)
        end
        isempty(clipped) && return eltype(x)[], eltype(y)[]
        pts = clipped
    end
    push!(pts, first(pts))
    return RecipesPipeline.inverse_scale_func(scales[1]).(first.(pts)),
        RecipesPipeline.inverse_scale_func(scales[2]).(last.(pts))
end

function gr_draw_shapes(series, clims)
    x, y = PlotsBase.shape_data(series)
    if ispolar(series)
        lims = gr_polar_rlims(series[:subplot])
        scale = series[:subplot][:yaxis][:scale]
        x, y = gr_convert_to_polar(gr_polar_theta(series[:subplot], x), y, lims, first(lims); scale)
    end
    limits = gr_clip_limits(series[:subplot])
    for segment in series_segments(series, :shape)
        i, rng = segment.attr_index, segment.range
        if length(rng) > 1
            # connect to the beginning
            rng = vcat(rng, rng[1])

            # get the segments
            xseg, yseg = gr_clip_polygon(x[rng], y[rng], series[:subplot], limits)
            length(xseg) > 2 || continue

            # draw the interior
            fc = get_fillcolor(series, clims, i, gr_colorbar_scale(series))
            gr_set_fill(fc)
            fs = get_fillstyle(series, i)
            gr_set_fillstyle(fs)
            gr_set_transparency(fc, get_fillalpha(series, i))
            GR.fillarea(xseg, yseg)

            # draw the shapes
            lc, lw = get_linecolor(series, clims, i, gr_colorbar_scale(series)), get_linewidth(series, i)
            gr_set_line(lw, get_linestyle(series, i), lc, series)
            gr_set_transparency(lc, get_linealpha(series, i))
            lw > 0 && GR.polyline(xseg, yseg)
        end
    end
    return
end

# scattered points are interpolated onto a grid, points already on a grid are only sorted onto it
function gr_gridit(x, y, z, nx = 200, ny = 200)
    xs, ys = sort(unique(x)), sort(unique(y))
    length(xs) * length(ys) == length(z) && allunique(zip(x, y)) || return GR.gridit(x, y, z, nx, ny)
    zs = Matrix{Float64}(undef, length(xs), length(ys))
    for (xi, yi, zi) in zip(x, y, z)
        zs[searchsortedfirst(xs, xi), searchsortedfirst(ys, yi)] = zi
    end
    return xs, ys, vec(zs)
end

# resample (θ, r) data onto a cartesian grid over the unit disk
function gr_polar_contour_grid(θ, r, z, (rmin, rmax), n = 300)
    first(θ) > last(θ) && ((θ, z) = (reverse(θ), reverse(z; dims = 1)))
    xs = range(-1, 1, n)
    zs = fill(NaN, n, n)
    for j in 1:n, i in 1:n
        h = hypot(xs[i], xs[j])
        ρ = rmin + h * (rmax - rmin)
        t = mod(atan(xs[j], xs[i]) - first(θ), 2π) + first(θ)
        (h ≤ 1 && r[1] ≤ ρ ≤ r[end] && t ≤ θ[end]) || continue
        a = clamp(searchsortedlast(θ, t), 1, length(θ) - 1)
        b = clamp(searchsortedlast(r, ρ), 1, length(r) - 1)
        u, v = (t - θ[a]) / (θ[a + 1] - θ[a]), (ρ - r[b]) / (r[b + 1] - r[b])
        zs[i, j] =
            (1 - u) * (1 - v) * z[a, b] + u * (1 - v) * z[a + 1, b] +
            (1 - u) * v * z[a, b + 1] + u * v * z[a + 1, b + 1]
    end
    return xs, xs, zs
end

function gr_draw_contour(series, x, y, z, clims)
    GR.setprojectiontype(0)
    GR.setspace(clims[1], clims[2], 0, 90)
    gr_set_line(get_linewidth(series), get_linestyle(series), get_linecolor(series), series)
    filled = series[:fillrange] ≢ nothing
    gr_set_transparency(filled ? get_fillalpha(series) : get_linealpha(series))
    if ispolar(series) && size(z) == (length(x), length(y))
        sp = series[:subplot]
        r, lims = gr_polar_scale(sp[:yaxis][:scale]), gr_polar_rlims(sp)
        x, y, z = gr_polar_contour_grid(gr_polar_theta(sp, x), r.(max.(y, minimum(lims))), z, r.(lims))
    end
    # GR contours a rectangular grid only, so the lines of another one come from Contour
    if ndims(x) == ndims(y) == 2 && length(unique(x)) * length(unique(y)) ≠ length(z)
        filled && @maxlog_warn "GR fills contours on a rectangular grid only, so it draws their lines."
        grad = _as_gradient(series[:linecolor])
        for cl in Contour.levels(Contour.contours(x, y, z, gr_contour_levels(series, clims)))
            gr_set_line(get_linewidth(series), get_linestyle(series), grad[(Contour.level(cl) - clims[1]) / (clims[2] - clims[1])], series)
            gr_set_transparency(get_linealpha(series))
            foreach(l -> gr_polyline(Contour.coordinates(l)...), Contour.lines(cl))
        end
        return nothing
    end
    length(x) == length(y) == length(z) && ((x, y, z) = gr_gridit(x, y, z))
    if filled
        # GR takes the lower edges of the bands, the highest of which reaches the maximum of `z`
        h = gr_band_edges(series, clims)[begin:(end - 1)]
        # GR leaves what is below the lowest level blank, so values below it take its color
        h[1] = min(h[1], ignorenan_minimum(z))
        GR.contourf(x, y, h, z, Int(DataSeries.contour_value_labels(series, "GR")))
    else
        h = gr_contour_levels(series, clims)
        black = plot_color(:black)
        coff = plot_color(series[:linecolor]) in (black, [black]) ? 0 : 1_000
        GR.contour(x, y, h, z, coff + Int(DataSeries.contour_value_labels(series, "GR")))
    end
    return nothing
end

function gr_draw_surface(series, x, y, z, clims)
    e_kwargs = series[:extra_kwargs]
    st = series[:seriestype]
    # GR colors by `z` only, so a `fill_z` of its own is drawn cell by cell
    if st ≡ :surface && (w = series[:fill_z]) ≢ nothing && ndims(z) == 2 &&
            PlotsBase.Colorbars.colors_surface_by_fill_z(series[:subplot].plt.backend, size(z), size(handle_surface(w)))
        return gr_draw_surface_cells(series, x, y, z, clims)
    end
    st ≡ :surface && gr_set_surface_gradient(series, clims)
    if st in (:surface, :wireframe) && ndims(x) == ndims(y) == ndims(z) == 2
        # GR takes a grid as one vector of x and one of y, so other grids are drawn cell by cell
        if all(==(x[1, :]), eachrow(x)) && all(==(y[:, 1]), eachcol(y))
            x, y, z = x[1, :], y[:, 1], permutedims(z)
        elseif all(==(x[:, 1]), eachcol(x)) && all(==(y[1, :]), eachrow(y))
            x, y = x[:, 1], y[1, :]
        else
            return gr_draw_surface_cells(series, x, y, z, clims)
        end
    end
    if st ≡ :surface
        fillalpha = get_fillalpha(series)
        fillcolor = get_fillcolor(series)
        translucent = (!isnothing(fillalpha) && fillalpha < 1) || alpha(single_color(fillcolor, 0.0)) < 1
        gr_needs_cells(series[:subplot], x, y, z; ascending = translucent) &&
            return gr_draw_surface_cells(series, x, y, z, clims)
        # NOTE: setting nx = 0 or ny = 0 disables GR.gridit interpolation
        nx, ny = get(e_kwargs, :nx, 200), get(e_kwargs, :ny, 200)
        if length(x) == length(y) == length(z) && nx > 0 && ny > 0
            x, y, z = gr_gridit(x, y, z, nx, ny)
        end
        d_opt = get(e_kwargs, :display_option, GR.OPTION_COLORED_MESH)
        if translucent
            gr_set_transparency(fillcolor, fillalpha)
            GR.surface(x, y, z, d_opt)
        elseif series[:lighting]
            GR.gr3.surface(x, y, z, d_opt)
        else
            gr3_unlit_surface(x, y, z, d_opt)
        end
    elseif st ≡ :wireframe
        gr_needs_cells(series[:subplot], x, y, z) && return gr_draw_surface_cells(series, x, y, z, clims)
        GR.setfillcolorind(0)
        gr_set_line(get_linewidth(series), get_linestyle(series), get_linecolor(series), series)
        GR.surface(x, y, z, get(e_kwargs, :display_option, GR.OPTION_FILLED_MESH))
    elseif st ≡ :mesh3d
        # without them, the points are joined as plotly does, by the triangles of their projection on the xy plane
        connections = @something series[:connections] Tuple.(eachrow(last(GR.delaunay(x, y))))
        if connections isa AbstractVector{<:AbstractVector{<:Integer}}
            # Combination of any polygon types
            cns = map(cns -> [length(cns), cns...], connections)
        elseif connections isa AbstractVector{<:NTuple{N, Integer}} where {N}
            # Only N-gons - connections have to be 1-based (indexing)
            N = length(connections[1])
            cns = map(cns -> [N, cns...], connections)
        elseif connections isa NTuple{3, <:AbstractVector{<:Integer}}
            # Only triangles - connections have to be 0-based (indexing)
            ci, cj, ck = connections
            if !(length(ci) == length(cj) == length(ck))
                "Argument connections must consist of equally sized arrays." |>
                    ArgumentError |>
                    throw
            end
            cns = map(i -> ([3, ci[i] + 1, cj[i] + 1, ck[i] + 1]), eachindex(ci))
        else
            "Unsupported `:connections` type $(typeof(connections)) for seriestype=$st" |>
                ArgumentError |>
                throw
        end
        fillalpha = get_fillalpha(series)
        flat = PlotsBase.mesh3d_flat_series(series, [@view(c[2:end]) for c in cns])
        facecolor = map(i -> set_RGBA_alpha(fillalpha, _cycle(get_fillcolor(flat, clims, i, gr_colorbar_scale(series)), 1)), eachindex(cns))
        GR.setborderwidth(get_category_scaling(series, :lines) * get_linewidth(series))
        gr_set_bordercolor(get_linecolor(series))
        gr_polygonmesh3d(series[:subplot], x, y, z, vcat(cns...), facecolor)
    else
        throw(ArgumentError("Not handled !"))  # COV_EXCL_LINE
    end
    return nothing
end

function gr3_unlit_surface(x, y, z, d_opt)
    lights = GR.gr3.getlightparameters()
    GR.gr3.setlightparameters(1, 0, 0, 1)
    GR.gr3.surface(x, y, z, d_opt)
    # the values gr3 starts with mean that it chooses its lights itself, which setting them would end
    # (GR.jl has no wrapper for the call that lets it choose again)
    if lights == (0.2f0, 0.8f0, 0.7f0, 128.0f0)
        ccall(GR.Libdl.dlsym(GR.libGR3_handle[], :gr3_setdefaultlightparameters), Cvoid, ())
    else
        GR.gr3.setlightparameters(lights...)
    end
    return nothing
end

# GR draws the faces by ascending projected z, which in its orthographic projection puts the nearest first,
# unless the near and far planes are swapped; √3 is the extent `GR.setspace3d` uses
function gr_polygonmesh3d(sp, x, y, z, cns, colors)
    ortho, d = gr_projections[sp[:projection_type]] == 1, √3
    # `polygonmesh3d` leaves out the flips of the axes. Its coordinates come with the log of the axes applied
    lims = map(l -> gr_log_scaled(sp, l, collect(axis_limits(sp, l))), (:x, :y, :z))
    x, y, z = gr_mirrored(sp, x, y, z, lims)
    ortho && GR.setorthographicprojection(-d, d, -d, d, 2d, -2d)
    GR.polygonmesh3d(x, y, z, cns, signed.(gr_color.(colors)))
    ortho && GR.setorthographicprojection(-d, d, -d, d, -2d, 2d)
    return nothing
end

# grids GR can't draw are drawn cell by cell: `GR.surface` takes `x` and `y` in strictly ascending order only, `gr3` in
# any order unless all are equal, and neither leaves out the NaN that nonpositive values become on a log axis
function gr_needs_cells(sp, x, y, z; ascending = true)
    ndims(z) == 2 || return false
    all(v -> ascending ? issorted(v; lt = <=) : !allequal(v), (x, y)) || return true
    return any(l -> sp[Symbol(l, :axis)][:scale] ≢ :identity, (:x, :y, :z)) &&
        !all(isfinite(v) for a in (x, y, z) for v in a)
end

function gr_draw_surface_cells(series, x, y, z, clims)
    fillgrad, fillalpha = _as_gradient(series[:fillcolor]), get_fillalpha(series)
    any(isfinite(v) for v in z) || return nothing
    if x isa AbstractVector
        x, y = repeat(x, 1, length(y)), repeat(permutedims(y), length(x), 1)
    end
    w = series[:seriestype] ≡ :wireframe || series[:fill_z] ≡ nothing ? nothing : handle_surface(series[:fill_z])
    faces = w ≢ nothing && size(w) == size(z) .- 1  # a value for each cell instead of each point
    w ≡ nothing || faces || size(w) == size(z) || (w = nothing)
    corners(i, j) = CartesianIndex.([i, i + 1, i + 1, i], [j, j, j + 1, j + 1])
    cells = filter(
        c -> all(isfinite(x[k]) && isfinite(y[k]) && isfinite(z[k]) for k in c) &&
            (w ≡ nothing || all(isfinite(w[k]) for k in (faces ? c[1:1] : c))),
        [corners(i, j) for i in 1:(size(z, 1) - 1) for j in 1:(size(z, 2) - 1)],
    )
    cns = mapreduce(c -> [4; LinearIndices(z)[c]], vcat, cells; init = Int[])
    if series[:seriestype] ≡ :wireframe
        colors = fill(plot_color(series[:subplot][:background_color_inside]), length(cells))
        GR.setborderwidth(get_category_scaling(series, :lines) * get_linewidth(series))
        gr_set_bordercolor(get_linecolor(series))
    else
        sp = series[:subplot]
        values = if w ≡ nothing
            # `z` is in the coordinates of its axis
            zi = scale_inverse_scale_func(sp[:zaxis][:scale])[2]
            [zi(sum(z[c]) / 4) for c in cells]
        else
            faces ? [w[first(c)] for c in cells] : [sum(w[c]) / 4 for c in cells]
        end
        fractions = gr_colorbar_fractions(sp, values, clims)
        colors = map(t -> plot_color(get(fillgrad, t), fillalpha), fractions)
        GR.setborderwidth(0)
    end
    gr_polygonmesh3d(series[:subplot], vec(x), vec(y), vec(z), cns, colors)
    return nothing
end

function gr_z_normalized_log_scaled(scale, z, clims)
    sf = RecipesPipeline.scale_func(scale)
    z_log = replace(x -> isinf(x) ? NaN : x, sf.(z))
    loglims = (
        !isfinite(sf(clims[1])) ? minimum(z_log) : sf(clims[1]),
        !isfinite(sf(clims[2])) ? maximum(z_log) : sf(clims[2]),
    )
    any(x -> !isfinite(x), loglims) && throw(
        DomainError(
            loglims,
            "Non-finite value in colorbar limits. Please provide explicit limits via `clims`.",
        ),
    )
    return z_log, get_z_normalized.(z_log, loglims...)
end

# GR has no shading between points, so an `interpolate`d heatmap is sampled on cells fine enough to look smooth
function gr_interpolated_heatmap(x, xscale, y, yscale, z; n = 400)
    X, Y, Z = PlotsBase.heatmap_interpolation_grid(x, xscale, y, yscale, permutedims(z))
    # interpolated and sampled evenly on the scales of the axes, as the cells are drawn
    (fx, ix), (fy, iy) = scale_inverse_scale_func(xscale)[1:2], scale_inverse_scale_func(yscale)[1:2]
    xe, ye = range(fx(first(X)), fx(last(X)), n + 1), range(fy(first(Y)), fy(last(Y)), n + 1)
    mids(e) = collect(e[1:(end - 1)] .+ step(e) / 2)
    zq = GR.interp2(fx.(X), fy.(Y), Z, mids(xe), mids(ye), 1)
    return ix.(xe), iy.(ye), permutedims(reshape(zq, n, n))
end

# the cell of the edges `e` under each of the samples spread evenly over them
function gr_cell_samples(e; n = max(1000, 2length(e)))
    mids = range(first(e), last(e), 2n + 1)[2:2:end]
    return clamp.(searchsortedlast.(Ref(e), mids; rev = first(e) > last(e)), 1, length(e) - 1)
end

function gr_draw_uneven_image(sp, x, y, colors)
    fx, fy = map(l -> scale_inverse_scale_func(sp[l][:scale])[1], (:xaxis, :yaxis))
    x, y = fx.(x), fy.(y)
    colors = colors[gr_cell_samples(x), gr_cell_samples(y)]
    # `drawimage` misplaces images on log axes unless evenly spaced in the data, so this one is drawn in log coordinates
    scaleop, window = Int(GR.inqscale()), GR.inqwindow()
    GR.setscale(scaleop & (GR.OPTION_FLIP_X | GR.OPTION_FLIP_Y))
    xlo, xhi, ylo, yhi = fx(window[1]), fx(window[2]), fy(window[3]), fy(window[4])
    GR.setwindow(xlo, xhi, ylo, yhi)
    gr_drawimage(first(x), last(x), last(y), first(y), size(colors)..., gr_color.(colors))
    GR.setwindow(window...)
    GR.setscale(scaleop)
    return nothing
end

# the cells of the edges `e` that overlap `lo..hi`
function gr_visible_cells(e, lo, hi)
    issorted(e) && isfinite(lo) && isfinite(hi) || return 1:(length(e) - 1)
    return max(searchsortedlast(e, lo), 1):min(searchsortedfirst(e, hi) - 1, length(e) - 1)
end

function gr_draw_heatmap(series, x, y, z, clims, alpha)
    fillgrad = _as_gradient(series[:fillcolor])
    GR.setprojectiontype(0)
    GR.setspace(clims..., 0, 90)
    sp = series[:subplot]
    uniform = !ispolar(series) &&
        x isa AbstractVector &&
        PlotsBase.is_uniformly_spaced(x) &&
        PlotsBase.is_uniformly_spaced(y)
    # only an image takes an alpha, so translucent cells of uneven sizes are sampled onto one
    as_image = uniform ||
        !ispolar(series) && x isa AbstractVector && alpha ≢ nothing && any(<(1), alpha)
    cell_alpha = as_image ? alpha : nothing
    if x isa AbstractVector
        # only the cells within the axis limits are drawn, so nothing relies on clipping
        xr = ispolar(series) ? (1:(length(x) - 1)) : gr_visible_cells(x, gr_x_axislims(sp)...)
        yr = gr_visible_cells(y, gr_y_axislims(sp)...)
        (isempty(xr) || isempty(yr)) && return nothing
        x, y = x[first(xr):(last(xr) + 1)], y[first(yr):(last(yr) + 1)]
        z = z[xr, yr]
        cell_alpha isa AbstractMatrix && (cell_alpha = cell_alpha[xr, yr])
    end
    w, h = length(x) - 1, length(y) - 1
    if as_image
        # For uniformly spaced data use GR.drawimage, which can be
        # much faster than GR.nonuniformcellarray, especially for
        # pdf output, and also supports alpha values.
        # Note that drawimage draws uniformly spaced data correctly
        # even on log scales, where it is visually non-uniform.
        _z, colors = if (scale = sp[:colorbar_scale]) ≡ :identity
            # `get` of the whole matrix boxes the color of each cell
            z, plot_color.(get.(Ref(fillgrad), z, Ref(clims)), cell_alpha)
        elseif scale ∈ _log_scales
            z_log, z_normalized = gr_z_normalized_log_scaled(scale, z, clims)
            z_log, plot_color.(map(z -> get(fillgrad, z), z_normalized), cell_alpha)
        end
        # broadcast, as a loop over the untyped `_z` and `colors` allocates for each cell
        colors .= ifelse.(isnan.(_z), set_RGBA_alpha.(0, colors), colors)
        if uniform
            gr_drawimage(first(x), last(x), last(y), first(y), w, h, gr_color.(colors))
        else
            gr_draw_uneven_image(sp, x, y, colors)
        end
    else
        if any(<(1), something(series[:fillalpha], 1))
            @maxlog_warn "GR: transparency not supported in non-uniform heatmaps. Alpha values ignored."
        end
        _z, z_normalized = if (scale = sp[:colorbar_scale]) ≡ :identity
            z, get_z_normalized.(z, clims...)
        elseif scale ∈ _log_scales
            gr_z_normalized_log_scaled(scale, z, clims)
        end
        rgba = map(x -> round(Int32, 1_000 + 255x), z_normalized)
        bg_rgba = gr_getcolorind(plot_color(sp[:background_color_inside]))
        rgba .= ifelse.(isnan.(_z), bg_rgba, rgba)
        if ispolar(series)
            rmin, rmax = gr_y_axislims(sp)
            f = gr_polar_scale(sp[:yaxis][:scale])
            y, rmin, rmax = f.(clamp.(y, rmin, rmax)), f(rmin), f(rmax)
            ρ = y .- rmin
            # flipped, as distances from the outer limit, which goes to the center
            sp[:yaxis][:flip] && ((ρ, rgba) = (rmax - rmin .- reverse(ρ), reverse(rgba; dims = 2)))
            GR.setwindow(rmin - rmax, rmax - rmin, rmin - rmax, rmax - rmin)  # square ar
            # nonuniformpolarcellarray(θ, ρ, nx, ny, color)
            GR.nonuniformpolarcellarray(rad2deg.(gr_polar_theta(sp, x)), ρ, w, h, rgba)
        elseif x isa AbstractMatrix  # a curvilinear grid, with the corners of each cell
            GR.setfillintstyle(GR.INTSTYLE_SOLID)
            GR.setlinetype(GR.LINETYPE_SOLID)
            GR.setlinewidth(1)
            for j in axes(rgba, 2), i in axes(rgba, 1)
                corners = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1), (i, j))
                xs, ys = [x[c...] for c in corners], [y[c...] for c in corners]
                GR.setfillcolorind(Int(rgba[i, j]))
                GR.fillarea(xs, ys)
                # outlined in its own color, so no seams show between neighbours
                GR.setlinecolorind(Int(rgba[i, j]))
                GR.polyline(xs, ys)
            end
        else
            GR.nonuniformcellarray(x, y, w, h, rgba)
        end
    end
    return nothing
end

# GR.drawimage mirrors the pixels on a flipped axis, but moves the image only with a log axis, else it is placed by hand
function gr_drawimage(x1, x2, y1, y2, w, h, colors)
    scaleop = Int(GR.inqscale())
    if scaleop & (GR.OPTION_X_LOG | GR.OPTION_Y_LOG) == 0
        xlo, xhi, ylo, yhi = GR.inqwindow()
        if scaleop & GR.OPTION_FLIP_X != 0
            x1, x2 = xlo + xhi - x2, xlo + xhi - x1
        end
        if scaleop & GR.OPTION_FLIP_Y != 0
            y1, y2 = ylo + yhi - y2, ylo + yhi - y1
        end
    end
    GR.drawimage(x1, x2, y1, y2, w, h, colors)
    return nothing
end

function gr_draw_image(series, x, y, z, clims)
    x_min, x_max = ignorenan_extrema(x)
    y_min, y_max = ignorenan_extrema(y)
    gr_drawimage(x_min, x_max, y_max, y_min, size(z)..., gr_color.(z))
    return nothing
end

# ----------------------------------------------------------------

# draw each of `plts` as a page of one file
function gr_print(io::IO, fmt::String, plts, dpi_factor = 1)
    in_memory = fmt in ("pdf", "png", "svg")  # GKS writes the others to a file only
    filepath = in_memory ? "!mem.$fmt" : tempname() * "." * fmt
    # workaround  windows bug github.com/JuliaLang/julia/issues/46989
    in_memory || touch(filepath)
    try
        withenv("GKS_ENCODING" => "utf8") do
            # ensure that the canvas' workstation viewport ist set
            gr_display(first(plts), dpi_factor, false)

            GR.beginprint(filepath)
            gr_printing_pdf[] = fmt in ("pdf", "ps", "eps")
            try
                for (i, plt) in enumerate(plts)
                    i > 1 && gr_display(plt, dpi_factor, false)  # the size of its page
                    gr_display(plt, dpi_factor)
                end
            finally
                gr_printing_pdf[] = false
                GR.endprint()
            end
        end
        write(io, in_memory ? GR.inqwsmemory() : read(filepath))
    finally
        in_memory ? GR.freewsmemory() : rm(filepath)
    end
    return nothing
end

for (mime, fmt) in (
        "application/pdf" => "pdf",
        "image/png" => "png",
        "application/postscript" => "ps",
        "image/eps" => "eps",
        "image/svg+xml" => "svg",
    )
    @eval PlotsBase._show(io::IO, ::MIME{Symbol($mime)}, plt::Plot{GRBackend}) =
        gr_print(io, $fmt, (plt,), gr_dpi_factor($fmt, plt))
end

# a pixel of `size` is 1/DPI inch, GKS has 72 of them per inch in a pdf and 600 in a ps or eps
gr_dpi_factor(fmt, plt) =
    fmt == "png" ? plt[:dpi] / DPI : fmt == "pdf" ? 72 / DPI : fmt in ("ps", "eps") ? 600 / DPI : 1

PlotsBase._show_pages(io::IO, ::GRBackend, plts) = gr_print(io, "pdf", plts, gr_dpi_factor("pdf", first(plts)))

function PlotsBase._display(plt::Plot{GRBackend})
    return if plt[:display_type] ≡ :inline
        # an inline image in the terminal, as iTerm2 takes them
        pdf = Base64.base64encode(show, MIME("application/pdf"), plt)
        println("\033]1337;File=inline=1;preserveAspectRatio=0:", pdf, "\a")
    else
        withenv("GKS_ENCODING" => "utf8", "GKS_DOUBLE_BUF" => true) do
            gr_display(plt)
        end
    end
end

PlotsBase.closeall(::GRBackend) = GR.emergencyclosegks()

PlotsBase.@precompile_backend GR

end
