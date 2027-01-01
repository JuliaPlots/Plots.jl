# https://plot.ly/javascript/getting-started
module Plotly

export PlotlyBackend, plotly_show_js, plotly_series, plotly_layout, html_head, html_body

import RecipesPipeline: RecipesPipeline, datetimeformatter, dateformatter, timeformatter
import Statistics
import Dates
import UUIDs
import Base64
import JSON

using PlotUtils

using PlotsBase.Colors: Colorant
using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Subplots
using PlotsBase.Surfaces
using PlotsBase.Commons
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Ticks
using PlotsBase.Axes

struct PlotlyBackend <: PlotsBase.AbstractBackend end

PlotsBase._backendType[:plotly] = PlotlyBackend
PlotsBase._backendSymbol[PlotlyBackend] = :plotly
push!(PlotsBase._initialized_backends, :plotly)

eval(PlotsBase.backend_defines(:PlotlyBackend, :plotly))
# any other keyword goes on to the plotly trace or layout
PlotsBase.is_extra_kwarg_supported(::PlotlyBackend, k) = true  # COV_EXCL_LINE
PlotsBase.Colorbars.colors_surface_by_fill_z(::PlotlyBackend, zsize, wsize) = true  # COV_EXCL_LINE

const _plotly_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :padding,
        :legend_background_color,
        :background_color_inside,
        :background_color_outside,
        :legend_foreground_color,
        :foreground_color_guide,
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
        :fill,
        :fillrange,
        :fillcolor,
        :fillalpha,
        :font_family,
        :font_family_subplot,
        Commons._font_weight_attrs...,
        :bins,
        :title,
        :titlelocation,
        :title_font_family,
        :title_font_size,
        :title_font_halign,
        :title_font_valign,
        :title_font_color,
        :legend_column,
        :legend_order,
        :legend_font,
        :legend_font_family,
        :legend_font_size,
        :legend_font_color,
        :legend_title,
        :legend_title_font_color,
        :legend_title_font_family,
        :legend_title_font_size,
        :tick_font_family,
        :tick_font_size,
        :tick_font_color,
        :guide_font_family,
        :guide_font_size,
        :guide_font_color,
        :window_title,
        :arrow,
        :guide,
        :limits_modifiers,
        :lims,
        :line,
        :ticks,
        :scale,
        :flip,
        :rotation,
        :tick_font,
        :guide_font,
        :legendfont,
        :grid,
        :gridalpha,
        :gridlinewidth,
        :border_width,
        :tick_line_width,
        :legend,
        :colorbar,
        :colorbar_title,
        :colorbar_title_font_family,
        :colorbar_title_font_size,
        :colorbar_title_font_color,
        :colorbar_ticks,
        :colorbar_scale,
        :colorbar_formatter,
        :colorbar_tick_color,
        :colorbar_tick_line_width,
        :colorbar_tick_font,
        :colorbar_tick_font_family,
        :colorbar_tick_font_size,
        :colorbar_tick_font_color,
        :colorbar_tick_font_rotation,
        :colorbar_border_color,
        :colorbar_border_width,
        :colorbar_width,
        :colorbar_height,
        :colorbar_entry,
        :marker_z,
        :fill_z,
        :line_z,
        :levels,
        :ribbon,
        :quiver,
        :orientation,
        # :overwrite_figure,
        :polar,
        :theta_offset,
        :plot_title,
        :plot_title_font_color,
        :plot_title_font_family,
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
        :normalize,
        :weights,
        # :contours,
        :aspect_ratio,
        :hover,
        :inset_subplots,
        :bar_width,
        :scaling,
        :clims,
        :framestyle,
        :tick_direction,
        :camera,
        :contour_labels,
        :interpolate,
        :connections,
        :xformatter,
        :xshowaxis,
        :xguide_font,
        :yformatter,
        :yshowaxis,
        :yguide_font,
        :zformatter,
        :zguide_font,
    ]
)

const _plotly_seriestypes = [
    :path,
    :scatter,
    :heatmap,
    :contour,
    :surface,
    :wireframe,
    :path3d,
    :scatter3d,
    :shape,
    :scattergl,
    :straightline,
    :mesh3d,
    :image,
    :volume,
]
const _plotly_styles = [:auto, :solid, :dash, :dot, :dashdot]
const _plotly_markers = [
    :none,
    :auto,
    :circle,
    :rect,
    :diamond,
    :utriangle,
    :dtriangle,
    :cross,
    :xcross,
    :pentagon,
    :hexagon,
    :octagon,
    :vline,
    :hline,
    :x,
]
const _plotly_scales = [:identity, :ln, :log2, :log10]

PlotsBase.default_output_format(plt::Plot{PlotlyBackend}) = "html"  # COV_EXCL_LINE

# ----------------------------------------------------------------

function PlotsBase.labelfunc(scale::Symbol, backend::PlotlyBackend)
    texfunc = PlotsBase.labelfunc_tex(scale)
    return x -> begin
        tex_x = texfunc(x)
        sup_x = replace(tex_x, r"\^{(.*)}" => s"<sup>\1</sup>")
        # replace dash with \minus (U+2212)
        replace(sup_x, "-" => "−")
    end
end

_plotly_framestyle(style::Symbol) =
if style in (:box, :axes, :zerolines, :grid, :none)
    style
else
    default_style = get((semi = :box, origin = :zerolines), style, :axes)
    @maxlog_warn "Framestyle :$style is not supported by Plotly and PlotlyJS. :$default_style was chosen instead."
    default_style
end

function plotly_font(font::Font, color = font.color; scale = 1)
    attrs = KW(
        :family => font.family,
        :size => round(Int, 1.4font.pointsize * scale),
        :color => rgba_string(color),
    )
    font.weight ≡ :bold && (attrs[:weight] = "bold")
    return attrs
end

plotly_annotation_dict(x, y, val; xref = "paper", yref = "paper", scale = 1) =
    KW(:text => val, :xref => xref, :x => x, :yref => yref, :y => y, :showarrow => false)

plotly_annotation_dict(x, y, ptxt::PlotText; xref = "paper", yref = "paper", scale = 1) = merge(
    plotly_annotation_dict(x, y, ptxt.str; xref = xref, yref = yref),
    KW(
        :font => plotly_font(ptxt.font; scale),
        :xanchor => ptxt.font.halign ≡ :hcenter ? :center : ptxt.font.halign,
        :yanchor => ptxt.font.valign ≡ :vcenter ? :middle : ptxt.font.valign,
        :textangle => -ptxt.font.rotation,
    ),
)

# an annotation of a 3d scene is placed in data coordinates
plotly_scene_annotation_dict(x, y, z, ptxt::PlotText; scale = 1) = KW(
    :text => ptxt.str,
    :x => x,
    :y => y,
    :z => z,
    :showarrow => false,
    :font => plotly_font(ptxt.font; scale),
    :xanchor => ptxt.font.halign ≡ :hcenter ? :center : ptxt.font.halign,
    :yanchor => ptxt.font.valign ≡ :vcenter ? :middle : ptxt.font.valign,
    :textangle => -ptxt.font.rotation,
)

plotly_scale(scale::Symbol) = scale ∈ _log_scales ? "log" : "-"

# a log axis looks alike in any base, and plotly takes its positions as log10
plotly_scale_func(scale::Symbol) = scale ∈ _log_scales ? log10 : identity

plotly_annotation_position(sp, args...) = args
function plotly_annotation_position(sp, x, y, txt)
    pos(v, letter) = sp[get_attr_symbol(letter, :axis)][:scale] ∈ _log_scales ? (v > 0 ? log10(v) : NaN) : v
    return pos(x, :x), pos(y, :y), txt
end

# plotly.js names the first scene `scene`, not `scene1`, and the axes in a scene `xaxis`, `yaxis` and `zaxis`
plotly_scene(sp::Subplot) = Symbol(:scene, sp[:subplot_index] == 1 ? "" : sp[:subplot_index])

function shrink_by(lo, sz, ratio)
    amt = 0.5(1 - ratio) * sz
    return lo + amt, sz - 2amt
end

function plotly_apply_aspect_ratio(sp::Subplot, plotarea, pcts)
    # a 3D scene's box proportions come from `scene.aspectmode` (see `plotly_scene_aspect`),
    # not from shrinking the domain rectangle it is drawn into - the ratio below is derived
    # from the `x`/`y` data ranges alone and is meaningless under a 3D projection
    RecipesPipeline.is3d(sp) && return pcts
    if (aspect_ratio = get_aspect_ratio(sp)) ≢ :none
        aspect_ratio ≡ :equal && (aspect_ratio = 1.0)
        xmin, xmax = axis_limits(sp, :x)
        ymin, ymax = axis_limits(sp, :y)
        want_ratio = ((xmax - xmin) / (ymax - ymin)) / aspect_ratio
        parea_ratio = width(plotarea) / height(plotarea)
        if want_ratio > parea_ratio
            # need to shrink y
            ratio = parea_ratio / want_ratio
            pcts[2], pcts[4] = shrink_by(pcts[2], pcts[4], ratio)
        elseif want_ratio < parea_ratio
            # need to shrink x
            ratio = want_ratio / parea_ratio
            pcts[1], pcts[3] = shrink_by(pcts[1], pcts[3], ratio)
        end
        pcts
    end
    return pcts
end

# the domain and ranges give the ratio only at the size of the plot, so plotly keeps it at
# the size it is drawn, by shrinking the domain as the ranges and their ticks are fixed
function plotly_aspect_ratio!(xax, yax, sp, x_idx)
    (ar = get_aspect_ratio(sp)) ≡ :none && return
    sp[:xaxis][:scale] ≡ sp[:yaxis][:scale] ≡ :identity || return
    # the first axis is `x` to plotly, it ignores an anchor to `x1`
    yax[:scaleanchor], yax[:scaleratio] = "x$(x_idx == 1 ? "" : x_idx)", ar ≡ :equal ? 1 : ar
    xax[:constrain] = yax[:constrain] = "domain"
    return
end

# this method gets the start/end in percentage of the canvas for this axis direction
function plotly_domain(sp::Subplot)
    # an inset in data coordinates takes its place in the domain of its parent, which its colorbar narrows
    if PlotsBase.isdatainset(sp)
        (x0, x1), (y0, y1) = plotly_domain(sp.parent)
        r = PlotsBase.inset_rect(sp)
        x = [x0 + v.value * (x1 - x0) for v in (left(r), right(r))]
        y = [y1 - v.value * (y1 - y0) for v in (bottom(r), top(r))]
        return x, y
    end
    x_domain, y_domain = plotly_own_domain(sp)
    for (letter, domain, i) in ((:x, x_domain, 1), (:y, y_domain, 2)), s in PlotsBase.Axes.narrowed_links(sp, letter)
        other = plotly_own_domain(s)[i]
        domain .= max(domain[1], other[1]), min(domain[2], other[2])
    end
    return x_domain, y_domain
