module PythonPlotExt

import PlotsBase: PlotsBase, PrecompileTools, RecipesPipeline, PlotUtils

import PythonPlot
import NaNMath

const PythonCall = PythonPlot.PythonCall
const pyisnone = @static if isdefined(PythonCall, :pyisnone)
    PythonCall.pyisnone
else
    PythonCall.Core.pyisnone
end

const mpl_toolkits = PythonCall.pynew()
const numpy = PythonCall.pynew()
const mpl = PythonCall.pynew()

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Surfaces
using PlotsBase.Subplots
using PlotsBase.Commons
using PlotsBase.Colors
using PlotsBase.Arrows
using PlotsBase.Shapes
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Ticks
using PlotsBase.Axes

struct PythonPlotBackend <: PlotsBase.AbstractBackend end

function PlotsBase.extension_init(::PythonPlotBackend)
    PythonCall.pycopy!(mpl, PythonCall.pyimport("matplotlib"))
    PythonCall.pycopy!(mpl_toolkits, PythonCall.pyimport("mpl_toolkits"))
    PythonCall.pycopy!(numpy, PythonCall.pyimport("numpy"))
    PythonCall.pyimport("mpl_toolkits.axes_grid1")
    numpy.seterr(invalid = "ignore")

    @static if false
        # FIXME: __init__ is bypassed in PythonPlot see PythonPlot.jl/src/init.jl
        # we duplicate the code of PythonPlot here
        PythonPlot.version =
            PythonPlot.vparse(PythonCall.pyconvert(String, mpl.__version__))
        backend_gui = PythonPlot.find_backend(mpl)
        PythonPlot.backend = backend_gui[1]
        PythonPlot.gui = backend_gui[2]
        PythonCall.pycopy!(PythonPlot.pyplot, PythonCall.pyimport("matplotlib.pyplot"))  # raw Python module
        PythonCall.pycopy!(
            PythonPlot.Gcf,
            PythonCall.pyimport("matplotlib._pylab_helpers").Gcf,
        )
        PythonCall.pycopy!(PythonPlot.orig_gcf, PythonPlot.pyplot.gcf)
        PythonCall.pycopy!(PythonPlot.orig_figure, PythonPlot.pyplot.figure)
        PythonPlot.pyplot.gcf = PythonPlot.gcf
        PythonPlot.pyplot.figure = PythonPlot.figure
    end

    PythonPlot.ioff()  # we don't want every command to update the figure

    # WARNING: matplotlib uses a reverse convention: `labeltop` instead of `toplabel`
    for keyword in (:linthresh, :base, :label)
        Commons.new_attr_dict!(keyword)
        for letter in (:x, :y, :z, Symbol(), :top, :bottom, :left, :right)
            Commons.set_attr_symbol!(keyword, string(letter))
        end
    end
    if PythonPlot.version < v"3.4"
        @maxlog_warn """You are using Matplotlib $(PythonPlot.version), which is no longer
        officially supported by the Plots community. To ensure smooth PlotsBase.jl
        integration update your Matplotlib library to a version ≥ 3.4.0
        """
    end
    # problem: github.com/tbreloff/Plots.jl/issues/308
    # solution: hack from @stevengj: github.com/JuliaPy/PyPlot.jl/pull/223#issuecomment-229747768
    return let otherdisplays =
            splice!(Base.Multimedia.displays, 2:length(Base.Multimedia.displays))
        append!(Base.Multimedia.displays, otherdisplays)
    end
end

PlotsBase.@extension_static PythonPlotBackend pythonplot

const _pythonplot_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :padding,
        :legend_background_color,
        :background_color_inside,
        :background_color_outside,
        :foreground_color_grid,
        :legend_foreground_color,
        :foreground_color_title,
        :foreground_color_axis,
        :foreground_color_border,
        :foreground_color_guide,
        :foreground_color_text,
        :label,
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
        :bar_width,
        :title,
        :titlelocation,
        :title_font,
        :window_title,
        :guide,
        :guide_position,
        :limits_modifiers,
        :lims,
        :ticks,
        :scale,
        :flip,
        :rotation,
        :title_font_family,
        :title_font_size,
        :title_font_color,
        :legend_font_family,
        :legend_font_size,
        :legend_font_color,
        :tick_font_family,
        :tick_font_size,
        :tick_font_color,
        :guide_font_family,
        :guide_font_size,
        :guide_font_color,
        :grid,
        :gridalpha,
        :gridstyle,
        :gridlinewidth,
        :foreground_color_minor_grid,
        :minorgrid,
        :minorgridalpha,
        :minorgridlinewidth,
        :minorgridstyle,
        :minorticks,
        :border_width,
        :tick_line_width,
        :legend_position,
        :legend_title,
        :colorbar,
        :colorbar_title,
        :colorbar_entry,
        :colorbar_ticks,
        :colorbar_formatter,
        :colorbar_tick_font_family,
        :colorbar_tick_font_size,
        :colorbar_tick_font_halign,
        :colorbar_tick_font_valign,
        :colorbar_tick_font_rotation,
        :colorbar_tick_font_color,
        :colorbar_title_font_color,
        :colorbar_title_font_size,
        :colorbar_scale,
        :colorbar_border_color,
        :colorbar_border_width,
        :colorbar_tick_color,
        :colorbar_tick_line_width,
        :colorbar_tick_font,
        :colorbar_width,
        :colorbar_extend,
        :colorbar_height,
        :marker_z,
        :line,
        :line_z,
        :fill,
        :fill_z,
        :font_family,
        :font_family_subplot,
        Commons._font_weight_attrs...,
        :legend_column,
        :legend_order,
        :legend_markersize,
        :legend_linewidth,
        :scaling,
        :legend_font,
        :legend_title,
        :legend_title_font_color,
        :legend_title_font_family,
        :legend_title_font_size,
        :levels,
        :ribbon,
        :quiver,
        :arrow,
        :overwrite_figure,
        :theta_offset,
        :normalize,
        :weights,
        :contours,
        :aspect_ratio,
        :clims,
        :inset_subplots,
        :dpi,
        :stride,
        :framestyle,
        :tick_direction,
        :camera,
        :contour_labels,
        :contour_label_positions,
        :interpolate,
        :connections,
    ]
)

const _pythonplot_seriestypes = [
    :path,
    :steppre,
    :stepmid,
    :steppost,
    :shape,
    :straightline,
    :scatter,
    :hexbin,
    :heatmap,
    :image,
    :contour,
    :contour3d,
    :path3d,
    :scatter3d,
    :mesh3d,
    :surface,
    :wireframe,
]

const _pythonplot_styles = [:auto, :solid, :dash, :dot, :dashdot]
const _pythonplot_markers = vcat(Commons._all_markers, :pixel)
const _pythonplot_scales = [:identity, :ln, :log2, :log10]

# github.com/stevengj/PythonPlot.jl

PlotsBase.is_marker_supported(::PythonPlotBackend, shape::Shape) = true  # COV_EXCL_LINE
PlotsBase.is_extra_kwarg_supported(::PythonPlotBackend, k) = k in (:mincnt, :edgecolors, :rasterized)

_py_handle_surface(v) = v
_py_handle_surface(z::Surface) = z.surf

_py_color(s) = _py_color(parse(Colorant, string(s)))
_py_color(c::Colorant) = [red(c), green(c), blue(c), alpha(c)]  # NOTE: returning a tuple fails `PythonPlot`
_py_color(cs::AVec) = map(_py_color, cs)
_py_color(grad::PlotUtils.AbstractColorList) = _py_color(PlotUtils.color_list(grad))
_py_color(c::Colorant, α) = _py_color(plot_color(c, α))
# a gradient without values to look up takes its middle color
_py_color(grad::PlotUtils.ColorGradient, α) = _py_color(single_color(grad), α)

# matplotlib draws no colorbar for a single value or none
_py_clims((lo, hi)) = !(isfinite(lo) && isfinite(hi)) ? (0.0, 1.0) : lo == hi ? (lo - 0.5, hi + 0.5) : (lo, hi)

# the color limits of a subplot, or of one of its series
function _py_clims(sp::Subplot, series::Series...)
    lo, hi = get_clims(sp, series...)
    # a single value gets widened to both sides, below zero for a small one
    usable = lo > 0 && hi > 0 && (lo != hi || lo > 0.5)
    (sp[:colorbar_scale] ∈ _log_scales && !usable) || return _py_clims((lo, hi))
    return _py_clims(PlotsBase.Colorbars.positive_clims(sp, (lo, hi), series...))
end

function _py_colormap(cg::PlotUtils.ColorGradient)
    pyvals = collect(zip(cg.values, _py_color(PlotUtils.color_list(cg))))
    cm = mpl.colors.LinearSegmentedColormap.from_list("tmp", pyvals)
    cm.set_bad(color = (0, 0, 0, 0.0), alpha = 0.0)
    return cm
end
function _py_colormap(cg::PlotUtils.CategoricalColorGradient)
    r = range(0, 1; length = 256)
    pyvals = collect(zip(r, _py_color(cg[r])))
    cm = mpl.colors.LinearSegmentedColormap.from_list("tmp", pyvals)
    cm.set_bad(color = (0, 0, 0, 0.0), alpha = 0.0)
    return cm
end
_py_colormap(c) = _py_colormap(_as_gradient(c))

PlotsBase.Colorbars.colors_surface_by_fill_z(::PythonPlotBackend, zsize, wsize) = true  # COV_EXCL_LINE

# the colors of the faces on the scale of the colorbar, without one where `fill_z` is `NaN`
function _py_facecolors(series::Series, zsize, norm)
    w = float.(_py_handle_surface(series[:fill_z]))
    if size(w) == zsize
        # a value for each point colors a face by the mean of its corners, as GR does
        w = (w[1:(end - 1), 1:(end - 1)] .+ w[2:end, 1:(end - 1)] .+ w[1:(end - 1), 2:end] .+ w[2:end, 2:end]) ./ 4
    end
    rgba = _py_surfacecolormap(series)(norm(numpy.asarray(w)))
    series[:lighting] || return rgba
    light = mpl.colors.LightSource(270, 45)
    height = numpy.nan_to_num(w; nan = ignorenan_minimum(w))  # the light spreads a `NaN` to the faces around it
    rgb = light.shade_rgb(numpy.take(rgba, 0:2; axis = 2), height; vert_exag = 0.1, blend_mode = "soft")
    return numpy.dstack((rgb, numpy.take(rgba, 3; axis = 2)))
end

# get the style (solid, dashed, etc)
function _py_linestyle(seriestype::Symbol, linestyle::Symbol)
    seriestype ≡ :none && return " "
    linestyle ≡ :solid && return "-"
    linestyle ≡ :dash && return "--"
    linestyle ≡ :dot && return ":"
    linestyle ≡ :dashdot && return "-."
    @maxlog_warn "Unknown linestyle $linestyle"
    return "-"
end

function _py_marker(marker::Shape)
    x, y = coords(marker)
    n = length(x)
    mat = zeros(n + 1, 2)
    @inbounds for i in eachindex(x)
        mat[i, 1] = x[i]
        mat[i, 2] = y[i]
    end
    mat[n + 1, :] = @view mat[1, :]
    return mpl.path.Path(mat)
end

# get the marker shape
function _py_marker(marker::Symbol)
    marker ≡ :none && return " "
    marker ≡ :circle && return "o"
    marker ≡ :rect && return "s"
    marker ≡ :diamond && return "D"
    marker ≡ :utriangle && return "^"
    marker ≡ :dtriangle && return "v"
    marker ≡ :+ && return "+"
    marker ≡ :x && return "x"
    marker ≡ :star5 && return "*"
    marker ≡ :pentagon && return "p"
    marker ≡ :hexagon && return "h"
    marker ≡ :octagon && return "8"
    marker ≡ :pixel && return ","
    marker ≡ :hline && return "_"
    marker ≡ :vline && return "|"
    let _shapes = Shapes._shapes
        haskey(_shapes, marker) && return _py_marker(_shapes[marker])
    end
    @maxlog_warn "Unknown marker $marker"
    return "o"
end

# _py_marker(markers::AVec) = map(_py_marker, markers)
function _py_marker(markers::AVec)
    @maxlog_warn "Vectors of markers are currently unsupported in PythonPlot: $markers"
    return markers |> first |> _py_marker
end

# pass through
function _py_marker(marker::AbstractString)
    @assert length(marker) == 1
    return marker
end

function _py_stepstyle(seriestype::Symbol)
    seriestype ≡ :steppost && return "steps-post"
    seriestype ≡ :stepmid && return "steps-mid"
    seriestype ≡ :steppre && return "steps-pre"
    return "default"
end

function _py_fillstepstyle(seriestype::Symbol)
    seriestype ≡ :steppost && return "post"
    seriestype ≡ :stepmid && return "mid"
    seriestype ≡ :steppre && return "pre"
    return nothing
end

_py_fillstyle(::Nothing) = nothing
_py_fillstyle(fillstyle::Symbol) = string(fillstyle)

