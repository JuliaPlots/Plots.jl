module UnicodePlotsExt

import PlotsBase: PlotsBase, PrecompileTools, texmath2unicode
import RecipesPipeline
import UnicodePlots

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

struct UnicodePlotsBackend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static UnicodePlotsBackend unicodeplots

const _unicodeplots_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :bins,
        :guide,
        :limits_modifiers,
        :grid,
        :label,
        :layout,
        :legend,
        :legend_title_font_color,
        :lims,
        :line,
        :linealpha,
        :linecolor,
        :linestyle,
        :markershape,
        :plot_title,
        :plot_xlabel,
        :plot_ylabel,
        :quiver,
        :arrow,
        :seriesalpha,
        :seriescolor,
        :scale,
        :flip,
        :title,
        # :marker_z,
        :line_z,
    ]
)
const _unicodeplots_seriestypes = [
    :path,
    :path3d,
    :scatter,
    :scatter3d,
    :straightline,
    # :bar,
    :shape,
    :histogram2d,
    :heatmap,
    :contour,
    # :contour3d,
    :image,
    :spy,
    :surface,
    :wireframe,
    :mesh3d,
]
const _unicodeplots_styles = [:auto, :solid]
const _unicodeplots_markers = [
    :none,
    :auto,
    :pixel,
    # vvvvvvvvvv shapes
    :circle,
    :rect,
    :star5,
    :diamond,
    :hexagon,
    :cross,
    :xcross,
    :utriangle,
    :dtriangle,
    :rtriangle,
    :ltriangle,
    :pentagon,
    # :heptagon,
    # :octagon,
    :star4,
    :star6,
    # :star7,
    :star8,
    :vline,
    :hline,
    :+,
    :x,
]
# UnicodePlots has no custom markers
up_marker(::Shape) = :circle  # COV_EXCL_LINE
up_marker(m::AVec) = map(up_marker, m)
up_marker(m) = m
const _unicodeplots_scales = [:identity, :ln, :log2, :log10]
_up_scale(axis) = axis[:scale] ∈ _unicodeplots_scales ? axis[:scale] : :identity

# https://github.com/JuliaPlots/UnicodePlots.jl

const _canvas_map = (
    braille = UnicodePlots.BrailleCanvas,
    density = UnicodePlots.DensityCanvas,
    heatmap = UnicodePlots.HeatmapCanvas,
    lookup = UnicodePlots.LookupCanvas,
    ascii = UnicodePlots.AsciiCanvas,
    block = UnicodePlots.BlockCanvas,
    dot = UnicodePlots.DotCanvas,
)

PlotsBase.should_warn_on_unsupported(::UnicodePlotsBackend) = false  # COV_EXCL_LINE