end

# the domain of the plot area, narrowed by the aspect ratio and the colorbar
function plotly_own_domain(sp::Subplot)
    figw, figh = sp.plt[:size]
    pcts = PlotsBase.bbox_to_pcts(sp.plotarea, figw * px, figh * px)
    pcts = plotly_apply_aspect_ratio(sp, sp.plotarea, pcts)
    x_domain = [pcts[1], pcts[1] + pcts[3]]
    y_domain = [pcts[2], pcts[2] + pcts[4]]
    for s in unique(plotly_colorbar_side, filter(hascolorbar, PlotsBase.twins(sp)))
        if (side = plotly_colorbar_side(s)) in (:left, :right)
            domain, room = x_domain, 0.25pcts[3]
        else
            # the height of the bar with its padding, tick labels and title
            needed = (isempty(s[:colorbar_title]) ? 70 : 85) / figh
            domain, room = y_domain, clamp(needed, 0.25pcts[4], 0.5pcts[4])
        end
        if side in (:left, :bottom)
            domain[1] += room
        else
            domain[2] -= room
        end
    end
    return x_domain, y_domain
end

plotly_colorbar_side(sp) = (side = sp[:colorbar]) in (:left, :top, :bottom) ? side : :right

# the room the axis on a side of the plot area takes there, the subplot's own or a twin's
function plotly_axis_width(sp::Subplot, side)
    (RecipesPipeline.is3d(sp) || ispolar(sp)) && return 0.0
    letter, i = side in (:left, :right) ? (:yaxis, 1) : (:xaxis, 2)
    width = maximum(PlotsBase.twins(sp)) do s
        axis = s[letter]
        axis[:mirror] == (side in (:right, :top)) && axis[:showaxis] || return 0mm
        return PlotsBase.tick_padding(s, axis) + PlotsBase.guide_padding(axis)
    end
    return width / px / sp.plt[:size][i]
end

function plotly_axis(axis, sp, anchor = nothing, domain = nothing)
    letter = axis[:letter]
    framestyle = sp[:framestyle]
    fonts, lines = get_category_scaling(sp, :fonts), get_category_scaling(sp, :lines)
    ax = KW(
        :visible => framestyle ≢ :none,
        :title => (guide = PlotsBase.get_guide(axis)) isa AbstractString ? guide : string(guide),
        :showgrid => axis[:grid],
        :gridcolor =>
            rgba_string(PlotsBase.grid_color(sp, axis[:foreground_color_grid], axis[:gridalpha])),
        :gridwidth => lines * axis[:gridlinewidth],
        :zeroline => framestyle ≡ :zerolines,
        :zerolinecolor => rgba_string(axis[:foreground_color_axis]),
        :showline => framestyle in (:box, :axes) && axis[:showaxis],
        :automargin => false,
        :linecolor => rgba_string(plot_color(axis[:foreground_color_border])),
        :ticks =>
            axis[:tick_direction] ≡ :out ? "outside" :
            axis[:tick_direction] ≡ :in ? "inside" : "",
        :mirror => framestyle ≡ :box,
        :showticklabels => axis[:showaxis],
    )
    # plotly puts a guide further out than the padding reaches, onto the subplot below an x guide,
    # or what is beside a y guide: a plot label, a subplot, a colorbar or an outer legend, also of the subplot to its left
    beside(s, side) = (legend = plotly_outer_legend(s)) ≢ nothing && first(legend) ≡ side
    main = PlotsBase.istwin(sp) ? sp.parent : sp
    colorbar_at(side) = any(s -> hascolorbar(s) && plotly_colorbar_side(s) ≡ side, PlotsBase.twins(sp))
    crowded = if letter ≡ :x
        true
    elseif axis[:mirror]
        beside(main, :right) || colorbar_at(:right) ||
            any(s -> left(bbox(s)) + width(bbox(s)) / 2 > right(bbox(main)), sp.plt.subplots)
    else
        beside(main, :left) || colorbar_at(:left) || !isempty(sp.plt[:plot_ylabel]) || any(s -> beside(s, :right), sp.plt.subplots)
    end
    if crowded && !RecipesPipeline.is3d(sp) && !isempty(ax[:title])
        ax[:title] = KW(:text => ax[:title], :standoff => 2)
    end
    # plotly's own width is 1, which is only spelled out to scale it
    for (key, w) in ((:linewidth, axis[:border_width]), (:tickwidth, axis[:tick_line_width]))
        (w ≡ :auto && lines == 1) || (ax[key] = lines * (w ≡ :auto ? 1 : w))
    end
    lines == 1 || (ax[:zerolinewidth] = lines)
    anchor ≡ nothing || (ax[:anchor] = anchor)
    domain ≡ nothing || (ax[:domain] = domain)
    axis[:mirror] && !RecipesPipeline.is3d(sp) && (ax[:side] = letter ≡ :x ? "top" : "right")

    ax[:tickangle] = -axis[:rotation]
    ax[:type] = plotly_scale(axis[:scale])
    lims = axis_limits(sp, letter)

    if axis[:ticks] ≢ :native || axis[:lims] ≢ :auto
        ax[:range] = map(plotly_scale_func(axis[:scale]), lims)
    end

    if !(axis[:ticks] in (nothing, :none, false))
        ax[:titlefont] = plotly_font(guidefont(axis); scale = fonts)
        ax[:tickfont] = plotly_font(tickfont(axis); scale = fonts)
        ax[:tickcolor] =
            framestyle in (:zerolines, :grid) || !axis[:showaxis] ?
            rgba_string(invisible()) : rgb_string(axis[:foreground_color_axis])
        ax[:linecolor] = rgba_string(axis[:foreground_color_border])

        # ticks
        if axis[:ticks] ≢ :native
            ticks = PlotsBase.get_ticks(sp, axis)
            ttype = PlotsBase.ticks_type(ticks)
            if ttype ≡ :ticks
                ax[:tickmode] = "array"
                ax[:tickvals] = ticks
            elseif ttype ≡ :ticks_and_labels
                ax[:tickmode] = "array"
                ax[:tickvals], ax[:ticktext] = ticks
            end
            if !RecipesPipeline.is3d(sp) && (minor = PlotsBase.get_minor_ticks(sp, axis, ticks)) ≢ nothing
                ax[:minor] = KW(
                    :tickmode => "array",
                    :tickvals => minor,
                    :ticks => ax[:ticks],
                    :showgrid => axis[:minorgrid],
                    :gridcolor => rgba_string(
                        PlotsBase.grid_color(sp, axis[:foreground_color_minor_grid], axis[:minorgridalpha]),
                    ),
                    :gridwidth => lines * axis[:minorgridlinewidth],
                )
                lines == 1 || (ax[:minor][:tickwidth] = lines)
            end
        end
    else
        ax[:ticks] = ""
        ax[:showticklabels] = false
        ax[:showgrid] = false
        fonts == 1 || (ax[:titlefont] = plotly_font(guidefont(axis); scale = fonts))
    end

    # flip
    if axis[:flip]
        haskey(ax, :range) ? (ax[:range] = reverse(ax[:range])) : (ax[:autorange] = "reversed")
    end

    if !RecipesPipeline.is3d(sp) && any(s -> any(plotly_unbounded, series_list(s)), axis.sps)
        # lines and spans are drawn far past the limits, which autoscaling is not to take in
        ex = axis[:extrema]
        ax[:autorangeoptions] =
            KW(:clipmin => min(lims[1], ex.emin), :clipmax => max(lims[2], ex.emax))
    end

    return ax
end

plotly_unbounded(series) =
    series[:seriestype] ≡ :straightline ||
    (series[:seriestype] ≡ :shape && (any(isinf, series[:x]) || any(isinf, series[:y])))

# the keys of a cartesian axis which plotly reads on a polar one
const _plotly_polaraxis_keys = (
    :visible, :type, :range, :autorange, :showline, :linecolor, :linewidth, :showgrid, :gridcolor, :gridwidth,
    :ticks, :tickcolor, :tickwidth, :tickmode, :tickvals, :ticktext, :showticklabels, :tickfont, :tickangle,
)

function plotly_polaraxis(sp::Subplot, axis::Axis)
    ax = filter(kv -> first(kv) in _plotly_polaraxis_keys, plotly_axis(axis, sp))
    axis[:formatter] ≡ :none && (ax[:showticklabels] = false)
    if axis[:letter] ≡ :x
        # an angle has no range or scale, and plotly takes and labels it in degrees
        foreach(k -> delete!(ax, k), (:range, :autorange, :type))
        if axis[:ticks] ≡ :auto && axis[:formatter] in (:auto, :none)
            foreach(k -> delete!(ax, k), (:tickmode, :tickvals, :ticktext))
        elseif haskey(ax, :tickvals)
            ax[:tickvals] = rad2deg.(ax[:tickvals])
        end
    end
    return ax
end

"""
    plotly_scene_aspect(sp::Subplot)

`plotly.js` defaults `scene.aspectmode` to `"auto"`, which proportions the 3D box to the
data but falls back to `"cube"` once one axis spans more than four times the two others.
That data dependent switch makes `plotly` the only backend whose 3D box proportions depend
on the data: `GR` (`GR.setwindow3d`) and `PythonPlot` (`set_box_aspect`) always draw a cube
unless told otherwise. Set the mode explicitly so the default no longer varies with the data.

`aspect_ratio` maps onto `"manual"` rather than `"data"`. Despite its documentation,
`plotly` derives `"data"` from the extent of the traces and ignores user `xlims`/`ylims`/
`zlims`, so an explicitly limited subplot would silently get a box that does not match its
own axes.
"""
function plotly_scene_aspect(sp::Subplot)
    manual(x, y, z) =
        KW(:aspectmode => "manual", :aspectratio => KW(:x => x, :y => y, :z => z))

    ar = get_aspect_ratio(sp)
    ar ≡ :equal && (ar = 1)
    return if ar isa AbstractVector && length(ar) == 3
        manual(ar...)  # matches `PythonPlot`'s `set_box_aspect(ratio)`
    elseif ar isa Number && ar == 1
        # equal units on every axis: size the box by the axis spans themselves, measured
        # in the same scale `plotly_axis` reports the range in, so that a `:log10` axis is
        # compared by decades rather than by its raw data span
        spans = axis_spans(sp)
        manual((spans ./ maximum(spans))...)
    else
        # `:none` (i.e. the `:auto` default) and numeric ratios, which have no meaning for
        # a 3D box - see JuliaPlots/Plots.jl#4148 for `aspect_ratio` support in 3D
        KW(:aspectmode => "cube")
    end
