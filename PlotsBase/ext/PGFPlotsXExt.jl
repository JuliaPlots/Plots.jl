module PGFPlotsXExt

import PlotsBase:
    PlotsBase, PrecompileTools, RecipesPipeline, PlotUtils, pgfx_sanitize_string, Plot
import LaTeXStrings: LaTeXString
import Printf: @sprintf

import Latexify
import Contour  # PGFPlotsX extension
import Colors  # PGFPlotsX extension
import PGFPlotsX

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Subplots
using PlotsBase.Surfaces
using PlotsBase.Commons
using PlotsBase.Colors
using PlotsBase.Shapes
using PlotsBase.Arrows
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Ticks
using PlotsBase.Axes

struct PGFPlotsXBackend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static PGFPlotsXBackend pgfplotsx

const _pgfplotsx_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :annotation_font_rotation,
        :annotation_font_halign,
        :annotation_font_size,
        :annotation_font_family,
        :annotation_font_color,
        Commons._font_weight_attrs...,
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
        :line,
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
        :colorbar_title_font_size,
        :colorbar_title_font_color,
        :colorbar_title_font_rotation,
        :colorbar_scale,
        :colorbar_ticks,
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
        :fill,
        :fill_z,
        :line_z,
        :marker_z,
        :levels,
        :legend_column,
        :legend_order,
        :legend_title,
        :legend_title_font_color,
        :legend_title_font_size,
        :ribbon,
        :quiver,
        :orientation,
        :overwrite_figure,
        :polar,
        :plot_title,
        :plot_title_font_color,
        :plot_title_font_rotation,
        :plot_title_font_size,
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
        :aspect_ratio,
        :normalize,
        :weights,
        :inset_subplots,
        :bar_width,
        :arrow,
        :framestyle,
        :tick_direction,
        :thickness_scaling,
        :scaling,
        :camera,
        :contour_labels,
        :interpolate,
        :connections,
        :thickness_scaling,
        :axis,
        :draw_arrow,
        :minorgrid,
        :minorgridalpha,
        :minorgridlinewidth,
        :minorgridstyle,
        :minorticks,
        :mirror,
        :rotation,
        :showaxis,
        :tick_font_rotation,
        :draw_arrow,
    ]
)
const _pgfplotsx_seriestypes = [
    :path,
    :scatter,
    :straightline,
    :path3d,
    :scatter3d,
    :surface,
    :wireframe,
    :heatmap,
    :mesh3d,
    :contour,
    :contour3d,
    :quiver,
    :shape,
    :steppre,
    :stepmid,
    :steppost,
    :ysticks,
    :xsticks,
]
const _pgfplotsx_styles = [:auto, :solid, :dash, :dot, :dashdot, :dashdotdot]
const _pgfplotsx_markers = [
    :none,
    :auto,
    :circle,
    :rect,
    :diamond,
    :utriangle,
    :dtriangle,
    :ltriangle,
    :rtriangle,
    :cross,
    :xcross,
    :x,
    :+,
    :star5,
    :star6,
    :pentagon,
    :hline,
    :vline,
]
const _pgfplotsx_scales = [:identity, :ln, :log2, :log10]
# the options `:omit => :theme` leaves out at each level
const _pgfplotsx_theme_options = (
    plot = ("show background rectangle", "/tikz/background rectangle/.style"),
    subplot = ("color", "draw opacity", "opacity", "fill", "fill opacity", "text", "text opacity", "font", "line width", "solid"),
    series = ("color", "pattern color", "line width", "solid", "mark size", "legend image code/.code"),
)
PlotsBase.is_marker_supported(::PGFPlotsXBackend, shape::Shape) = true  # COV_EXCL_LINE
# any other keyword goes on to pgfplots
PlotsBase.is_extra_kwarg_supported(::PGFPlotsXBackend, k) = true  # COV_EXCL_LINE

# additional constants
const _pgfplotsx_series_ids = KW()

const Options = PGFPlotsX.Options
const Table = PGFPlotsX.Table

Base.@kwdef mutable struct PGFPlotsXPlot
    is_created::Bool = false
    was_shown::Bool = false
    the_plot::PGFPlotsX.TikzDocument = PGFPlotsX.TikzDocument()
    function PGFPlotsXPlot(is_created, was_shown, the_plot)
        pgfx_plot = new(is_created, was_shown, the_plot)
        # for symbols such as `ℝ` in labels, unless a custom preamble has a math font with them
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\ifdefined\\mathbb\\else\\usepackage{amssymb}\\fi")
        # tikz libraries
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\usetikzlibrary{arrows.meta}")
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\usetikzlibrary{backgrounds}")
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\usetikzlibrary{patterns}")
        # pgfplots libraries
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\usepgfplotslibrary{patchplots}")
        PGFPlotsX.push_preamble!(pgfx_plot.the_plot, "\\usepgfplotslibrary{fillbetween}")
        # compatibility fixes
        # add background layer to standard layers
        PGFPlotsX.push_preamble!(
            pgfx_plot.the_plot,
            raw"""\pgfplotsset{%
                layers/standard/.define layer set={%
                    background,axis background,axis grid,axis ticks,axis lines,axis tick labels,pre main,main,axis descriptions,axis foreground%
                }{
                    grid style={/pgfplots/on layer=axis grid},%
                    tick style={/pgfplots/on layer=axis ticks},%
                    axis line style={/pgfplots/on layer=axis lines},%
                    label style={/pgfplots/on layer=axis descriptions},%
                    legend style={/pgfplots/on layer=axis descriptions},%
                    title style={/pgfplots/on layer=axis descriptions},%
                    colorbar style={/pgfplots/on layer=axis descriptions},%
                    ticklabel style={/pgfplots/on layer=axis tick labels},%
                    axis background@ style={/pgfplots/on layer=axis background},%
                    3d box foreground style={/pgfplots/on layer=axis foreground},%
                },
            }
            """,
        )
        pgfx_plot
    end
end

## end user utility functions

pgfx_axes(pgfx_plot::PGFPlotsXPlot) = pgfx_plot.the_plot.elements[1].elements

pgfx_preamble() = pgfx_preamble(PlotsBase.current())
function pgfx_preamble(pgfx_plot::Plot{PGFPlotsXBackend})
    old_flag = pgfx_plot.attr[:tex_output_standalone]
    pgfx_plot.attr[:tex_output_standalone] = true
    fulltext = String(repr("application/x-tex", pgfx_plot))
    preamble = fulltext[1:(first(findfirst("\\begin{document}", fulltext)) - 1)]
    pgfx_plot.attr[:tex_output_standalone] = old_flag
    return preamble
end

PlotsBase.Colorbars.colors_surface_by_fill_z(::PGFPlotsXBackend, zsize, wsize) = wsize == zsize  # COV_EXCL_LINE

function surface_to_vecs(x::AVec, y::AVec, s::Union{AMat, Surface})
    a = Array(s)
    xn = Vector{eltype(x)}(undef, length(a))
    yn = Vector{eltype(y)}(undef, length(a))
    zn = Vector{eltype(s)}(undef, length(a))
    for (n, (i, j)) in enumerate(Tuple.(CartesianIndices(a)))
        if length(x) == size(s, 1)
            i, j = j, i
        end
        xn[n] = x[j]
        yn[n] = y[i]
        zn[n] = a[i, j]
    end
    return xn, yn, zn
end
surface_to_vecs(x::AVec, y::AVec, z::AVec) = x, y, z
surface_to_vecs(x, y, z) = vec(Array(x)), vec(Array(y)), vec(Array(z))  # matrix x and y, the size of z

Base.push!(pgfx_plot::PGFPlotsXPlot, item) = push!(pgfx_plot.the_plot, item)

function pgfx_split_extra_kw(extra)
    omit = get(extra, :omit, ())
    omit isa Union{Tuple, AbstractVector} || (omit = (omit,))
    keys = map(pgfx_option_name, filter(≠(:theme), collect(Any, omit)))
    return (
        get(extra, :add, nothing),
        keys,
        filter(x -> first(x) ∉ (:add, :omit), extra),
        :theme in omit,
    )
end

# Match the public PGFPlotsX option-name convention.
pgfx_option_name(key::Symbol) = replace(String(key), '_' => ' ')
pgfx_option_name(key::AbstractString) = String(key)
function pgfx_option_name(key)
    throw(ArgumentError("PGFPlotsX :omit expects an option name or a tuple or vector of option names"))
end

function pgfx_omit_options!(options::Options, keys)
    for key in keys
        delete!(options, key)
    end
    return options
end

# also from nested styles, where an emptied one goes as a whole, but not what the user gave in `keep`
function pgfx_omit_theme!(options::Options, keys, keep = ())
    for (key, value) in collect(options.dict)
        key in keep && continue
        if key in keys
            delete!(options, key)
        elseif value isa Options
            pgfx_omit_theme!(value, keys)
            isempty(value.dict) && delete!(options, key)
        end
    end
    return options
end

# leaves the look of the `\addplot` commands from index `first` on to the `cycle list`
function pgfx_follow_cycle_list!(axis, first, series, keep, shift)
    i = first
    while i ≤ length(axis.contents)
        if (item = axis.contents[i]) isa PGFPlotsX.Plot
            options = item.options
            # a bare `fill` takes the color of the cycle list
            for o in (options, get(options.dict, "mark options", nothing))
                o isa Options && haskey(o, "fill") && "fill" ∉ keep && (o["fill"] = nothing)
            end
            pgfx_omit_theme!(options, _pgfplotsx_theme_options.series, keep)
            haskey(options, "fill") || delete!(options, "area legend")
            haskey(options, "mark") || (options["mark"] = "none")
            axis.contents[i] = PGFPlotsX.Plot(item.is3d, true, options, item.data, item.trailing)
            # `forget plot`, as on the further segments of a line, doesn't count, so the entry is picked here
            counted = count(x -> x isa PGFPlotsX.Plot && !haskey(x.options, "forget plot"), axis.contents[1:(i - 1)])
            if (new_shift = series[:series_index] - 1 - counted) != shift
                shift = new_shift
                insert!(axis.contents, i, "\\pgfplotsset{cycle list shift=$shift}")
                i += 1
            end
        end
        i += 1
    end
    return shift
end

curly(obj) = "{$(string(obj))}"

# anything other than `Function`, `:plain`, `:latex`, `:si`, `:offset` or `:none` should map to `:latex` formatter instead
latex_formatter(formatter::Symbol) = formatter in (:plain, :latex, :si, :offset, :none) ? formatter : :latex
latex_formatter(formatter::Function) = formatter

# values outside of the domain of a scale (`log` of a non-positive number) are handed over as
# `NaN`, which pgfplots leaves blank
function pgfx_scaled_value(sf, v)
    sv = sf(v)
    return isfinite(sv) ? sv : NaN
end

# series types which pgfplots colors through `point meta`
pgfx_meta_colored(series) =
    series[:seriestype] in (:heatmap, :surface, :wireframe, :contour, :contour3d)

# pgfplots maps `point meta` linearly onto the colormap, hence log scaled colors are obtained by
# handing over log scaled meta data and limits: `heatmap` and `surface` are the series types
# writing such a scaled `meta` column, any other one keeps the whole axis linear, as its colors
# are resolved either from unscaled `point meta` (contours, `wireframe`) or against the unscaled
# color limits (`marker_z` & friends)
pgfx_meta_scaled(series) =
    series[:seriestype] in (:heatmap, :surface) ||
    !(pgfx_meta_colored(series) || hascolorbar(series))

function pgfx_colorbar_scale_func(sp)
    (
        (scale = sp[:colorbar_scale]) ∈ _log_scales &&
            all(pgfx_meta_scaled, series_list(sp))
    ) || return identity
    sf = RecipesPipeline.scale_func(scale)
    return v -> pgfx_scaled_value(sf, v)
end

# color limits mapped through the colorbar scale, falling back to the extrema of the scaled data
# whenever a limit is out of the domain of the scale (non-positive data on a log scale)
function pgfx_colorbar_limits(sp)
    sf = pgfx_colorbar_scale_func(sp)
    cmin, cmax = map(sf, get_clims(sp))
    if isnan(cmin) || isnan(cmax)
        zmin, zmax = Inf, -Inf
        for series in series_list(sp)
            z = series[PlotsBase.Colorbars._colored_by_fill_z(series) ? :fill_z : :z]
            (hascolorbar(series) && z ≢ nothing) || continue
            for v in Iterators.map(sf, handle_surface(z))
                isnan(v) || ((zmin, zmax) = (min(zmin, v), max(zmax, v)))
            end
        end
        isfinite(zmin) && isfinite(zmax) || return 0.0, 1.0  # nothing left to scale
        cmin, cmax = isnan(cmin) ? zmin : cmin, isnan(cmax) ? zmax : cmax
    end
    # pgfplots needs a span, a single value gets the middle of the colormap
    return cmin == cmax ? (cmin - 0.5, cmax + 0.5) : (cmin, cmax)