function PlotsBase._before_layout_calcs(plt::Plot{UnicodePlotsBackend})
    plt.o = UnicodePlots.Plot[]
    up_width = UnicodePlots.DEFAULT_WIDTH[]
    up_height = UnicodePlots.DEFAULT_HEIGHT[]

    has_layout = prod(size(plt.layout)) > 1
    for sp in plt.subplots
        sp_kw = sp[:extra_kwargs]
        xaxis = sp[:xaxis]
        yaxis = sp[:yaxis]
        xlim = collect(axis_limits(sp, :x))
        ylim = collect(axis_limits(sp, :y))
        zlim = collect(axis_limits(sp, :z))
        F = float(eltype(xlim))

        # We set x/y to have a single point,
        # since we need to create the plot with some data.
        # Since this point is at the bottom left corner of the plot,
        # it should be hidden by consecutive plotting commands.
        x = Vector{F}(xlim)
        y = Vector{F}(ylim)
        z = Vector{F}(zlim)

        plot_3d = RecipesPipeline.is3d(sp)

        # create a plot window with xlim/ylim set,
        # but the X/Y vectors are outside the bounds
        canvas = if (up_c = get(sp_kw, :canvas, :auto)) ≡ :auto
            PlotsBase.isijulia() ? :ascii : :braille
        else
            up_c
        end

        # of a plot title or label only the text shows, over the smallest canvas
        is_text = PlotsBase.is_plot_text(sp)

        border = if (up_b = get(sp_kw, :border, :auto)) ≡ :auto
            if plot_3d || is_text
                :none  # no plots border in 3d (consistency with other backends)
            else
                PlotsBase.isijulia() ? :ascii : :solid
            end
        else
            up_b
        end

        # blank plots will not be shown
        width = has_layout && isempty(series_list(sp)) ? 0 : get(sp_kw, :width, up_width)
        height = is_text ? 2 : get(sp_kw, :height, up_height)

        blend = get(sp_kw, :blend, true)
        grid = xaxis[:grid] && yaxis[:grid]
        quiver = contour = false
        for series in series_list(sp)
            st = series[:seriestype]
            blend &= get(series[:extra_kwargs], :blend, true)
            quiver |= series[:arrow] isa Arrow  # post-pipeline detection (:quiver -> :path)
            contour |= st ≡ :contour
            if st ≡ :histogram2d
                xlim = ylim = (0, 0)
            elseif st ≡ :spy || st ≡ :heatmap
                width = height = nothing
                grid = false
            end
        end
        grid &= !(quiver || contour)
        blend &= !(quiver || contour)

        plot_3d && (xlim = ylim = (0, 0))  # determined using projection
        azimuth, elevation = sp[:camera]
        # use the same convention as `gr`, `PyPlot`, `PlotlyJS`, and wrap in range [-180, 180]
        azimuth = mod(azimuth + 180 - 90, 360) - 180
        # => this defaults to azimuth = -60, elevation = 30
        projection = if plot_3d
            (
                auto = :ortho,  # we choose to unify backends by using `:ortho` proj when `:auto`
                ortho = :ortho,
                orthographic = :ortho,
                persp = :persp,
                perspective = :persp,
            )[sp[:projection_type]]
        else
            nothing
        end

        kw = (
            compact = true,
            title = texmath2unicode(sp[:title]),
            xlabel = texmath2unicode(PlotsBase.get_guide(xaxis)),
            ylabel = texmath2unicode(PlotsBase.get_guide(yaxis)),
            labels = !(plot_3d || is_text),  # guide labels and limits do not make sense in 3d
            xscale = _up_scale(xaxis),
            yscale = _up_scale(yaxis),
            xflip = xaxis[:flip],
            yflip = yaxis[:flip],
            xticks = has_ticks(xaxis),
            yticks = has_ticks(yaxis),
            border,
            height,
            width,
            blend,
            grid,
            xlim,
            ylim,
            # 3d
            projection,
            elevation,
            azimuth,
            zoom = get(sp_kw, :zoom, 1),
            up = get(sp_kw, :up, :z),
        )

        o = UnicodePlots.Plot(x, y, plot_3d ? z : nothing, _canvas_map[canvas]; kw...)
        for series in series_list(sp)
            o = addUnicodeSeries!(sp, o, kw, series, sp[:legend_position] ≢ :none, plot_3d)
        end

        for ann in sp[:annotations]
            pos..., val = locate_annotation(sp, ann...)
            x, y = length(pos) == 3 ? up_project(o, pos...) : pos
            o = UnicodePlots.annotate!(
                o,
                x,
                y,
                texmath2unicode(val.str);
                color = up_color(val.font.color),
                halign = val.font.halign,
                valign = val.font.valign,
            )
        end

        push!(plt.o, o)  # save the object
    end
    return
end

up_color(col::UnicodePlots.UserColorType) = col
up_color(col::RGBA) =
    (c = convert(ARGB32, col); map(Int, (red(c).i, green(c).i, blue(c).i)))
up_color(::Any) = :auto  # COV_EXCL_LINE

# the position on the canvas of a point of a 3d plot
up_project(o, x, y, z) = only.(UnicodePlots.transform(o.projection, x, y, z))