end

function plotly_layout(plt::Plot)
    plotattributes_out = KW()

    w, h = plt[:size]
    plotattributes_out[:width], plotattributes_out[:height] = w, h
    plotattributes_out[:paper_bgcolor] = rgba_string(plt[:background_color_outside])
    # the subplots are laid out with their margins, so the paper needs none of its own
    plotattributes_out[:margin] = KW(:l => 0, :b => 0, :r => 0, :t => 0)

    plotattributes_out[:annotations] = KW[]

    multiple_subplots = length(plt.subplots) > 1

    for sp in plt.subplots
        spidx = multiple_subplots ? sp[:subplot_index] : ""
        x_idx, y_idx = multiple_subplots ? plotly_link_indices(plt, sp) : ("", "")

        # add an annotation for the title
        if sp[:title] |> !isempty
            bb = plotarea(sp)
            tpos = sp[:titlelocation]
            if tpos ≡ :left
                xmm, ymm = left(bb), top(bbox(sp))
                halign, valign = :left, :top
            elseif tpos ≡ :center
                xmm, ymm = 0.5(left(bb) + right(bb)), top(bbox(sp))
                halign, valign = :hcenter, :top
            elseif tpos ≡ :right
                xmm, ymm = right(bb), top(bbox(sp))
                halign, valign = :right, :top
            else
                xmm = left(bb) + tpos[1] * width(bb)
                # inverting to make consistent with GR
                ymm = bottom(bb) - tpos[2] * height(bb)
                halign, valign = sp[:title_font_halign], sp[:title_font_valign]
            end
            titlex, titley = xy_mm_to_pcts(xmm, ymm, w * px, h * px)
            title_font = font(titlefont(sp), halign = halign, valign = valign)
            push!(
                plotattributes_out[:annotations],
                plotly_annotation_dict(titlex, titley, text(sp[:title], title_font); scale = get_category_scaling(sp, :fonts)),
            )
        end

        plotattributes_out[:plot_bgcolor] = rgba_string(sp[:background_color_inside])

        # set to supported framestyle
        sp[:framestyle] = _plotly_framestyle(sp[:framestyle])

        if ispolar(sp)
            x_domain, y_domain = plotly_domain(sp)
            angularaxis = plotly_polaraxis(sp, sp[:xaxis])
            angularaxis[:rotation] = rad2deg(sp[:theta_offset])
            angularaxis[:direction] = sp[:xaxis][:flip] ? "clockwise" : "counterclockwise"
            plotattributes_out[Symbol("polar$(spidx == 1 ? "" : spidx)")] = KW(
                :domain => KW(:x => x_domain, :y => y_domain),
                :angularaxis => angularaxis,
                :radialaxis => plotly_polaraxis(sp, sp[:yaxis]),
            )
        else
            x_domain, y_domain = plotly_domain(sp)
            if RecipesPipeline.is3d(sp)
                azim = sp[:camera][1] - 90 #convert azimuthal to match GR behaviour
                theta = 90 - sp[:camera][2] #spherical coordinate angle from z axis
                plotattributes_out[plotly_scene(sp)] = KW(
                    :domain => KW(:x => x_domain, :y => y_domain),
                    :xaxis => plotly_axis(sp[:xaxis], sp),
                    :yaxis => plotly_axis(sp[:yaxis], sp),
                    :zaxis => plotly_axis(sp[:zaxis], sp),
                    plotly_scene_aspect(sp)...,

                    #2.6 multiplier set camera eye such that whole plot can be seen
                    :camera => KW(
                        :eye => KW(
                            :x => 2.6cosd(azim) * sind(theta),
                            :y => 2.6sind(azim) * sind(theta),
                            :z => 2.6cosd(theta),
                        ),
                        :projection => (
                            auto = "orthographic",  # we choose to unify backends by using a default "orthographic" proj when `:auto`
                            ortho = "orthographic",
                            orthographic = "orthographic",
                            persp = "perspective",
                            perspective = "perspective",
                        )[sp[:projection_type]],
                    ),
                )
            else
                xax = plotly_axis(sp[:xaxis], sp, string("y", y_idx), x_domain)
                plotattributes_out[Symbol("xaxis$(x_idx)")] = xax
                # don't allow yaxis to be reupdated/reanchored in a linked subplot
                if spidx == y_idx
                    yax = plotly_axis(sp[:yaxis], sp, string("x", x_idx), y_domain)
                    plotly_aspect_ratio!(xax, yax, sp, x_idx)
                    plotattributes_out[Symbol("yaxis$(y_idx)")] = yax
                elseif PlotsBase.Axes.has_own_limits(sp, :y)
                    # a y axis written by a linked subplot keeps the ratio of this one
                    plotly_aspect_ratio!(xax, plotattributes_out[Symbol("yaxis$(y_idx)")], sp, x_idx)
                end
                # a twin overlays its subplot, else it gets a background of its own over the series there
                if PlotsBase.istwin(sp)
                    xp, yp = plotly_link_indices(plt, sp.parent)
                    xax[:overlaying] = "x$xp"
                    spidx == y_idx && (yax[:overlaying] = "y$yp")
                end
            end
        end

        # legend
        plotly_add_legend!(plotattributes_out, sp)

        # annotations
        for ann in sp[:annotations]
            # drawn by `plotly_polar_annotations`
            ispolar(sp) && length(ann) == 3 && continue
            if RecipesPipeline.is3d(sp)
                scene = plotattributes_out[plotly_scene(sp)]
                push!(
                    get!(scene, :annotations, KW[]),
                    plotly_scene_annotation_dict(locate_annotation(sp, ann...)...; scale = get_category_scaling(sp, :fonts)),
                )
                continue
            end
            append!(
                plotattributes_out[:annotations],
                KW[
                    plotly_annotation_dict(
                        plotly_annotation_position(sp, locate_annotation(sp, ann...)...)...;
                        xref = "x$(x_idx)",
                        yref = "y$(y_idx)",
                        scale = get_category_scaling(sp, :fonts),
                    ),
                ],
            )
        end
        # series_annotations
        for series in series_list(sp)
            ispolar(sp) && break
            anns, z = series[:series_annotations], series[:z]
            for (i, (xi, yi, str, fnt)) in enumerate(EachAnn(anns, series[:x], series[:y]))
                if RecipesPipeline.is3d(sp) && z isa AVec
                    scene = plotattributes_out[plotly_scene(sp)]
                    push!(get!(scene, :annotations, KW[]), plotly_scene_annotation_dict(xi, yi, _cycle(z, i), PlotText(str, fnt); scale = get_category_scaling(sp, :fonts)))
                    continue
                end
                push!(
                    plotattributes_out[:annotations],
                    plotly_annotation_dict(
                        plotly_annotation_position(sp, xi, yi, PlotText(str, fnt))...;
                        xref = "x$(x_idx)",
                        yref = "y$(y_idx)",
                        scale = get_category_scaling(sp, :fonts),
                    ),
                )
            end
        end

        # arrows
        if !RecipesPipeline.is3d(sp) && !ispolar(sp)
            xscale = plotly_scale_func(sp[:xaxis][:scale])
            yscale = plotly_scale_func(sp[:yaxis][:scale])
            for series in series_list(sp)
                (a = series[:arrow]) isa PlotsBase.Arrow || continue
                clims = get_clims(sp, series)
                # plotly takes "x" but not "x1" as `axref`
                xr, yr = string("x", x_idx == 1 ? "" : x_idx), string("y", y_idx == 1 ? "" : y_idx)
                x, y = series[:x], series[:y]
                for (side, xs, ys) in ((:head, x, y), (:tail, reverse(x), reverse(y)))
                    a.side in (side, :both) || continue
                    PlotsBase.add_arrows(xs, ys) do (x0, y0), (x1, y1), i
                        # the head takes the color of the segment it ends
                        k = side ≡ :head ? i - 1 : length(x) + 1 - i
                        ann = KW(
                            :x => xscale(x1), :y => yscale(y1),
                            :ax => xscale(x0), :ay => yscale(y0),
                            :xref => xr, :yref => yr, :axref => xr, :ayref => yr,
                            :text => "", :showarrow => true, :arrowhead => 2,
                            :arrowsize => (a.headlength + a.headwidth) / 2,
                            :arrowwidth => get_category_scaling(series, :lines) * get_linewidth(series, 1),
                            :arrowcolor => rgba_string(plot_color(get_linecolor(series, clims, k), get_linealpha(series, k))),
                        )
                        push!(plotattributes_out[:annotations], ann)
                    end
                end
            end
        end

        plotattributes_out
    end

    # turn off hover if nothing's using it
    if all(series -> series.plotattributes[:hover] in (false, :none), plt.series_list)
        plotattributes_out[:hovermode] = "none"
    end

    return plotattributes_out =
        PlotsBase.recursive_merge(plotattributes_out, plt.attr[:extra_plot_kwargs])
end

# plotly lists the legend by rank, so any order but `:normal` ranks the entries
function plotly_legendrank!(plotattributes_out::KW, series::Series)
    sp = series[:subplot]
    sp[:legend_order] ≡ :normal && return nothing
    rank = findfirst(s -> s ≡ series, PlotsBase.legend_series_list(sp))
    rank ≡ nothing || (plotattributes_out[:legendrank] = rank)
    return nothing
end

# each subplot has a legend of its own, `legend`, `legend2`, ..., which its twins share
plotly_legend_name(sp::Subplot) =
    (i = (PlotsBase.istwin(sp) ? sp.parent : sp)[:subplot_index]) == 1 ? "legend" : "legend$i"

plotly_legend_labels(sp::Subplot) =
    [string(s[:label]) for t in PlotsBase.twins(sp) for s in PlotsBase.series_list(t) if should_add_to_legend(s)]

# plotly has no number of columns, only a legend in one row or in one column
function plotly_legend_in_row(sp::Subplot)
    n = length(plotly_legend_labels(sp))
    return n > 1 && PlotsBase.legend_ncols(sp, n) == n
end