function _py_get_matching_math_font(parent_fontfamily)
    # matplotlib supported math fonts according to
    # matplotlib.org/stable/tutorials/text/mathtext.html
    _py_math_supported_fonts = Dict{String, String}(
        "serif" => "dejavuserif",
        "sans-serif" => "dejavusans",
        "stixsans" => "stixsans",
        "stix" => "stix",
        "cm" => "cm",
    )
    # Fallback to "dejavusans" or "dejavuserif" in case the parentfont is different
    # from supported by matplotlib fonts
    matching_font(font) = occursin("serif", lowercase(font)) ? "dejavuserif" : "dejavusans"
    return get(_py_math_supported_fonts, parent_fontfamily, matching_font(parent_fontfamily))
end

get_locator_and_formatter(vals::AVec) =
    mpl.ticker.FixedLocator(eachindex(vals)), mpl.ticker.FixedFormatter(vals)

# `mathdefault` takes the font of the text, where a formula has the math font
PlotsBase.labelfunc(scale::Symbol, backend::PythonPlotBackend) =
    (s -> PythonPlot.LaTeXStrings.latexstring("\\mathdefault{", s, "}")) ∘ PlotsBase.labelfunc_tex(scale)

_py_mask_nans(z) = PythonPlot.pycall(numpy.ma.masked_invalid, z)

# ---------------------------------------------------------------------------

function fix_xy_lengths!(plt::Plot{PythonPlotBackend}, series::Series)
    return if (x = series[:x]) ≢ nothing
        y = series[:y]
        nx, ny = length(x), length(y)
        if !(get(series.plotattributes, :z, nothing) isa Surface || nx == ny)
            if nx < ny
                series[:x] = map(i -> Float64(x[mod1(i, nx)]), 1:ny)
            else
                series[:y] = map(i -> Float64(y[mod1(i, ny)]), 1:nx)
            end
        end
    end
end

is_valid_cgrad_color(::PlotUtils.ColorSchemes.ColorScheme) = true  # COV_EXCL_LINE
is_valid_cgrad_color(::PlotUtils.ColorGradient) = true  # COV_EXCL_LINE
is_valid_cgrad_color(::AbstractVector) = true  # COV_EXCL_LINE
is_valid_cgrad_color(::Nothing) = false  # COV_EXCL_LINE
is_valid_cgrad_color(::Symbol) = true  # COV_EXCL_LINE
is_valid_cgrad_color(::Any) = false  # COV_EXCL_LINE

# `cgrad` makes a categorical gradient continuous unless asked otherwise
_py_cgrad(color, alpha) = cgrad(
    color; alpha, categorical = color isa PlotUtils.CategoricalColorGradient ? true : nothing,
)

_py_linecolormap(series::Series) =
if (color = get(series, :linecolor, nothing)) |> is_valid_cgrad_color
    _py_colormap(_py_cgrad(color, get_linealpha(series)))
else
    nothing
end
_py_fillcolormap(series::Series) =
if (color = get(series, :fillcolor, nothing)) |> is_valid_cgrad_color
    _py_colormap(_py_cgrad(color, PlotsBase.uniform_fillalpha(series)))
else
    nothing
end
# a single color fills a heatmap or surface with that color and a palette gives categories, as in the other backends
_py_surfacecolormap(series::Series) =
if (color = get(series, :fillcolor, nothing)) isa Union{Colorant, PlotUtils.ColorPalette}
    _py_colormap(_py_cgrad(_as_gradient(color), get_fillalpha(series)))
else
    _py_fillcolormap(series)
end
_py_markercolormap(series::Series) =
if (color = get(series, :markercolor, nothing)) |> is_valid_cgrad_color
    _py_colormap(_py_cgrad(color, get_markeralpha(series)))
else
    nothing
end

# ---------------------------------------------------------------------------
# Figure utils -- F*** matplotlib for making me work so hard to figure this crap out

# the drawing surface
_py_canvas(fig) = fig.canvas

# the object controlling draw commands
_py_renderer(fig) = _py_canvas(fig).get_renderer()

# draw commands... paint the screen (probably updating internals too)
_py_drawfig(fig) = fig.draw(_py_renderer(fig))

# `get_points` returns a numpy array in the form [x0 y0; x1 y1] coords (origin is bottom-left (0, 0)!)
_py_extents(obj) = PythonPlot.PyArray(obj.get_window_extent().get_points())

# see cjdoris.github.io/PythonCall.jl/stable/conversion-to-julia/#py2jl-conversion
to_vec(x) = PythonPlot.pyconvert(Vector, x)
to_str(x) = PythonPlot.pyconvert(String, x)

# compute a bounding box (with origin top-left), however PythonPlot gives coords with origin bottom-left
function _py_bbox(obj)
    pyisnone(obj) && return _py_bbox(nothing)
    fl, fr, fb, ft = bb = _py_extents(obj.get_figure())
    l, r, b, t = ex = _py_extents(obj)
    # @show obj bb ex
    x0, y0, w, h = l * px, (ft - t) * px, (r - l) * px, (t - b) * px
    # @show w h
    return BoundingBox(x0, y0, w, h)
end

_py_bbox(::Nothing) = BoundingBox(0mm, 0mm)

# get the bounding box of the union of the objects
function _py_bbox(v::AVec)
    bbox_union = DEFAULT_BBOX[]
    for obj in v
        bbox_union += _py_bbox(obj)
    end
    return bbox_union
end

get_axis(l::Symbol, x::Union{Symbol, AbstractString}) = Symbol(:get_, l, x)
set_axis(l::Symbol, x::Union{Symbol, AbstractString}) = Symbol(:set_, l, x)

# bounding box: union of axis tick labels
function _py_bbox_ticks(ax, letter)
    to_str(ax.name) == "3d" && return _py_bbox(nothing)  # FIXME: broken in `3d` (huge extents)
    labels = getproperty(ax, get_axis(letter, :ticklabels))() |> to_vec
    # `matplotlib` locators also give ticks out of the limits, which it doesn't draw
    lo, hi = minmax(to_vec(getproperty(ax, get_axis(letter, :lim))())...)
    tol = 1.0e-8 * (hi - lo)
    i = letter ≡ :x ? 0 : 1
    filter!(t -> lo - tol ≤ PythonPlot.pyconvert(Float64, t.get_position()[i]) ≤ hi + tol, labels)
    # the common factor or offset, e.g. `1e8`
    offset = getproperty(ax, get_axis(letter, :axis))().get_offset_text()
    isempty(to_str(offset.get_text())) || push!(labels, offset)
    return _py_bbox(labels)
end

# bounding box: axis guide
_py_bbox_axislabel(ax, letter) =
    getproperty(ax, get_axis(letter, :axis))().label |> _py_bbox

# bounding box: union of axis ticks and guide
function _py_bbox_axis(ax, letter)
    ticks = _py_bbox_ticks(ax, letter)
    labels = _py_bbox_axislabel(ax, letter)
    return ticks + labels
end

# bounding box: axis title
function _py_bbox_title(ax)
    bb = DEFAULT_BBOX[]
    for s in (:title, :_left_title, :_right_title)
        bb += _py_bbox(getproperty(ax, s))
    end
    return bb
end

# bounding box: legend
_py_bbox_legend(ax) = _py_bbox(ax.get_legend())
_py_scale(x, category, ptsz) = ptsz * PlotsBase.get_scaling(x, category)

# the colorbar of a polar plot is as long as its circle, not as the area which holds the circle
function _py_span_cbar!(cax, ax, horizontal::Bool)
    locator = cax.get_axes_locator()
    spanned = (_, renderer) -> begin
        bar, circle = locator(cax, renderer), ax.get_position(original = false)
        along, across = horizontal ? (circle, bar) : (bar, circle)
        mpl.transforms.Bbox.from_bounds(along.x0, across.y0, along.width, across.height)
    end
    cax.set_axes_locator(PythonCall.pyfunc(spanned))
    return cax
end

"""
    _py_shrink_cbar!(cax, frac, horizontal)

Shrink the colorbar axes `cax` to the fraction `frac` of its length, keeping it centered.
The axes created by an axes divider are positioned by a locator, which is therefore wrapped
instead of setting the position directly. A `frac` of `:auto` leaves `cax` untouched.
"""
function _py_shrink_cbar!(cax, frac, horizontal::Bool)
    frac ≡ :auto && return cax
    locator = cax.get_axes_locator()
    shrunk = (ax, renderer) -> begin
        bb = locator(ax, renderer)
        x, y, w, h = (
            PythonCall.pyconvert(Float64, getproperty(bb, s)) for
                s in (:x0, :y0, :width, :height)
        )
        mpl.transforms.Bbox.from_bounds(
            horizontal ? x + 0.5(1 - frac)w : x,
            horizontal ? y : y + 0.5(1 - frac)h,
            horizontal ? frac * w : w,
            horizontal ? h : frac * h,
        )
    end
    cax.set_axes_locator(PythonCall.pyfunc(shrunk))
    return cax
end

# ---------------------------------------------------------------------------

# Create the window/figure for this backend.
function PlotsBase._create_backend_figure(plt::Plot{PythonPlotBackend})
    w, h = map(s -> Commons.px2inch(s * plt[:dpi] / DPI), plt[:size])
    # reuse the current figure ?
    return plt[:overwrite_figure] ? PythonPlot.gcf() : PythonPlot.figure()
end

# Set up the subplot within the backend object.
# function _initialize_subplot(plt::Plot{PythonPlotBackend}, sp::Subplot{PythonPlotBackend})

function _py_init_subplot(plt::Plot{PythonPlotBackend}, sp::Subplot{PythonPlotBackend})
    fig = plt.o
    projection = (proj = sp[:projection]) ∈ (nothing, :none) ? nothing : string(proj)
    kw = if projection == "3d"
        # PythonPlot defaults to "persp" projection by default, we choose to unify backends
        # by using a default "ortho" proj when `:auto`
        (;
            proj_type = (
                auto = "ortho",
                ortho = "ortho",
                orthographic = "ortho",
                persp = "persp",
                perspective = "persp",
            )[sp[:projection_type]],
        )
    else
        (;)
    end
    # add a new axis, and force it to create a new one by setting a distinct label
    return sp.o = fig.add_subplot(; label = string(gensym()), projection, kw...)
end

# ---------------------------------------------------------------------------
const _py_line_series = :path, :path3d, :steppre, :stepmid, :steppost, :straightline
const _py_marker_series =
    :path, :scatter, :path3d, :scatter3d, :steppre, :stepmid, :steppost, :bar
const _py_legend_series = :path, :straightline, :scatter, :steppre, :stepmid, :steppost, :contour

function _py_clabel(series::Series, handle; kw...)
    # the labels take the colors of the lines, which would hide them on the bands of a fill
    colors = series[:fillrange] ≡ nothing ? nothing : [_py_color(series[:subplot][:foreground_color_subplot])]
    levels = PythonCall.pyconvert(Vector{Float64}, handle.levels)
    texts = DataSeries.contour_label_texts(series, levels)
    fmt = texts ≡ nothing ? (;) : (; fmt = PythonCall.pydict(Dict(zip(levels, string.(texts)))))
    fontsize = _py_scale(series, :fonts, PythonCall.pyconvert(Float64, PythonPlot.matplotlib.rcParams["font.size"]))
    # not `handle.clabel`, 3d axes leave the labels out here, where it fails
    return series[:subplot].o.clabel(handle, handle.levels; colors, fontsize, fmt..., kw...)
end

# matplotlib picks the nearest line on screen, so this needs the final scales, limits and plot areas
function _py_clabel_positions(plt::Plot{PythonPlotBackend})
    contours = filter(plt.series_list) do series
        series[:seriestype] ≡ :contour && series[:contour_label_positions] ≢ nothing
    end
    isempty(contours) && return
    plt.o.canvas.draw()
    for series in contours
        sp = series[:subplot]
        handle = first(series[:serieshandle])
        # matplotlib fails without a line to label, or with a point which is nowhere on screen
        any(path -> length(path.vertices) > 0, handle.get_paths()) || continue
        points = map(series[:contour_label_positions]) do (x, y)
            DataSeries.coordinate_value(sp[:xaxis], x), DataSeries.coordinate_value(sp[:yaxis], y)
        end
        filter!(points) do point
            all(isfinite, PythonCall.pyconvert(Vector{Float64}, handle.axes.transData.transform(point)))
        end
        _py_clabel(series, handle; manual = points)
    end
    return
end