function up_cmap(series)
    cg = get_colorgradient(series)
    # a single color, as `contour(x, y, z; color = :black)` has, colors every value alike
    colors = cg isa Colorant ? fill(cg, 256) : get(cg, range(0, 1, length = 256))
    return map(c -> (red(c), green(c), blue(c)), colors)
end

# add a single series
function addUnicodeSeries!(
        sp::Subplot{UnicodePlotsBackend},
        up::UnicodePlots.Plot,
        kw,
        series,
        addlegend::Bool,
        plot_3d::Bool,
    )
    st = series[:seriestype]
    se_kw = series[:extra_kwargs]

    # get the series data and label
    x, y = if st ≡ :straightline
        PlotsBase.straightline_data(series)
    elseif st ≡ :shape
        PlotsBase.shape_data(series)
    else
        series[:x], series[:y]
    end

    if ispolar(sp)
        pkw = (;
            rlim = (0, axis_limits(sp, :y)[2]),
            scatter = st ≡ :scatter,
            color = up_color(get_linecolor(series, 1)),
            name = addlegend ? series[:label] : "",
        )
        series ≡ first(series_list(sp)) || return UnicodePlots.polarplot!(up, x, y; pkw...)
        return UnicodePlots.polarplot(x, y; kw.title, kw.width, kw.height, kw.compact, pkw...)
    end

    # special handling (src/interface)
    fix_ar = get(se_kw, :fix_ar, true)
    if st ≡ :histogram2d
        return UnicodePlots.densityplot(x, y; kw...)
    elseif st ≡ :spy
        return UnicodePlots.spy(Array(series[:z]); fix_ar = fix_ar, kw...)
    elseif st ≡ :image
        return UnicodePlots.imageplot(Array(series[:z]); kw...)
    elseif st in (:contour, :heatmap)  # 2D
        colormap = get(se_kw, :colormap, :none)
        kw = (
            kw...,
            zlabel = texmath2unicode(string(sp[:colorbar_title])),
            colormap = colormap ≡ :none ? up_cmap(series) : colormap,
            colorbar = hascolorbar(sp),
        )
        z = Array(series[:z])
        if st ≡ :contour
            isfilledcontour(series) &&
                @maxlog_warn "PlotsBase(UnicodePlots): filled contour is not implemented"
            if (levels = series[:levels]) isa AbstractVector
                @maxlog_warn "PlotsBase(UnicodePlots): contour levels are spread evenly, as many as given"
                levels = length(levels)
            end
            return UnicodePlots.contourplot(x, y, z; kw..., levels)
        elseif st ≡ :heatmap
            # UnicodePlots places the cells at their indices, so the axis limits can only crop `z`
            (cols, xs), (rows, ys) = map((x, y), (:x, :y), reverse(size(z))) do v, letter, n
                # `v` holds the edges of the cells when it is longer than `z`
                centers = length(v) > n ? (v[begin:(end - 1)] .+ v[(begin + 1):end]) ./ 2 : v
                lmin, lmax = axis_limits(sp, letter)
                shown = findall(c -> lmin ≤ c ≤ lmax, centers)
                shown, centers[shown]
            end
            hm = UnicodePlots.heatmap(z[rows, cols]; fix_ar, kw..., xlim = (0, 0), ylim = (0, 0))
            if !isempty(rows) && !isempty(cols)  # label the corners with the coordinates, not the indices
                label(v) = UnicodePlots.nice_repr(v, hm)
                UnicodePlots.label!(hm, :bl, label(first(xs)))
                UnicodePlots.label!(hm, :br, label(last(xs)))
                UnicodePlots.label!(hm, :l, 1, label(last(ys)))
                UnicodePlots.label!(hm, :l, UnicodePlots.nrows(hm.graphics), label(first(ys)))
            end
            return hm
        end
    elseif st in (:surface, :wireframe)  # 3D
        colormap = get(se_kw, :colormap, :none)
        lines = get(se_kw, :lines, st ≡ :wireframe)
        zscale = get(se_kw, :zscale, :aspect)
        kw = (
            kw...,
            zlabel = texmath2unicode(string(sp[:colorbar_title])),
            color = st ≡ :wireframe ? up_color(get_linecolor(series, 1)) : nothing,
            colormap = colormap ≡ :none ? up_cmap(series) : colormap,
            colorbar = hascolorbar(sp),
            zscale,
            lines,
        )
        z = Array(series[:z])
        x isa AbstractVector || ((x, y) = (transpose(Array(x)), transpose(Array(y))))
        return UnicodePlots.surfaceplot(x, y, z isa AMat ? transpose(z) : z; kw...)
    elseif st ≡ :mesh3d
        PlotsBase.mesh3d_check_connections(series[:connections])
        return UnicodePlots.lineplot!(
            up,
            PlotsBase.mesh3d_triangles(x, y, series[:z], series[:connections])...,
        )
    end

    # now use the ! functions to add to the plot
    if st in (:path, :path3d, :straightline, :shape, :mesh3d)
        func = UnicodePlots.lineplot!
        series_kw = (; head_tail = series[:arrow] isa Arrow ? series[:arrow].side : nothing)
    elseif st in (:scatter, :scatter3d) || series[:markershape] ≢ :none
        func = UnicodePlots.scatterplot!
        # UnicodePlots scatters 3d data as pixels only
        shape = series[:markershape]
        shape isa PlotsBase.RecipesBase.CyclingAttribute && (shape = _getvalues(shape, eachindex(x)))
        series_kw = (; marker = plot_3d ? :pixel : up_marker(shape))
    else
        throw(ArgumentError("PlotsBase(UnicodePlots): series type $st not supported"))
    end

    label = addlegend ? series[:label] : ""

    # as the invisible scatter which `bar` adds for its hover labels and annotations
    hidden = func ≡ UnicodePlots.scatterplot! && !any(>(0), _getvalue(series[:markersize]))
    for (n, segment) in enumerate(hidden ? () : series_segments(series, st; check = true))
        i, rng = segment.attr_index, segment.range
        lc = get_linecolor(series, i)
        # the default black outline of shapes (bars, histograms) is invisible on dark terminals
        if st ≡ :shape && lc == plot_color(sp[:foreground_color_subplot])
            lc = get_fillcolor(series, i)
        end
        up = func(
            up,
            x[rng],
            y[rng],
            plot_3d ? series[:z][rng] : nothing;
            color = up_color(lc),
            name = n == 1 ? label : "",
            series_kw...,
        )
    end

    for (i, (xi, yi, str, fnt)) in enumerate(EachAnn(series[:series_annotations], x, y))
        if plot_3d && series[:z] isa AVec
            xi, yi = up_project(up, xi, yi, _getvalue(series[:z], i))
        end
        up = UnicodePlots.annotate!(
            up,
            xi,
            yi,
            str;
            color = up_color(fnt.color),
            halign = fnt.halign,
            valign = fnt.valign,
        )
    end

    return up