# the side of an outer legend, and the room in pixels it takes there
function plotly_outer_legend(sp::Subplot)
    sp ∈ sp.plt.inset_subplots && return nothing
    group = PlotsBase.twins(sp)
    i = findfirst(s -> s[:legend_position] ≢ :none, group)
    i ≡ nothing && return nothing
    lsp = group[i]
    leg = PlotsBase.legend_angle(lsp[:legend_position])
    leg isa Tuple{Real, Symbol} && leg[2] ≡ :outer || return nothing
    labels = plotly_legend_labels(sp)
    isempty(labels) && return nothing
    c, s = cosd(leg[1]), sind(leg[1])
    side = abs(c) > 0.1 ? (c < 0 ? :left : :right) : (s > 0 ? :top : :bottom)
    # plotly measures the text in the browser, so this is an estimate, and a long list scrolls
    title = lsp[:legend_title] ≡ nothing ? "" : string(lsp[:legend_title])
    scale = get_category_scaling(lsp, :fonts)
    size, title_size = (plotly_font(f; scale)[:size] for f in (legendfont(lsp), legendtitlefont(lsp)))
    in_row = plotly_legend_in_row(lsp)
    row_width = sum(l -> 45 + 0.55size * length(l), labels) + 0.55title_size * length(title)
    room = if side in (:left, :right)
        in_row ? row_width : 55 + 0.55 * max(size * maximum(length, labels), title_size * length(title) - 40)
    else
        rows = in_row ? ceil(row_width / sp.plt[:size][1]) : length(labels)  # a long row wraps
        25 + rows * max(19, 1.3size + 3) + (isempty(title) || in_row ? 0 : 1.3title_size + 3)
    end
    return side, min(room, sp.plt[:size][side in (:left, :right) ? 1 : 2] / 2)
end

PlotsBase._update_min_padding!(sp::Subplot{PlotlyBackend}) = plotly_update_min_padding!(sp)

function plotly_update_min_padding!(sp::Subplot)
    pad(s) = invoke(PlotsBase._update_min_padding!, Tuple{Subplot}, s)
    (legend = plotly_outer_legend(sp)) ≡ nothing && return pad(sp)
    side, room = legend
    room *= px
    # the padding of a top x axis leaves out the title, which the legend is below
    side ≡ :top && sp[:xaxis][:mirror] && (room += PlotsBase.title_padding(sp))
    i = (left = 1, top = 2, right = 3, bottom = 4)[side]
    # the legend goes beyond the axes on its side, also those of twins
    beyond = maximum(s -> pad(s)[i], PlotsBase.twins(sp)) + room
    pad(sp)
    return sp.minpad = Base.setindex(sp.minpad, beyond, i)
end

# an outer legend hangs from the edge of its subplot, where the padding has room for it
function plotly_outer_legend_anchor(sp::Subplot)
    PlotsBase.istwin(sp) && (sp = sp.parent)
    (legend = plotly_outer_legend(sp)) ≡ nothing && return nothing
    figw, figh = sp.plt[:size]
    x, y, w, h = PlotsBase.bbox_to_pcts(bbox(sp), figw * px, figh * px)
    side = first(legend)
    side ≡ :left && return (x = x + sp[:left_margin] / (figw * px), xanchor = "left")
    side ≡ :right && return (x = x + w - sp[:right_margin] / (figw * px), xanchor = "right")
    side ≡ :bottom && return (y = y + sp[:bottom_margin] / (figh * px), yanchor = "bottom")
    above = sp[:top_margin] + PlotsBase.title_padding(sp)
    return (y = y + h - above / (figh * px), yanchor = "top")
end

function plotly_add_legend!(plotattributes_out::KW, sp::Subplot)
    get!(plotattributes_out, :showlegend, false)
    name = Symbol(plotly_legend_name(sp))
    (sp[:legend_position] ≡ :none || haskey(plotattributes_out, name)) && return
    plotattributes_out[:showlegend] = true
    legend_position = plotly_legend_pos(sp[:legend_position])
    # the positions are on the paper, so put the legend in the plot area of its subplot
    (x0, x1), (y0, y1) = plotly_domain(sp)
    x, y = legend_position.coords
    legend = plotattributes_out[name] = KW(
        :bgcolor => rgba_string(sp[:legend_background_color]),
        :bordercolor => rgba_string(sp[:legend_foreground_color]),
        :borderwidth => get_category_scaling(sp, :lines),
        :orientation => plotly_legend_in_row(sp) ? "h" : "v",
        :traceorder => "normal",
        :xanchor => legend_position.xanchor,
        :yanchor => legend_position.yanchor,
        :font => plotly_font(legendfont(sp); scale = get_category_scaling(sp, :fonts)),
        :tracegroupgap => 0,
        :x => x0 + x * (x1 - x0),
        :y => y0 + y * (y1 - y0),
        :title => KW(
            :text => sp[:legend_title] ≡ nothing ? "" : string(sp[:legend_title]),
            :font => plotly_font(legendtitlefont(sp); scale = get_category_scaling(sp, :fonts)),
        ),
    )
    (anchor = plotly_outer_legend_anchor(sp)) ≡ nothing || merge!(legend, KW(pairs(anchor)))
    return legend
end

plotly_legend_position_mapping = let center = 0.5,
        xcenter = 0.55, ycenter = 0.52,
        xleft = 0.07, xright = 1.0,
        ybot = 0.07, ytop = 1.0,
        youtertop = 1.1, youterbot = -0.15,
        xouterright = 1.05, xouterleft = -0.15
    (
        right = (coords = [xright, ycenter], xanchor = "right", yanchor = "middle"),
        left = (coords = [xleft, ycenter], xanchor = "left", yanchor = "middle"),
        top = (coords = [xcenter, ytop], xanchor = "center", yanchor = "top"),
        bottom = (coords = [xcenter, ybot], xanchor = "center", yanchor = "bottom"),
        bottomleft = (coords = [xleft, ybot], xanchor = "left", yanchor = "bottom"),
        bottomright = (coords = [xright, ybot], xanchor = "right", yanchor = "bottom"),
        topright = (coords = [xright, ytop], xanchor = "right", yanchor = "top"),
        topleft = (coords = [xleft, ytop], xanchor = "left", yanchor = "top"),
        # an outer legend is anchored on its side away from the plot
        outertop = (coords = [center, youtertop], xanchor = "center", yanchor = "middle"),
        outerbottom = (coords = [center, youterbot], xanchor = "center", yanchor = "middle"),
        outerleft = (coords = [xouterleft, center], xanchor = "right", yanchor = "middle"),
        outerright = (coords = [xouterright, center], xanchor = "left", yanchor = "middle"),
        outertopleft = (coords = [xouterleft, ytop], xanchor = "right", yanchor = "top"),
        outertopright = (coords = [xouterright, ytop], xanchor = "left", yanchor = "top"),
        outerbottomleft = (coords = [xouterleft, ybot], xanchor = "right", yanchor = "bottom"),
        outerbottomright = (coords = [xouterright, ybot], xanchor = "left", yanchor = "bottom"),
        default = (coords = [xright, ytop], xanchor = "auto", yanchor = "auto"),
    )
end

plotly_legend_pos(pos::Symbol) =
    get(plotly_legend_position_mapping, pos, plotly_legend_position_mapping.default)

plotly_legend_pos(v::Tuple{S, T}) where {S <: Real, T <: Real} =
    (coords = v, xanchor = "left", yanchor = "top")

plotly_legend_pos(theta::Real) = plotly_legend_pos((theta, :inner))

function plotly_legend_pos(v::Tuple{S, Symbol}) where {S <: Real}
    (s, c) = sincosd(v[1])
    xanchors = ["left", "center", "right"]
    yanchors = ["bottom", "middle", "top"]

    if v[2] ≡ :inner
        rect = 0.07, 0.5, 1.0, 0.07, 0.52, 1.0
        xanchor = xanchors[PlotsBase.legend_anchor_index(c)]
        yanchor = yanchors[PlotsBase.legend_anchor_index(s)]
    else
        rect = -0.15, 0.5, 1.05, -0.15, 0.52, 1.1
        xanchor = xanchors[4 - PlotsBase.legend_anchor_index(c)]
        yanchor = yanchors[4 - PlotsBase.legend_anchor_index(s)]
    end
    return (
        coords = PlotsBase.legend_pos_from_angle(v[1], rect...),
        xanchor = xanchor,
        yanchor = yanchor,
    )
end

plotly_colorscale(cg::ColorGradient, α = nothing) =
    map(v -> [v, rgba_string(plot_color(cg.colors[v], α))], cg.values)
plotly_colorscale(c::AbstractVector{<:Colorant}, α = nothing) =
if length(c) == 1
    [[0.0, rgba_string(plot_color(c[1], α))], [1.0, rgba_string(plot_color(c[1], α))]]
else
    vals = range(0.0, stop = 1.0, length = length(c))
    map(i -> [vals[i], rgba_string(plot_color(c[i], α))], eachindex(c))
end

function plotly_colorscale(cg::PlotUtils.CategoricalColorGradient, α = nothing)
    n = length(cg)
    cinds = repeat(1:n, inner = 2)
    vinds = vcat((i:(i + 1) for i in 1:n)...)
    return map(
        i -> [
            cg.values[vinds[i]],
            rgba_string(plot_color(PlotsBase.color_list(cg)[cinds[i]], α)),
        ],
        eachindex(cinds),
    )
end
plotly_colorscale(c, α = nothing) = plotly_colorscale(_as_gradient(c), α)

# plotly interpolates the colorscale linearly in `z`, so a log colorbar scale is obtained
# by handing it the log transformed data and color limits (mirroring `gr_z_normalized_log_scaled`):
# the colors then follow the log mapping and the colorbar axis is evenly spaced in the exponent
function plotly_z_log_scaled(scale, z, clims)
    sf = RecipesPipeline.scale_func(scale)
    z_log = map(zi -> zi > 0 ? sf(zi) : NaN, z)  # non-positive values are out of range
    finite = filter(isfinite, vec(z_log))
    lo, hi = map(lim -> lim > 0 ? sf(lim) : NaN, clims)
    # fall back to the data range whenever a limit cannot be log transformed
    isfinite(lo) || (lo = isempty(finite) ? NaN : minimum(finite))
    isfinite(hi) || (hi = isempty(finite) ? NaN : maximum(finite))
    isempty(finite) && @maxlog_warn "No positive value to show on a `$scale` colorbar scale."
    return z_log, (lo, hi)
end