end

# `colorbar sampled` draws equal cells, hence a number of cells which puts every level on a cell edge,
# or the closest bar of at most 400 cells
function pgfx_colorbar_samples(levels, cmin, cmax)
    fracs = [(l - cmin) / (cmax - cmin) for l in levels if cmin < l < cmax]
    cells = something(findfirst(n -> all(f -> abs(f * n - round(f * n)) < 1.0e-6, fracs), 1:400), 400)
    return cells + 1
end

PlotsBase.labelfunc(scale::Symbol, backend::PGFPlotsXBackend) =
if scale in _log_scales
    x -> "\$$(PlotsBase.labelfunc_tex(scale)(x))\$"  # a power needs math mode
else
    PlotsBase.labelfunc_tex(scale)
end

pgfx_halign(k) = (left = "left", hcenter = "center", center = "center", right = "right")[k]

function (pgfx_plot::PGFPlotsXPlot)(plt::Plot{PGFPlotsXBackend})
    if !pgfx_plot.is_created || pgfx_plot.was_shown
        pgfx_sanitize_plot!(plt)
        # extract extra kwargs
        extra_plot, omit_plot, extra_plot_opt, theme_plot = pgfx_split_extra_kw(plt[:extra_plot_kwargs])
        the_plot = PGFPlotsX.TikzPicture(Options(extra_plot_opt...))
        extra_plot ≢ nothing && push!(the_plot, wraptuple(extra_plot)...)
        bgc = plt.attr[
            if plt.attr[:background_color_outside] ≡ :match
                :background_color
            else
                :background_color_outside
            end,
        ]
        if bgc isa Colors.Colorant
            cstr = plot_color(bgc)
            push!(
                the_plot.options,
                "/tikz/background rectangle/.style" => Options(
                    # "draw" => "black",
                    "fill" => cstr,
                    "fill opacity" => alpha(cstr),
                    "draw opacity" => alpha(cstr),
                ),
                "show background rectangle" => nothing,
            )
        end
        for sp in plt.subplots
            bb2 = bbox(sp)
            dx, dy = bb2.x0
            sp_w, sp_h = width(bb2), height(bb2)
            if PlotsBase.is_plot_text(sp)
                is_title = sp.attr[:plot_text] ≡ :title
                is_ylabel = sp.attr[:plot_text] ≡ :ylabel
                # the tick labels reach into the column of the y label, so put its top on the left edge
                x = is_ylabel ? dx : dx + sp_w / 2 - 10mm  # FIXME: get rid of magic constant
                is_own_title = sp[:subplot_index] == plt[:plot_titleindex]
                # y is negative below the top of the page, the plot title sits above it
                y = (is_own_title ? 1 : -1) * (dy + sp_h / 2)
                text_font = is_own_title ? plottitlefont(plt) : titlefont(sp)
                pgfx_add_annotation!(
                    the_plot,
                    (x, y),
                    PlotText(is_own_title ? plt[:plot_title] : sp[:title], text_font),
                    pgfx_scaling(plt, :fonts);
                    options = Options("anchor" => is_ylabel ? "north" : "center"),
                    cs = "",
                )
                continue
            end

            lpad = leftpad(sp) + sp[:left_margin]
            rpad = rightpad(sp) + sp[:right_margin]
            tpad = toppad(sp) + sp[:top_margin]
            bpad = bottompad(sp) + sp[:bottom_margin]
            dx += lpad
            dy += tpad
            axis_w, axis_h = sp_w - (rpad + lpad), sp_h - (tpad + bpad)
            # pgfplots fails on a narrow axis, which the room of a legend, here or in another subplot, can leave
            any(s -> rightpad(s) > 0mm, plt.subplots) && (axis_w = max(axis_w, 30mm))
            # a twin of an inset takes the box of the inset, as its own padding isn't measured
            base = PlotsBase.istwin(sp) ? sp.parent : sp
            base ∈ plt.inset_subplots && ((dx, dy, axis_w, axis_h) = pgfx_inset_box(base))
            if ispolar(sp) && sp_w > 0mm && sp_h > 0mm
                # a circle in the middle of the plot area
                side = min(axis_w, axis_h)
                dx += (axis_w - side) / 2
                dy += (axis_h - side) / 2
                axis_w = axis_h = side
            end
            title_cstr = plot_color(sp[:title_font_color])
            bgc_inside = plot_color(sp[:background_color_inside])
            update_clims(sp)
            cbar_min, cbar_max = pgfx_colorbar_limits(sp)
            axis_opt = Options(
                "point meta max" => cbar_max,
                "point meta min" => cbar_min,
                "legend cell align" => "left",
                "legend columns" => sp[:legend_column],
                "title" => sp[:title],
                "title style" => Options(
                    pgfx_get_title_pos(sp[:titlelocation])...,
                    "font" => pgfx_font(sp[:title_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(sp[:title_font_weight])),
                    "color" => title_cstr,
                    "draw opacity" => alpha(title_cstr),
                    "rotate" => sp[:title_font_rotation],
                    "align" => pgfx_halign(sp[:title_font_halign]),
                ),
                "legend style" => pgfx_get_legend_style(sp),
                "axis background/.style" =>
                    Options("fill" => bgc_inside, "opacity" => alpha(bgc_inside)),
                # these are for layouting
                "anchor" => "north west",
                "xshift" => string(dx),
                "yshift" => string(-dy),
            )
            sp_w > 0mm && push!(axis_opt, "width" => string(axis_w))
            sp_h > 0mm && push!(axis_opt, "height" => string(axis_h))
            pgfx_exact_axis(sp) && push!(axis_opt, "scale only axis" => nothing)
            if (order = sp[:legend_order]) ≡ :reversed
                push!(axis_opt, "reverse legend" => nothing)
            elseif order isa AVec
                @maxlog_warn "pgfplotsx can only reverse the legend, ignoring legend_order=$order"
            end
            for letter in (:x, :y, :z)
                if letter ≢ :z || RecipesPipeline.is3d(sp)
                    pgfx_axis!(axis_opt, sp, letter)
                end
            end
            # Search series for any gradient. In case one series uses a gradient set the colorbar and colomap.
            # The reasoning behind doing this on the axis level is that
            # pgfplots colorbar seems to only work on axis level and needs the proper colormap for correctly displaying it.
            # It's also possible to assign the colormap to the series itself but
            # then the colormap needs to be added twice, once for the axis and once for the series.
            # As it is likely that all series within the same axis use the same colormap this should not cause any problem.
            for series in series_list(sp)
                if hascolorbar(series)
                    cg = get_colorgradient(series)
                    cm = pgfx_colormap(cg)
                    # defined by the axis, so that the file needs no preamble of its own plot
                    push!(
                        axis_opt,
                        "colormap" => "{plots$(sp.attr[:subplot_index])}{$cm}",
                        "colormap name" => "plots$(sp.attr[:subplot_index])",
                    )
                    if cg isa PlotUtils.CategoricalColorGradient
                        push!(
                            axis_opt,
                            "colormap access" => "piecewise const",
                            "colorbar sampled" => nothing,
                        )
                    end
                    break
                end
            end

            if hascolorbar(sp)
                formatter = latex_formatter(sp[:colorbar_formatter])
                cbar_ticks, cbar_labels = get_colorbar_ticks(sp; formatter = formatter)
                # the colorbar axis carries the scaled meta values, hence its ticks have to be
                # scaled as well, keeping the unscaled values as labels
                cbar_sf = pgfx_colorbar_scale_func(sp)
                keep = findall(t -> isfinite(cbar_sf(t)), cbar_ticks)
                isempty(cbar_labels) || (cbar_labels = cbar_labels[keep])
                cbar_ticks = map(cbar_sf, cbar_ticks[keep])
                cticks = curly(join(cbar_ticks, ','))
                letter = sp[:colorbar] ≡ :top ? :x : :y

                colorbar_style = push!(
                    Options("$(letter)label" => sp[:colorbar_title]),
                    "$(letter)label style" => pgfx_get_colorbar_title_style(sp),
                    "$(letter)tick" => cticks,
                    "$(letter)ticklabel style" => pgfx_get_colorbar_ticklabel_style(sp),
                )

                # pgfplots labels the ticks itself, so the computed labels are only handed over
                # when they were asked for through `colorbar_ticks` or `colorbar_formatter`, or
                # when the tick positions were scaled
                if !isempty(cbar_labels) && (
                        cbar_sf ≢ identity ||
                            sp[:colorbar_ticks] ∉ (:auto, :native, true) ||
                            sp[:colorbar_formatter] ≢ :auto
                    )
                    # without the common factor pgfplots would add to the labels it no longer writes
                    push!(
                        colorbar_style,
                        "$(letter)ticklabels" => curly(join(cbar_labels, ',')),
                        "scaled $(letter) ticks" => false,
                    )
                end

                if (room = pgfx_twin_colorbar_room(sp)) > 0mm
                    push!(colorbar_style, "xshift" => string(room))
                end

                if sp[:colorbar] ≡ :top
                    # above the title, whose node is drawn before the colorbar
                    at = if isempty(sp[:title])
                        "(0.5, 1.05)"
                    else
                        name = "sp$(sp[:subplot_index]) title"
                        push!(axis_opt["title style"], "name" => name)
                        "(parent axis.north |- $name.north)"
                    end
                    push!(
                        colorbar_style,
                        "at" => at,
                        "anchor" => "south",
                        "xticklabel pos" => "upper",
                    )
                end

                if !_has_ticks(sp[:colorbar_ticks])
                    push!(
                        colorbar_style,
                        "$(letter)tick style" => "{draw=none}",
                        "$(letter)ticklabels" => "{,,}",
                    )
                end

                # tick marks
                tick_color, tick_width = colorbar_tick_line(sp)
                if tick_width ≡ :auto && get_category_scaling(sp, :lines) != 1
                    push!(colorbar_style, "$(letter)tick style" => pgfx_width(sp, tick_width, 0.2))
                end
                tick_width ≡ :auto || push!(
                    colorbar_style,
                    "$(letter)tick style" => pgfx_linestyle(
                        pgfx_scaling(sp, :lines) * tick_width,
                        tick_color,
                        1,
                    ),
                )

                # bar size, given as a fraction of the plot area
                (cbw = sp[:colorbar_width]) ≡ :auto || push!(
                    colorbar_style,
                    "width" => "$(cbw)*\\pgfkeysvalueof{/pgfplots/parent axis width}",
                )
                (cbh = sp[:colorbar_height]) ≡ :auto || push!(
                    colorbar_style,
                    "height" => "$(cbh)*\\pgfkeysvalueof{/pgfplots/parent axis height}",
                )

                # border around the bar
                border_color, border_width = colorbar_border(sp)
                if border_width ≡ :auto && get_category_scaling(sp, :lines) != 1
                    push!(colorbar_style, "axis line style" => pgfx_width(sp, border_width, 0.4))  # `thin`
                end
                border_width ≡ :auto || push!(
                    colorbar_style,
                    "axis line style" => pgfx_linestyle(
                        pgfx_scaling(sp, :lines) * border_width,
                        border_color,
                        1,
                    ),
                )

                if (i = findfirst(hascolorbar, series_list(sp))) ≢ nothing &&
                        (cg = get_colorgradient(series_list(sp)[i])) isa PlotUtils.CategoricalColorGradient
                    push!(colorbar_style, "samples" => pgfx_colorbar_samples(cg.values, 0, 1))
                end

                # a bar of flat bands at the filled levels, as the smooth bar is mis-rendered by some viewers
                if (i = findfirst(s -> hascolorbar(s) && isfilledcontour(s), series_list(sp))) ≢ nothing
                    series = series_list(sp)[i]
                    levels = DataSeries.contour_levels(series, get_clims(sp, series))
                    push!(colorbar_style, "samples" => pgfx_colorbar_samples(levels, pgfx_colorbar_limits(sp)...))
                    push!(axis_opt, "colorbar sampled" => nothing)
                end

                push!(
                    axis_opt,
                    "colorbar $(pgfx_get_colorbar_pos(sp[:colorbar]))" => nothing,
                    "colorbar style" => colorbar_style,
                )
                # `colorbar horizontal` shifts the bar down to clear the x tick labels below the axis
                sp[:colorbar] ≡ :top && push!(axis_opt, "colorbar shift/.style" => "")
            else
                push!(axis_opt, "colorbar" => "false")
            end
            if RecipesPipeline.is3d(sp)
                if (ar = sp[:aspect_ratio]) ≢ :auto
                    push!(axis_opt, "unit vector ratio" => ar ≡ :equal ? 1 : join(ar, ' '))
                end
                push!(axis_opt, "view" => tuple(sp[:camera]))
            elseif (ar = get_aspect_ratio(sp)) ≢ :none
                # shrink the axis as the other backends do, rather than change the limits
                push!(axis_opt, "unit vector ratio" => "1 $(ar ≡ :equal ? 1 : ar)", "unit rescale keep size" => "false")
            end
            axisf = if sp[:projection] ≡ :polar
                # push!(axis_opt, "xmin" => 90)
                # push!(axis_opt, "xmax" => 450)
                PGFPlotsX.PolarAxis
            else
                PGFPlotsX.Axis
            end
            extra_sp, omit_sp, extra_sp_opt, theme_sp = pgfx_split_extra_kw(sp[:extra_kwargs])
            axis = axisf(merge(axis_opt, Options(extra_sp_opt...)))
            extra_sp ≢ nothing && push!(axis, wraptuple(extra_sp)...)
            if sp[:legend_title] ≢ nothing
                legtfont = legendtitlefont(sp)
                leg_opt = Options(
                    "font" => pgfx_font(legtfont.pointsize, pgfx_scaling(sp, :fonts), pgfx_weight_font(legtfont.weight)),
                    "text" => legtfont.color,
                )
                theme_sp && pgfx_omit_theme!(leg_opt, _pgfplotsx_theme_options.subplot)
                push!(
                    axis,
                    Options("\\addlegendimage{empty legend}" => nothing),
                    PGFPlotsX.LegendEntry(
                        leg_opt,
                        "\\hspace{-.6cm}{\\textbf{$(sp[:legend_title])}}",
                        false,
                    ),
                )
            end
            cycle_shift = 0
            for (series_index, series) in enumerate(series_list(sp))
                # give each series an id for fillbetween
                series_id = maximum(values(_pgfplotsx_series_ids), init = 0) + 1
                _pgfplotsx_series_ids[Symbol("$series_index")] = series_id
                opt = series.plotattributes
                st = series[:seriestype]
                extra_series, omit_series, extra_series_opt, theme_series = pgfx_split_extra_kw(series[:extra_kwargs])
                series_opt = Options(
                    "color" => single_color(opt[:linecolor]),
                    "name path" => string(series_id),
                )
                series_func =
                if (
                        RecipesPipeline.is3d(series) ||
                            st in (:heatmap, :contour) ||
                            (st ≡ :quiver && opt[:z] ≢ nothing)
                    )
                    PGFPlotsX.Plot3
                else
                    PGFPlotsX.Plot
                end
                if (
                        series[:fillrange] ≢ nothing &&
                            series[:ribbon] ≡ nothing &&
                            !isfilledcontour(series)
                    )
                    push!(series_opt, "area legend" => nothing)
                end
                n_contents = length(axis.contents)
                pgfx_add_series!(Val(st), axis, series_opt, series, series_func, opt)
                length(axis.contents) == n_contents && continue
                last_plot =
                    axis.contents[end] isa PGFPlotsX.LegendEntry ? axis.contents[end - 1] :
                    axis.contents[end]
                merge!(last_plot.options, Options(extra_series_opt...))
                if !isempty(omit_series)
                    # A single series may emit multiple \addplot commands.
                    for i in (n_contents + 1):length(axis.contents)
                        item = axis.contents[i]
                        item isa PGFPlotsX.Plot && pgfx_omit_options!(item.options, omit_series)
                    end
                end
                if extra_series ≢ nothing
                    push!(axis.contents[end], wraptuple(extra_series)...)
                end
                # colors, widths and sizes which differ within a series carry its data
                if theme_series && !(hascolorbar(series) || DataSeries.has_attribute_segments(series))
                    keep = keys(Options(extra_series_opt...).dict)
                    cycle_shift = pgfx_follow_cycle_list!(axis, n_contents + 1, series, keep, cycle_shift)
                end
                # add series annotations
                anns = series[:series_annotations]
                for (i, (xi, yi, str, fnt)) in enumerate(EachAnn(anns, series[:x], series[:y]))
                    pos = RecipesPipeline.is3d(sp) && series[:z] isa AVec ? (xi, yi, _cycle(series[:z], i)) : (xi, yi)
                    # a node at a NaN coordinate fails the LaTeX run
                    all(isfinite, pos) || continue
                    ispolar(sp) && (pos = (rad2deg(pos[1]), pos[2]))
                    pgfx_add_annotation!(
                        axis,
                        pos,
                        PlotText(str, fnt),
                        pgfx_scaling(series, :fonts),
                    )
                end
            end  # for series
            # add subplot annotations
            for ann in sp[:annotations]
                # [1:end-1] -> coordinates, [end] is string
                loc_val = locate_annotation(sp, ann...)
                pos = loc_val[1:(end - 1)]
                # a polar axis takes degrees, a position given relative to the limits is left as it is
                ispolar(sp) && length(ann) == 3 && (pos = (rad2deg(pos[1]), pos[2]))
                pgfx_add_annotation!(
                    axis,
                    pos,
                    loc_val[end],
                    pgfx_scaling(sp, :fonts),
                )
            end
            # Some series types set axis options while rendering their data.
            pgfx_omit_options!(axis.options, omit_sp)
            theme_sp && pgfx_omit_theme!(axis.options, _pgfplotsx_theme_options.subplot, keys(Options(extra_sp_opt...).dict))
            push!(the_plot, axis)
            if length(plt.o.the_plot.elements) > 0
                plt.o.the_plot.elements[1] = the_plot
            else
                push!(plt.o, the_plot)
            end
        end  # for subplots
        pgfx_omit_options!(the_plot.options, omit_plot)
        theme_plot && pgfx_omit_theme!(the_plot.options, _pgfplotsx_theme_options.plot, keys(Options(extra_plot_opt...).dict))
        pgfx_plot.is_created = true
        pgfx_plot.was_shown = false
    end
    return pgfx_plot
end

## seriestype specifics
function pgfx_add_series!(axis, series_opt, series, series_func, opt)
    series_opt = series_func(series_opt, Table(pgfx_series_arguments(series, opt)...))
    return pgfx_add_legend!(push!(axis, series_opt), series, opt)
end

# whether the segments of a `line_z` line differ in nothing but their color, which a `mesh` plot can draw
function pgfx_meshable(series, opt)
    z, cg = opt[:line_z], opt[:linecolor]
    if series[:seriestype] ∉ (:path, :path3d) || !(z isa AbstractVector) || !hascolorbar(series)
        return false
    end
    if opt[:markershape] ≢ :none || opt[:arrow] isa Arrow || opt[:fillrange] ≢ nothing || !(opt[:label] isa AbstractString)
        return false
    end
    if opt[:linestyle] ≢ :solid || opt[:linewidth] isa AbstractArray || opt[:linealpha] isa AbstractArray
        return false
    end
    if !(cg isa PlotUtils.ContinuousColorGradient) || (opt[:linealpha] ≡ nothing && any(c -> alpha(c) < 1, PlotUtils.color_list(cg)))
        return false
    end
    sp = series[:subplot]
    cmin, cmax = get_clims(sp)
    # the mesh takes its colors from the colormap of the axis, which is that of the first series with a colorbar
    axis_cg = get_colorgradient(first(Iterators.filter(hascolorbar, series_list(sp))))
    return pgfx_colorbar_scale_func(sp) ≡ identity && -Inf < cmin < cmax < Inf && all(isfinite, z) &&
        length(z) ≥ length(opt[:y]) - 1 && pgfx_colormap(cg) == pgfx_colormap(axis_cg)
end

function pgfx_add_line_mesh!(axis, series_opt, series, series_func, opt, start)
    rng = start:length(opt[:y])
    letters = RecipesPipeline.is3d(series) ? (:x, :y, :z) : (:x, :y)
    columns = [l => c for (l, c) in zip(letters, pgfx_series_arguments(series, opt, rng))]
    # a segment takes the color of its first point, the last point starts none
    meta = opt[:line_z][min.(rng, lastindex(opt[:line_z]))]
    mesh_opt = merge(
        series_opt,
        pgfx_linestyle(opt),
        Options(
            "mesh" => nothing,
            "shader" => "flat corner",
            "point meta" => "\\thisrow{meta}",
            "unbounded coords" => "jump",
            "forget plot" => nothing,
        ),
    )
    return push!(axis, series_func(mesh_opt, Table([columns; :meta => meta])))
end

function pgfx_add_series!(::Val{:path}, axis, series_opt, series, series_func, opt)
    # treat segments
    segments = collect(series_segments(series, series[:seriestype]; check = true))
    # markers and arrows are drawn with each segment, so those stay as they are
    if opt[:markershape] ≡ :none && !(opt[:arrow] isa Arrow)
        filled = opt[:fillrange] ≢ nothing
        segments = DataSeries.join_segments(series, segments, get_clims(series[:subplot]); filled)
    end
    # once for all segments, as polar angles and shapes are converted as a whole
    args = isempty(segments) ? () : pgfx_series_arguments(series, opt)
    # one `\addplot` per segment takes latex quadratic time, the first one is kept for the legend
    mesh = length(segments) > 2 && pgfx_meshable(series, opt)
    for (k, segment) in enumerate(mesh ? segments[1:1] : segments)
        i, rng = segment.attr_index, segment.range
        segment_opt = pgfx_linestyle(opt, i)
        series[:seriestype] ≡ :shape && (segment_opt = merge(segment_opt, pgfx_fillstyle(opt, i)))
        if opt[:markershape] ≢ :none
            if (marker = _cycle(opt[:markershape], i)) isa Shape
                # in units of the mark size, as a coordinate without one is taken in axis units
                pts = map((x, y) -> "\\pgfqpoint{$(round(x, digits = 4))\\pgfplotmarksize}{$(round(y, digits = 4))\\pgfplotmarksize}", marker.x, marker.y)
                path = "\\pgfpathmoveto{$(first(pts))}" * prod(p -> "\\pgfpathlineto{$p}", pts[2:end]; init = "")
                PGFPlotsX.push_preamble!(
                    series[:subplot].plt.o.the_plot,
                    "\\pgfdeclareplotmark{$(pgfx_shape_mark(opt, i))}{$path\\pgfpathclose\\pgfusepathqfillstroke}",
                )
            end
            segment_opt = merge(segment_opt, pgfx_marker(opt, i))
        elseif (lms = get(opt, :legend_markershape, :none)) ≢ :none
            # its markers are a series of their own, as for steps or `markevery`, so the legend takes them here
            mopt = copy(opt)
            mopt[:markershape] = lms
            push!(segment_opt, "legend image post style" => pgfx_marker(mopt, i))
        end
        # add fillrange
        if (sf = opt[:fillrange]) ≢ nothing && !isfilledcontour(series)
            # an infinite fillrange goes to the edge of the plot area, where pgfplots leaves its points out
            lo, hi = axis_limits(series[:subplot], RecipesPipeline.is3d(series) ? :z : :y)
            edge(v) = isinf(v) && !ispolar(series) ? (v > 0 ? hi : lo) : v
            if sf isa Number || sf isa AVec
                pgfx_fillrange_series!(axis, series, series_func, i, edge.(_cycle(sf, rng)), rng)
            elseif sf isa Tuple
                pgfx_fillrange_series!(axis, series, series_func, i, map(f -> edge.(_cycle(f, rng)), sf), rng)
            end
            if (
                    i == 1 &&
                        series[:subplot][:legend_position] ≢ :none &&
                        pgfx_should_add_to_legend(series)
                )
                pgfx_filllegend!(series_opt, opt)
            end
        end
        # handle arrows
        arrow = opt[:arrow]
        log_arrow = arrow isa Arrow && !pgfx_quiver_axes(series[:subplot])
        log_arrow && push!(segment_opt, pgfx_arrow_tips(arrow) => nothing)
        coordinates = if arrow isa Arrow && !log_arrow
            arrow_opt = merge(
                segment_opt,
                Options(
                    "quiver" => Options(
                        "u" => "\\thisrow{u}",
                        "v" => "\\thisrow{v}",
                        pgfx_arrow(arrow, :head) => nothing,
                    ),
                ),
            )
            isempty(opt[:label]) && push!(arrow_opt, "forget plot" => nothing)
            letters = RecipesPipeline.is3d(series) ? (:x, :y, :z) : (:x, :y)
            length(letters) == 3 && push!(arrow_opt["quiver"], "w" => "\\thisrow{w}")
            cols = map(letter -> opt[letter][rng], letters)
            n = length(rng)
            # the start and tip of each arrow, and the path left between them
            ia, ip = if arrow.side ≡ :head
                [n - 1, n], 1:(n - 1)
            elseif arrow.side ≡ :tail
                [2, 1], 2:n
            elseif arrow.side ≡ :both
                [2, 1, n - 1, n], 2:(n - 1)
            end
            coords = Table(
                [
                    (letter => c[ia[1:2:end]] for (letter, c) in zip(letters, cols))...,
                    (d => c[ia[2:2:end]] .- c[ia[1:2:end]] for (d, c) in zip((:u, :v, :w), cols))...,
                ]
            )
            arrow_plot = series_func(merge(series_opt, arrow_opt), coords)
            push!(series_opt, "forget plot" => nothing)
            push!(axis, arrow_plot)
            Table(map(c -> c[ip], cols)...)
        else
            Table(map(a -> a[rng], args)...)
        end
        push!(axis, series_func(merge(series_opt, segment_opt), coordinates))
        pgfx_add_legend!(axis, series, opt, k)
    end  # for segments
    mesh && pgfx_add_line_mesh!(axis, series_opt, series, series_func, opt, first(segments[2].range))

    # get that last marker, which the segments of a line stop short of
    if !isnothing(opt[:y]) && !any(isnan, opt[:y]) && opt[:markershape] isa AVec && length(segments) < length(opt[:y])
        push!(
            axis,
            PGFPlotsX.PlotInc(  # additional plot
                pgfx_marker(opt, length(segments) + 1),
                PGFPlotsX.Coordinates(tuple((last(opt[:x]), last(opt[:y])))),
            ),
        )
    end
    return nothing
end

pgfx_add_series!(::Val{:straightline}, args...) = pgfx_add_series!(Val(:path), args...)
pgfx_add_series!(::Val{:path3d}, args...) = pgfx_add_series!(Val(:path), args...)

function pgfx_add_series!(::Val{:scatter}, axis, series_opt, args...)
    push!(series_opt, "only marks" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_series!(::Val{:scatter3d}, axis, series_opt, args...)
    push!(series_opt, "only marks" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

# the mesh which the points of a surface of vectors form: the length of its lines and the order to write them in
function pgfx_mesh_lines(x, y, st = :surface)
    n = length(x)
    n < 2 && return 1, Colon()
    ny = length(unique(y))
    grid = length(unique(x)) * ny == n && allunique(zip(x, y))
    monotonic(v) = issorted(v) || issorted(v; rev = true)
    # listed line by line, one coordinate starts over with each line, as it does on a grid, sheared or not
    for (v, w) in ((y, x), (x, y)), k in 2:(n ÷ 2)
        n % k == 0 || continue
        line = view(v, firstindex(v):(firstindex(v) + k - 1))
        !all(isequal(first(line)), line) && all(isequal.(v, repeat(line, n ÷ k))) || continue
        # a grid whose lines jump back and forth would fold, so it gets sorted
        grid && !(monotonic(line) && monotonic(w)) || return k, Colon()
    end
    grid && return ny, sortperm(collect(zip(x, y)))
    others = st ≡ :surface ? ". GR and PythonPlot also take scattered points" :
        st ≡ :contour ? ". GR also takes scattered points" : ""
    throw(ArgumentError("PGFPlotsX draws a `$st` of vectors only when their points form a grid, listed line by line$others"))
end

# vectors of points which form a mesh become the matrices of that mesh, one line per column
function pgfx_mesh_matrices(series, opt)
    opt[:z] isa AVec || return opt
    n, order = pgfx_mesh_lines(opt[:x], opt[:y], series[:seriestype])
    opt = copy(opt)
    opt[:x], opt[:y], opt[:z] = map(v -> Surface(reshape(v[order], n, :)), (opt[:x], opt[:y], opt[:z]))
    return opt
end

function pgfx_add_series!(::Val{:surface}, axis, series_opt, series, series_func, opt)
    x, y, z = pgfx_series_arguments(series, opt)
    rows, cols = if opt[:z] isa AVec
        cols, order = pgfx_mesh_lines(x, y)
        x, y, z = x[order], y[order], z[order]
        length(z) ÷ cols, cols
    else
        size(opt[:z], 2), size(opt[:z], 1)
    end
    push!(
        series_opt,
        "surf" => nothing,
        "mesh/rows" => rows,
        "mesh/cols" => cols,
        "z buffer" => "sort",
        "opacity" => something(get_fillalpha(series), 1.0),
        "unbounded coords" => "jump",  # a NaN dropped from the mesh breaks it
    )
    sf = pgfx_colorbar_scale_func(series[:subplot])
    by_fill_z = PlotsBase.Colorbars._colored_by_fill_z(series)
    table = if by_fill_z || sf ≢ identity
        # `surf` colors by the z coordinate, which has to be replaced by meta data
        meta = by_fill_z ? surface_to_vecs(opt[:x], opt[:y], series[:fill_z])[3] : z
        push!(series_opt, "point meta" => "\\thisrow{meta}")
        Table(["x" => x, "y" => y, "z" => z, "meta" => map(sf, meta)])
    else
        # on a log z axis pgfplots colors by the log of z, where the color limits are of z itself
        series[:subplot][:zaxis][:scale] ∈ _log_scales && push!(series_opt, "point meta" => "rawz")
        Table(x, y, z)
    end
    push!(axis, series_func(series_opt, table))
    return pgfx_add_legend!(axis, series, opt)
end

function pgfx_add_series!(::Val{:wireframe}, axis, series_opt, series, series_func, opt)
    opt = pgfx_mesh_matrices(series, opt)
    series_opt = merge(series_opt, pgfx_linestyle(opt))
    # pgfplots draws a mesh in the colormap, so it gets the line color as an explicit one
    c = series_opt["color"]
    push!(
        series_opt,
        "mesh" => nothing,
        "mesh/rows" => opt[:x] isa AVec ? length(opt[:x]) : size(opt[:z], 2),
        "mesh/color input" => "explicit mathparse",
        "point meta" => "{symbolic={$(red(c)),$(green(c)),$(blue(c))}}",
    )
    return pgfx_add_series!(axis, series_opt, series, series_func, opt)
end

function pgfx_add_series!(::Val{:heatmap}, axis, series_opt, series, series_func, opt)
    push!(axis.options, "view" => "{0}{90}")
    # `matrix plot*` puts a cell around each point, so the edges of the cells, as an image gives, become their centers
    x, y = map((:x, :y), reverse(size(opt[:z]))) do letter, n
        (v = opt[letter]) isa AVec && length(v) == n + 1 || return v
        f, invf, _ = scale_inverse_scale_func(series[:subplot][get_attr_symbol(letter, :axis)][:scale])
        invf.((f.(v[1:(end - 1)]) .+ f.(v[2:end])) ./ 2)
    end
    z = opt[:z]
    # a mesh through the centers and the outer edges, shaded linearly between its points
    interpolate = series[:interpolate] && !ispolar(series) && opt[:x] isa AVec
    scale(letter) = series[:subplot][get_attr_symbol(letter, :axis)][:scale]
    function uneven(letter)
        v = opt[letter]
        f, = scale_inverse_scale_func(scale(letter))
        return v isa AVec && !PlotsBase.is_uniformly_spaced(f.(v); tol = 1.0e-4)
    end
    # `matrix plot*` draws cells of one size and needs two rows and columns, a mesh through the edges takes any
    mesh = !interpolate && (1 in size(z) || uneven(:x) || uneven(:y))
    if interpolate
        x, y, z = PlotsBase.heatmap_interpolation_grid(opt[:x], scale(:x), opt[:y], scale(:y), Array(z))
    elseif mesh
        x, y = PlotsBase.heatmap_edges(opt[:x], scale(:x), opt[:y], scale(:y), size(z), ispolar(series))
        z = Array(z)[[axes(z, 1); end], [axes(z, 2); end]]
    end
    push!(
        series_opt,
        (interpolate || mesh ? "surf" : "matrix plot*") => nothing,
        "mesh/rows" => length(x),
        "mesh/cols" => length(y),
        "point meta" => "\\thisrow{meta}",
        "opacity" => something(PlotsBase.uniform_fillalpha(series), 1.0),
    )
    interpolate && push!(series_opt, "shader" => "interp")
    mesh && push!(series_opt, "shader" => "flat corner")
    args = surface_to_vecs(x, y, z)
    sf = pgfx_colorbar_scale_func(series[:subplot])
    meta = map(r -> any(!isfinite, r) ? NaN : sf(r[3]), zip(args...))
    for arg in args
        arg[(!isfinite).(arg)] .= 0
    end
    table = Table(
        [
            "x" => ispolar(series) ? rad2deg.(args[1]) : args[1],
            "y" => args[2],
            "z" => args[3],
            "meta" => meta,
        ]
    )
    push!(axis, series_func(series_opt, table))
    return pgfx_add_legend!(axis, series, opt)
end

function pgfx_add_series!(::Val{:mesh3d}, axis, series_opt, series, series_func, opt)
    PlotsBase.mesh3d_check_connections(opt[:connections])
    ptable, face = if (cns = opt[:connections]) isa Tuple{Array, Array, Array}  # 0-based indexing
        map((i, j, k) -> "$i $j $k", cns...), eachindex(cns[1])
    elseif cns isa AVec{<:Tuple{Vararg{Integer}}}  # 1-based indexing, other polygons split into triangles
        ["$(c[1] - 1) $(c[n] - 1) $(c[n + 1] - 1)" for c in cns for n in 2:(length(c) - 1)],
            [m for (m, c) in enumerate(cns) for _ in 3:length(c)]
    else
        """
        Argument connections has to be either a tuple of three arrays (0-based indexing)
        or an AbstractVector of NTuples (1-based indexing).
        """ |>
            ArgumentError |>
            throw
    end
    flat = PlotsBase.mesh3d_flat_series(series, cns)
    fill = if opt[:fill_z] ≡ nothing && !(opt[:fillcolor] isa Union{AVec, PlotUtils.ColorPalette})
        ("patch table" => join(ptable .* "\\\\", "\n        "), "fill" => single_color(opt[:fillcolor]))
    else
        # a color for each face, after a header, as pgfplots takes a first row that isn't numeric for one
        rows = map(ptable, face) do t, m
            c = single_color(get_fillcolor(flat, m))
            "$t rgb=$(red(c)),$(green(c)),$(blue(c))"
        end
        (
            "patch table with point meta" => join(["i j k c"; rows] .* "\\\\", "\n        "),
            "point meta" => "explicit symbolic",
            "mesh/color input" => "explicit",
        )
    end
    lc = single_color(get_linecolor(series))
    push!(
        series_opt,
        "color" => lc,
        "patch" => nothing,
        "table/row sep" => "\\\\",
        fill...,
        "faceted color" => lc,
        "opacity" => something(get_fillalpha(series), 1.0),
        "draw opacity" => something(get_linealpha(series), 1.0),
    )
    return pgfx_add_series!(axis, series_opt, series, series_func, opt)
end

function pgfx_add_series!(::Val{:contour}, axis, series_opt, series, series_func, opt)
    push!(axis.options, "view" => "{0}{90}")
    opt = pgfx_mesh_matrices(series, opt)
    if isfilledcontour(series)
        pgfx_add_series!(Val(:filledcontour), axis, series_opt, series, series_func, opt)
        return nothing
    end
    return pgfx_add_series!(Val(:contour3d), axis, series_opt, series, series_func, opt)
end

function pgfx_add_series!(::Val{:filledcontour}, axis, series_opt, series, series_func, opt)
    push!(
        series_opt,
        "contour filled" => Options(), # labels not supported
        "patch type" => "bilinear",
        "shader" => "flat",
        "unbounded coords" => "jump",  # as for `surface`, leaves a hole at a NaN
    )
    # a number of levels spreads them over `clims`, as on GR, pgfplots fails coloring levels beyond them
    push!(series_opt["contour filled"], "levels" => collect(DataSeries.contour_levels(series, get_clims(series[:subplot], series))))
    opt[:x] isa AVec && return pgfx_add_series!(axis, series_opt, series, series_func, opt)
    # a table of points on a grid needs its size when `x` and `y` are matrices
    nrows, ncols = size(opt[:z].surf)
    push!(series_opt, "mesh/rows" => ncols, "mesh/cols" => nrows)
    push!(axis, series_func(series_opt, Table(surface_to_vecs(opt[:x], opt[:y], opt[:z])...)))
    return pgfx_add_legend!(axis, series, opt)
end

function pgfx_add_series!(::Val{:contour3d}, axis, series_opt, series, series_func, opt)
    opt = pgfx_mesh_matrices(series, opt)
    contour_opt = Options("labels" => DataSeries.has_contour_labels(series))
    # pgfplots maps the levels on the colormap of the axis unless the lines have a color of their own
    if (lc = opt[:linecolor]) isa Colorant
        push!(contour_opt, "draw color" => lc)
    else
        key = PlotsBase.contour_key_color(series, get_clims(series[:subplot], series))
        push!(series_opt, "legend image post style" => Options("draw" => key))
    end
    # the nodes and not the label style as a whole, whose `scale` also spreads the labels further apart
    (scale = pgfx_scaling(series, :fonts)) == 1 ||
        push!(contour_opt, "contour label style" => Options("every node/.append style" => Options("scale" => scale)))
    push!(series_opt, "contour prepared" => contour_opt)
    x, y, z = pgfx_series_arguments(series, opt)
    # Contour.jl would take its levels from an extremum which is `NaN`
    (n = opt[:levels]) isa Integer && (n = Contour.contourlevels(ignorenan_extrema(z), n))
    contours = Contour.contours(x, y, z, n)
    # the lines have `NaN` vertices around `NaN` values, which pgfplots would otherwise draw across
    push!(series_opt, "unbounded coords" => "jump")
    levels = Contour.level.(Contour.levels(contours))
    texts = DataSeries.contour_label_texts(series, levels)
    plot_opt = merge(series_opt, pgfx_linestyle(opt))
    if texts ≡ nothing
        push!(axis, series_func(plot_opt, Table(contours)))
    else
        # pgfplots writes the value of a level, so a text of its own takes a plot for that level
        opt[:contour_labels] isa Function && (texts = map(t -> pgfx_sanitize_string(t isa AbstractString ? t : string(t)), texts))
        drawn = filter(((cl, _),) -> !isempty(Contour.lines(cl)), collect(zip(Contour.levels(contours), texts)))
        for (cl, text) in drawn
            level_opt = merge(contour_opt, Options("label node code/.code" => "\\node {$text};"))
            one = merge(plot_opt, Options("contour prepared" => level_opt, "forget plot" => nothing))
            push!(axis, series_func(one, Table(Contour.ContourCollection([cl]))))
        end
        isempty(drawn) || delete!(axis.contents[end].options, "forget plot")
    end
    return pgfx_add_legend!(axis, series, opt)
end

function pgfx_add_series!(::Val{:quiver}, axis, series_opt, series, series_func, opt)
    if (quiver = opt[:quiver]) ≢ nothing
        x, y, z = opt[:x], opt[:y], opt[:z]
        pts = z ≡ nothing ? (x, y) : (x, y, z)
        # arrows with an end that isn't finite are left out, as on the other backends
        arrows = filter(i -> all(v -> isfinite(v[i]), (pts..., quiver...)), eachindex(x))
        # as drawn by the quiver recipe on other backends
        arw = opt[:arrow] isa Arrow ? opt[:arrow] : arrow()
        # an arrow for each plot where pgfplots can't draw a quiver, or the arrows have a color or width of their own
        if !pgfx_quiver_axes(series[:subplot]) || DataSeries.has_attribute_segments(series)
            z ≡ nothing || pgfx_axis!(axis.options, series[:subplot], :z)
            push!(series_opt, pgfx_arrow_tips(arw) => nothing)
            for i in arrows
                ends = map((p, d) -> [p[i], p[i] + d[i]], pts, quiver)
                arrow_opt = merge(series_opt, pgfx_linestyle(opt, i), Options("forget plot" => nothing))
                push!(axis, series_func(arrow_opt, PGFPlotsX.Coordinates(ends...)))
            end
            isempty(arrows) || delete!(axis.contents[end].options, "forget plot")
            return pgfx_add_legend!(axis, series, opt)
        end
        push!(
            series_opt,
            "quiver" => Options(
                "u" => "\\thisrow{u}",
                "v" => "\\thisrow{v}",
                pgfx_arrow(arw) => nothing,
            ),
        )
        table = if z ≢ nothing
            push!(series_opt["quiver"], "w" => "\\thisrow{w}")
            pgfx_axis!(axis.options, series[:subplot], :z)
            [:x => x[arrows], :y => y[arrows], :z => z[arrows], :u => quiver[1][arrows], :v => quiver[2][arrows], :w => quiver[3][arrows]]
        else
            [:x => x[arrows], :y => y[arrows], :u => quiver[1][arrows], :v => quiver[2][arrows]]
        end
        pgfx_add_legend!(push!(axis, series_func(series_opt, Table(table))), series, opt)
    end
    return nothing
end

function pgfx_add_series!(::Val{:shape}, axis, series_opt, series, series_func, opt)
    push!(series_opt, "area legend" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, series, series_func, opt)
end

function pgfx_add_series!(::Val{:steppre}, axis, series_opt, args...)
    push!(series_opt, "const plot mark right" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_series!(::Val{:stepmid}, axis, series_opt, args...)
    push!(series_opt, "const plot mark mid" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_series!(::Val{:steppost}, axis, series_opt, args...)
    push!(series_opt, "const plot" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_series!(::Val{:ysticks}, axis, series_opt, args...)
    push!(series_opt, "const plot" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_series!(::Val{:xsticks}, axis, series_opt, args...)
    push!(series_opt, "const plot" => nothing)
    return pgfx_add_series!(Val(:path), axis, series_opt, args...)
end

function pgfx_add_legend!(axis, series, opt, i = 1)
    if series[:subplot][:legend_position] ≢ :none
        leg_entry = if (lab = opt[:label]) isa AVec
            get(lab, i, "")
        elseif lab isa AbstractString
            i == 1 ? lab : ""
        else
            throw(ArgumentError("Malformed label `$lab`"))
        end
        if isempty(leg_entry) || !pgfx_should_add_to_legend(series)
            push!(axis.contents[end].options, "forget plot" => nothing)
        else
            push!(axis, PGFPlotsX.LegendEntry(Options(), leg_entry, false))
        end
    end
    return nothing
end

pgfx_series_arguments(series, opt) =
if (st = series[:seriestype]) in (:contour, :contour3d)
    map(handle_surface, (opt[:x], opt[:y], opt[:z]))
elseif st in (:heatmap, :surface, :wireframe)
    surface_to_vecs(opt[:x], opt[:y], opt[:z])
elseif RecipesPipeline.is3d(st)
    opt[:x], opt[:y], opt[:z]
elseif st ≡ :straightline
    PlotsBase.straightline_data(series)
elseif st ≡ :shape
    PlotsBase.shape_data(series)
elseif ispolar(series)
    theta, r = opt[:x], opt[:y]
    rad2deg.(theta), r
else
    opt[:x], opt[:y]
end

pgfx_get_linestyle(k::AbstractString) = pgfx_get_linestyle(Symbol(k))
pgfx_get_linestyle(k::Symbol) = get(
    (
        solid = "solid",
        dash = "dash pattern=on 6\\pgflinewidth off 3\\pgflinewidth",
        dot = "dotted",
        dashdot = "dash pattern=on 6\\pgflinewidth off 3\\pgflinewidth on \\pgflinewidth off 3\\pgflinewidth",
        dashdotdot = "dash pattern=on 6\\pgflinewidth off 3\\pgflinewidth on \\pgflinewidth off 3\\pgflinewidth on \\pgflinewidth off 3\\pgflinewidth",
    ),
    k,
    "solid",
)

pgfx_get_marker(k::AbstractString) = pgfx_get_marker(Symbol(k))
pgfx_get_marker(k::Symbol) = get(
    (
        none = "none",
        cross = "+",
        xcross = "x",
        (+) = "+",
        x = "x",
        utriangle = "triangle*",
        dtriangle = "triangle*",
        rtriangle = "triangle*",
        ltriangle = "triangle*",
        circle = "*",
        rect = "square*",
        star5 = "star",
        star6 = "asterisk",
        diamond = "diamond*",
        pentagon = "pentagon*",
        hline = "-",
        vline = "|",
    ),
    k,
    "*",
)

pgfx_get_xguide_pos(k::AbstractString) = pgfx_get_xguide_pos(Symbol(k))
pgfx_get_xguide_pos(k::Symbol) = get(
    (
        top = "at={(0.5,1)},above",
        bottom = "at={(0.5,0)},below",
        right = "at={(ticklabel* cs:1.02)}, anchor=west",
        left = "at={(ticklabel* cs:-0.02)}, anchor=east",
    ),
    k,
    nothing,
)

pgfx_get_yguide_pos(k::AbstractString) = pgfx_get_yguide_pos(Symbol(k))
pgfx_get_yguide_pos(k::Symbol) = get(
    (
        top = "at={(ticklabel* cs:1.02)}, anchor=south",
        right = "at={(1,0.5)},below",
        left = "at={(0,0.5)},above",
        bottom = "at={(ticklabel* cs:-0.02)}, anchor=north",
    ),
    k,
    nothing,
)

# the guides of a polar plot go below and left of the circle, as on PythonPlot, clear of the angle labels
function pgfx_polar_guide_pos(sp, letter)
    axis = sp[get_attr_symbol(letter, :axis)]
    far = axis[:guide_position] ≡ (letter ≡ :x ? :top : :right)
    # the angle labels are wider than high
    room = (letter ≡ :x ? 2 : 3.5) * sp[:xaxis][:tick_font_size] * pgfx_scaling(sp, :fonts)
    shift = "$(far ? room : -room)pt"
    return if letter ≡ :x
        along = get((left = 0, right = 1), axis[:guide_font_halign], 0.5)
        ("at" => "{($along, $(Int(far)))}", "anchor" => far ? "south" : "north", "yshift" => shift)
    else
        along = get((bottom = 0, top = 1), axis[:guide_font_valign], 0.5)
        ("at" => "{($(Int(far)), $along)}", "anchor" => far ? "north" : "south", "xshift" => shift)
    end
end

pgfx_get_legend_pos(k::AbstractString) = pgfx_get_legend_pos(Symbol(k))
pgfx_get_legend_pos(t::Tuple{<:Real, <:Real}) = ("at" => curly(t), "anchor" => "north west")
pgfx_get_legend_pos(nt::NamedTuple) = ("at" => curly(nt.at), "anchor" => string(nt.anchor))
pgfx_get_legend_pos(theta::Real) = pgfx_get_legend_pos((theta, :inner))
pgfx_get_legend_pos(k::Symbol) = get(
    (
        top = ("at" => "(0.5, 0.98)", "anchor" => "north"),
        bottom = ("at" => "(0.5, 0.02)", "anchor" => "south"),
        left = ("at" => "(0.02, 0.5)", "anchor" => "west"),
        right = ("at" => "(0.98, 0.5)", "anchor" => "east"),
        bottomleft = ("at" => "(0.02, 0.02)", "anchor" => "south west"),
        bottomright = ("at" => "(0.98, 0.02)", "anchor" => "south east"),
        topright = ("at" => "(0.98, 0.98)", "anchor" => "north east"),
        topleft = ("at" => "(0.02, 0.98)", "anchor" => "north west"),
        outertop = ("at" => "(0.5, 1.02)", "anchor" => "south"),
        outerbottom = ("at" => "(0.5, -0.02)", "anchor" => "north"),
        outerleft = ("at" => "(-0.02, 0.5)", "anchor" => "east"),
        outerright = ("at" => "(1.02, 0.5)", "anchor" => "west"),
        outerbottomleft = ("at" => "(-0.02, -0.02)", "anchor" => "north east"),
        outerbottomright = ("at" => "(1.02, -0.02)", "anchor" => "north west"),
        outertopright = ("at" => "(1.02, 1)", "anchor" => "north west"),
        outertopleft = ("at" => "(-0.02, 1)", "anchor" => "north east"),
    ),
    k,
    ("at" => "(1.02, 1)", "anchor" => "north west"),
)
function pgfx_get_legend_pos(v::Tuple{<:Real, Symbol})
    s, c = sincosd(first(v))
    anchors = [
        "south west" "south" "south east"
        "west" "center" "east"
        "north west" "north" "north east"
    ]
    i, j = PlotsBase.legend_anchor_index(s), PlotsBase.legend_anchor_index(c)
    rect, anchor = if v[2] ≡ :inner
        (0.07, 0.5, 1.0, 0.07, 0.52, 1.0), anchors[i, j]
    else
        (-0.15, 0.5, 1.05, -0.15, 0.52, 1.1), anchors[4 - i, 4 - j]
    end
    return "at" => string(PlotsBase.legend_pos_from_angle(v[1], rect...)),
        "anchor" => anchor
end

# an outer legend below the axes goes below the tick labels, or below the node of the x label
pgfx_xlabel_name(sp) = "sp$(sp[:subplot_index]) xlabel"
pgfx_legend_below_labels(sp) = sp[:legend_position] ≡ :outerbottom && !sp[:xaxis][:mirror]
function pgfx_outer_bottom_pos(sp)
    pgfx_legend_below_labels(sp) || return ()
    at = if isempty(string(sp[:xaxis][:guide]))
        "xticklabel cs:0.5"
    else
        "{axis description cs:0.5,0} |- {$(pgfx_xlabel_name(sp)).south}"
    end
    return ("at" => "($at)", "anchor" => "north")
end

function pgfx_get_legend_style(sp)
    cstr = plot_color(sp[:legend_background_color])
    lp = sp[:legend_position]
    lp ≡ :best && (lp = PlotsBase._guess_best_legend_position(lp, sp))
    return merge(
        pgfx_linestyle(
            pgfx_scaling(sp, :lines),
            sp[:legend_foreground_color],
            alpha(plot_color(sp[:legend_foreground_color])),
            "solid",
        ),
        Options(
            "fill" => cstr,
            "fill opacity" => alpha(cstr),
            "text opacity" => alpha(plot_color(sp[:legend_font_color])),
            "font" => pgfx_font(sp[:legend_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(sp[:legend_font_weight])),
            "text" => plot_color(sp[:legend_font_color]),
            "cells" => Options(
                "anchor" => get(
                    (left = "west", right = "east", hcenter = "center"),
                    legendfont(sp).halign,
                    "west",
                ),
            ),
            pgfx_get_legend_pos(lp)...,
            pgfx_outer_bottom_pos(sp)...,
        ),
    )
end

pgfx_get_colorbar_pos(k::AbstractString) = pgfx_get_colorbar_pos(Symbol(k))
pgfx_get_colorbar_pos(b::Bool) = ""  # COV_EXCL_LINE
pgfx_get_colorbar_pos(s::Symbol) =
    get((left = " left", bottom = " horizontal", top = " horizontal"), s, "")

pgfx_get_title_pos(k::AbstractString) = pgfx_get_title_pos(Symbol(k))
pgfx_get_title_pos(t::Tuple) = ("at" => curly(t), "anchor" => "south")
pgfx_get_title_pos(nt::NamedTuple) = ("at" => curly(nt.at), "anchor" => string(nt.anchor))
pgfx_get_title_pos(s::Symbol) = get(
    (
        left = ("at" => "{(0,1)}", "anchor" => "south west"),
        right = ("at" => "{(1,1)}", "anchor" => "south east"),
    ),
    s,
    ("at" => "{(0.5,1)}", "anchor" => "south"),
)

function pgfx_get_ticklabel_style(sp, axis)
    cstr = plot_color(axis[:tick_font_color])
    opt = Options(
        "font" => pgfx_font(axis[:tick_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(axis[:tick_font_weight])),
        "color" => cstr,
        "draw opacity" => alpha(cstr),
        "rotate" => axis[:tick_font_rotation],
    )
    # aligning rotated tick labels to ticks
    if RecipesPipeline.is3d(sp)
        if axis ≡ sp[:xaxis]
            push!(opt, "anchor" => axis[:rotation] < 60 ? "north east" : "east")
        elseif axis ≡ sp[:yaxis]
            push!(opt, "anchor" => axis[:rotation] < 45 ? "north west" : "north east")
        else
            push!(
                opt,
                "anchor" =>
                    axis[:rotation] == 0 ? "east" :
                    axis[:rotation] < 90 ? "south east" : "south",
            )
        end
    else
        if mod(axis[:rotation], 90) > 0 # 0 and ±90 already look good with the default anchor
            push!(opt, "anchor" => axis ≡ sp[:xaxis] ? "north east" : "south east")
        end
    end
    return opt
end

function pgfx_get_colorbar_ticklabel_style(sp)
    cstr = plot_color(sp[:colorbar_tick_font_color])
    return Options(
        "font" => pgfx_font(sp[:colorbar_tick_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(sp[:colorbar_tick_font_weight])),
        "color" => cstr,
        "draw opacity" => alpha(cstr),
        "rotate" => sp[:colorbar_tick_font_rotation],
    )
end
function pgfx_get_colorbar_title_style(sp)
    cstr = plot_color(sp[:colorbar_title_font_color])
    return Options(
        "font" => pgfx_font(sp[:colorbar_title_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(sp[:colorbar_title_font_weight])),
        "color" => cstr,
        "draw opacity" => alpha(cstr),
        "rotate" => sp[:colorbar_title_font_rotation],
    )
end

## --------------------------------------------------------------------------------------
pgfx_arrow(arr, args...) = "every arrow/.append style={$(pgfx_arrow_tips(arr, args...))}"

# pgfplots draws no `quiver` on a log axis, so arrows there are drawn as paths with arrow tips
pgfx_quiver_axes(sp) = all(l -> sp[get_attr_symbol(l, :axis)][:scale] ≡ :identity, (:x, :y, :z))

pgfx_arrow_tips(::Nothing, args...) = "-"  # COV_EXCL_LINE
function pgfx_arrow_tips(arr::Arrow, side = arr.side)
    components = ""
    arrow_head = "{Stealth[scale length = $(arr.headlength), scale width = $(arr.headwidth)"
    arr.style ≡ :open && (arrow_head *= ", open")
    arrow_head *= "]}"
    (side ≡ :both || side ≡ :tail) && (components *= arrow_head)
    components *= "-"
    (side ≡ :both || side ≡ :head) && (components *= arrow_head)
    return components
end

function pgfx_filllegend!(series_opt, opt)
    style = strip(sprint(PGFPlotsX.print_tex, pgfx_fillstyle(opt)), ['[', ']', ' '])
    return push!(
        series_opt,
        "legend image code/.code" => "{\n\\draw[$style] (0cm,-0.1cm) rectangle (0.6cm,0.1cm);\n}",
    )
end

# Generates a colormap for pgfplots based on a ColorGradient
pgfx_colormap(cl::PlotUtils.AbstractColorList) = pgfx_colormap(PlotUtils.color_list(cl))
# a single color, as `contour(x, y, z; color = :black)` has, colors every level alike
pgfx_colormap(c::Colorant) = pgfx_colormap([c, c])
pgfx_colormap(v::Vector{<:Colorant}) =
    join(map(c -> @sprintf("rgb=(%.8f,%.8f,%.8f)", red(c), green(c), blue(c)), v), '\n')
# a categorical gradient has one value more than colors, `piecewise const` ends the last color there
pgfx_colormap(cg::PlotUtils.ColorGradient) = join(
    map(eachindex(cg.values)) do i
        c = cg.colors[min(i, length(cg))]
        @sprintf("rgb(%.8f)=(%.8f,%.8f,%.8f)", cg.values[i], red(c), green(c), blue(c))
    end,
    '\n',
)

pgfx_framestyle(style::Symbol) =
if style in (:box, :axes, :origin, :zerolines, :grid, :none)
    style
else
    default_style = style ≡ :semi ? :box : :axes
    @maxlog_warn "Framestyle :$style is not (yet) supported by the PGFPlotsX backend. :$default_style was chosen instead."
    default_style
end

pgfx_bare_axis(sp) = isempty(sp[:title]) && all((:x, :y)) do letter
    axis = sp[get_attr_symbol(letter, :axis)]
    axis[:ticks] in (nothing, false, :none) && isempty(PlotsBase.get_guide(axis))
end

# a width left to pgfplots is only spelled out to scale it
pgfx_width(sp, w, default) = if w ≡ :auto
    (lines = get_category_scaling(sp, :lines)) == 1 ? Options() : Options("line width" => lines * default)
else
    Options("line width" => pgfx_scaling(sp, :lines) * w)
end

pgfx_scaling(x::Union{Plot, Subplot, Series}, category) = get_scaling(x, category)
pgfx_scaling(plotattributes, category) = get_scaling(Series(plotattributes), category)

const pgfx_patterns = (
    (/) = "north east lines",
    (\) = "north west lines",
    (|) = "vertical lines",
    (-) = "horizontal lines",
    (+) = "grid",
    (x) = "crosshatch",
)

function pgfx_fillstyle(plotattributes, i = 1)
    # a gradient without values to look up takes its middle color
    fc = single_color(get_fillcolor(plotattributes, i))
    (a = get_fillalpha(plotattributes, i)) ≡ nothing && (a = alpha(fc))
    # a hatch is drawn in the fill color, without a solid background
    (fs = get_fillstyle(plotattributes, i)) ≡ nothing && return Options("fill" => fc, "fill opacity" => a)
    return Options("pattern" => get(pgfx_patterns, fs, "north east lines"), "pattern color" => fc, "fill opacity" => a)
end

function pgfx_linestyle(linewidth::Real, color, α = 1, linestyle = :solid)
    cstr = plot_color(color, α)
    return Options(
        "color" => cstr,
        "draw opacity" => alpha(cstr),
        "line width" => linewidth,
        pgfx_get_linestyle(linestyle) => nothing,
    )
end

function pgfx_linestyle(plotattributes, i = 1)
    lw = pgfx_scaling(plotattributes, :lines) * get_linewidth(plotattributes, i)
    lc = single_color(get_linecolor(plotattributes, i))
    la = get_linealpha(plotattributes, i)
    ls = get_linestyle(plotattributes, i)
    return pgfx_linestyle(lw, lc, la, ls)
end

pgfx_weight_font(weight) = weight ≡ :bold ? "\\bfseries\\boldmath\\selectfont" : "\\selectfont"

function pgfx_font(fontsize, scaling = 1, font = "\\selectfont")
    fs = fontsize * scaling
    return "{\\fontsize{$fs pt}{$(1.3fs) pt}$font}"
end

# If a particular fontsize parameter is `nothing`, produce a figure that doesn't specify the
# font size, and therefore uses whatever fontsize is utilised by the doc in which the
# figure is located.
pgfx_font(fontsize::Nothing, scaling = 1, font = "\\selectfont") = curly(font)

pgfx_should_add_to_legend(series::Series) =
    series.plotattributes[:primary] &&
    !isfilledcontour(series) &&
    series.plotattributes[:seriestype] ∉ (
    :hexbin,
    :bins2d,
    :histogram2d,
    :hline,
    :vline,
    :contourf,
    :contour3d,
    :heatmap,
    :image,
)

pgfx_shape_mark(plotattributes, i) =
    "PlotsShape$(plotattributes[:subplot][:subplot_index])-$(plotattributes[:series_plotindex])-$i"

function pgfx_marker(plotattributes, i = 1)
    shape = _cycle(plotattributes[:markershape], i)
    cstr = plot_color(
        single_color(get_markercolor(plotattributes, i)),
        get_markeralpha(plotattributes, i),
    )
    # pgfplots draws these marks as lines only, which take the marker color as on the other backends
    cstr_stroke = shape in (:cross, :xcross, :+, :x, :hline, :vline) ? cstr : plot_color(
            get_markerstrokecolor(plotattributes, i),
            get_markerstrokealpha(plotattributes, i),
        )
    mark_size =
        pgfx_scaling(plotattributes, :markers) *
        0.75 *
        _cycle(plotattributes[:markersize], i)
    # the scan of `y` last, as this runs for each point of a series with a value per point
    mark_freq = if plotattributes[:markershape] isa AVec && !any(isnan, plotattributes[:y])
        length(plotattributes[:markershape])
    else
        1
    end
    return Options(
        "mark" => shape isa Shape ? pgfx_shape_mark(plotattributes, i) : pgfx_get_marker(shape),
        "mark size" => "$mark_size pt",
        "mark repeat" => mark_freq,
        "mark options" => Options(
            "color" => cstr_stroke,
            "draw opacity" => alpha(cstr_stroke),
            "fill" => cstr,
            "fill opacity" => alpha(cstr),
            "line width" =>
                pgfx_scaling(plotattributes, :lines) *
                0.75 *
                _cycle(plotattributes[:markerstrokewidth], i),
            "rotate" => if shape ≡ :dtriangle
                180
            elseif shape ≡ :rtriangle
                270
            elseif shape ≡ :ltriangle
                90
            else
                0
            end,
            pgfx_get_linestyle(_cycle(plotattributes[:markerstrokestyle], i)) =>
                nothing,
        ),
    )
end

function pgfx_add_annotation!(
        o,
        pos,
        val,
        scaling = 1;
        cs = "axis cs:",
        options = Options(),
    )
    # Construct the style string.
    cstr = val.font.color
    ann_opt = merge(
        Options(
            join(
                (
                    get((vcenter = "", top = "below", bottom = "above"), val.font.valign, ""),
                    get((hcenter = "", left = "right", right = "left"), val.font.halign, ""),
                ),
                ' '
            ) => nothing,
            "color" => cstr,
            "draw opacity" => float(alpha(cstr)),  # float(...): convert N0f8
            "rotate" => val.font.rotation,
            "font" => pgfx_font(val.font.pointsize, scaling, pgfx_weight_font(val.font.weight)),
        ),
        options,
    )
    return push!(
        o,
        "\\node$(sprint(PGFPlotsX.print_tex, ann_opt)) at ($(cs)$(join(pos, ','))) {$(val.str)};",
    )
end

function pgfx_fillrange_series!(axis, series, series_func, i, fillrange, rng)
    # not `draw opacity = 0`, which also hides the lines of a `pattern`
    fr_opt = Options("draw" => "none")
    fr_opt = merge(fr_opt, pgfx_fillstyle(series, i))
    push!(
        fr_opt,
        "mark" => "none",  # no markers on fillranges
        "forget plot" => nothing,
    )
    opt = series.plotattributes
    args = if RecipesPipeline.is3d(series)
        opt[:x][rng], opt[:y][rng], opt[:z][rng]
    elseif ispolar(series)
        rad2deg.(opt[:x][rng]), opt[:y][rng]
    elseif series[:seriestype] ≡ :straightline
        PlotsBase.straightline_data(series)
    else
        opt[:x][rng], opt[:y][rng]
    end
    return push!(axis, PGFPlotsX.PlotInc(fr_opt, pgfx_fillrange_attrs(fillrange, args...)))
end

function pgfx_fillrange_attrs(fillrange, x, y)
    n = length(x)
    x_fill = [x; x[n:-1:1]; x[1]]
    y_fill = [y; _cycle(fillrange, n:-1:1); y[1]]
    return PGFPlotsX.Coordinates(x_fill, y_fill)
end

function pgfx_fillrange_attrs(fillrange, x, y, z)
    n = length(x)
    x_fill = [x; x[n:-1:1]; x[1]]
    y_fill = [y; y[n:-1:1]; y[1]]
    z_fill = [z; _cycle(fillrange, n:-1:1); z[1]]
    return PGFPlotsX.Coordinates(x_fill, y_fill, z_fill)
end

# a tuple fills between its lower and upper bounds
pgfx_fillrange_attrs((lo, hi)::Tuple, x, y) = pgfx_fillrange_attrs(hi, x, lo)
pgfx_fillrange_attrs((lo, hi)::Tuple, x, y, z) = pgfx_fillrange_attrs(hi, x, y, lo)

pgfx_sanitize_string(p::PlotText) = PlotText(pgfx_sanitize_string(p.str), p.font)
pgfx_sanitize_string(s::LaTeXString) = LaTeXString(replace(s, r"\\?([#%])" => s"\\\1"))
function pgfx_sanitize_string(s::AbstractString)
    # regular latex text with the following special characters won't compile if not sanitized (escaped)
    sanitized = replace(
        s, r"\\?([#%_&\{\}\$])" => s"\\\1", r"\\(?![#%_&\{\}\$])" => s"\\textbackslash{}", r"(?<!\\)\^" => s"\\^{}"
    )
    return map(collect(sanitized)) do c
        if isascii(c)
            c
        else
            # one without a LaTeX command stays text, to be set in the font of the document
            tex = Latexify.latexify(c; parse = false)
            any(isascii, chop(tex; head = 1, tail = 1)) ? tex : c
        end
    end |> join |> LaTeXString
end

# whether the width and height of an axis are those of its box, where pgfplots takes the room for the labels out of them.
# So it is for an inset, for an axis with nothing around it, as pgfplots refuses a small one, and for the parent of an
# inset in data coordinates, for them to line up
function pgfx_exact_axis(sp)
    insets = sp.plt.inset_subplots
    if (PlotsBase.istwin(sp) ? sp.parent : sp) ∈ insets
        return true
    end
    return pgfx_bare_axis(sp) || any(s -> PlotsBase.isdatainset(s) && s.parent ∈ PlotsBase.twins(sp), insets)
end

# the box of the axis of an inset, within that of its parent, which is smaller than the plot area of the parent
function pgfx_inset_box(sp)
    p, r = sp.parent, plotarea(sp)
    x, y, w, h = left(r), top(r), width(r), height(r)
    if p isa Subplot
        pa = plotarea(p)
        pw = width(pa) - p[:left_margin] - p[:right_margin]
        ph = height(pa) - p[:top_margin] - p[:bottom_margin]
        if !pgfx_exact_axis(p)
            pw -= 45pt  # what pgfplots takes out for the labels
            ph -= 45pt
        end
        x = left(pa) + p[:left_margin] + (x - left(pa)) / width(pa) * pw
        y = top(pa) + p[:top_margin] + (y - top(pa)) / height(pa) * ph
        w, h = w / width(pa) * pw, h / height(pa) * ph
    end
    return x, y, w, h
end

function pgfx_sanitize_plot!(plt)
    for (key, value) in plt.attr
        if value isa Union{AbstractString, AVec{<:AbstractString}}
            plt.attr[key] = pgfx_sanitize_string.(value)
        end
    end
    for subplot in plt.subplots
        for (key, value) in subplot.attr
            if key ≡ :annotations && subplot.attr[:annotations] ≢ nothing
                old_ann = subplot.attr[key]
                for i in eachindex(old_ann)
                    # [1:end-1] is a tuple of coordinates, [end] - text
                    subplot.attr[key][i] =
                        (old_ann[i][1:(end - 1)]..., pgfx_sanitize_string(old_ann[i][end]))
                end
            elseif value isa Union{AbstractString, AVec{<:AbstractString}}
                subplot.attr[key] = pgfx_sanitize_string.(value)
            elseif value isa PlotsBase.Axis
                for (k, v) in value.plotattributes
                    if v isa Union{AbstractString, AVec{<:AbstractString}}
                        value.plotattributes[k] = pgfx_sanitize_string.(v)
                    end
                end
            end
        end
    end
    for series in plt.series_list
        for (key, value) in series.plotattributes
            if key ≡ :series_annotations &&
                    series.plotattributes[:series_annotations] ≢ nothing
                old_ann = series.plotattributes[key].strs
                for i in eachindex(old_ann)
                    series.plotattributes[key].strs[i] = pgfx_sanitize_string(old_ann[i])
                end
            elseif value isa Union{AbstractString, AVec{<:AbstractString}}
                series.plotattributes[key] = pgfx_sanitize_string.(value)
            end
        end
    end
    return
end

pgfx_is_inline_math(lab) = (
    (startswith(lab, '$') && endswith(lab, '$')) ||
        (startswith(lab, "\\(") && endswith(lab, "\\)"))
)

# surround the power part of label with curly braces
function wrap_power_label(label::AbstractString)
    pgfx_is_inline_math(label) && return label  # already in `mathmode` form
    occursin('^', label) || return label
    base, power = split(label, '^')
    return "$base^$(curly(power))"
end

wrap_power_labels(labels::AVec{LaTeXString}) = labels
function wrap_power_labels(labels::AVec{<:AbstractString})
    new_labels = similar(labels)
    for (i, label) in enumerate(labels)
        new_labels[i] = wrap_power_label(label)
    end
    return new_labels
end

# the degree sign of the angle ticks, in math mode
function pgfx_angle_ticks(sp, axis)
    formatter = axis[:formatter]
    vals, labs = get_ticks(sp, axis, formatter = latex_formatter(formatter))
    (formatter isa Function || axis[:ticks] isa Tuple) && return vals, labs
    return vals, replace.(labs, r"^(.*)°$" => s"$\1^\\circ$")
end

# --------------------------------------------------------------------------------------
function pgfx_axis!(opt::Options, sp::Subplot, letter)
    axis = sp[get_attr_symbol(letter, :axis)]

    # turn off scaled ticks
    tick_color = plot_color(axis[:foreground_color_axis])
    push!(
        opt,
        "scaled $(letter) ticks" => "false",
        "$(letter)label" => PlotsBase.get_guide(axis),
        "$(letter) tick style" => merge(
            Options("color" => color(tick_color), "opacity" => alpha(tick_color)),
            pgfx_width(sp, axis[:tick_line_width], 0.2),  # pgfplots draws ticks `very thin`
        ),
        "$(letter) tick label style" => Options(
            "color" => color(tick_color),
            "opacity" => alpha(tick_color),
            "rotate" => axis[:rotation],
        ),
    )

    # set to supported framestyle
    framestyle = pgfx_framestyle(sp[:framestyle] == false ? :none : sp[:framestyle])

    # a guide by its tick labels is placed along them by its alignment, one moved to another side by `guide_position`
    ticks_side = letter ≡ :x ? (axis[:mirror] ? :top : :bottom) : (axis[:mirror] ? :right : :left)
    labelpos = if axis[:guide_position] ≡ ticks_side || RecipesPipeline.is3d(sp)
        nothing
    elseif letter ≡ :x
        pgfx_get_xguide_pos(axis[:guide_position])
    elseif letter ≡ :y
        pgfx_get_yguide_pos(axis[:guide_position])
    end
    along = "{(ticklabel cs:$(letter ≡ :y ? get((bottom = 0, top = 1), axis[:guide_font_valign], 0.5) : get((left = 0, right = 1), axis[:guide_font_halign], 0.5)))}"

    # pgfplots slopes the x guide of a polar axis along the circle, cleared before the label style appends to it
    ispolar(sp) && letter ≡ :x && push!(opt, "every axis x label/.style" => "")

    # add label font
    cstr = plot_color(axis[:guide_font_color])
    push!(
        opt,
        "$(letter)label style" => Options(
            (
                ispolar(sp) ? pgfx_polar_guide_pos(sp, letter) :
                    labelpos ≡ nothing ? ("at" => along, "anchor" => "near ticklabel") : (labelpos => nothing,)
            )...,
            "font" => pgfx_font(axis[:guide_font_size], pgfx_scaling(sp, :fonts), pgfx_weight_font(axis[:guide_font_weight])),
            "color" => cstr,
            "draw opacity" => alpha(cstr),
            "rotate" => axis[:guide_font_rotation] + (ispolar(sp) && letter ≡ :y ? 90 : 0),
        ),
    )
    letter ≡ :x && pgfx_legend_below_labels(sp) && push!(opt["xlabel style"], "name" => pgfx_xlabel_name(sp))

    # flip/reverse?
    flip_radius = ispolar(sp) && letter ≡ :y
    axis[:flip] && !flip_radius && push!(opt, "$letter dir" => "reverse")

    # scale
    scale = axis[:scale]
    is_log_scale = scale in (:ln, :log2, :log10)
    if is_log_scale && !(ispolar(sp) && letter ≡ :y)
        push!(opt, "$(letter)mode" => "log")
        scale ≡ :ln || push!(opt, "log basis $letter" => "$(scale ≡ :log2 ? 2 : 10)")
    end

    # ticks on or off
    if axis[:ticks] in (nothing, false, :none) || framestyle ≡ :none
        push!(opt, "$(letter)majorticks" => "false")
    elseif framestyle in (:grid, :zerolines)
        push!(opt, "$letter tick style" => Options("draw" => "none"))
    end

    # grid on or off
    push!(opt, "$(letter)majorgrids" => string(axis[:grid] && framestyle ≢ :none))

    # limits
    lims = if ispolar(sp) && letter ≡ :x
        rad2deg.(axis_limits(sp, :x))
    else
        axis_limits(sp, letter)
    end
    if !is_log_scale && !ispolar(sp)
        # pgfplots scales the values by the power of 10 that takes the larger limit to at least 1500, and the unit of
        # the axis, its length over the scaled span, must stay below TeX's largest dimension of 16384pt
        len = max(width(bbox(sp)), height(bbox(sp))) / pt
        datascale = exp10(ceil(log10(1500 / max(abs(lims[1]), abs(lims[2])))))
        if (minspan = len / 16384 / datascale) > lims[2] - lims[1]
            mid = (lims[1] + lims[2]) / 2
            lims = (mid - minspan / 2, mid + minspan / 2)
        end
    end
    push!(opt, "$(letter)min" => lims[1], "$(letter)max" => lims[2])
    if flip_radius && (is_log_scale || axis[:flip] || lims[1] != 0)
        # pgfplots keeps radius 0 at the center, so shift the radii to start the radial axis at its lower limit,
        # or mirror them to end it at its upper one when flipped
        lo, hi = is_log_scale ? log.(lims) : lims
        trafo, inverse = if axis[:flip]
            push!(opt, "ymin" => lims[2], "ymax" => lims[1])
            "($hi)-(#1)", "($hi)-(#1)"
        else
            "#1-($lo)", "#1+($lo)"
        end
        trafo, inverse = "\\pgfmathparse{$trafo}", "\\pgfmathparse{$inverse}"
        if is_log_scale
            # a `polaraxis` has no log mode, and TeX's fixed point numbers are too small for the radii
            trafo =
                "\\pgfmathfloatparsenumber{#1}\\pgfmathfloatln{\\pgfmathresult}\\pgfmathfloattofixed{\\pgfmathresult}" *
                replace(trafo, "#1" => "\\pgfmathresult")
            inverse *= "\\pgfmathfloatparsenumber{\\pgfmathresult}\\pgfmathfloatexp{\\pgfmathresult}"
        end
        push!(opt, "y coord trafo/.code" => trafo, "y coord inv trafo/.code" => inverse)
    end
    # pgfplots fails with "Dimension too large" for points far outside the axis, those are left out
    if !is_log_scale && !ispolar(sp) && !RecipesPipeline.is3d(sp) && all(isfinite, lims)
        lo, hi = lims .+ (-10, 10) .* (lims[2] - lims[1])
        outside(v) = v isa Real && isfinite(v) && !(lo ≤ v ≤ hi)
        if any(s -> (v = s[letter]) isa AbstractArray && any(outside, v), series_list(sp))
            push!(opt, "restrict $letter to domain" => "$lo:$hi", "unbounded coords" => "jump")
        end
    end

    if axis[:ticks] ∉ (nothing, false, :none, :native) && framestyle ≢ :none
        angles = ispolar(sp) && letter ≡ :x
        vals, labs = ticks = if angles
            pgfx_angle_ticks(sp, axis)
        else
            get_ticks(sp, axis, formatter = latex_formatter(axis[:formatter]))
        end
        tick_values = angles ? rad2deg.(vals) : vals
        tick_labels = if axis[:showaxis]
            if is_log_scale && axis[:ticks] ≡ :auto && axis[:formatter] ∉ (:si, :none)
                labels = wrap_power_labels(labs)
                if (lab = first(labels)) isa LaTeXString || pgfx_is_inline_math(lab)
                    join(labels, ',')
                else
                    "\\(" * join(labels, "\\),\\(") * "\\)"
                end
            else
                join(is_log_scale ? wrap_power_labels(labs) : labs, ',')
            end
        else
            ""
        end
        push!(
            opt,
            "$(letter)ticklabels" => curly(tick_labels),
            # pgfplots places its own ticks given an empty list
            "$(letter)tick" => isempty(tick_values) ? "\\empty" : curly(join(tick_values, ',')),
            if (tick_dir = axis[:tick_direction]) ≡ :none || axis[:showaxis] ≡ false
                "$(letter)tick style" => "draw=none"
            else
                "$(letter)tick align" => "$(tick_dir)side"
            end,
            "$(letter)ticklabel style" => pgfx_get_ticklabel_style(sp, axis),
            "$letter grid style" => pgfx_linestyle(
                pgfx_scaling(sp, :lines) * axis[:gridlinewidth],
                PlotsBase.grid_color(sp, axis[:foreground_color_grid], axis[:gridalpha]),
                nothing,
                axis[:gridstyle],
            ),
        )

        # minor ticks
        # NOTE: PGFPlots would provide "minor x ticks num", but this only places minor ticks
        #       between major ticks and not outside first and last tick to the axis limits.
        #       Hence, we hack around with extra ticks.
        #       Unfortunately this conflicts with `:zerolines` framestyle hack.
        #       So minor ticks are not working with `:zerolines`.
        if (minor_ticks = get_minor_ticks(sp, axis, ticks)) ≢ nothing
            angles && (minor_ticks = rad2deg.(minor_ticks))
            push!(
                opt,
                "extra $letter ticks" => curly(join(minor_ticks, ',')),
                "extra $letter tick labels" => "",
                "extra $letter tick style" => Options(
                    "grid" => axis[:minorgrid] ? "major" : "none",
                    "$letter grid style" => pgfx_linestyle(
                        pgfx_scaling(sp, :lines) * axis[:minorgridlinewidth],
                        PlotsBase.grid_color(sp, axis[:foreground_color_minor_grid], axis[:minorgridalpha]),
                        nothing,
                        axis[:minorgridstyle],
                    ),
                    if length(minor_ticks) > 0
                        "major tick length" => "0.1cm"
                    else
                        "major tick length" => "0"
                    end,
                ),
            )
        end
    elseif axis[:ticks] ≢ :native
        # else pgfplots places ticks, grid lines and room for labels of its own
        push!(opt, "$(letter)tick" => "\\empty")
    end

    # framestyle
    # heatmaps and contours are seen from above in 3d, where a reversed x takes the y axis to the right
    top_view = any(s -> s[:seriestype] in (:heatmap, :contour), series_list(sp))
    side = xor(axis[:mirror], letter ≡ :y && sp[:xaxis][:flip] && top_view) ? "right" : "left"
    if framestyle in (:axes, :origin)
        push!(
            opt,  # the unstarred key would also reset the label style, so the arrow goes in the line style
            "axis $letter line*" => (framestyle ≡ :origin && !axis[:mirror] ? "middle" : side),
        )
    end

    # allow axis mirroring with :box framestyle
    if framestyle in (:box,)
        push!(opt, "$(letter)ticklabel pos" => side)
        # with no ticks on the side where a twin has its axis
        PlotsBase.twin_on_other_side(sp, letter) && push!(opt, "$(letter)tick pos" => side)
    end

    if framestyle ≡ :zerolines
        gs = pgfx_linestyle(pgfx_scaling(sp, :lines), axis[:foreground_color_border], 1)
        push!(
            opt,
            "extra $letter ticks" => "0",
            "extra $letter tick labels" => "",
            "extra $letter tick style" =>
                Options("grid" => "major", "$letter grid style" => gs),
        )
    end

    axis[:showaxis] || push!(opt, "separate axis lines")

    push!(
        opt,
        "$letter axis line style" =>
            if !axis[:showaxis] || framestyle in (:zerolines, :grid, :none)
            "{draw opacity = 0}"
        else
            ls = pgfx_linestyle(
                pgfx_scaling(sp, :lines) * ((w = axis[:border_width]) ≡ :auto ? 1 : w),
                axis[:foreground_color_border],
                1,
            )
            axis[:draw_arrow] && framestyle in (:axes, :origin) && push!(ls, "-stealth" => nothing)
            ls
        end,
    )
    return nothing
end

# --------------------------------------------------------------------------------------
# display calls this and then _display, its called 3 times for plot(1:5)
# Set the (left, top, right, bottom) minimum padding around the plot area
# to fit ticks, tick labels, guides, colorbars, etc.
PlotsBase._update_min_padding!(sp::Subplot{PGFPlotsXBackend}) =
    sp.minpad = (0mm, 0mm, pgfx_outer_right_legend_room(sp) + pgfx_twin_colorbar_room(sp), 0mm)

# the width of the tick labels and guide of a twin on the right, past which the colorbar goes
function pgfx_twin_colorbar_room(sp)
    if PlotsBase.istwin(sp) || !hascolorbar(sp) || sp[:colorbar] in (:left, :top, :bottom)
        return 0mm
    end
    room = 0mm
    for twin in PlotsBase.twins(sp)
        axis = twin[:yaxis]
        if twin ≡ sp || !axis[:mirror] || !axis[:showaxis]
            continue
        end
        ticks = get_ticks(twin, axis)
        chars = ticks ≡ nothing ? 0 : maximum(length ∘ string, ticks[2]; init = 0)
        w = 0.55 * chars * axis[:tick_font_size] * pt
        if !isempty(axis[:guide])
            w += 1.5 * axis[:guide_font_size] * pt
        end
        room = max(room, w * pgfx_scaling(sp, :fonts))
    end
    return room
end

# LaTeX sets the real width of an outer legend on the right, so this is an estimate which errs on the wide side
function pgfx_outer_right_legend_room(sp)
    sp ∈ sp.plt.inset_subplots && !PlotsBase.istwin(sp) && return 0mm
    pos = sp[:legend_position]
    pos in (:outertopright, :outerright, :outerbottomright) ||
        (pos isa Tuple{Real, Real} && pos[1] ≥ 1) ||
        (pos isa Tuple{Real, Symbol} && pos[2] ≡ :outer && cosd(pos[1]) > 0.1) ||
        return 0mm
    labels = [string(s[:label]) for s in PlotsBase.series_list(sp) if pgfx_should_add_to_legend(s)]
    filter!(!isempty, labels)
    isempty(labels) && return 0mm
    title = sp[:legend_title] ≡ nothing ? "" : string(sp[:legend_title])
    chars = max(length(title), maximum(length, labels))
    columns = (n = sp[:legend_column]) < 0 ? length(labels) : min(n, length(labels))
    # less 8mm, as pgfplots leaves more of an axis to its tick labels than they take
    room = columns * (0.55 * chars * sp[:legend_font_size] * pgfx_scaling(sp, :fonts) * pt + 10mm) - 8mm
    # about the width of the subplot, which is not laid out yet
    width, layout = sp.plt[:size][1] * px, (PlotsBase.istwin(sp) ? sp.parent : sp).parent
    while layout isa PlotsBase.GridLayout
        width, layout = width / size(layout.grid, 2), layout.parent
    end
    # about half is left to the axis and its tick labels, even if a long legend then overlaps
    return min(room, width / 3)
end

PlotsBase._create_backend_figure(plt::Plot{PGFPlotsXBackend}) = plt.o = PGFPlotsXPlot()

PlotsBase._series_added(plt::Plot{PGFPlotsXBackend}, series::Series) =
    plt.o.is_created = false

PlotsBase._update_plot_object(plt::Plot{PGFPlotsXBackend}) = plt.o(plt)

for mime in ("application/pdf", "image/svg+xml", "image/png")
    @eval function PlotsBase._show(
            io::IO,
            mime::MIME{Symbol($mime)},
            plt::Plot{PGFPlotsXBackend},
        )
        plt.o.was_shown = true
        return show(io, mime, plt.o.the_plot)
    end
end

function PlotsBase._show(
        io::IO,
        mime::MIME{Symbol("application/x-tex")},
        plt::Plot{PGFPlotsXBackend},
    )
    plt.o.was_shown = true
    return PGFPlotsX.print_tex(
        io,
        plt.o.the_plot,
        include_preamble = plt.attr[:tex_output_standalone],
    )
end

function PlotsBase._display(plt::Plot{PGFPlotsXBackend})
    plt.o.was_shown = true
    return display(PGFPlotsX.PGFPlotsXDisplay(), plt.o.the_plot)
end

PlotsBase.@precompile_backend PGFPlotsX

end