end

function unsupported_layout_error()
    """
    PlotsBase(UnicodePlots): complex nested layout is currently unsupported.
    Consider using plain `UnicodePlots` commands and `grid` from Term.jl as an alternative.
    """ |>
        ArgumentError |>
        throw
    return nothing
end

# ------------------------------------------------------------------------------------------

up_is_plot_text(cell) = cell isa Subplot && PlotsBase.is_plot_text(cell)

# the plot in a cell of a grid, `nothing` for an empty cell,
# or a grid for a plot title or label and the layout next to it
function up_cell(plt, grid, r, c)
    l = grid[r, c]
    l isa GridLayout && any(up_is_plot_text, grid.grid) && return l
    while l isa GridLayout
        any(up_is_plot_text, l.grid) && return l
        size(l) == (1, 1) || unsupported_layout_error()
        l = l[1, 1]
    end
    i = findfirst(sp -> sp ≡ l, plt.subplots)
    return i ≡ nothing ? nothing : plt.o[i]
end

up_image(plt, ::Nothing) = nothing
up_image(plt, p::UnicodePlots.Plot) = UnicodePlots.png_image(p; pixelsize = 32)

function up_image(plt, l::GridLayout)
    nr, nc = size(l)
    imgs = [up_image(plt, up_cell(plt, l, r, c)) for r in 1:nr, c in 1:nc]
    all(isnothing, imgs) && return nothing
    m1 = maximum(i -> i ≡ nothing ? 0 : size(i, 1), imgs; dims = 2)
    m2 = maximum(i -> i ≡ nothing ? 0 : size(i, 2), imgs; dims = 1)
    img = zeros(eltype(something(imgs...)), sum(m1), sum(m2))
    n1 = 1
    for r in 1:nr
        n2 = 1
        for c in 1:nc
            if (sp = imgs[r, c]) ≢ nothing
                h, w = size(sp)
                img[n1:(n1 + (h - 1)), n2:(n2 + (w - 1))] = sp
            end
            n2 += m2[c]
        end
        n1 += m1[r]
    end
    return img