get_plotly_marker(k, def) = get(
    (
        rect = "square",
        xcross = "x",
        x = "x",
        utriangle = "triangle-up",
        dtriangle = "triangle-down",
        star5 = "star-triangle-up",
        vline = "line-ns",
        hline = "line-ew",
    ),
    k,
    def,
)
get_plotly_marker(::PlotsBase.Shapes.Shape, def) = "circle"  # plotly has no custom markers, the series warns about it

# find indices of axes to which the subplot links to
function plotly_link_indices(plt::Plot, sp::Subplot)
    if plt[:link] in (:x, :y, :both)
        x_idx = sp[:xaxis].sps[1][:subplot_index]
        y_idx = sp[:yaxis].sps[1][:subplot_index]
    else
        x_idx = y_idx = sp[:subplot_index]
    end
    return x_idx, y_idx
end

# the Shape constructor will automatically close the shape. since we need it closed,
# we split by NaNs and then construct/destruct the shapes to get the closed coords
function plotly_data(series::Series, letter::Symbol, data)
    axis = series[:subplot][get_attr_symbol(letter, :axis)]

    data = if axis[:ticks] ≡ :native && data ≢ nothing
        plotly_native_data(axis, data)
    else
        data
    end

    return if series[:seriestype] in (:heatmap, :contour, :surface, :wireframe, :mesh3d)
        handle_surface(data)
    else
        plotly_data(data)
    end
end
plotly_data(v) = v ≢ nothing ? collect(v) : v
plotly_data(v::AbstractArray) = v
plotly_data(surf::Surface) = surf.surf
plotly_data(v::AbstractArray{R}) where {R <: Rational} = float(v)

# the center of the first pixel and the size of one, from the edges of an image
function plotly_image_pixels(edges, n)
    d = (last(edges) - first(edges)) / n
    return first(edges) + d / 2, d
end
plotly_rgba(c) = (c = RGBA(c); (round.(Int, 255 .* (red(c), green(c), blue(c)))..., alpha(c)))

plotly_native_data(axis::Axis, a::Surface) = Surface(plotly_native_data(axis, a.surf))
plotly_native_data(axis::Axis, data::AbstractArray) =
if !isempty(axis[:discrete_values])
    map(
        xi -> axis[:discrete_values][searchsortedfirst(axis[:continuous_values], xi)],
        data,
    )
elseif axis[:formatter] in (datetimeformatter, dateformatter, timeformatter)
    plotly_convert_to_datetime(data, axis[:formatter])
else
    data
end

plotly_convert_to_datetime(x::AbstractArray, formatter::Function) =
if formatter == datetimeformatter
    map(xi -> isfinite(xi) ? replace(formatter(xi), "T" => " ") : missing, x)
elseif formatter == dateformatter
    map(xi -> isfinite(xi) ? replace(formatter(xi), "T" => " ") : missing, x)
elseif formatter == timeformatter
    map(xi -> isfinite(xi) ? string(Dates.today(), " ", formatter(xi)) : missing, x)
else
    error(
        "Invalid DateTime formatter. Expected PlotsBase.datetime/date/time formatter but got $formatter",
    )
end

#ensures that a gradient is called if a single color is supplied where a gradient is needed (e.g. if a series recipe defines marker_z)
as_gradient(grad::ColorGradient, α) = grad
as_gradient(grad, α) = cgrad(alpha = α)

# `volume` wants the coordinates of every voxel, not of every axis
function plotly_volume(series::Series, plotattributes_out::KW)
    vol = series[:y]
    xs, ys, zs = map(
        (e, n) -> range(first(e), n == 1 ? first(e) : last(e), n),
        (vol.x_extents, vol.y_extents, vol.z_extents),
        size(vol.v),
    )
    # plotly.js reads the voxels with `x` varying slowest
    inds = vec(permutedims(CartesianIndices(vol.v), (3, 2, 1)))
    plotattributes_out[:type] = "volume"
    plotattributes_out[:x] = [xs[I[1]] for I in inds]
    plotattributes_out[:y] = [ys[I[2]] for I in inds]
    plotattributes_out[:z] = [zs[I[3]] for I in inds]
    plotattributes_out[:value] = vol.v[inds]
    # the isosurfaces must be translucent for the inner ones to show through
    α = series[:fillalpha]
    plotattributes_out[:opacity] = α ≡ nothing ? 0.1 : α
    plotattributes_out[:surface] = KW(:count => 20)
    cg = series[:fillcolor]
    plotattributes_out[:colorscale] = plotly_colorscale(cg isa ColorGradient ? cg : cgrad())
    plotattributes_out[:showscale] = false
    plotattributes_out[:showlegend] = false
    plotly_adjust_hover_label!(plotattributes_out, series[:hover])
    return [merge(plotattributes_out, series[:extra_kwargs])]
end

# plotly.js replaces equal color limits by the range of the data
plotly_clims((lo, hi)) = lo == hi ? (lo - 0.5, hi + 0.5) : (lo, hi)