function _py_add_series(plt::Plot{PythonPlotBackend}, series::Series)
    # plotattributes = series.plotattributes
    st = series[:seriestype]
    sp = series[:subplot]
    xaxis, yaxis = sp[:xaxis], sp[:yaxis]
    ax = sp.o

    # PythonPlot doesn't handle mismatched x/y
    fix_xy_lengths!(plt, series)

    # ax = getAxis(plt, series)
    x, y, z = (_py_handle_surface(series[letter]) for letter in (:x, :y, :z))
    if st ≡ :straightline
        x, y = PlotsBase.straightline_data(series)
    elseif st ≡ :shape
        x, y = PlotsBase.shape_data(series)
    end

    # make negative radii positive and flip the angle (PythonPlot ignores negative radii)
    if ispolar(series) && length(x) == length(y)
        x = @. ifelse(y < 0, x - π, x)
        y = abs.(y)
    end

    xyargs = st ∈ Commons._3dTypes ? (x, y, z) : (x, y)

    # handle zcolor and get c/cmap
    needs_colorbar = hascolorbar(sp)
    vmin, vmax = clims = _py_clims(sp, series)

    # Dict to store extra kwargs
    extrakw = if st ≡ :wireframe || st ≡ :hexbin
        # vmin, vmax cause an error for wireframe plot
        # We are not supporting clims for hexbin as calculation of bins is not trivial
        KW()
    elseif sp[:colorbar_scale] ∈ _log_scales
        # a `norm` maps the data through the colorbar scale, and is exclusive with vmin / vmax
        KW(:norm => mpl.colors.LogNorm(vmin = vmin, vmax = vmax))
    else
        KW(:vmin => vmin, :vmax => vmax)
    end

    # holds references to any python object representing the matplotlib series
    handles = []
    push_h(x) = push!(handles, x)

    # pass in an integer value as an arg, but a levels list as a keyword arg
    levels = series[:levels]
    # within given `clims` the levels spread over them, as on GR, where matplotlib spreads them over the data
    # pointed ends, as `clims`, take levels given to `contourf`
    extended = series[:fillrange] ≢ nothing && any(Colorbars.colorbar_extends(sp))
    if isscalar(levels) && iscontour(series) && (sp[:clims] ≢ :auto || extended)
        levels = collect(contour_levels(series, clims))
    end
    levelargs = isscalar(levels) ? levels : ()
    isvector(levels) && (extrakw[:levels] = levels)

    # add custom frame shapes to markershape?
    series_annotations_shapes!(series, :xy)

    # some defaults
    cbar_scale = sp[:colorbar_scale]
    linewidths = linewidth = _py_scale(plt, :lines, get_linewidth(series))
    linestyles = linestyle = _py_linestyle(st, get_linestyle(series))
    edgecolor = edgecolors = _py_color(get_linecolor(series, 1, cbar_scale))
    facecolor = facecolors = _py_color(series[:fillcolor])
    zorder = findfirst(s -> s ≡ series, series_list(sp))  # as ordered by `z_order`
    alpha = get_fillalpha(series)
    label = series[:label]

    # add lines ?
    if st ∈ _py_line_series && maximum(series[:linewidth]) > 0
        segments = series_segments(series, st; check = true)
        segments = DataSeries.join_segments(series, segments, clims, cbar_scale)
        color_of(i) = _py_color(single_color(get_linecolor(series, clims, i, cbar_scale)), get_linealpha(series, i))
        width_of(i) = _py_scale(plt, :lines, get_linewidth(series, i))
        style_of(i) = _py_linestyle(st, get_linestyle(series, i))
        # a `plot` call for each segment is slow. In 3d a collection is layered by its depth, hence `plot` there
        if length(segments) > 1 && DataSeries.has_attribute_segments(series) && !RecipesPipeline.is3d(sp)
            inds = [segment.attr_index for segment in segments]
            drawstyle = _py_stepstyle(st)
            paths = map(segments) do segment
                points = map(arg -> Float64.(arg[segment.range]), xyargs)
                if drawstyle == "default"
                    numpy.asarray(stack(points))
                else
                    # the corners, which `plot` would add for its `drawstyle`
                    mpl.cbook.STEP_LOOKUP_MAP[drawstyle](points...).T
                end
            end
            # a `PolyCollection`, as the `:best` legend position does not look at the paths of a `LineCollection`
            mpl.collections.PolyCollection(
                PythonCall.pylist(paths);
                closed = false,
                label,
                facecolors = "none",
                edgecolors = numpy.asarray(stack(color_of, inds; dims = 1)),
                linewidths = Float64[width_of(i) for i in inds],
                linestyles = PythonCall.pylist(map(style_of, inds)),
                capstyle = "butt",
                joinstyle = "round",  # as `Line2D`
                zorder,
            ) |>
                ax.add_collection |>
                push_h
        else
            for (k, segment) in enumerate(segments)
                i, rng = segment.attr_index, segment.range
                ax.plot(
                    map(arg -> arg[rng], xyargs)...;
                    label = k == 1 ? label : "",
                    color = color_of(i),
                    linewidth = width_of(i),
                    linestyle = style_of(i),
                    solid_capstyle = "butt",
                    dash_capstyle = "butt",
                    drawstyle = _py_stepstyle(st),
                    zorder,
                ) |> push_h
            end
        end

        if (a = series[:arrow]) ≢ nothing && !RecipesPipeline.is3d(st)  # TODO: handle 3d later
            if typeof(a) != Arrow
                @maxlog_warn "Unexpected type for arrow: $(typeof(a))"
            else
                arrowprops = Dict(
                    "arrowstyle" => "simple,head_length=$(a.headlength),head_width=$(a.headwidth)",
                    "linewidth" => linewidth,
                    "linestyle" => linestyle,
                    "shrinkA" => 0,
                    "shrinkB" => 0,
                )
                for (side, xs, ys) in ((:head, x, y), (:tail, reverse(x), reverse(y)))
                    a.side in (side, :both) || continue
                    add_arrows(xs, ys) do xyprev, xy, i
                        # the head takes the color of the segment it ends
                        k = side ≡ :head ? i - 1 : length(x) + 1 - i
                        c = _py_color(single_color(get_linecolor(series, clims, k, cbar_scale)), get_linealpha(series, k))
                        ax.annotate(
                            "";
                            xytext = (0.001xyprev[1] + 0.999xy[1], 0.001xyprev[2] + 0.999xy[2]),
                            zorder = 999,
                            arrowprops = merge(arrowprops, Dict("edgecolor" => c, "facecolor" => c)),
                            xy,
                        )
                    end
                end
            end
        end
    end

    # add markers ?
    if series[:markershape] ≢ :none && st ∈ _py_marker_series
        # points which share a shape and a stroke style go to one `scatter`, as a call for each is slow.
        # Not in 3d, where each call has its own depth shading
        look(i) = _cycle(series[:markershape], i), _cycle(series[:markerstrokestyle], i)
        groups = Vector{DataSeries.SeriesSegment}[]
        for segment in series_segments(series, :scatter)
            if !isfinite(_cycle(series[:markersize], segment.attr_index))
                continue  # matplotlib fails to draw it
            end
            if length(segment.range) == 1 && !isempty(groups) && !RecipesPipeline.is3d(sp) &&
                    length(last(groups)[1].range) == 1 && look(last(groups)[1].attr_index) == look(segment.attr_index)
                push!(last(groups), segment)
            else
                push!(groups, [segment])
            end
        end
        for group in groups
            i = group[1].attr_index
            shape, strokestyle = look(i)
            # matplotlib scales its "," marker like any other
            pixel = shape ≡ :pixel
            size_of(i) = pixel ? (72 / DPI)^2 : _py_scale(series, :markers, _cycle(series[:markersize], i)) .^ 2
            markercolor_of(i) = _py_color(get_markercolor(series, i, cbar_scale), get_markeralpha(series, i))
            strokecolor_of(i) = _py_color(get_markerstrokecolor(series, i), get_markerstrokealpha(series, i))
            linewidth_of(i) = pixel ? 0 : _py_scale(plt, :lines, get_markerstrokewidth(series, i))
            rng, s, facecolors, edgecolors, linewidths = if length(group) == 1
                group[1].range, size_of(i), markercolor_of(i), strokecolor_of(i), linewidth_of(i)
            else
                inds = [segment.attr_index for segment in group]
                (
                    [first(segment.range) for segment in group],
                    Float64[size_of(i) for i in inds],
                    numpy.asarray(stack(markercolor_of, inds; dims = 1)),
                    numpy.asarray(stack(strokecolor_of, inds; dims = 1)),
                    Float64[linewidth_of(i) for i in inds],
                )
            end
            args = x[rng], y[rng]
            RecipesPipeline.is3d(sp) && (args = (args..., z[rng]))
            ax.scatter(
                args...;
                zorder = zorder + 0.5,
                marker = _py_marker(shape),
                s,
                facecolors,
                edgecolors,
                linewidths,
                linestyles = _py_linestyle(st, strokestyle),
                label,
                extrakw...,
            ) |> push_h
        end
    end

    if st ≡ :shape
        # matplotlib misplaces gouraud triangles on non-affine axes, where the shapes keep their mean color
        linear = !ispolar(series) && sp[:xaxis][:scale] ≡ sp[:yaxis][:scale] ≡ :identity
        corners = linear ? PlotsBase.DataSeries.shape_corners(series) : nothing
        segments = series_segments(series, st)
        # many shapes go to one collection. A collection has one hatch, and gradients go between the outlines
        if corners ≡ nothing && series[:fillstyle] ≡ nothing && DataSeries.has_attribute_segments(series)
            shapes = filter(segment -> length(segment.range) > 1, collect(segments))
            if length(shapes) > 1
                inds = [segment.attr_index for segment in shapes]
                paths = map(shapes) do segment
                    numpy.asarray(Float64[x[segment.range] y[segment.range]])
                end
                edgecolor_of(i) = _py_color(get_linecolor(series, clims, i, cbar_scale), get_linealpha(series, i))
                facecolor_of(i) = _py_color(get_fillcolor(series, clims, i, cbar_scale), get_fillalpha(series, i))
                mpl.collections.PolyCollection(
                    PythonCall.pylist(paths);
                    closed = false,
                    label,
                    edgecolors = numpy.asarray(stack(edgecolor_of, inds; dims = 1)),
                    facecolors = numpy.asarray(stack(facecolor_of, inds; dims = 1)),
                    linewidths = Float64[_py_scale(plt, :lines, get_linewidth(series, i)) for i in inds],
                    linestyles = PythonCall.pylist([_py_linestyle(st, get_linestyle(series, i)) for i in inds]),
                    capstyle = "butt",
                    joinstyle = "miter",  # as `PathPatch`
                    zorder,
                ) |>
                    ax.add_collection |>
                    push_h
                segments = ()
            end
        end
        for segment in segments
            i, rng = segment.attr_index, segment.range
            if length(rng) > 1
                lc = get_linecolor(series, clims, i, cbar_scale)
                fc = get_fillcolor(series, clims, i, cbar_scale)
                la = get_linealpha(series, i)
                fa = get_fillalpha(series, i)
                ls = get_linestyle(series, i)
                fs = get_fillstyle(series, i)
                has_fs = !isnothing(fs)

                path = mpl.path.Path(hcat(x[rng], y[rng]))

                # colors interpolated between the corners, over a fan of triangles from the first one
                if corners ≢ nothing && !has_fs && length(rng) > 2
                    ax.tripcolor(
                        x[rng], y[rng], corners[i][2];
                        triangles = [(0, k, k + 1)[j] for k in 1:(length(rng) - 2), j in 1:3],
                        shading = "gouraud",
                        cmap = _py_colormap(PlotsBase.Commons.get_gradient(series[:fillcolor])),
                        alpha = fa,
                        zorder,
                        extrakw...,
                    ) |> push_h
                end

                # shape outline (and potentially solid fill)
                mpl.patches.PathPatch(
                    path;
                    edgecolor = _py_color(lc, la),
                    facecolor = _py_color(fc, has_fs ? 0 : fa),
                    linewidth = _py_scale(plt, :lines, get_linewidth(series, i)),
                    linestyle = _py_linestyle(st, ls),
                    fill = !has_fs && corners ≡ nothing,
                    zorder,
                    label,
                ) |>
                    ax.add_patch |>
                    push_h
                # shape hatched fill - hatch color/alpha are controlled by edge (not face) color/alpha
                if has_fs
                    mpl.patches.PathPatch(
                        path;
                        label = "",
                        edgecolor = _py_color(fc, fa),
                        facecolor = _py_color(fc, 0), # don't fill with solid background
                        hatch = _py_fillstyle(fs),
                        linewidth = 0, # don't replot shape outline (doesn't affect hatch linewidth)
                        linestyle = _py_linestyle(st, ls),
                        fill = false,
                        zorder,
                    ) |>
                        ax.add_patch |>
                        push_h
                end
            end
        end
    elseif st ≡ :image
        x, y = series[:x], series[:y]
        xmin, xmax = ignorenan_extrema(x)
        ymin, ymax = ignorenan_extrema(y)
        z = if eltype(z) <: Colors.AbstractGray
            float.(Colors.gray.(z))  # `float` keeps the gray type once ColorVectorSpace is loaded
        elseif eltype(z) <: Colorant
            rgba = Array{Float64, 3}(undef, size(z)..., 4)
            rgba[:, :, 1] = Colors.red.(z)
            rgba[:, :, 2] = Colors.green.(z)
            rgba[:, :, 3] = Colors.blue.(z)
            rgba[:, :, 4] = Colors.alpha.(z)
            rgba
        else
            z  # hopefully it's in a data format that will "just work" with imshow
        end
        aspect = if get_aspect_ratio(sp) ≡ :equal
            "equal"
        else
            "auto"
        end
        ax.imshow(
            z;
            cmap = _py_colormap(cgrad(plot_color([:black, :white]))),
            extent = (xmin, xmax, ymax, ymin),
            vmin = 0.0,
            vmax = 1.0,
            zorder,
            aspect,
        ) |> push_h
    elseif st ≡ :heatmap
        xe, ye = PlotsBase.heatmap_edges(x, xaxis[:scale], y, yaxis[:scale], size(z))
        expand_extrema!(xaxis, xe)
        expand_extrema!(yaxis, ye)
        cell_alpha = PlotsBase.heatmap_alpha(series, z)
        opts = (;
            cmap = _py_surfacecolormap(series),
            zorder,
            label,
            extrakw...,
        )
        # agg and vector files show the edges of translucent gouraud triangles, an image of the cells does not
        as_image = series[:interpolate] && x isa AVec && cell_alpha ≢ nothing && !ispolar(series) &&
            xaxis[:scale] ≡ yaxis[:scale] ≡ :identity && !any(isnan, z) &&
            PlotsBase.is_uniformly_spaced(xe) && PlotsBase.is_uniformly_spaced(ye)
        if as_image
            ax.imshow(
                z;
                interpolation = "bilinear",
                origin = "lower",
                extent = (first(xe), last(xe), first(ye), last(ye)),
                aspect = get_aspect_ratio(sp) ≡ :equal ? "equal" : "auto",
                alpha = cell_alpha,
                opts...,
            ) |> push_h
        else
            if series[:interpolate] && x isa AVec
                cell_alpha isa AbstractMatrix &&
                    (cell_alpha = last(PlotsBase.heatmap_interpolation_grid(x, xaxis[:scale], y, yaxis[:scale], cell_alpha)))
                x, y, z = PlotsBase.heatmap_interpolation_grid(x, xaxis[:scale], y, yaxis[:scale], z)
                opts = (; opts..., shading = "gouraud")
            else
                x, y = xe, ye
            end
            # matplotlib leaves out a whole cell which has a corner below the center of the circle
            ispolar(sp) && (y = clamp.(y, axis_limits(sp, :y)...))
            ax.pcolormesh(
                x,
                y,
                _py_mask_nans(z);
                # edgecolors = (series[:linewidth] > 0 ? _py_linecolor(series) : "face"),
                alpha = cell_alpha,
                opts...,
            ) |> push_h
        end
    elseif st ≡ :mesh3d
        # without them, the points are joined as plotly does, by the triangles of their projection on the xy plane
        cns = @something series[:connections] begin
            tri = PythonCall.pyimport("matplotlib.tri").Triangulation(x, y).triangles
            Tuple.(eachrow(PythonCall.pyconvert(Matrix{Int}, tri) .+ 1))
        end
        # a face is a tuple of its corners, as matplotlib takes the length of a Julia
        # matrix for its number of corners and can't convert a vector of vectors
        polygons = if cns isa AbstractVector{<:AbstractVector{<:Integer}}
            # Combination of any polygon types
            map(inds -> Tuple(map(i -> [x[i], y[i], z[i]], inds)), cns)
        elseif cns isa AbstractVector{<:NTuple{N, Integer}} where {N}
            # Only N-gons - connections have to be 1-based (indexing)
            map(inds -> map(i -> [x[i], y[i], z[i]], inds), cns)
        elseif cns isa NTuple{3, <:AbstractVector{<:Integer}}
            # Only triangles - connections have to be 0-based (indexing)
            X, Y, Z = PlotsBase.mesh3d_triangles(x, y, z, cns)
            map(m -> ntuple(k -> [X[m + k], Y[m + k], Z[m + k]], 3), 0:4:(length(X) - 1))
        else
            "Unsupported `:connections` type $(typeof(series[:connections])) for seriestype=$st" |>
                ArgumentError |>
                throw
        end
        flat = PlotsBase.mesh3d_flat_series(series, cns)
        mpl_toolkits.mplot3d.art3d.Poly3DCollection(
            polygons;
            linewidths,
            edgecolors,
            facecolors = _py_color(map(i -> single_color(get_fillcolor(flat, clims, i, cbar_scale)), eachindex(polygons))),
            zorder,
            alpha,
        ) |>
            ax.add_collection3d |>
            push_h
    elseif st ≡ :hexbin
        sekw = series[:extra_kwargs]
        # without data matplotlib draws the edges of all the empty cells
        extrakw[:mincnt] = get(sekw, :mincnt, any(isfinite, x .+ y) ? nothing : 1)
        extrakw[:edgecolors] = get(sekw, :edgecolors, edgecolor)
        ax.hexbin(
            x,
            y;
            C = series[:weights],
            gridsize = series[:bins] ≡ :auto ? 100 : series[:bins],  # 100 is the default value
            cmap = _py_fillcolormap(series),  # applies to the pcolorfast object
            linewidths,
            zorder,
            alpha,
            label,
            extrakw...,
        ) |> push_h
    elseif st ∈ (:contour, :contour3d)
        contour, contourf = ax.contour, ax.contourf
        # a vector of `z` has a value per point, which matplotlib triangulates
        if (scattered = z isa AbstractVector)
            finite = @. isfinite(x) & isfinite(y) & isfinite(z)
            x, y, z = x[finite], y[finite], z[finite]
            contour, contourf = ax.tricontour, ax.tricontourf
        end
        if st ≡ :contour3d
            # matplotlib takes the depth of the extrusion from the distance between two levels, and fails without a line
            zmin, zmax = ignorenan_extrema(z)
            extrakw[:extend3d] = isvector(levels) ? length(levels) > 1 && any(l -> zmin < l < zmax, levels) : zmin < zmax
            if !scattered && (!ismatrix(x) || !ismatrix(y))
                x, y = repeat(x', length(y), 1), repeat(y, 1, length(x))
            end
        end
        if typeof(series[:linecolor]) <: AbstractArray
            extrakw[:colors] = _py_color.(series[:linecolor])
        elseif (cmap = _py_linecolormap(series)) ≢ nothing
            extrakw[:cmap] = cmap
        else
            extrakw[:colors] = [_py_color(series[:linecolor], get_linealpha(series))]
        end
        (
            handle = contour(
                x,
                y,
                z,
                levelargs...;
                linestyles,
                linewidths,
                zorder,
                extrakw...,
            )
        ) |> push_h
        # matplotlib's own levels start at the minimum, where a line only traces flat ground, as the rounding
        # noise around a 2D density. GR draws none there
        if st ≡ :contour && !isvector(levels) && PythonCall.pyconvert(Float64, handle.levels[0]) == ignorenan_minimum(z)
            handle.get_paths()[0] = mpl.path.Path(numpy.empty((0, 2)))
        end
        # `extend3d` puts another collection in place of the contour set
        if st ≡ :contour3d && extrakw[:extend3d] && haskey(series[:extra_kwargs], :rasterized)
            ax.collections[-1].set_rasterized(series[:extra_kwargs][:rasterized])
        end
        # labels at given positions wait for `_update_plot_object`
        DataSeries.has_contour_labels(series) && series[:contour_label_positions] ≡ nothing &&
            _py_clabel(series, handle)

        # contour fills
        if series[:fillrange] ≢ nothing
            delete!(extrakw, :extend3d)  # `contourf` does not take it
            # `contourf` needs two levels, so the sides of a lone one are bands of their own, in the end colors
            if isvector(levels) && length(levels) == 1
                # one outside both the data and the `clims` colors the same from their edge
                level = clamp(float(only(levels)), extrema((clims..., ignorenan_extrema(z)...))...)
                levels = [min(clims[1], prevfloat(level)), level, max(clims[2], nextfloat(level))]
                extrakw[:levels] = levels
                extrakw[:norm] = mpl.colors.BoundaryNorm(levels, 256)
                delete!(extrakw, :vmin)
                delete!(extrakw, :vmax)
            end
            # fill beyond the outer levels with the end colors, as GR does
            if isvector(levels)
                lower, upper = Colorbars.colorbar_extends(sp)
                below = lower || ignorenan_minimum(z) < minimum(levels)
                above = upper || ignorenan_maximum(z) > maximum(levels)
                extrakw[:extend] = below && above ? "both" : below ? "min" : above ? "max" : "neither"
            end
            contourf(
                x,
                y,
                z,
                levelargs...;
                zorder = zorder + 0.5,
                alpha,
                extrakw...,
            ) |> push_h
        end
    elseif st ∈ (:surface, :wireframe)
        if z isa AbstractMatrix
            if !ismatrix(x) || !ismatrix(y)
                x, y = repeat(x', length(y), 1), repeat(y, 1, length(x))
            end
            # 3d axes do not clip, so the cells outside the limits are left out
            (x0, x1), (y0, y1), (z0, z1) = axis_limits.(Ref(sp), (:x, :y, :z))
            z = @. ifelse((x0 ≤ x ≤ x1) & (y0 ≤ y ≤ y1) & (z0 ≤ z ≤ z1), z, NaN)
            if st ≡ :surface
                if series[:fill_z] ≢ nothing
                    # the surface colors are different than z-value
                    norm = get(() -> mpl.colors.Normalize(vmin, vmax), extrakw, :norm)
                    extrakw[:facecolors] = _py_facecolors(series, size(z), norm)
                    extrakw[:shade] = false
                else
                    extrakw[:cmap] = _py_surfacecolormap(series)
                end
            end
            rstride, cstride = series[:stride]
            getproperty(ax, Symbol(:plot_, st))(
                x,
                y,
                z;
                edgecolor,
                linewidth,
                rstride,
                cstride,
                zorder,
                label,
                extrakw...,
            ) |> push_h

            # contours on the axis planes
            series[:contours] && for (zdir, mat) in (("x", x), ("y", y), ("z", z))
                offset = zdir == "y" ? ignorenan_maximum(mat) : ignorenan_minimum(mat)
                ax.contourf(
                    x,
                    y,
                    z,
                    levelargs...;
                    cmap = _py_surfacecolormap(series),
                    offset,  # where to draw the contour plane
                    zdir,
                ) |> push_h
            end
        elseif typeof(z) <: AbstractVector
            # tri-surface plot (matplotlib.org/mpl_toolkits/mplot3d/tutorial.html#tri-surface-plots)
            ax.plot_trisurf(
                x,
                y,
                z;
                cmap = _py_surfacecolormap(series),
                edgecolor,
                linewidth,
                zorder,
                label,
                extrakw...,
            ) |> push_h
        else
            error("Unsupported z type $(typeof(z)) for seriestype=$st")
        end
    end

    series[:serieshandle] = handles

    # # smoothing
    # handleSmooth(plt, ax, series, series[:smooth])

    # handle area filling
    if (fillrange = series[:fillrange]) ≢ nothing && st ∉ (:contour, :contour3d)
        for segment in series_segments(series, st)
            i, rng = segment.attr_index, segment.range
            f, dim1, dim2 = :fill_between, x[rng], y[rng]
            n = length(dim1)
            # an infinite fill goes to the edge of the plot area, where matplotlib leaves it out
            edge = PlotsBase.fill_edge(sp, :y, axis_limits(sp, :y))
            args = if typeof(fillrange) <: Union{Real, AVec}
                dim1, edge.(_cycle(fillrange, rng)), dim2
            elseif is_2tuple(fillrange)
                dim1, edge.(_cycle(fillrange[1], rng)), edge.(_cycle(fillrange[2], rng))
            end

            la = get_linealpha(series, i)
            fc = get_fillcolor(series, clims, i, cbar_scale)
            fa = get_fillalpha(series, i)
            fs = get_fillstyle(series, i)
            has_fs = !isnothing(fs)

            getproperty(ax, f)(
                args...,
                trues(n),
                false,
                _py_fillstepstyle(st);
                # hatch color/alpha are controlled by edge (not face) color/alpha
                # if has_fs, set edge color/alpha <- fill color/alpha and face alpha <- 0
                edgecolor = _py_color(fc, has_fs ? fa : la),
                facecolor = _py_color(fc, has_fs ? 0 : fa),
                hatch = _py_fillstyle(fs),
                linewidths = 0,
                zorder,
            ) |> push_h
        end
    end

    # this is all we need to add the series_annotations text
    for (i, (xi, yi, str, fnt)) in enumerate(EachAnn(series[:series_annotations], x, y))
        pos = RecipesPipeline.is3d(sp) && series[:z] isa AVec ? (xi, yi, _cycle(series[:z], i)) : (xi, yi)
        _py_add_annotations(sp, pos..., PlotText(str, fnt))
    end

    if haskey(series[:extra_kwargs], :rasterized)
        # matplotlib warns that it ignores the flag of a contour set, and rasterizes the set all the same
        warnings = PythonCall.pyimport("warnings")
        PythonCall.pywith(warnings.catch_warnings()) do _
            warnings.filterwarnings("ignore"; message = "Rasterization of .*ContourSet")
            # `setp` goes into the lists that `plot` returns
            mpl.artist.setp(PythonCall.pylist(handles); rasterized = series[:extra_kwargs][:rasterized])
        end
    end
    return
end

# --------------------------------------------------------------------------

_py_set_lims(ax, sp::Subplot, axis::Axis) =
let letter = axis[:letter]
    getproperty(ax, set_axis(letter, :lim))(axis_limits(sp, letter)...)
end

function _py_native_formatter(axis::Axis)
    f = axis[:formatter]
    if f isa Function && PlotsBase.is_explicit(axis.plotattributes, :formatter)
        g = PlotsBase.typed_formatter(f, axis[:formatted])
        return mpl.ticker.FuncFormatter((x, _) -> string(g(PythonCall.pyconvert(Float64, x))))
    end
    fmt = mpl.ticker.ScalarFormatter()
    if f ≡ :plain
        fmt.set_scientific(false)
    elseif f ≡ :scientific
        fmt.set_powerlimits((0, 0))
    end
    return fmt
end

# mathtext, which the tick labels are, takes no weight from the font
_py_bold_math(s) = replace(replace(string(s), "\\mathdefault{" => "{"), r"^\$((?:[^\$\\]|\\.)*)\$$" => s"$\\mathbf{\1}$")  # a single formula only

# only a bold weight is passed, so that the one of the rcParams holds otherwise
_py_weight(w) = w ≡ :bold ? (; fontweight = "bold") : (;)

function _py_set_ticks(sp, ax, ticks, letter, weight)
    ticks ≡ :auto && return
    axis = getproperty(ax, get_attr_symbol(letter, :axis))
    if ticks ≡ :none || ticks ≡ nothing || ticks == false
        kw = KW()
        for dir in (:top, :bottom, :left, :right)
            kw[dir] = kw[get_attr_symbol(:label, dir)] = false
        end
        axis.set_tick_params(; which = "both", kw...)
        return
    end

    tick_values, tick_labels = if (ttype = ticks_type(ticks)) ≡ :ticks
        ticks, []
    elseif ttype ≡ :ticks_and_labels
        ticks
    else
        error("Invalid input for $(letter)ticks: $ticks")
    end
    length(tick_values) > 0 && axis.set_ticks(tick_values)
    length(tick_labels) > 0 && axis.set_ticklabels(weight ≡ :bold ? _py_bold_math.(tick_labels) : tick_labels)
    return nothing
end

function _py_compute_axis_minval(sp::Subplot, axis::Axis)
    # compute the smallest nonzero absolute value for the log scale's linear threshold
    minval = 1.0
    for sp in axis.sps, series in series_list(sp)
        (v = filter(!iszero, abs.(series.plotattributes[axis[:letter]]))) |> isempty && continue
        minval = NaNMath.min(minval, ignorenan_minimum(v))
    end

    # now if the axis limits go to a smaller abs value, use that instead
    for lim in axis_limits(sp, axis[:letter])
        iszero(lim) || (minval = NaNMath.min(minval, abs(lim)))
    end
    return minval
end

function _py_set_scale(ax, sp::Subplot, scale::Symbol, letter::Symbol)
    scale ∈ PlotsBase.supported_scales() ||
        return @maxlog_warn "Unhandled scale value in PythonPlot: $scale"
    scl, kw = if scale ≡ :identity
        "linear", KW()
    else
        "symlog",
            KW(
                get_attr_symbol(:base, Symbol()) => float(Commons._log_scale_bases[scale]),
                get_attr_symbol(:linthresh, Symbol()) => NaNMath.max(
                    floatmin(Float64),
                    _py_compute_axis_minval(sp, sp[get_attr_symbol(letter, :axis)]),
                ),
            )
    end
    return getproperty(ax, set_axis(letter, :scale))(scl; kw...)
end

_py_set_scale(ax, sp::Subplot, axis::Axis) =
    _py_set_scale(ax, sp, axis[:scale], axis[:letter])

_py_set_spine_color(spines, color) = foreach(loc -> spines[loc].set_color(color), spines)

_py_set_spine_color(spines::Dict, color) =
    foreach(spine -> spine.set_color(color), values(spines))

function _py_set_axis_colors(sp, ax, a::Axis)
    _py_set_spine_color(ax.spines, _py_color(a[:foreground_color_border]))
    if (w = a[:border_width]) ≢ :auto
        sides = a[:letter] ≡ :x ? ("bottom", "top") : a[:letter] ≡ :y ? ("left", "right") : ()
        # polar axes have other spines
        foreach(loc -> string(loc) in sides && ax.spines[loc].set_linewidth(_py_scale(sp.plt, :lines, w)), ax.spines)
    end
    axis_sym = get_attr_symbol(a[:letter], :axis)
    return if hasproperty(ax, axis_sym)
        tickcolor =
            sp[:framestyle] ∈ (:zerolines, :grid) ?
            _py_color(PlotsBase.grid_color(sp, a[:foreground_color_grid], a[:gridalpha])) :
            _py_color(a[:foreground_color_axis])
        ax.tick_params(
            axis = string(a[:letter]),
            which = "both",
            colors = tickcolor,
            labelcolor = _py_color(a[:tick_font_color]),
        )
        getproperty(ax, axis_sym).label.set_color(_py_color(a[:guide_font_color]))
    end
end

# --------------------------------------------------------------------------
_py_hide_spines(ax) =
    foreach(spine -> getproperty(ax.spines, string(spine)).set_visible(false), ax.spines)

PlotsBase._aspect_scale(::PythonPlotBackend, axis) = RecipesPipeline.scale_func(axis[:scale])

function PlotsBase._before_layout_calcs(plt::Plot{PythonPlotBackend})
    # update the fig
    w, h = plt[:size]
    fig = plt.o
    fig.clear()
    # matplotlib truncates the size to whole pixels, 0.001 keeps rounding error from losing one
    fig.set_size_inches((w + 0.001) / DPI, (h + 0.001) / DPI, forward = true)
    fig.set_facecolor(_py_color(plt[:background_color_outside]))
    fig.set_dpi(plt[:dpi])

    # resize the window
    PythonPlot.get_current_fig_manager().resize(w, h)

    # initialize subplots
    foreach(sp -> _py_init_subplot(plt, sp), plt.subplots)

    # add the series
    foreach(series -> _py_add_series(plt, series), plt.series_list)

    # update subplots
    dividers = IdDict()
    for sp in plt.subplots
        (ax = sp.o) ≡ nothing && continue
        xaxis, yaxis = sp[:xaxis], sp[:yaxis]

        # add the annotations
        foreach(
            ann -> _py_add_annotations(sp, locate_annotation(sp, ann...)...),
            sp[:annotations],
        )

        # title
        if (title = sp[:title]) |> !isempty  # support symbols
            if PlotsBase.is_plot_text(sp) && (xy = sp[:titlelocation]) isa Tuple
                halign, valign = sp[:title_font_halign], sp[:title_font_valign]
                ax.text(
                    xy..., PlotsBase.tex_rows(string(title));
                    transform = ax.transAxes,
                    horizontalalignment = halign ≡ :hcenter ? "center" : string(halign),
                    verticalalignment = valign ≡ :vcenter ? "center" : string(valign),
                    rotation = sp[:title_font_rotation],
                    fontsize = _py_scale(plt, :fonts, sp[:title_font_size]),
                    family = sp[:title_font_family],
                    math_fontfamily = _py_get_matching_math_font(sp[:title_font_family]),
                    _py_weight(sp[:title_font_weight])...,
                    color = _py_color(sp[:title_font_color]),
                    clip_on = false,
                )
            else
                loc = lowercase(string(sp[:titlelocation]))
                func = getproperty(
                    ax, if loc == "left"
                        :_left_title
                    elseif loc == "right"
                        :_right_title
                    else
                        :title
                    end
                )
                func.set_text(PlotsBase.tex_rows(string(title)))
                func.set_fontsize(_py_scale(plt, :fonts, sp[:title_font_size]))
                func.set_family(sp[:title_font_family])
                sp[:title_font_weight] ≡ :bold && func.set_fontweight("bold")
                func.set_math_fontfamily(_py_get_matching_math_font(sp[:title_font_family]))
                func.set_color(_py_color(sp[:title_font_color]))
            end
        end

        # add the colorbar legend
        if hascolorbar(sp)
            cbar_scale = sp[:colorbar_scale]
            # add keyword args for a discrete colorbar
            slist = series_list(sp)
            cbar_series = slist[findfirst(hascolorbar, slist)]
            kw = KW()
            # matplotlib fails on the colorbar of a single contour level, so that one spans the `clims`
            lone_level = cbar_series[:seriestype] ∈ (:contour, :contour3d) &&
                length(cbar_series[:serieshandle][end].levels) == 1
            handle =
            if !isempty(sp[:zaxis][:discrete_values]) &&
                    cbar_series[:seriestype] ≡ :heatmap
                kw[:ticks], kw[:format] =
                    get_locator_and_formatter(sp[:zaxis][:discrete_values])
                # kw[:values] = eachindex(sp[:zaxis][:discrete_values])
                kw[:values] = sp[:zaxis][:continuous_values]
                kw[:boundaries] = vcat(0, kw[:values] .+ 0.5)
                cbar_series[:serieshandle][end]
            elseif lone_level || any(
                    cbar_series[attr] ≢ nothing for attr in (:line_z, :fill_z, :marker_z)
                )
                cmin, cmax = _py_clims(sp)
                norm = if cbar_scale ≡ :identity
                    mpl.colors.Normalize(vmin = cmin, vmax = cmax)
                else
                    mpl.colors.LogNorm(vmin = cmin, vmax = cmax)
                end
                # blank behind the line of a level, as matplotlib draws it for more levels
                cmap = lone_level ? mpl.colors.ListedColormap(PythonPlot.pylist(["none"])) : nothing
                for func in (_py_linecolormap, _py_fillcolormap, _py_markercolormap)
                    cmap ≡ nothing || break
                    cmap = func(cbar_series)
                end
                c_map = mpl.cm.ScalarMappable(; cmap, norm)
                c_map.set_array(PythonPlot.pylist([]))
                c_map
            else
                cbar_series[:serieshandle][end]
            end
            kw[:spacing] = "proportional"
            # matplotlib takes the ends of a contour set from its `contourf`, and categories have none
            lower, upper = Colorbars.colorbar_extends(sp)
            if (lower || upper) && !haskey(kw, :boundaries)
                kw[:extend] = lower && upper ? "both" : lower ? "min" : "max"
            end

            cb_sym = sp[:colorbar]
            label = string("cbar", sp[:subplot_index])
            cbar = if RecipesPipeline.is3d(sp)
                # the colorbar axes is repositioned in `_update_plot_object`,
                # where `colorbar_width` and `colorbar_height` are taken into account
                cax = fig.add_axes([0.9, 0.1, 0.03, 0.8]; label)
                fig.colorbar(handle; cax, kw...)
            else
                # divider approach works only with 2d and polar plots, a subplot and its twins share one
                parent = first(PlotsBase.twins(sp))
                base = parent.o
                Size = mpl_toolkits.axes_grid1.axes_size
                # the divider takes a unit of `y` as long as one of `x`, unless told the aspect ratio
                ratio = get_aspect_ratio(parent)
                yref = Size.AxesY(base; aspect = ratio isa Real ? ratio : 1)
                divider = get!(dividers, base) do
                    d = mpl_toolkits.axes_grid1.axes_divider.AxesDivider(base; yref)
                    base.set_axes_locator(d.new_locator(nx = 0, ny = 0))
                    return d
                end
                pos = cb_sym in (:left, :top, :bottom) ? cb_sym : :right  # `:right` or `:best`
                orientation = pos in (:top, :bottom) ? "horizontal" : "vertical"
                # widened in `_update_min_padding!` by the axis labels (and the title) on its side
                sp.attr[:cbar_pad] = Size.Fixed(0)
                ref = orientation == "vertical" ? Size.AxesX(base) : yref
                # the labels of a circle move as it is resized, so a polar plot gets more room than measured
                pad = Size.from_any(ispolar(sp) ? "5%" : "2.5%", fraction_ref = ref) + sp.attr[:cbar_pad]
                # thickness of the bar, `5%` is a reasonable value for most usecases
                thickness =
                    sp[orientation == "vertical" ? :colorbar_width : :colorbar_height]
                cbar_size = thickness ≡ :auto ? "5%" : "$(100thickness)%"
                cax = divider.append_axes(string(pos); size = cbar_size, axes_class = mpl.axes.Axes, label, pad)
                # matplotlib takes the aspect ratio of a log axis from its own transform, not from the limits
                log_aspect = ratio ≢ :none && any(l -> parent[l][:scale] ≢ :identity, (:xaxis, :yaxis))
                if ispolar(sp) || log_aspect
                    # the divider would keep the aspect of the limits, the plot area or circle keeps its own
                    divider.set_aspect(false)
                    base.set_anchor((right = "E", left = "W", top = "N", bottom = "S")[pos])
                    _py_span_cbar!(cax, base, orientation == "horizontal")
                end
                # length of the bar, along the plot area
                _py_shrink_cbar!(
                    cax,
                    sp[orientation == "vertical" ? :colorbar_height : :colorbar_width],
                    orientation == "horizontal",
                )
                # the tick labels face away from the plot area
                fig.colorbar(handle; orientation, cax, ticklocation = string(pos), kw...)
            end
            if lone_level
                cs = cbar_series[:serieshandle][end]
                level = PythonCall.pyconvert(Float64, cs.levels[0])
                lo, hi = _py_clims(sp)
                if lo ≤ level ≤ hi
                    # not `add_lines`, which misplaces the line on a log scale
                    mark = sp[:colorbar] in (:top, :bottom) ? cbar.ax.axvline : cbar.ax.axhline
                    mark(level; color = cs.to_rgba(cs.cvalues, cs.alpha)[0], linewidth = cs.get_linewidths()[0])
                end
            end

            cbar.set_label(
                PlotsBase.tex_rows(sp[:colorbar_title]);
                size = _py_scale(plt, :fonts, sp[:colorbar_title_font_size]),
                family = sp[:colorbar_title_font_family],
                _py_weight(sp[:colorbar_title_font_weight])...,
                math_fontfamily = _py_get_matching_math_font(sp[:colorbar_title_font_family]),
                color = _py_color(sp[:colorbar_title_font_color]),
            )

            # cbar.formatter.set_useOffset(false)  # this for some reason does not work, must be a pyplot bug, instead this is a workaround:
            if cbar_scale ≡ :identity && PythonCall.pyhasattr(cbar.formatter, "set_powerlimits")
                cbar.formatter.set_powerlimits((-Inf, Inf))
            end
            cbar.update_ticks()

            ticks = _has_ticks(sp[:colorbar_ticks]) ? get_colorbar_ticks(sp) : :none
            # the automatic ticks are of the limits as given, where matplotlib knows those of the bar
            if cbar_scale ∈ _log_scales && sp[:colorbar_ticks] ≡ :auto && !all(>(0), get_clims(sp))
                ticks = :auto
            end
            axis, cbar_axis, ticks_letter = if sp[:colorbar] ∈ (:top, :bottom)
                xaxis, cbar.ax.xaxis, :x  # colorbar inherits from x axis
            else
                yaxis, cbar.ax.yaxis, :y  # colorbar inherits from y axis
            end
            _py_set_scale(cbar.ax, sp, sp[:colorbar_scale], ticks_letter)
            if ticks isa NTuple{2, AVec}
                # matplotlib widens the bar with blank space for ticks beyond its levels
                lo, hi = PythonCall.pyconvert(Tuple, getproperty(cbar.ax, get_axis(ticks_letter, :lim))())
                keep = lo .≤ first(ticks) .≤ hi
                ticks = first(ticks)[keep], last(ticks)[keep]
            end
            sp[:colorbar_ticks] ≡ :native || _py_set_ticks(sp, cbar.ax, ticks, ticks_letter, sp[:colorbar_tick_font_weight])

            for lab in cbar_axis.get_ticklabels()
                lab.set_fontsize(_py_scale(plt, :fonts, sp[:colorbar_tick_font_size]))
                lab.set_family(sp[:colorbar_tick_font_family])
                sp[:colorbar_tick_font_weight] ≡ :bold && lab.set_fontweight("bold")
                lab.set_math_fontfamily(
                    _py_get_matching_math_font(sp[:colorbar_tick_font_family]),
                )
                lab.set_color(_py_color(sp[:colorbar_tick_font_color]))
                lab.set_rotation(sp[:colorbar_tick_font_rotation])
            end

            # Adjust thickness of the cbar ticks
            intensity = 0.5
            tick_color, tick_width = colorbar_tick_line(sp)
            cbar_axis.set_tick_params(
                # colorbar ticks point outward, as they do with the other backends
                direction = "out",
                width = _py_scale(
                    plt, :lines,
                    tick_width ≡ :auto ? intensity : tick_width,
                ),
                length = axis[:tick_direction] ≡ :none ? 0 :
                    5_py_scale(plt, :lines, intensity),
                color = _py_color(tick_color),
            )

            # border around the bar
            border_color, border_width = colorbar_border(sp)
            cbar.outline.set_linewidth(
                _py_scale(plt, :lines, border_width ≡ :auto ? 1 : border_width),
            )
            cbar.outline.set_edgecolor(_py_color(border_color))

            sp.attr[:cbar_handle] = cbar
            sp.attr[:cbar_ax] = cax
        end

        framestyle = sp[:framestyle]
        if !ispolar(sp) && !RecipesPipeline.is3d(sp)
            for pos in ("left", "right", "top", "bottom")
                # Scale all axes by default first
                getproperty(ax.spines, pos).set_linewidth(_py_scale(plt, :lines, 1))
            end

            # Then set visible some of them
            if framestyle ≡ :semi
                intensity = 0.5

                pyspine = getproperty(ax.spines, yaxis[:mirror] ? "left" : "right")
                pyspine.set_alpha(intensity)
                pyspine.set_linewidth(_py_scale(plt, :lines, intensity))

                pyspine = getproperty(ax.spines, xaxis[:mirror] ? "bottom" : "top")
                pyspine.set_linewidth(_py_scale(plt, :lines, intensity))
                pyspine.set_alpha(intensity)
            elseif framestyle ∈ (:axes, :origin)
                for loc in
                    (xaxis[:mirror] ? "bottom" : "top", yaxis[:mirror] ? "left" : "right")
                    getproperty(ax.spines, loc).set_visible(false)
                end
                if framestyle ≡ :origin
                    # a spine outside the limits stays at the edge
                    (ymin, ymax) = axis_limits(sp, :y)
                    (xmin, xmax) = axis_limits(sp, :x)
                    ymin ≤ 0 ≤ ymax && ax.spines.bottom.set_position("zero")
                    xmin ≤ 0 ≤ xmax && ax.spines.left.set_position("zero")
                end
            elseif framestyle ∈ (:grid, :none, :zerolines)
                _py_hide_spines(ax)
                if framestyle ≡ :zerolines
                    ax.axhline(
                        y = 0,
                        color = _py_color(xaxis[:foreground_color_axis]),
                        lw = _py_scale(plt, :lines, 0.75),
                    )
                    ax.axvline(
                        x = 0,
                        color = _py_color(yaxis[:foreground_color_axis]),
                        lw = _py_scale(plt, :lines, 0.75),
                    )
                end
            end

            if xaxis[:mirror]
                ax.xaxis.set_label_position("top")  # the guides
                ax.xaxis.tick_top()
            end

            if yaxis[:mirror]
                ax.yaxis.set_label_position("right")  # the guides
                ax.yaxis.tick_right()
            end

            # a box has ticks on the other side too, unless the axis of a twin is there
            framestyle ≡ :box && ax.tick_params(;
                (xaxis[:mirror] ? :bottom : :top) => !PlotsBase.twin_on_other_side(sp, :x),
                (yaxis[:mirror] ? :left : :right) => !PlotsBase.twin_on_other_side(sp, :y),
            )
        end

        # axis attributes
        for letter in (:x, :y, :z)
            axis_sym = get_attr_symbol(letter, :axis)
            hasproperty(ax, axis_sym) || continue
            axis = sp[axis_sym]
            pyaxis = getproperty(ax, axis_sym)

            if RecipesPipeline.is3d(sp)
                pyaxis.set_pane_color(_py_color(sp[:background_color_inside]))
                framestyle ≡ :box && pyaxis.pane.set_edgecolor(_py_color(axis[:foreground_color_axis]))
            end

            # a 3d axis has no sides to put its guide on
            sides = letter ≡ :x ? (:bottom, :top) : (:left, :right)  # `guide_position` is given to both axes
            if axis[:guide_position] in sides && !RecipesPipeline.is3d(sp)
                pyaxis.set_label_position(string(axis[:guide_position]))
            end

            _py_set_scale(ax, sp, axis)
            _py_set_lims(ax, sp, axis)
            (ispolar(sp) && letter ≡ :y) && ax.set_rlabel_position(90)
            if ispolar(sp) && letter ≡ :x
                ax.set_theta_offset(sp[:theta_offset])
                ax.set_theta_direction(axis[:flip] ? -1 : 1)
            end
            ticks = framestyle ≡ :none ? nothing : get_ticks(sp, axis)

            has_major_ticks = ticks ≢ :none && ticks ≢ nothing && ticks ≢ false
            has_major_ticks &= if (ttype = ticks_type(ticks)) ≡ :ticks
                length(ticks) > 0
            elseif ttype ≡ :ticks_and_labels
                tcs, labs = ticks
                if framestyle ≡ :origin
                    # don't show the 0 tick label for the origin framestyle
                    labs[tcs .== 0] .= ""
                end
                length(tcs) > 0
            else
                true
            end

            # Set ticks
            intensity = 0.5  # this value corresponds to scaling of other grid elements
            length_factor = 6  # arbitrary factor (closest to mpl examples)

            if axis[:ticks] ≡ :native # it is easier to reset than to account for this
                _py_set_lims(ax, sp, axis)
                pyaxis.set_major_locator(mpl.ticker.AutoLocator())
                pyaxis.set_major_formatter(_py_native_formatter(axis))
            elseif has_major_ticks
                fontProperties = Dict(
                    "math_fontfamily" => _py_get_matching_math_font(axis[:tick_font_family]),
                    "size" => _py_scale(plt, :fonts, axis[:tick_font_size]),
                    "rotation" => axis[:rotation],
                    "family" => axis[:tick_font_family],
                )
                axis[:tick_font_weight] ≡ :bold && (fontProperties["fontweight"] = "bold")
                positions = getproperty(ax, get_axis(letter, :ticks))()
                pyaxis.set_major_locator(mpl.ticker.FixedLocator(positions))
                kw = if RecipesPipeline.is3d(sp)
                    NamedTuple(Symbol(k) => v for (k, v) in fontProperties)
                else
                    (; fontdict = PythonPlot.PyDict(fontProperties))
                end
                getproperty(ax, set_axis(letter, :ticklabels))(positions; kw...)
                _py_set_ticks(sp, ax, ticks, letter, axis[:tick_font_weight])

                pyaxis.set_tick_params(
                    direction = axis[:tick_direction] ≡ :out ? "out" : "in",
                    labelrotation = axis[:rotation],
                    width = _py_scale(plt, :lines, (w = axis[:tick_line_width]) ≡ :auto ? intensity : w),
                    length = axis[:tick_direction] ≡ :none ? 0 :
                        length_factor * _py_scale(plt, :lines, intensity),
                )
            else
                pyaxis.set_major_locator(mpl.ticker.NullLocator())
            end

            getproperty(ax, set_axis(letter, :label))(PlotsBase.tex_rows(PlotsBase.get_guide(axis)))
            pyaxis.label.set_fontsize(_py_scale(plt, :fonts, axis[:guide_font_size]))
            pyaxis.label.set_family(axis[:guide_font_family])
            axis[:guide_font_weight] ≡ :bold && pyaxis.label.set_fontweight("bold")
            pyaxis.label.set_math_fontfamily(
                _py_get_matching_math_font(axis[:guide_font_family]),
            )

            RecipesPipeline.is3d(sp) && pyaxis.set_rotate_label(false)
            axis[:flip] && getproperty(ax, Symbol(:invert_, letter, :axis))()

            axis[:guide_font_rotation] + if letter ≡ :y && !RecipesPipeline.is3d(sp)
                90
            else
                0
            end |> pyaxis.label.set_rotation

            if axis[:grid] && has_major_ticks
                c = PlotsBase.grid_color(sp, axis[:foreground_color_grid], axis[:gridalpha])
                pyaxis.grid(
                    true,
                    color = _py_color(c),
                    linestyle = _py_linestyle(:line, axis[:gridstyle]),
                    linewidth = _py_scale(plt, :lines, axis[:gridlinewidth]),
                    alpha = alpha(c),
                )
                ax.set_axisbelow(true)
            else
                pyaxis.grid(false)
            end

            # minorticks
            if !no_minor_intervals(axis) && has_major_ticks
                t = ttype ≡ :ticks_and_labels ? first(ticks) : ticks
                step = t isa AVec{<:Real} && length(t) ≥ 2 ? t[2] - t[1] : nothing
                n_minor_intervals = num_minor_intervals(axis, step)
                if (scale = axis[:scale]) ≡ :identity
                    mpl.ticker.AutoMinorLocator(n_minor_intervals)
                else
                    mpl.ticker.LogLocator(
                        base = Commons._log_scale_bases[scale],
                        subs = 1:n_minor_intervals,
                    )
                end |> pyaxis.set_minor_locator
                pyaxis.set_tick_params(;
                    which = "minor",
                    direction = axis[:tick_direction] ≡ :out ? "out" : "in",
                    length = axis[:tick_direction] ≡ :none ? 0 :
                        0.5length_factor * _py_scale(plt, :lines, intensity),
                    ((w = axis[:tick_line_width]) ≡ :auto ? (;) : (; width = _py_scale(plt, :lines, w)))...,
                )
            end

            c = PlotsBase.grid_color(sp, axis[:foreground_color_minor_grid], axis[:minorgridalpha])
            axis[:minorgrid] && pyaxis.grid(
                true;
                which = "minor",
                color = _py_color(c),
                linestyle = _py_linestyle(:line, axis[:minorgridstyle]),
                linewidth = _py_scale(plt, :lines, axis[:minorgridlinewidth]),
                alpha = alpha(c),
            )

            _py_set_axis_colors(sp, ax, axis)
        end

        # showaxis
        if !xaxis[:showaxis]
            kw = KW()
            ispolar(sp) && ax.spines.polar.set_visible(false)
            for dir in (:top, :bottom)
                ispolar(sp) || getproperty(ax.spines, string(dir)).set_visible(false)
                kw[dir] = kw[get_attr_symbol(:label, dir)] = false
            end
            ax.xaxis.set_tick_params(; which = "both", kw...)
        end
        if !yaxis[:showaxis]
            kw = KW()
            for dir in (:left, :right)
                ispolar(sp) || getproperty(ax.spines, string(dir)).set_visible(false)
                kw[dir] = kw[get_attr_symbol(:label, dir)] = false
            end
            ax.yaxis.set_tick_params(; which = "both", kw...)
        end

        # aspect ratio
        if (ratio = get_aspect_ratio(sp)) ≢ :none
            if RecipesPipeline.is3d(sp)
                if ratio ≡ :auto
                    nothing
                elseif ratio ≡ :equal  # equal units, the box sized by the axis spans
                    ax.set_box_aspect(axis_spans(sp))
                else  # a y unit `ratio` times as long as an x unit, as in 2d
                    ax.set_box_aspect(axis_spans(sp) .* (1, ratio, 1))
                end
            else
                ax.set_aspect(ratio isa Symbol ? string(ratio) : ratio)  # anchored by a colorbar
            end
        end

        # camera/view angle
        if RecipesPipeline.is3d(sp)
            # convert azimuth to match GR behaviour
            azimuth, elevation = sp[:camera] .- (90, 0)
            ax.view_init(elevation, azimuth)
        end

        # legend
        _py_add_legend(plt, sp, ax)

        # this sets the bg color inside the grid
        ax.set_facecolor(_py_color(sp[:background_color_inside]))

        # a twin takes the plot area of its subplot as drawn, narrowed by a colorbar or the aspect ratio
        PlotsBase.istwin(sp) &&
            ax.set_axes_locator(PythonCall.pyfunc((_, _) -> sp.parent.o.get_position(original = false)))

        # and so does an inset in data coordinates, over its part of that area. One with a colorbar
        # is left to the divider which places the two
        if PlotsBase.isdatainset(sp) && !hascolorbar(sp)
            r = PlotsBase.inset_rect(sp)
            ax.set_axes_locator(
                PythonCall.pyfunc() do _, _
                    p = sp.parent.o.get_position(original = false)
                    x0, y0, pw, ph = PythonCall.pyconvert(NTuple{4, Float64}, p.bounds)
                    mpl.transforms.Bbox.from_bounds(
                        x0 + left(r).value * pw, y0 + (1 - bottom(r).value) * ph, width(r).value * pw, height(r).value * ph,
                    )
                end,
            )
        end

        # link axes
        x_ax_link, y_ax_link = xaxis.sps[1].o, yaxis.sps[1].o
        if Bool(ax != x_ax_link)  # twinx
            ax.sharey(y_ax_link)
        end
        if Bool(ax != y_ax_link)  # twiny
            ax.sharex(x_ax_link)
        end
    end  # for sp in pl.subplots
    return _py_drawfig(fig)
end

# give `sp` the width or height of the subplots linked to it which their aspect ratio narrows
function _py_match_narrowed_links!(sp)
    xs, ys = map(letter -> PlotsBase.Axes.narrowed_links(sp, letter), (:x, :y))
    isempty(xs) && isempty(ys) && return
    ax = sp.o
    locator = ax.get_axes_locator()  # the divider of a colorbar
    matched = (_, renderer) -> begin
        bb = PythonCall.pyis(locator, PythonCall.pybuiltins.None) ? ax.get_position(original = true) :
            locator(ax, renderer)
        x, y, w, h = PythonCall.pyconvert(NTuple{4, Float64}, bb.bounds)
        for (s, along_x) in Iterators.flatten((zip(xs, Iterators.repeated(true)), zip(ys, Iterators.repeated(false))))
            # the other one may not be drawn yet, narrow it here
            other = s.o.get_axes_locator()
            s.o.apply_aspect(PythonCall.pyis(other, PythonCall.pybuiltins.None) ? nothing : other(s.o, renderer))
            ox, oy, ow, oh = PythonCall.pyconvert(NTuple{4, Float64}, s.o.get_position(original = false).bounds)
            if along_x
                x, w = max(x, ox), min(x + w, ox + ow) - max(x, ox)
            else
                y, h = max(y, oy), min(y + h, oy + oh) - max(y, oy)
            end
        end
        mpl.transforms.Bbox.from_bounds(x, y, w, h)
    end
    return ax.set_axes_locator(PythonCall.pyfunc(matched))
end

expand_padding!(padding, bb, plotbb) =
if ispos(width(bb)) && ispos(height(bb))
    padding[1] = max(padding[1], left(plotbb) - left(bb))
    padding[2] = max(padding[2], top(plotbb) - top(bb))
    padding[3] = max(padding[3], right(bb) - right(plotbb))
    padding[4] = max(padding[4], bottom(bb) - bottom(plotbb))
end

_py_cbar_side(sp) = sp[:colorbar] in (:left, :top, :bottom) ? sp[:colorbar] : :right

# set the (left, top, right, bottom) minimum padding around the plot area
# to fit ticks, tick labels, guides, colorbars, etc.
function PlotsBase._update_min_padding!(sp::Subplot{PythonPlotBackend})
    (ax = sp.o) ≡ nothing && return sp.minpad
    plotbb = _py_bbox(ax)

    # TODO: this should initialize to the margin from sp.attr
    # figure out how much the axis components and title "stick out" from the plot area
    padding = [0mm, 0mm, 0mm, 0mm]  # leftpad, toppad, rightpad, bottompad
    # the extents are in pixels of the dpi, the margins are not
    margins = [sp[:left_margin], sp[:top_margin], sp[:right_margin], sp[:bottom_margin]]

    # the title goes over the top axis of a twin, which matplotlib doesn't know of
    if !PlotsBase.istwin(sp)
        above(bb) = ispos(width(bb)) && ispos(height(bb)) ? max(0mm, top(plotbb) - top(bb)) : 0mm
        lift = maximum(s -> above(_py_bbox_axis(s.o, :x)), PlotsBase.twins(sp)[2:end]; init = 0mm)
        ax._set_title_offset_trans(PythonCall.pyconvert(Float64, mpl.rcParams["axes.titlepad"]) + lift / px * 72 / sp.plt[:dpi])
    end
    for bb in (_py_bbox_axis(ax, :x), _py_bbox_axis(ax, :y), _py_bbox_title(ax))
        expand_padding!(padding, bb, plotbb)
    end
    legbb = _py_bbox_legend(ax)
    if (side = _py_outer_legend_side(sp)) ≡ nothing
        expand_padding!(padding, legbb, plotbb)
    elseif ispos(width(legbb))
        # an outer legend goes beyond the tick labels, guide and title on its side
        i = (left = 1, top = 2, right = 3, bottom = 4)[side]
        padding[i] += side in (:left, :right) ? width(legbb) : height(legbb)
        margins[i] += 2mm
    end
    if haskey(sp.attr, :cbar_pad)
        side = _py_cbar_side(sp)
        past(bb, d) = ispos(width(bb)) && ispos(height(bb)) ? max(0mm, d) : 0mm
        sp.attr[:cbar_pad].fixed_size = maximum(PlotsBase.twins(sp)) do s
            axbb, xbb, ybb = _py_bbox(s.o), _py_bbox_axis(s.o, :x), _py_bbox_axis(s.o, :y)
            # the angle and radius labels of a polar plot stick out on any side
            ispolar(s) && (xbb = ybb = xbb + ybb)
            topbb = xbb + _py_bbox_title(s.o)
            ext = if side ≡ :right
                past(ybb, right(ybb) - right(axbb))
            elseif side ≡ :left
                past(ybb, left(axbb) - left(ybb))
            elseif side ≡ :bottom
                past(xbb, bottom(xbb) - bottom(axbb))
            else
                past(topbb, top(axbb) - top(topbb))
            end
            ext / px / sp.plt[:dpi]
        end
    end
    if haskey(sp.attr, :cbar_ax) # Treat colorbar the same way
        cbar_ax = sp.attr[:cbar_handle].ax
        for bb in (
                _py_bbox_axis(cbar_ax, :x),
                _py_bbox_axis(cbar_ax, :y),
                _py_bbox_title(cbar_ax),
            )
            expand_padding!(padding, bb, plotbb)
        end
    end

    # an outer legend also goes beyond the tick labels and title of a colorbar on its side
    if (legend_side = _py_outer_legend_side(sp)) ≢ nothing && ispos(width(legbb)) && !RecipesPipeline.is3d(sp)
        i = (left = 1, top = 2, right = 3, bottom = 4)[legend_side]
        for s in PlotsBase.twins(sp)
            haskey(s.attr, :cbar_ax) && _py_cbar_side(s) ≡ legend_side || continue
            cax = s.attr[:cbar_handle].ax
            barbb, beyond = _py_bbox(cax), [0mm, 0mm, 0mm, 0mm]
            for bb in (_py_bbox_axis(cax, :x), _py_bbox_axis(cax, :y), _py_bbox_title(cax))
                expand_padding!(beyond, bb, barbb)
            end
            padding[i] = max(padding[i], beyond[i] + (legend_side in (:left, :right) ? width(legbb) : height(legbb)))
        end
    end

    # optionally add the width of colorbar labels and colorbar to rightpad
    if RecipesPipeline.is3d(sp)
        expand_padding!(padding, _py_bbox_axis(ax, :z), plotbb)
        if haskey(sp.attr, :cbar_ax)
            bb = sp.attr[:cbar_bbox] = _py_bbox(sp.attr[:cbar_handle].ax)
            # the colorbar stands between the plot area and an outer legend on the right
            beside = _py_cbar_beside(sp, legbb)
            ispos(beside) && (padding[3] = max(padding[3], 2width(bb) + 4mm + beside))
        end
    end

    return sp.minpad = Tuple((DPI / sp.plt[:dpi]) .* padding .+ margins)
end

# -----------------------------------------------------------------

_py_add_annotations(sp::Subplot{PythonPlotBackend}, x, y, val) =
    sp.o.annotate(PlotsBase.tex_rows(val), xy = (x, y), annotation_clip = false, zorder = 999)

_py_add_annotations(sp::Subplot{PythonPlotBackend}, x, y, val::PlotText) = sp.o.annotate(
    PlotsBase.tex_rows(val.str);
    xy = (x, y),
    size = _py_scale(sp.plt, :fonts, val.font.pointsize),
    horizontalalignment = val.font.halign ≡ :hcenter ? "center" : string(val.font.halign),
    verticalalignment = val.font.valign ≡ :vcenter ? "center" : string(val.font.valign),
    color = _py_color(val.font.color),
    rotation = val.font.rotation,
    family = val.font.family,
    _py_weight(val.font.weight)...,
    annotation_clip = false,
    zorder = 999,
)

_py_add_annotations(sp::Subplot{PythonPlotBackend}, x, y, z, val::PlotText) = sp.o.text3D(
    x,
    y,
    z,
    PlotsBase.tex_rows(val.str);
    size = _py_scale(sp.plt, :fonts, val.font.pointsize),
    horizontalalignment = val.font.halign ≡ :hcenter ? "center" : string(val.font.halign),
    verticalalignment = val.font.valign ≡ :vcenter ? "center" : string(val.font.valign),
    color = _py_color(val.font.color),
    rotation = val.font.rotation,
    family = val.font.family,
    _py_weight(val.font.weight)...,
    zorder = 999,
)

# -----------------------------------------------------------------

_py_legend_pos(pos::Tuple{S, T}) where {S <: Real, T <: Real} = "lower left"  # COV_EXCL_LINE

function _py_legend_pos(pos::Tuple{<:Real, Symbol})
    s, c = sincosd(pos[1]) .* (pos[2] ≡ :outer ? -1 : 1)
    yanchors = "lower", "center", "upper"
    xanchors = "left", "center", "right"
    return let lac = PlotsBase.legend_anchor_index
        join([yanchors[lac(s)], xanchors[lac(c)]], ' ')
    end
end

# legend_pos_from_angle(theta, xmin, xcenter, xmax, ymin, ycenter, ymax)
_py_legend_bbox(pos::Tuple{<:Real, Symbol}) =
    PlotsBase.legend_pos_from_angle(pos[1], 0.0, 0.5, 1.0, 0.0, 0.5, 1.0)
_py_legend_bbox(pos) = pos

# the side of the plot area an outer legend sits on, beside it unless it is straight above or below
function _py_outer_legend_side(sp)
    (leg = PlotsBase.legend_angle(sp[:legend_position])) isa Tuple{<:Real, Symbol} && leg[2] ≡ :outer ||
        return nothing
    c, s = cosd(leg[1]), sind(leg[1])
    return abs(c) > 0.1 ? (c < 0 ? :left : :right) : (s > 0 ? :top : :bottom)
end

# an outer legend is anchored at the edge of its subplot, past the axis labels and the title
function _py_outer_legend_anchor(sp, side)
    pa, bb = sp.plotarea, sp.bbox
    s = sind(first(PlotsBase.legend_angle(sp[:legend_position])))
    va = s > 0.1 ? "upper" : s < -0.1 ? "lower" : "center"
    y = va == "upper" ? top(pa) : va == "lower" ? bottom(pa) : top(pa) + 0.5height(pa)
    return if side ≡ :left
        left(bb) + sp[:left_margin], y, "$va left"
    elseif side ≡ :right
        right(bb) - sp[:right_margin], y, "$va right"
    elseif side ≡ :top
        left(pa) + 0.5width(pa), top(bb) + sp[:top_margin], "upper center"
    else
        left(pa) + 0.5width(pa), bottom(bb) - sp[:bottom_margin], "lower center"
    end
end

# how far an outer legend on the right moves a 3D colorbar towards the plot area
function _py_cbar_beside(sp, legbb)
    _py_outer_legend_side(sp) ≡ :right && ispos(width(legbb)) || return 0mm
    cax = sp.attr[:cbar_handle].ax
    bar = _py_bbox(cax)
    # the tick labels have the width of the bar, a title reaches further
    return width(legbb) + max(0mm, right(_py_bbox_axis(cax, :y)) - right(bar) - width(bar))
end

function _py_add_legend(plt::Plot, sp::Subplot, ax)
    (leg = sp[:legend_position]) ≡ :none && return

    # gotta do this to ensure both axes are included
    labels, handles = [], []
    push_h(x) = push!(handles, x)

    nseries = 0
    for series in PlotsBase.legend_series_list(sp)
        clims = get_clims(series[:subplot], series)
        cbar_scale = series[:subplot][:colorbar_scale]
        nseries += 1
        # add a line/marker and a label
        if series[:seriestype] ≡ :shape || series[:fillrange] ≢ nothing
            lc = get_linecolor(series, clims, 1, cbar_scale)
            fc = get_fillcolor(series, clims, 1, cbar_scale)
            la = get_linealpha(series)
            fa = get_fillalpha(series)
            ls = get_linestyle(series)
            fs = get_fillstyle(series)
            has_fs = !isnothing(fs)

            # line (and potentially solid fill)
            patch = mpl.patches.Patch(
                edgecolor = _py_color(single_color(lc), la),
                facecolor = _py_color(single_color(fc), has_fs ? 0 : fa),
                linewidth = _py_scale(plt, :lines, PlotsBase.legend_linewidth(sp, series, clamp(get_linewidth(series), 0, 5))),
                linestyle = _py_linestyle(series[:seriestype], ls),
                capstyle = "butt",
            )

            # plot two handles on top of each other by passing in a tuple
            # matplotlib.org/stable/tutorials/intermediate/legend_guide.html

            # hatched fill
            # hatch color/alpha are controlled by edge (not face) color/alpha
            has_fs && (
                patch = PythonCall.pytuple(
                    (
                        patch,
                        mpl.patches.Patch(
                            edgecolor = _py_color(single_color(fc), fa),
                            facecolor = _py_color(single_color(fc), 0), # don't fill with solid background
                            hatch = _py_fillstyle(fs),
                            linewidth = 0, # don't replot shape outline (doesn't affect hatch linewidth)
                            linestyle = _py_linestyle(series[:seriestype], ls),
                            capstyle = "butt",
                        ),
                    ),
                )
            )
            push_h(patch)
        elseif series[:seriestype] ∈ _py_legend_series
            has_line = get_linewidth(series) > 0
            # a path whose markers are a series of their own, as steps or `markevery`, keeps them in its key
            marker = _py_marker(_cycle(get(series.plotattributes, :legend_markershape, series[:markershape]), 1))
            mc = _py_color(
                single_color(get_markercolor(series, clims, 1, cbar_scale)),
                get_markeralpha(series),
            )
            # `scatter` draws a marker without fill, as `:x` or `:vline`, in the marker color, `Line2D` in its edge color
            filled = PythonPlot.pyconvert(Bool, mpl.markers.MarkerStyle(marker).is_filled())
            key = PythonPlot.pyplot.Line2D(
                (0, 1),
                (0, 0),
                color = _py_color(
                    single_color(
                        series[:seriestype] ≡ :contour ? PlotsBase.contour_key_color(series, clims) :
                            get_linecolor(series, clims, 1, cbar_scale)
                    ),
                    get_linealpha(series),
                ),
                linewidth = _py_scale(
                    plt, :lines,
                    PlotsBase.legend_linewidth(sp, series, has_line * sp[:legend_font_size] / 8),
                ),
                linestyle = _py_linestyle(:path, get_linestyle(series)),
                solid_capstyle = "butt",
                solid_joinstyle = "miter",
                dash_capstyle = "butt",
                dash_joinstyle = "miter",
                marker = marker,
                markersize = _py_scale(series, sp[:legend_markersize] ≡ :auto ? :fonts : :markers, PlotsBase.legend_markersize(sp, series)),
                markeredgecolor = filled ? _py_color(
                        single_color(get_markerstrokecolor(series)),
                        get_markerstrokealpha(series),
                    ) : mc,
                markerfacecolor = mc,
                markeredgewidth = _py_scale(
                    plt, :lines,
                    get_markerstrokewidth(series) * (
                        sp[:legend_markersize] ≡ :auto ? 0.8sp[:legend_font_size] / first(series[:markersize]) : 1
                    ),
                ),   # retain the markersize/markerstroke ratio from the markers on the plot, unless the size is given
            )
            # the error bars cross the key under the marker
            bars = map(PlotsBase.errorbar_series(series)) do es
                PythonPlot.pyplot.Line2D(
                    (0, 1),
                    (0, 0);
                    linestyle = "None",
                    marker = es[:markershape] ≡ :hline ? "|" : "_",
                    markersize = _py_scale(plt, :fonts, 1.5sp[:legend_font_size]),
                    markeredgewidth = _py_scale(plt, :lines, get_linewidth(es)),
                    color = _py_color(single_color(get_linecolor(es)), get_linealpha(es)),
                )
            end
            (isempty(bars) ? key : PythonCall.pytuple((bars..., key))) |> push_h
        else
            first(series[:serieshandle]) |> push_h
        end
        push!(labels, PlotsBase.tex_rows(series[:label]))
    end

    # if anything was added, call ax.legend and set the colors
    isempty(handles) && return

    # matplotlib places a `:best` legend where it covers the least data
    best = leg ≡ :best
    leg = PlotsBase.legend_angle(leg)
    ncol = PlotsBase.legend_ncols(sp, nseries)
    # matplotlib fills a column before the next, reordered to read row by row as in GR
    order = reduce(vcat, (i:ncol:nseries for i in 1:ncol))
    leg = ax.legend(
        handles[order],
        labels[order];
        loc = if (side = _py_outer_legend_side(sp)) ≢ nothing
            last(_py_outer_legend_anchor(sp, side))
        else
            best ? "best" : _py_legend_pos(leg)
        end,
        bbox_to_anchor = best ? nothing : _py_legend_bbox(leg),
        borderaxespad = side ≡ nothing ? 0.5 : 0,
        scatterpoints = 1,
        fontsize = _py_scale(plt, :fonts, sp[:legend_font_size]),
        facecolor = _py_color(sp[:legend_background_color]),
        edgecolor = _py_color(sp[:legend_foreground_color]),
        framealpha = alpha(plot_color(sp[:legend_background_color])),
        fancybox = false,  # makes the legend box square
        # borderpad = 0.8,  # to match GR legendbox
        ncol,
    )
    leg.get_frame().set_linewidth(_py_scale(plt, :lines, 1))
    leg.set_zorder(1_000)
    if sp[:legend_title] ≢ nothing
        leg.set_title(PlotsBase.tex_rows(string(sp[:legend_title])))
        PythonPlot.setp(
            leg.get_title();
            color = _py_color(sp[:legend_title_font_color]),
            family = sp[:legend_title_font_family],
            _py_weight(sp[:legend_title_font_weight])...,
            fontsize = _py_scale(plt, :fonts, sp[:legend_title_font_size]),
        )
    end

    for txt in leg.get_texts()
        PythonPlot.setp(
            txt;
            color = _py_color(sp[:legend_font_color]),
            family = sp[:legend_font_family],
            _py_weight(sp[:legend_font_weight])...,
            fontsize = _py_scale(plt, :fonts, sp[:legend_font_size]),
        )
    end
    return nothing
end

# -----------------------------------------------------------------

# Use the bounding boxes (and methods left/top/right/bottom/width/height) `sp.bbox` and `sp.plotarea` to
# position the subplot in the backend.
function PlotsBase._update_plot_object(plt::Plot{PythonPlotBackend})
    for sp in plt.subplots
        (ax = sp.o) ≡ nothing && return
        figw, figh = sp.plt[:size] .* px

        # ax.set_position signature: `[left, bottom, width, height]`
        bbox_to_pcts(sp.plotarea, figw, figh) |> ax.set_position
        _py_match_narrowed_links!(sp)
        leg = ax.get_legend()
        if (side = _py_outer_legend_side(sp)) ≢ nothing && !pyisnone(leg)
            x, y = _py_outer_legend_anchor(sp, side)
            leg.set_bbox_to_anchor(xy_mm_to_pcts(x, y, figw, figh), transform = ax.figure.transFigure)
        end

        if haskey(sp.attr, :cbar_ax) && RecipesPipeline.is3d(sp)  # 2D plots are completely handled by axis dividers
            # an inset of the whole figure gets no padding pass that would store it
            bb = haskey(sp.attr, :cbar_bbox) ? sp.attr[:cbar_bbox] : _py_bbox(sp.attr[:cbar_handle].ax)
            # this is the bounding box of just the colors of the colorbar (not labels)
            pad = 2mm
            # `colorbar_width` / `colorbar_height` are fractions of the plot area
            cb_width = (w = sp[:colorbar_width]) ≡ :auto ? width(bb) : w * width(sp.plotarea)
            cb_height = if (h = sp[:colorbar_height]) ≡ :auto
                height(sp.bbox) - 2pad
            else
                h * height(sp.bbox)
            end
            beside = pyisnone(leg) ? 0mm : _py_cbar_beside(sp, _py_bbox(leg))
            # how far the tick labels and title would reach out of the subplot
            cax = sp.attr[:cbar_handle].ax
            past = right(_py_bbox_axis(cax, :y)) - right(_py_bbox(cax)) + pad - (2width(bb) + 2pad - cb_width)
            cb_bbox = BoundingBox(
                right(sp.bbox) - 2width(bb) - 2pad - max(beside, past),  # x0
                top(sp.bbox) + 0.5(height(sp.bbox) - cb_height),  # y0, vertically centered
                cb_width,  # width
                cb_height,  # height
            )
            get(sp[:extra_kwargs], "3d_colorbar_axis", bbox_to_pcts(cb_bbox, figw, figh)) |>
                sp.attr[:cbar_ax].set_position
        end
    end
    _py_clabel_positions(plt)
    return PythonPlot.draw()
end

# -----------------------------------------------------------------
# display/output

PlotsBase._display(plt::Plot{PythonPlotBackend}) = plt.o.show()
PlotsBase._wait_window(::Plot{PythonPlotBackend}) = PythonPlot.pyplot.show(block = true)

for (mime, fmt) in (
        "application/eps" => "eps",
        "image/eps" => "eps",
        "application/pdf" => "pdf",
        "image/png" => "png",
        "application/postscript" => "ps",
        "image/svg+xml" => "svg",
        "application/x-tex" => "pgf",
    )
    @eval function PlotsBase._show(
            io::IO,
            ::MIME{Symbol($mime)},
            plt::Plot{PythonPlotBackend},
        )
        fig = plt.o
        return fig.canvas.print_figure(
            io,
            format = $fmt,
            # bbox_inches = "tight",
            facecolor = fig.get_facecolor(),
            edgecolor = "none",
            dpi = plt[:dpi],
        )
    end
end

PlotsBase.closeall(::PythonPlotBackend) = PythonPlot.close("all")

# without a window, `pyplot` shows the figures left open at the end of an IJulia cell
PlotsBase._frame_saved(plt::Plot{PythonPlotBackend}) =
    PythonPlot.isjulia_display[] && PythonPlot.pyplot.close(plt.o)

PlotsBase.@precompile_backend PythonPlot

end