end

up_lines(plt, ::Nothing, color) = String[]
function up_lines(plt, p::UnicodePlots.Plot, color)
    lines = split(string(p; color), '\n')
    any(i -> plt.o[i] ≡ p && PlotsBase.is_plot_text(plt.subplots[i]), eachindex(plt.o)) || return lines
    blank(line) = all(c -> isspace(c) || c == '\u2800', UnicodePlots.no_ansi_escape(line))
    return lines[1:something(findlast(!blank, lines), 0)]
end

function up_lines(plt, l::GridLayout, color)
    nr, nc = size(l)
    cells = [up_lines(plt, up_cell(plt, l, r, c), color) for r in 1:nr, c in 1:nc]
    textlen(line) = length(UnicodePlots.no_ansi_escape(line))
    w_max = [maximum(cell -> maximum(textlen, cell; init = 0), cells[:, c]) for c in 1:nc]
    pad(cell, n, w) = n > length(cell) ? ' '^w : cell[n] * ' '^(w - textlen(cell[n]))
    return [
        join((pad(cells[r, c], n, w_max[c]) for c in 1:nc), ' ')
            for r in 1:nr for n in 1:maximum(length, cells[r, :])
    ]
end

Base.showable(::MIME"image/png", ::Type{Plot{UnicodePlotsBackend}}) = applicable(UnicodePlots.save_image, devnull)

function PlotsBase._show(io::IO, ::MIME"image/png", plt::Plot{UnicodePlotsBackend})
    applicable(UnicodePlots.save_image, io) ||
        "PlotsBase(UnicodePlots): saving to `.png` requires `import FreeType, FileIO`" |>
        ArgumentError |>
        throw
    PlotsBase.prepare_output(plt)
    if (img = up_image(plt, plt.layout)) ≡ nothing
        @maxlog_warn "PlotsBase(UnicodePlots) failed to render `png` from plot (font issue)."
    elseif !isempty(img)  # early return on failing fonts
        UnicodePlots.save_image(io, img)
    end
    return nothing
end

Base.show(plt::Plot{UnicodePlotsBackend}) = show(stdout, plt)
Base.show(io::IO, plt::Plot{UnicodePlotsBackend}) =
    PlotsBase._show(io, MIME("text/plain"), plt)

# NOTE: _show(...) must be kept for Base.showable (src/output.jl)
function PlotsBase._show(io::IO, ::MIME"text/plain", plt::Plot{UnicodePlotsBackend})
    PlotsBase.prepare_output(plt)
    nr, nc = size(plt.layout)
    if nr == 1 && nc == 1  # fast path
        n = length(plt.o)
        for (i, p) in enumerate(plt.o)
            show(io, p)
            i < n && println(io)
        end
    else
        join(io, up_lines(plt, plt.layout, get(io, :color, false)), '\n')
    end
    return nothing
end

# we only support MIME"text/plain", hence display(...) falls back to plain-text on stdout
function PlotsBase._display(plt::Plot{UnicodePlotsBackend})
    show(stdout, plt)
    return println(stdout)
end

PlotsBase.@precompile_backend UnicodePlots

end