# get a dictionary representing the series params (plotattributes is the Plots-dict, plotattributes_out is the Plotly-dict)
function plotly_series(plt::Plot, series::Series)
    sp = series[:subplot]
    clims = get_clims(sp, series)

    (st = series[:seriestype]) ≡ :shape && return plotly_series_shapes(plt, series, clims)

    plotattributes_out = KW()

    # these are the axes that the series should be mapped to
    if RecipesPipeline.is3d(sp)
        spidx = length(plt.subplots) > 1 ? sp[:subplot_index] : ""
        plotattributes_out[:xaxis] = "x$spidx"
        plotattributes_out[:yaxis] = "y$spidx"
        plotattributes_out[:zaxis] = "z$spidx"
        plotattributes_out[:scene] = string(plotly_scene(sp))
    else
        x_idx, y_idx = length(plt.subplots) > 1 ? plotly_link_indices(plt, sp) : ("", "")
        plotattributes_out[:xaxis] = "x$(x_idx)"
        plotattributes_out[:yaxis] = "y$(y_idx)"
    end
    plotattributes_out[:showlegend] = should_add_to_legend(series)
    plotly_legendrank!(plotattributes_out, series)

    st ≡ :volume && return plotly_volume(series, plotattributes_out)

    if st ≡ :straightline
        x, y = PlotsBase.straightline_data(series, 100)
        z = series[:z]
    else
        x, y, z = series[:x], series[:y], series[:z]
    end

    x, y, z = (
        plotly_data(series, letter, data) for (letter, data) in zip((:x, :y, :z), (x, y, z))
    )

    plotattributes_out[:name] = series[:label]

    isscatter = st in (:scatter, :scatter3d, :scattergl)
    hasmarker = plotly_hasmarker(series, isscatter)
    hasline = st in (:path, :path3d, :straightline)
    hasfillrange =
        st in (:path, :scatter, :scattergl, :straightline) &&
        (isa(series[:fillrange], AbstractVector) || isa(series[:fillrange], Tuple))

    # only the heatmap `z` is drawn in log space below, hence the colorbar of any other
    # series type stays linear
    plotattributes_out[:colorbar] =
        plotly_colorbar(sp, st ≡ :heatmap ? sp[:colorbar_scale] : :identity)

    if PlotsBase.is_2tuple(clims) && all(!isnan, clims)
        plotattributes_out[:zmin], plotattributes_out[:zmax] = plotly_clims(clims)
    end

    # set the "type"
    if st in (:path, :scatter, :scattergl, :straightline, :path3d, :scatter3d)
        return plotly_series_segments(series, plotattributes_out, x, y, z, clims)

    elseif st ≡ :heatmap
        x, y = PlotsBase.heatmap_edges(x, sp[:xaxis][:scale], y, sp[:yaxis][:scale], reverse(size(z)))
        plotattributes_out[:type] = "heatmap"
        plotattributes_out[:x], plotattributes_out[:y], plotattributes_out[:z] = x, y, z
        series[:interpolate] && (plotattributes_out[:zsmooth] = "best")
        if (scale = sp[:colorbar_scale]) ∈ _log_scales
            z_log, loglims = plotly_z_log_scaled(scale, z, clims)
            plotattributes_out[:z] = z_log
            all(isfinite, loglims) &&
                ((plotattributes_out[:zmin], plotattributes_out[:zmax]) = plotly_clims(loglims))
            if series[:hover] ≡ nothing  # keep the original values in the hover label
                plotattributes_out[:text] = z
                plotattributes_out[:hovertemplate] =
                    "x: %{x}<br>y: %{y}<br>z: %{text}<extra></extra>"
            end
        end
        plotattributes_out[:colorscale] =
            plotly_colorscale(series[:fillcolor], PlotsBase.uniform_fillalpha(series))
        plotattributes_out[:showscale] = hascolorbar(sp)

    elseif st ≡ :contour
        filled = isfilledcontour(series)
        plotattributes_out[:type] = "contour"
        plotattributes_out[:x], plotattributes_out[:y], plotattributes_out[:z] = x, y, z
        plotattributes_out[:contours] = KW(
            :coloring => filled ? "fill" : "lines",
            :showlabels => DataSeries.contour_value_labels(series, "Plotly"),
        )
        # 12 is the font size of plotly.js
        (fonts = get_category_scaling(series, :fonts)) == 1 || (plotattributes_out[:contours][:labelfont] = KW(:size => 12fonts))
        plotattributes_out[:line] = KW(:width => get_category_scaling(series, :lines) * series[:linewidth], :dash => string(get_linestyle(series)))
        # Plotly does not support arbitrary sets of contours
        # (https://github.com/plotly/plotly.js/issues/4503)
        # so we distinguish AbstractRanges and AbstractVectors
        let levels = series[:levels]
            if levels isa AbstractRange
                plotattributes_out[:contours][:start] = first(levels)
                plotattributes_out[:contours][:end] = last(levels)
                plotattributes_out[:contours][:size] = step(levels)
            elseif levels isa AVec
                levels_range =
                    range(first(levels), stop = last(levels), length = length(levels))
                plotattributes_out[:contours][:start] = first(levels_range)
                plotattributes_out[:contours][:end] = last(levels_range)
                plotattributes_out[:contours][:size] = step(levels_range)
                @maxlog_warn """
                setting arbitrary contour levels with Plotly backend is not supported;
                use a range to set equally-spaced contours or an integer to set the
                approximate number of contours with the keyword `levels`.
                Setting levels to $(levels_range)
                """
            elseif levels isa Integer
                plotattributes_out[:ncontours] = levels + 2
            end
        end
        plotattributes_out[:colorscale] =
            plotly_colorscale(series[:linecolor], series[:linealpha])
        plotattributes_out[:showscale] = hascolorbar(sp) && hascolorbar(series)

    elseif st in (:surface, :wireframe)
        plotattributes_out[:type] = "surface"
        if ndims(z) ≠ 2 || any(a -> ndims(a) ≠ 1 && size(a) ≠ size(z), (x, y))
            throw(ArgumentError("Plotly draws a $st from a matrix `z`, with `x` and `y` as vectors or matrices of its size"))
        end
        plotattributes_out[:x], plotattributes_out[:y], plotattributes_out[:z] = x, y, z
        if st ≡ :wireframe
            plotattributes_out[:hidesurface] = true
            wirelines = KW(
                :show => true,
                :color =>
                    rgba_string(plot_color(series[:linecolor], series[:linealpha])),
                :highlightwidth => get_category_scaling(series, :lines) * series[:linewidth],
                :width => clamp(get_category_scaling(series, :lines) * series[:linewidth], 1, 16),  # the range plotly.js takes
            )
            plotattributes_out[:contours] =
                KW(:x => wirelines, :y => wirelines, :z => wirelines)
            plotattributes_out[:showscale] = false
        else
            plotattributes_out[:colorscale] =
                plotly_colorscale(series[:fillcolor], series[:fillalpha])
            plotattributes_out[:opacity] = series[:fillalpha]
            if series[:fill_z] ≢ nothing
                plotattributes_out[:surfacecolor] = handle_surface(series[:fill_z])
                all(isfinite, clims) && ((plotattributes_out[:cmin], plotattributes_out[:cmax]) = plotly_clims(clims))
            end
            plotattributes_out[:showscale] = hascolorbar(sp)
        end
    elseif st ≡ :mesh3d
        plotattributes_out[:type] = "mesh3d"
        plotattributes_out[:x], plotattributes_out[:y], plotattributes_out[:z] = x, y, z
        fill_z = series[:fill_z]
        face = nothing  # the polygon of each triangle
        nfaces = 0  # of the polygons in `connections`

        if series[:connections] ≢ nothing
            if typeof(series[:connections]) <: Tuple{Array, Array, Array}
                # 0-based indexing
                i, j, k = series[:connections]
                if !(length(i) == length(j) == length(k))
                    throw(
                        ArgumentError(
                            "Argument connections must consist of equally sized arrays.",
                        ),
                    )
                end
                plotattributes_out[:i] = i
                plotattributes_out[:j] = j
                plotattributes_out[:k] = k
                face = eachindex(i)
                nfaces = length(i)
            elseif series[:connections] isa AbstractVector{<:Tuple{Vararg{Integer}}}
                # 1-based indexing, polygons split into triangles fanning out from their first corner
                cns = series[:connections]
                tris = [(c[1], c[n], c[n + 1]) .- 1 for c in cns for n in 2:(length(c) - 1)]
                plotattributes_out[:i] = getindex.(tris, 1)
                plotattributes_out[:j] = getindex.(tris, 2)
                plotattributes_out[:k] = getindex.(tris, 3)
                face = [m for (m, c) in enumerate(cns) for _ in 3:length(c)]
                nfaces = length(cns)
                fill_z ≡ nothing || PlotsBase.mesh3d_by_vertex(series, nfaces) || (fill_z = fill_z[face])
            else
                throw(
                    ArgumentError(
                        "Argument connections has to be either a tuple of three arrays (0-based indexing)
                         or an AbstractVector of tuples (1-based indexing).",
                    ),
                )
            end
        end
        plotattributes_out[:colorscale] =
            plotly_colorscale(series[:fillcolor], series[:fillalpha])
        plotattributes_out[:opacity] = series[:fillalpha]
        if fill_z ≢ nothing
            # a value for each triangle or vertex
            plotattributes_out[:intensity] = fill_z
            plotattributes_out[:intensitymode] = PlotsBase.mesh3d_by_vertex(series, nfaces) ? "vertex" : "cell"
            plotattributes_out[:cmin], plotattributes_out[:cmax] = plotly_clims(clims)
        elseif series[:fillcolor] isa AVec && face ≢ nothing
            plotattributes_out[:facecolor] = map(m -> rgba_string(plot_color(get_fillcolor(series, m), get_fillalpha(series, m))), face)
        else
            plotattributes_out[:color] = rgba_string(plot_color(get_fillcolor(series, 1), get_fillalpha(series, 1)))
        end
        plotattributes_out[:showscale] = hascolorbar(sp)
    elseif st ≡ :image
        plotattributes_out[:type] = "image"
        plotattributes_out[:colormodel] = "rgba"
        plotattributes_out[:z] = [plotly_rgba.(row) for row in eachrow(z)]
        plotattributes_out[:x0], plotattributes_out[:dx] = plotly_image_pixels(x, size(z, 2))
        plotattributes_out[:y0], plotattributes_out[:dy] = plotly_image_pixels(y, size(z, 1))
    else
        @maxlog_warn "Plotly: seriestype $st isn't supported."
        return KW()
    end

    if st in (:surface, :mesh3d) && series[:lighting] ≢ true
        # a dictionary is passed on to plotly
        plotattributes_out[:lighting] = if series[:lighting] ≡ false
            KW(:ambient => 1, :diffuse => 0, :specular => 0, :fresnel => 0)
        else
            series[:lighting]
        end
    end

    # add "marker"
    if hasmarker
        inds = eachindex(x)
        plotattributes_out[:marker] = KW(
            :symbol =>
                get_plotly_marker(series[:markershape], string(series[:markershape])),
            # :opacity => series[:markeralpha],
            :size => 2get_category_scaling(series, :markers) * _cycle(series[:markersize], inds),
            :color => rgba_string.(
                plot_color.(get_markercolor.(series, inds), get_markeralpha.(series, inds)),
            ),
            :line => KW(
                :color => rgba_string.(
                    plot_color.(
                        get_markerstrokecolor.(series, inds),
                        get_markerstrokealpha.(series, inds),
                    ),
                ),
                :width => get_category_scaling(series, :lines) * _cycle(series[:markerstrokewidth], inds),
            ),
        )
    end

    plotly_polar!(plotattributes_out, series)
    plotly_adjust_hover_label!(plotattributes_out, series[:hover])

    return [merge(plotattributes_out, series[:extra_kwargs])]
end

function plotly_colorbar(sp::Subplot, scale::Symbol = :identity)
    x_domain, y_domain = plotly_domain(sp)
    fonts, lines = get_category_scaling(sp, :fonts), get_category_scaling(sp, :lines)
    plot_attribute = KW(
        :title => KW(
            :text => sp[:colorbar_title],
            :font => plotly_font(colorbartitlefont(sp); scale = fonts),
        ),
        :tickfont => plotly_font(colorbartickfont(sp); scale = fonts),
        :tickangle => -sp[:colorbar_tick_font_rotation],
    )

    side = plotly_colorbar_side(sp)
    horizontal = side in (:top, :bottom)
    along, across = horizontal ? (x_domain, y_domain) : (y_domain, x_domain)
    room = plotly_axis_width(sp, side)
    position = side in (:left, :bottom) ? across[1] - room : across[2] + room
    plot_attribute[:len] = diff(along)[1]
    if horizontal
        plot_attribute[:orientation] = "h"
        plot_attribute[:title][:side] = "top"
        plot_attribute[:x], plot_attribute[:y] = Statistics.mean(along), position
        plot_attribute[:yanchor] = side ≡ :top ? "bottom" : "top"
    else
        plot_attribute[:x], plot_attribute[:y] = position, Statistics.mean(along)
        side ≡ :left && (plot_attribute[:xanchor] = "right")
    end

    # tick marks
    tick_color, tick_width = colorbar_tick_line(sp)
    if tick_width ≢ :auto
        plot_attribute[:tickwidth] = lines * tick_width
        plot_attribute[:tickcolor] = rgba_string(plot_color(tick_color))
    elseif lines != 1
        plot_attribute[:tickwidth] = lines
    end

    # bar size, given as a fraction of the plot area
    len, thickness = sp[:colorbar_height], sp[:colorbar_width]
    horizontal && ((len, thickness) = (thickness, len))
    len ≡ :auto || (plot_attribute[:len] *= len)
    if thickness ≢ :auto
        plot_attribute[:thicknessmode] = "fraction"
        plot_attribute[:thickness] = thickness * diff(across)[1]
    end

    # border around the bar
    border_color, border_width = colorbar_border(sp)
    if border_width ≢ :auto
        plot_attribute[:outlinewidth] = lines * border_width
        plot_attribute[:outlinecolor] = rgba_string(plot_color(border_color))
    elseif lines != 1
        plot_attribute[:outlinewidth] = lines
    end

    if !_has_ticks(sp[:colorbar_ticks])
        plot_attribute[:ticks] = ""
        plot_attribute[:showticklabels] = false
    elseif (log_scaled = scale ∈ _log_scales) ||
            sp[:colorbar_ticks] ∉ (:auto, :native, true) ||
            sp[:colorbar_formatter] ≢ :auto
        # plotly labels the ticks itself unless we hand it both values and labels, which is
        # what a custom `colorbar_ticks` or `colorbar_formatter` asks for
        ticks_vals, ticks_labels = get_colorbar_ticks(sp)
        if log_scaled
            # the bar is drawn in log space, so place the ticks there too, keeping the
            # labels reading the data values and dropping what cannot be transformed
            sf = RecipesPipeline.scale_func(scale)
            keep = map(t -> t > 0 && isfinite(sf(t)), ticks_vals)
            isempty(ticks_labels) || (ticks_labels = ticks_labels[keep])
            ticks_vals = map(sf, ticks_vals[keep])
        end
        if !isempty(ticks_vals)
            plot_attribute[:tickmode] = "array"
            plot_attribute[:tickvals] = ticks_vals
            isempty(ticks_labels) || (plot_attribute[:ticktext] = ticks_labels)
        end
    end
    return plot_attribute
end

function plotly_series_shapes(plt::Plot, series::Series, clims)
    segments = collect(series_segments(series, series[:seriestype]; check = true))
    plotattributes_outs = map(i -> KW(), 1:length(segments))

    # these are the axes that the series should be mapped to
    x_idx, y_idx = plotly_link_indices(plt, series[:subplot])
    plotattributes_base = KW(
        :xaxis => "x$(x_idx)",
        :yaxis => "y$(y_idx)",
        :name => series[:label],
        :legendgroup => series[:label],
        :colorbar => plotly_colorbar(series[:subplot]),
    )

    x, y = (
        plotly_data(series, letter, data) for
            (letter, data) in zip((:x, :y), PlotsBase.shape_data(series, 100))
    )

    for (k, segment) in enumerate(segments)
        i, rng = segment.attr_index, segment.range
        length(rng) < 2 && continue

        # to draw polygons, we actually draw lines with fill
        plotattributes_out = merge(
            plotattributes_base,
            KW(
                :type => "scatter",
                :mode => "lines",
                :x => vcat(x[rng], x[rng[1]]),
                :y => vcat(y[rng], y[rng[1]]),
                :fill => "tozeroy",
                :fillcolor => rgba_string(
                    plot_color(get_fillcolor(series, clims, i), get_fillalpha(series, i)),
                ),
            ),
        )
        plotattributes_out[:line] = KW(
            :color => rgba_string(
                plot_color(get_linecolor(series, clims, i), get_linealpha(series, i)),
            ),
            :width => get_category_scaling(series, :lines) * get_linewidth(series, i),
            :dash => string(get_linestyle(series, i)),
        )
        plotattributes_out[:showlegend] = k == 1 ? should_add_to_legend(series) : false
        plotly_legendrank!(plotattributes_out, series)
        plotly_polar!(plotattributes_out, series)
        plotly_adjust_hover_label!(plotattributes_out, _cycle(series[:hover], i))
        plotattributes_outs[k] = merge(plotattributes_out, series[:extra_kwargs])
    end
    if series[:fill_z] ≢ nothing
        push!(plotattributes_outs, plotly_colorbar_hack(series, plotattributes_base, :fill))
    elseif series[:line_z] ≢ nothing
        push!(plotattributes_outs, plotly_colorbar_hack(series, plotattributes_base, :line))
    elseif series[:marker_z] ≢ nothing
        push!(
            plotattributes_outs,
            plotly_colorbar_hack(series, plotattributes_base, :marker),
        )
    end
    return plotattributes_outs
end

# markers that vary from point to point split a scatter into a trace a point, which plotly draws much
# faster as one trace taking the marker attributes per point
function plotly_merge_points(traces)
    allequal(get.(traces, :hoverinfo, nothing)) || return traces
    data = haskey(first(traces), :x) ? (:x, :y, :z) : (:theta, :r)
    n = map(t -> length(t[first(data)]), traces)
    per_point(f) = (v = map(f, traces); allequal(v) ? first(v) : reduce(vcat, fill.(v, n)))
    merged = copy(first(traces))
    foreach(k -> haskey(merged, k) && (merged[k] = reduce(vcat, [t[k] for t in traces])), data)
    if haskey(merged, :text)
        texts = map(traces, n) do t, m
            # one text stands for all points of its trace
            t[:text] isa AbstractVector ? t[:text] : fill(t[:text], m)
        end
        merged[:text] = reduce(vcat, texts)
    end
    merged[:marker] = merge(
        merged[:marker],
        KW(
            :symbol => per_point(t -> t[:marker][:symbol]),
            :opacity => 1,  # plotly lowers the opacity of markers of varying size
            :size => per_point(t -> t[:marker][:size]),
            :color => per_point(t -> t[:marker][:color]),
            :line => KW(
                :color => per_point(t -> t[:marker][:line][:color]),
                :width => per_point(t -> t[:marker][:line][:width]),
            ),
        ),
    )
    return [merged]
end

# plotly draws a `:vline` marker of size 0, as the caps of error bars with `errorbar_capsize = 0`
plotly_hasmarker(series, isscatter) = isscatter || series[:markershape] ≢ :none && any(>(0), series[:markersize])

function plotly_series_segments(series::Series, plotattributes_base::KW, x, y, z, clims)
    st = series[:seriestype]
    sp = series[:subplot]
    isscatter = st in (:scatter, :scatter3d, :scattergl)
    hasmarker = plotly_hasmarker(series, isscatter)
    hasline = st in (:path, :path3d, :straightline)
    fr = series[:fillrange]
    # a polar trace only fills its own outline, so take the outline out to the fill range and back
    if ispolar(sp) && fr isa Union{Real, AbstractVector} && fr ≢ false
        fr = (fr ≡ true ? 0 : fr, y)
    end
    tozero = fr ≡ true || fr == 0
    hasfillrange =
        st in (:path, :scatter, :scattergl, :straightline) &&
        (fr isa Union{AbstractVector, Tuple} || fr isa Real && !tozero)

    segments = collect(series_segments(series, st))
    plotattributes_outs = fill(KW(), (hasfillrange ? 2 : 1) * length(segments))

    needs_scatter_fix = !isscatter && hasmarker && !any(isnan, y) && length(segments) > 1

    for (k, segment) in enumerate(segments)
        i, rng = segment.attr_index, segment.range

        plotattributes_out = deepcopy(plotattributes_base)
        plotattributes_out[:showlegend] = k == 1 ? should_add_to_legend(series) : false
        plotattributes_out[:legendgroup] = series[:label]

        # set the type
        if st in (:path, :scatter, :scattergl, :straightline)
            plotattributes_out[:type] = st ≡ :scattergl ? "scattergl" : "scatter"
            plotattributes_out[:mode] = if hasmarker
                hasline ? "lines+markers" : "markers"
            else
                hasline ? "lines" : "none"
            end
            if tozero || fr isa Tuple
                plotattributes_out[:fill] = "tozeroy"
                plotattributes_out[:fillcolor] = rgba_string(
                    plot_color(get_fillcolor(series, clims, i), get_fillalpha(series, i)),
                )
            elseif typeof(series[:fillrange]) <: Union{AbstractVector{<:Real}, Real}
                plotattributes_out[:fill] = "tonexty"
                plotattributes_out[:fillcolor] = rgba_string(
                    plot_color(get_fillcolor(series, clims, i), get_fillalpha(series, i)),
                )
            elseif !(series[:fillrange] in (false, nothing))
                @maxlog_warn "fillrange ignored... plotly only supports filling to zero and to a vector of values. fillrange: $(series[:fillrange])"
            end
            plotattributes_out[:x], plotattributes_out[:y] = x[rng], y[rng]

        elseif st in (:path3d, :scatter3d)
            plotattributes_out[:type] = "scatter3d"
            plotattributes_out[:mode] = if hasmarker
                hasline ? "lines+markers" : "markers"
            else
                hasline ? "lines" : "none"
            end
            plotattributes_out[:x], plotattributes_out[:y], plotattributes_out[:z] =
                x[rng], y[rng], z[rng]
        end

        # add "marker"
        if hasmarker
            mcolor = rgba_string(
                plot_color(get_markercolor(series, clims, i), get_markeralpha(series, i)),
            )
            mcolor_next = if (mz = series[:marker_z]) ≢ nothing && i < length(mz)
                plot_color(
                    get_markercolor(series, clims, i + 1),
                    get_markeralpha(series, i + 1),
                ) |> rgba_string
            else
                mcolor
            end
            # plotly draws `:vline` and `:hline` with their outline only, which takes the marker color as on the other backends
            stroke(j, mc) = _cycle(series[:markershape], j) in (:vline, :hline) ? mc :
                rgba_string(plot_color(get_markerstrokecolor(series, j), get_markerstrokealpha(series, j)))
            lcolor, lcolor_next = stroke(i, mcolor), stroke(i + 1, mcolor_next)

            plotattributes_out[:marker] = KW(
                :symbol => get_plotly_marker(
                    _cycle(series[:markershape], i),
                    string(_cycle(series[:markershape], i)),
                ),
                # :opacity => needs_scatter_fix ? [1, 0] : 1,
                :size => 2get_category_scaling(series, :markers) * _cycle(series[:markersize], i),
                :color => needs_scatter_fix ? [mcolor, mcolor_next] : mcolor,
                :line => KW(
                    :color => needs_scatter_fix ? [lcolor, lcolor_next] : lcolor,
                    :width => get_category_scaling(series, :lines) * _cycle(series[:markerstrokewidth], i),
                ),
            )
        end

        # add "line"
        if hasline
            plotattributes_out[:line] = KW(
                :color => rgba_string(
                    plot_color(get_linecolor(series, clims, i), get_linealpha(series, i)),
                ),
                :width => get_category_scaling(series, :lines) * get_linewidth(series, i),
                :shape => "linear",
                :dash => string(get_linestyle(series, i)),
            )
        end

        plotly_adjust_hover_label!(plotattributes_out, _cycle(series[:hover], rng))

        if hasfillrange
            # if hasfillrange is true, return two dictionaries (one for original
            # series, one for series being filled to) instead of one
            plotattributes_out_fillrange = deepcopy(plotattributes_out)
            plotattributes_out_fillrange[:showlegend] = false
            get!(plotattributes_out_fillrange, :line, KW())[:width] = 0
            plotattributes_out_fillrange[:mode] = "lines"
            delete!(plotattributes_out_fillrange, :marker)
            # an infinite fillrange goes to the edge of the plot area
            edge = PlotsBase.fill_edge(sp, :y, axis_limits(sp, :y))
            if !isa(fr, Tuple)
                plotattributes_out_fillrange[:y] = edge.(_cycle(fr, rng))
                plotattributes_out_fillrange[:hoverinfo] = "skip"
                delete!(plotattributes_out_fillrange, :fill)
                delete!(plotattributes_out_fillrange, :fillcolor)
            else
                # if fillrange is a tuple with upper and lower limit, plotattributes_out_fillrange
                # is the series that will do the filling
                plotattributes_out_fillrange[:x], plotattributes_out_fillrange[:y] =
                    PlotsBase.concatenate_fillrange(x[rng], map(f -> edge.(_cycle(f, rng)), fr))
                plotattributes_out_fillrange[:fill] = "toself"
                delete!(plotattributes_out, :fill)
                delete!(plotattributes_out, :fillcolor)
                # the legend shows the fill when the line can't be seen
                if get_linealpha(series, i) == 0 || get_linewidth(series, i) == 0
                    plotattributes_out_fillrange[:showlegend] = plotattributes_out[:showlegend]
                    plotattributes_out[:showlegend] = false
                end
            end

            plotattributes_outs[(2k - 1):(2k)] =
                [plotattributes_out_fillrange, plotattributes_out]
        else
            plotattributes_outs[k] = plotattributes_out
        end
        j = hasfillrange ? 2k : k
        foreach(t -> plotly_polar!(t, series), view(plotattributes_outs, (hasfillrange ? j - 1 : j):j))
        plotattributes_outs[j] = merge(plotattributes_outs[j], series[:extra_kwargs])
    end
    isscatter && !hasfillrange && length(segments) > 1 &&
        (plotattributes_outs = plotly_merge_points(plotattributes_outs))

    # the markers of a path of steps are a series of their own, so a trace without points shows them in the legend
    if (msh = _cycle(get(series.plotattributes, :legend_markershape, :none), 1)) ≢ :none &&
            (j = findfirst(d -> get(d, :showlegend, false), plotattributes_outs)) ≢ nothing
        key = deepcopy(plotattributes_outs[j])
        plotattributes_outs[j][:showlegend] = false
        foreach(k -> haskey(key, k) && (key[k] = [nothing]), (:x, :y, :r, :theta))
        key[:mode] = "lines+markers"
        mc = rgba_string(plot_color(get_markercolor(series, clims, 1), get_markeralpha(series, 1)))
        key[:marker] = KW(
            :symbol => get_plotly_marker(msh, string(msh)),
            :size => 2get_category_scaling(series, :markers) * first(series[:markersize]),
            :color => mc,
            :line => KW(
                :color => msh in (:vline, :hline) ? mc : rgba_string(plot_color(get_markerstrokecolor(series, 1), get_markerstrokealpha(series, 1))),
                :width => get_category_scaling(series, :lines) * first(series[:markerstrokewidth]),
            ),
        )
        insert!(plotattributes_outs, j + 1, key)
    end

    if series[:line_z] ≢ nothing
        push!(plotattributes_outs, plotly_colorbar_hack(series, plotattributes_base, :line))
    elseif series[:fill_z] ≢ nothing
        push!(plotattributes_outs, plotly_colorbar_hack(series, plotattributes_base, :fill))
    elseif series[:marker_z] ≢ nothing
        push!(
            plotattributes_outs,
            plotly_colorbar_hack(series, plotattributes_base, :marker),
        )
    end

    return plotattributes_outs
end

function plotly_colorbar_hack(series::Series, plotattributes_base::KW, sym::Symbol)
    plotattributes_out = deepcopy(plotattributes_base)
    cmin, cmax = get_clims(series[:subplot])
    plotattributes_out[:showlegend] = false
    plotattributes_out[:type] = RecipesPipeline.is3d(series) ? :scatter3d : :scatter
    plotattributes_out[:hoverinfo] = :none
    plotattributes_out[:mode] = :markers
    plotattributes_out[:x], plotattributes_out[:y] = first(series[:x], 1), first(series[:y], 1)
    if RecipesPipeline.is3d(series)
        plotattributes_out[:z] = first(series[:z], 1)
    end
    # zrange = zmax == zmin ? 1 : zmax - zmin # if all marker_z values are the same, plot all markers same color (avoids division by zero in next line)
    plotattributes_out[:marker] = KW(
        :size => 1.0e-10,
        :opacity => 1.0e-10,
        :color => [0.5],
        :cmin => cmin,
        :cmax => cmax,
        :colorscale => plotly_colorscale(series[Symbol("$(sym)color")], 1),
        :showscale => hascolorbar(series[:subplot]),
        # plotly takes the colorbar of a scatter trace from its marker
        :colorbar => plotattributes_base[:colorbar],
    )
    plotly_polar!(plotattributes_out, series)
    return plotattributes_out
end

plotly_polar!(plotattributes_out::KW, series::Series) =
if ispolar(series[:subplot])  # convert polar plots x/y to theta/radius
    # a polar trace has no `tozeroy`
    get(plotattributes_out, :fill, nothing) == "tozeroy" && (plotattributes_out[:fill] = "toself")
    theta, r = pop!(plotattributes_out, :x), pop!(plotattributes_out, :y)
    plotattributes_out[:theta] = rad2deg.(theta)
    plotattributes_out[:r] = r
    plotattributes_out[:type] = :scatterpolar
    plotattributes_out[:subplot] = plotly_polar_name(series[:subplot])
end

# plotly names the first polar subplot "polar", not "polar1"
plotly_polar_name(sp::Subplot) = "polar$(sp[:subplot_index] == 1 ? "" : sp[:subplot_index])"

# plotly places layout annotations on cartesian axes only, so those in polar coordinates are text traces
function plotly_polar_annotations(sp::Subplot)
    anns = Any[locate_annotation(sp, ann...) for ann in sp[:annotations] if length(ann) == 3]
    for series in series_list(sp), (x, y, str, fnt) in EachAnn(series[:series_annotations], series[:x], series[:y])
        push!(anns, (x, y, PlotText(str, fnt)))
    end
    return map(anns) do (θ, r, ptxt)
        # `textposition` says on which side of the point the text goes, the opposite of an alignment
        vside = ptxt.font.valign ≡ :top ? "bottom" : ptxt.font.valign ≡ :bottom ? "top" : "middle"
        hside = ptxt.font.halign ≡ :left ? "right" : ptxt.font.halign ≡ :right ? "left" : "center"
        KW(
            :type => :scatterpolar,
            :mode => :text,
            :theta => [rad2deg(θ)],
            :r => [r],
            :text => [ptxt.str],
            :textfont => plotly_font(ptxt.font),
            :textposition => "$vside $hside",
            :subplot => plotly_polar_name(sp),
            :cliponaxis => false,
            :showlegend => false,
            :hoverinfo => :skip,
        )
    end
end

function plotly_adjust_hover_label!(plotattributes_out::KW, hover)
    if hover ≡ nothing
        return
    elseif all(in([:none, false]), hover)
        plotattributes_out[:hoverinfo] = "none"
    elseif any(!isnothing, hover)
        plotattributes_out[:hoverinfo] = "text"
        plotattributes_out[:text] = hover
    end
    return nothing
end

# the series of each subplot in its drawing order, set by `z_order`, in the places which they take among those of the plot
function plotly_drawing_order(plt::Plot)
    queues = Dict(sp => Iterators.Stateful(series_list(sp)) for sp in plt.subplots)
    return Series[popfirst!(queues[series[:subplot]]) for series in plt.series_list]
end

# get a list of dictionaries, each representing the series params
function plotly_series(plt::Plot)
    series_traces = mapreduce(vcat, plotly_drawing_order(plt); init = KW[]) do series
        traces = plotly_series(plt, series)
        (name = plotly_legend_name(series[:subplot])) == "legend" || foreach(t -> t[:legend] = name, traces)
        traces
    end
    foreach(sp -> ispolar(sp) && append!(series_traces, plotly_polar_annotations(sp)), plt.subplots)
    return series_traces
end

# JSON.jl 1.x throws for the values json lacks, where 0.21 wrote `null`
const _json_kw = if pkgversion(JSON) < v"1"
    (;)
else
    (; allownan = true, nan = "null", inf = "null", ninf = "null")
end

plotly_json(x) = JSON.json(x; _json_kw...)

# `</script>` or `<!--` in a label would end the script or hide the rest of it
plotly_js(x) = replace(plotly_json(x), "</" => "<\\/", "<!--" => "\\u003c!--")

# get json string for a list of dictionaries, each representing the series params
plotly_series_json(plt::Plot) = plotly_js(plotly_series(plt))

# ----------------------------------------------------------------

html_head(plt::Plot{PlotlyBackend}) = plotly_html_head(plt)
html_body(plt::Plot{PlotlyBackend}) = plotly_html_body(plt)

plotly_url() = if (fn = PlotsBase._plotly_local_file_path[]) ≡ nothing
    PlotsBase._plotly_cdn_url
else
    # a page can not import a `file://` url
    "data:text/javascript;base64,$(Base64.base64encode(read(fn)))"
end

const _mathjax_cdn_url = "https://cdn.jsdelivr.net/npm/mathjax@3.2.2/es5/tex-svg-full.js"

function plotly_html_head(plt::Plot)
    file = get(plt[:extra_plot_kwargs], :include_mathjax, "")
    return file in ("", "cdn") ? "" : "<script src=\"file://$file\"></script>"
end

function plotly_html_body(plt, style = nothing)
    responsive = style ≡ nothing && get(plt[:extra_plot_kwargs], :responsive, false)
    if style ≡ nothing
        w, h = plt[:size]
        width = responsive ? "100%" : "$(w)px"
        style = "width:$width;height:$(h)px;"
    end

    unique_tag = "id_$(replace(string(UUIDs.uuid4()), '-' => '_'))"
    mathjax = get(plt[:extra_plot_kwargs], :include_mathjax, "") == "cdn" ?
        "if (window.MathJax == null) await import('$_mathjax_cdn_url')" : ""

    # the plots of a page load the libraries one after the other, since these are globals.
    # with an AMD loader on the page, as in classic Jupyter, plotly registers there instead of defining a global
    return """
        <div id=\"$unique_tag\" style=\"$style\"></div>
        <script type="module">
        window.plotsjl_loading = (window.plotsjl_loading ?? Promise.resolve()).catch(() => {}).then(async () => {
            $mathjax
            if (window.Plotly == null) {
                const url = '$(plotly_url())'
                if (window.define?.amd && window.requirejs)
                    window.Plotly = await new Promise((resolve, reject) => window.requirejs([url], resolve, reject))
                else
                    await import(url)
            }
        })
        await window.plotsjl_loading
        $(js_body(plt, unique_tag; responsive))
        </script>
    """
end

function js_body(plt::Plot, unique_tag; responsive = false)
    layout = plotly_layout(plt)
    config = ""
    if responsive
        # plotly only fills the width of the div when the layout has none
        delete!(layout, :width)
        config = ", {responsive: true}"
    end
    return "Plotly.newPlot('$unique_tag', $(plotly_series_json(plt)), $(plotly_js(layout))$config);"
end

# one `write`, since `JSON.print` to a file is slow with its many small ones
plotly_show_js(io::IO, plot::Plot) =
    write(io, plotly_json(Dict(:data => plotly_series(plot), :layout => plotly_layout(plot))))

# ----------------------------------------------------------------

Base.showable(::MIME"application/prs.juno.plotpane+html", plt::Plot{PlotlyBackend}) = true  # COV_EXCL_LINE

PlotsBase._show(io::IO, ::MIME"application/vnd.plotly.v1+json", plot::Plot{PlotlyBackend}) =
    plotly_show_js(io, plot)

PlotsBase._show(io::IO, ::MIME"text/html", plt::Plot{PlotlyBackend}) =
    write(io, PlotsBase.embeddable_html(plt))

PlotsBase._display(plt::Plot{PlotlyBackend}) = PlotsBase.standalone_html_window(plt)  # COV_EXCL_LINE

end
