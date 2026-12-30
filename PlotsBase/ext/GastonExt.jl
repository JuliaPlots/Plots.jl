module GastonExt

import PlotsBase: PlotsBase, PrecompileTools, RecipesPipeline, PlotUtils
import Gaston

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Colorbars
using PlotsBase.Surfaces
using PlotsBase.Subplots
using PlotsBase.Commons
using PlotsBase.Colors
using PlotsBase.Plots
using PlotsBase.Ticks
using PlotsBase.Fonts
using PlotsBase.Axes

struct GastonBackend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static GastonBackend gaston

const _gaston_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        # :background_color_legend,
        # :background_color_inside,
        # :background_color_outside,
        # :foreground_color_legend,
        # :foreground_color_grid, :foreground_color_axis,
        # :foreground_color_text, :foreground_color_border,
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
        :scaling,
        # :markerstrokewidth, :markerstrokecolor, :markerstrokealpha, :markerstrokestyle,
        # :fillrange, :fillcolor, :fillalpha,
        # :bins,
        # :bar_width, :bar_edges,
        :title,
        :window_title,
        :guide,
        :guide_position,
        :limits_modifiers,
        :lims,
        :ticks,
        :scale,
        :flip,
        :rotation,
        :tick_font,
        :guide_font,
        :legendfont,
        setdiff(Commons._font_weight_attrs, (:colorbar_title_font_weight,))...,  # no colorbar title
        :grid,
        :legend,
        # :colorbar, :colorbar_title,
        # :fill_z, :line_z, :marker_z, :levels,
        # :ribbon,
        :quiver,
        :arrow,
        # :orientation, :overwrite_figure,
        :polar,
        # :normalize, :weights, :contours,
        :aspect_ratio,
        :tick_direction,
        # :framestyle,
        # :camera,
        # :contour_labels,
        :connections,
    ]
)

const _gaston_seriestypes = [
    :path,
    :path3d,
    :scatter,
    :steppre,
    :stepmid,
    :steppost,
    :ysticks,
    :xsticks,
    :contour,
    :shape,
    :straightline,
    :scatter3d,
    :contour3d,
    :wireframe,
    :heatmap,
    :surface,
    :mesh3d,
    :image,
]

const _gaston_styles = [:auto, :solid, :dash, :dot, :dashdot, :dashdotdot]

const _gaston_markers = [
    :none,
    :auto,
    :pixel,
    :cross,
    :xcross,
    :+,
    :x,
    :star5,
    :rect,
    :circle,
    :utriangle,
    :dtriangle,
    :diamond,
    :pentagon,
    # :hline,
    # :vline,
]

const _gaston_scales = [:identity, :ln, :log2, :log10]

# https://github.com/mbaz/Gaston.

PlotsBase.should_warn_on_unsupported(::GastonBackend) = false  # COV_EXCL_LINE

# create the window/figure for this backend.
function PlotsBase._create_backend_figure(plt::Plot{GastonBackend})
    return plt.o = Gaston.Figure(nothing; autolayout = false)  # for now all the figures will be kept
end

function PlotsBase._before_layout_calcs(plt::Plot{GastonBackend})
    empty!(plt.o.axes)  # the subplots of an earlier output
    # initialize all the subplots first
    # twins go first, each with the whole of its own cell
    foreach(sp -> gaston_init_subplot!(plt, sp), filter(PlotsBase.istwin, unique(plt.inset_subplots)))
    if length(plt.subplots) > 0
        n, sps = gaston_get_subplots(0, plt.subplots, plt.layout)
    end

    r, c = gaston_init_subplots!(plt, sps)
    # the insets of the whole figure, those of a subplot follow it
    for isp in unique(plt.inset_subplots)
        isp.parent isa Subplot || gaston_init_subplot!(plt, isp)
    end
    plt.o.multiplot = "layout $r,$c columnsfirst"

    # then add the series (curves in gaston)
    foreach(series -> gaston_add_series(plt, series), plt.series_list)

    for sp in plt.subplots
        sp ≡ nothing && continue
        # gnuplot draws nothing without a curve, not even the title, so it gets transparent points
        if isempty(sp.o.plots)
            points = ntuple(_ -> [0.0, 1.0], sp.o.is3d ? 3 : 2)
            push!(sp.o.plots, Gaston.Plot(points..., "w points lc rgbcolor '#ff000000' notitle"))
        end
        for ann in sp[:annotations]
            x, y, val = locate_annotation(sp, ann...)
            sp.o.settings *= "; set label $(gaston_string(val.str)) at $x,$y $(gaston_font(val.font; scale = PlotsBase.get_category_scaling(sp, :fonts)))"
        end
        if _debug[]
            sp.o.settings = replace(sp.o.settings, "; " => "\n")
            println(sp.o.settings)
            foreach(x -> println("== n°$(x[1]) ==\n", x[2].plotline), enumerate(sp.o.plots))
        end
    end
    return nothing
end

PlotsBase._update_min_padding!(sp::Subplot{GastonBackend}) = sp.minpad = 0mm, 0mm, 0mm, 0mm

function PlotsBase._update_plot_object(plt::Plot{GastonBackend})
    # respect the layout ratio
    dat = gaston_multiplot_pos_size(plt.layout, (0, 0, 1, 1))
    gaston_multiplot_pos_size!(dat)
    gaston_inset_pos_size!(plt)
    return nothing
end

# only gnuplot knows where the plot area of a subplot is, as variables which hold until the next one is drawn
function gaston_inset_pos_size!(plt)
    saved = Set{Subplot}()
    for isp in unique(plt.inset_subplots)
        (PlotsBase.istwin(isp) || isempty(isp.o.plots)) && continue
        p = isp.parent
        anchored = p isa Subplot && !isempty(p.o.plots)
        pa, ia = anchored ? plotarea(p) : plt.layout.bbox, plotarea(isp)
        name = anchored ? "sp$(p[:subplot_index])" : ""
        # a margin at the given fraction of the parent plot area, from its left or bottom
        at(f, a) = anchored ? "at screen $(name)_$(a)0 + $f * ($(name)_$(a)1 - $(name)_$(a)0)" : "at screen $f"
        settings = [
            "reset",
            isp.o.settings,
            "set lmargin $(at((left(ia) - left(pa)) / width(pa), :x))",
            "set rmargin $(at((right(ia) - left(pa)) / width(pa), :x))",
            "set bmargin $(at((bottom(pa) - bottom(ia)) / height(pa), :y))",
            "set tmargin $(at((bottom(pa) - top(ia)) / height(pa), :y))",
        ]
        # as on GR, an inset hides what it covers
        bg = gaston_color(isp[:background_color_inside])
        push!(settings, "set object 1 rectangle from graph 0,0 to graph 1,1 behind fc $bg fs solid noborder")
        if anchored && p ∉ saved
            push!(saved, p)
            # the two ends come in either order, as on a flipped axis
            box = vec(
                map(Iterators.product(("X", "Y"), ((0, "<"), (1, ">")))) do (A, (k, op))
                    lo, hi = "GPVAL_TERM_$(A)MIN", "GPVAL_TERM_$(A)MAX"
                    "$(name)_$(lowercase(A))$k = ($lo $op $hi ? $lo : $hi) * GPVAL_TERM_SCALE / GPVAL_TERM_$(A)SIZE"
                end
            )
            prepend!(settings, box)
        end
        isp.o.settings = join(settings, "; ")
    end
    return nothing
end

for (mime, term) in (
        "application/eps" => "epscairo",
        "image/eps" => "epscairo",
        "application/pdf" => "pdfcairo",
        "application/postscript" => "postscript",
        "image/png" => "pngcairo",
        "image/svg+xml" => "svg",
        "text/latex" => "tikz",
        "application/x-tex" => "tikz",  # `cairolatex` puts the drawing in a second file
        "text/plain" => "dumb",
    )
    @eval function PlotsBase._show(io::IO, ::MIME{Symbol($mime)}, plt::Plot{GastonBackend})
        term = String($term)
        if plt.o ≢ nothing
            filename = tempname() * ".$term"
            Gaston.producefigure(plt.o; filename, term = "$term $(gaston_saveopts(plt, term))")
            while !isfile(filename)
            end  # avoid race condition with read in next line
            output = read(filename)
            rm(filename; force = true)
            isempty(output) && error(
                "gnuplot wrote no `$term` output, `JULIA_GNUPLOT_EXE` can be set to a gnuplot built with that terminal"
            )
            # `tikz` takes the font family for LaTeX code, and would write its name in front of each label
            write(io, term == "tikz" ? replace(String(output), r"font=\{[^\\{}]+" => "font={") : output)
        end
        return nothing
    end
end

PlotsBase._display(plt::Plot{GastonBackend}) = display(plt.o)

# --------------------------------------------
# These functions are Gaston specific
# --------------------------------------------

function gaston_saveopts(plt::Plot{GastonBackend}, term)
    # only a png is scaled by the dpi, as on GR, and the vector terminals measure in inches, where a pixel of `size` is a point
    raster = startswith(term, "png")
    scaling = raster ? plt[:dpi] / DPI : 1
    w, h = plt[:size]
    saveopts = [
        if raster
            "size $(round(Int, scaling * w)),$(round(Int, scaling * h))"
        elseif term in ("pdfcairo", "epscairo", "postscript", "tikz")
            "size $(w / 72)in,$(h / 72)in"
        else
            "size $w,$h"
        end,
    ]

    push!(
        saveopts,
        gaston_font(
            plottitlefont(plt),
            rot = false,
            align = false,
            color = false,
            scale = 1,
        ),
        "background $(gaston_color(plt[:background_color]))",
        # "title '$(plt[:plot_title])'",  # FIXME: save hangs
        "fontscale $scaling lw $scaling dl $scaling",  # ps $scaling
    )

    return join(saveopts, " ")
end

function gaston_get_subplots(n, plt_subplots, layout)
    nr, nc = size(layout)
    sps = Array{Any}(nothing, nr, nc)
    for r in 1:nr, c in 1:nc  # NOTE: col major
        sps[r, c] = if (l = layout[r, c]) isa GridLayout
            n, sub = gaston_get_subplots(n, plt_subplots, l)
            size(sub) == (1, 1) ? only(sub) : sub
        else
            if get(l.attr, :blank, false)
                nothing
            else
                n += 1
                l
            end
        end
    end
    return n, sps
end

function gaston_init_subplots!(plt, sps)
    sz = nr, nc = size(sps)
    for c in 1:nc, r in 1:nr  # NOTE: row major
        if (sp = sps[r, c]) isa Subplot || sp ≡ nothing
            gaston_init_subplot!(plt, sp)
        else
            gaston_init_subplots!(plt, sp)
            sz = max.(sz, size(sp))
        end
    end
    return sz
end

function gaston_init_subplot!(
        plt::Plot{GastonBackend},
        sp::Union{Nothing, Subplot{GastonBackend}},
    )
    obj = if sp ≡ nothing
        Gaston.Axis()
    else
        dims = RecipesPipeline.is3d(sp) || sp[:projection] == "3d" || needs_any_3d_axes(sp) ? 3 : 2
        any_label = false
        for series in series_list(sp)
            if dims == 2 && series[:seriestype] ∈ (:heatmap, :contour)
                dims = 3  # we need heatmap/contour to use splot, not plot
            end
            any_label |= should_add_to_legend(series)
        end
        settings = gaston_parse_axes_attrs(plt, sp, dims, any_label)
        sp.o = Gaston.Axis(settings, Gaston.Plot[], dims == 3)
    end
    push!(plt.o, obj)  # add new Axis ≡ subplot
    for isp in unique(plt.inset_subplots)
        sp ≢ nothing && isp.parent ≡ sp && !PlotsBase.istwin(isp) && gaston_init_subplot!(plt, isp)
    end
    return nothing
end

function gaston_multiplot_pos_size(layout, parent_xy_wh)
    nr, nc = size(layout)
    dat = Array{Any}(nothing, nr, nc)
    for r in 1:nr, c in 1:nc
        l = layout[r, c]
        # width and height (pct) are multiplicative (parent)
        w = layout.widths[c].value * parent_xy_wh[3]
        h = layout.heights[r].value * parent_xy_wh[4]
        if isa(l, EmptyLayout)
            dat[r, c] = (c - 1) * w, (r - 1) * h, w, h, nothing
        else
            # previous position (origin)
            prev_r = r > 1 ? dat[r - 1, c] : nothing
            prev_c = c > 1 ? dat[r, c - 1] : nothing
            while prev_r isa Array
                prev_r = prev_r[end, end]
            end
            while prev_c isa Array
                prev_c = prev_c[end, end]
            end
            x = prev_c ≢ nothing ? prev_c[1] + prev_c[3] : parent_xy_wh[1]
            y = prev_r ≢ nothing ? prev_r[2] + prev_r[4] : parent_xy_wh[2]
            dat[r, c] = if l isa GridLayout
                sub = gaston_multiplot_pos_size(l, (x, y, w, h))
                size(sub) == (1, 1) ? only(sub) : sub
            else
                x, y, w, h, l
            end
        end
    end
    return dat
end

function gaston_multiplot_pos_size!(dat)
    nr, nc = size(dat)
    for r in 1:nr, c in 1:nc
        if (xy_wh_sp = dat[r, c]) isa Array
            gaston_multiplot_pos_size!(xy_wh_sp)
        elseif xy_wh_sp isa Tuple
            x, y, w, h, sp = xy_wh_sp
            sp ≡ nothing && continue
            sp.o ≡ nothing && continue
            # gnuplot screen coordinates: bottom left at 0,0 and top right at 1,1
            gx, gy = x, 1 - y - h
            # gnuplot keeps the settings of a plot for the next one of a multiplot, as its labels and grid
            sp.o.settings = "reset; set origin $gx, $gy; set size $w, $h; " * sp.o.settings
        end
    end
    return nothing
end

function gaston_add_series(plt::Plot{GastonBackend}, series::Series)
    sp = series[:subplot]
    (gsp = sp.o) ≡ nothing && return
    x, y, z = series[:x], series[:y], series[:z]
    st = series[:seriestype]
    if !gsp.is3d && z ≡ nothing
        # gnuplot leaves out an infinite bound, which fills up to the edge of the plot area
        edge = PlotsBase.fill_edge(sp, :y, axis_limits(sp, :y))
        for (n, seg) in enumerate(series_segments(series, st; check = true))
            i, rng = seg.attr_index, seg.range
            # a filled path takes the two bounds of its fill after the data, as `gaston_seriesconf!` reads them
            lo, hi = (fr = series[:fillrange]) isa Tuple ? fr : (y, fr)
            cols = fr ≡ nothing || st ∉ (:path, :straightline) ? (_cycle(fr, rng),) : (edge.(_cycle(lo, rng)), edge.(_cycle(hi, rng)))
            for sc in gaston_seriesconf!(sp, series, n == 1, i)
                push!(gsp.plots, Gaston.Plot(x[rng], y[rng], cols..., sc))
            end
        end
    else
        if z isa Surface
            z = z.surf
            x isa Surface && ((x, y) = (x.surf, y.surf))  # matrix x and y
            if st ≡ :image
                z = reverse(Float32.(Gray.(z)), dims = 1)  # flip y axis
                nr, nc = size(z)
                if (ly = length(y)) == 2 && ly != nr
                    y = collect(range(y[1], y[2], length = nr))
                end
                if (lx = length(x)) == 2 && lx != nc
                    x = collect(range(x[1], x[2], length = nc))
                end
            end
            if st ≡ :heatmap && x isa AVec
                # pm3d fills the quads between points, so it gets the edges of the cells, each quad taking the
                # value of its first corner
                x, y = PlotsBase.heatmap_edges(x, sp[:xaxis][:scale], y, sp[:yaxis][:scale], size(z))
                z = z[[1:end; end], [1:end; end]]
            else
                length(x) == size(z, 2) + 1 && (x = (x[1:(end - 1)] + x[2:end]) / 2)
                length(y) == size(z, 1) + 1 && (y = (y[1:(end - 1)] + y[2:end]) / 2)
            end
        end
        if st ≡ :mesh3d
            PlotsBase.mesh3d_check_connections(series[:connections])
            x, y, z = PlotsBase.mesh3d_triangles(x, y, z, series[:connections])
        elseif st ≡ :surface
            if ndims(x) == ndims(y) == ndims(z) == 1
                # must reinterpret 1D data for `pm3d` (points are ordered)
                x, y = unique(x), unique(y)
                z = reshape(z, length(y), length(x))
            end
        end
        for sc in gaston_seriesconf!(sp, series, true, 1)
            push!(gsp.plots, Gaston.Plot(x, y, z, sc))
        end
    end

    # Gaston @v1
    # for c in curves
    #     append = length(gsp.curves) > 0
    #     push!(gsp.curves, c)
    #     Gaston.write_data(c, gsp.dims, gsp.datafile; append)
    # end
    return nothing
end

function gaston_seriesconf!(
        sp::Subplot{GastonBackend},
        series::Series,
        add_to_legend::Bool,
        i::Int,
    )
    #=
    gnuplot abbreviations (see gnuplot/src/set.c)
    ---------------------------------------------
    dl: dashlength
    dt: dashtype
    fc: fillcolor
    fs: fillstyle
    lc: linecolor
    lp: linespoints
    ls: linestyle
    lt: linetype
    lw: linewidth
    pi: pointinterval
    pn: pointnumber
    ps: pointscale
    pt: pointtype
    tc: textcolor
    w: with
    =#
    gsp = sp.o
    st = series[:seriestype]
    add_to_legend &= should_add_to_legend(series)
    curveconf = add_to_legend ? "title $(gaston_string(series[:label])) " : "notitle "
    extra_curves = String[]

    clims = get_clims(sp, series)
    if st ∈ (:scatter, :scatter3d)
        lc, dt, lw = gaston_lc_ls_lw(series, clims, i)
        pt, ps, mc = gaston_mk_ms_mc(series, clims, i)
        curveconf *= "w points pt $pt ps $ps lc $mc"
    elseif st ∈ (:path, :straightline, :path3d)
        fr = series[:fillrange]
        fc = gaston_color(get_fillcolor(series, i), get_fillalpha(series, i))
        fs = gaston_fillstyle(get_fillstyle(series, i))
        lc, dt, lw = gaston_lc_ls_lw(series, clims, i)
        curveconf = if fr ≢ nothing && st ≢ :path3d  # filled curves, but not filled curves with markers
            "using 1:3:4 $(curveconf)w filledcurves fc $fc fs $fs border lc $lc lw $lw dt $dt,'' using 1:2 w lines lc $lc lw $lw dt $dt"
        elseif series[:markershape] ≡ :none  # simplepath
            curveconf * "w lines lc $lc dt $dt lw $lw"
        else
            pt, ps, mc = gaston_mk_ms_mc(series, clims, i)
            curveconf * "w lp lc $mc dt $dt lw $lw pt $pt ps $ps"
        end
    elseif st ≡ :shape
        fc = gaston_color(get_fillcolor(series, i), get_fillalpha(series, i))
        fs = gaston_fillstyle(get_fillstyle(series, i))
        lc, = gaston_lc_ls_lw(series, clims, i)
        curveconf *= "w filledcurves fc $fc fs $fs border lc $lc"
    elseif st ∈ (:steppre, :stepmid, :steppost)
        step = if st ≡ :steppre
            "fsteps"
        elseif st ≡ :stepmid
            "histeps"
        elseif st ≡ :steppost
            "steps"
        end
        curveconf *= "w $step"
        lc, dt, lw = gaston_lc_ls_lw(series, clims, i)
        push!(extra_curves, "w points lc $lc dt $dt lw $lw notitle")
    elseif st ≡ :image
        gsp.settings *= gaston_palette_conf(series)
        curveconf *= "w image pixels"
    elseif st ∈ (:contour, :contour3d)
        filled = isfilledcontour(series)
        curveconf *= filled ? "w pm3d" : "w lines"
        if DataSeries.contour_value_labels(series, "Gaston")
            gsp.settings *= "; set cntrlabel font \",7\" start 12 interval 60"
            push!(extra_curves, "w labels notitle")
        end
        levels = collect(contour_levels(series, clims))
        if st ≡ :contour  # 2D
            gsp.settings *= if filled
                "; set view map; set palette maxcolors $(length(levels))"
            else
                "; set view map; unset surface"
            end
        end
        gsp.settings *= "; set contour both; set cntrparam levels discrete $(join(map(string, levels), ", "))"
    elseif st ∈ (:surface, :heatmap)
        curveconf *= "w pm3d"
        gsp.settings *= gaston_palette_conf(series)
        st ≡ :heatmap && (gsp.settings *= "; set view map; set pm3d corners2color c1")
    elseif st ∈ (:wireframe, :mesh3d)
        lc, dt, lw = gaston_lc_ls_lw(series, clims, i)
        curveconf *= "w lines lc $lc dt $dt lw $lw"
    else
        @maxlog_warn "PlotsBase(Gaston): $st is not implemented yet"
    end

    return [curveconf, extra_curves...]
end

const gp_borders = (
    bottom_left_front = 1 << 0,
    bottom_left_back = 1 << 1,
    bottom_right_front = 1 << 2,
    bottom_right_back = 1 << 3,
    left_vertical = 1 << 4,
    back_vertical = 1 << 5,
    right_vertical = 1 << 6,
    front_vertical = 1 << 7,
    top_left_back = 1 << 8,
    top_right_back = 1 << 9,
    top_left_front = 1 << 10,
    top_right_front = 1 << 11,
    polar = 1 << 11,
)

const gp_fillstyle = Dict(
    :x => 1,
    :\ => 4,
    :/ => 5,
    # :|, :-, :+  # unimplemented
)

gaston_fillstyle(x) =
if haskey(gp_fillstyle, x)
    "pattern $(gp_fillstyle[x])"
else
    "solid"
end

function gaston_parse_axes_attrs(
        plt::Plot{GastonBackend},
        sp::Subplot{GastonBackend},
        dims::Int,
        any_label::Bool,
    )
    # settings = ["set margins 2, 2, 2, 2"]  # left, right, bottom, top
    settings = String[]

    polar = ispolar(sp) && dims == 2  # cannot splot in polar coordinates

    # the cell of a `plot_title` or label is too small for margins, so its text is a label in the middle
    if PlotsBase.is_plot_text(sp)
        fnt = gaston_font(titlefont(sp); scale = PlotsBase.get_category_scaling(sp, :fonts))
        push!(settings, "unset border", "unset tics", "unset key", "unset colorbox", "set margins 0, 0, 0, 0")
        push!(settings, "set label $(gaston_string(sp[:title])) at graph 0.5, 0.5 $fnt")
        return join(settings, "; ")
    end

    fs = sp[:framestyle]
    for letter in (:x, :y, :z)
        (letter ≡ :z && dims == 2) && continue
        axis = sp[get_attr_symbol(letter, :axis)]

        # NOTE: there is no `z2tics` concept in gnuplot (only 2D)
        I = if dims == 2 && axis[:mirror]
            push!(settings, "unset $(letter)tics")
            "2"
        else
            ""
        end

        # guide labels
        guide_font = guidefont(axis)
        if letter ≡ :y && dims == 2
            # vertical by default (consistency with other backends)
            guide_font = font(guide_font; rotation = guide_font.rotation + 90)
        end
        push!(
            settings,
            "set $(letter)$(I)label $(gaston_string(PlotsBase.get_guide(axis))) $(gaston_font(guide_font; scale = PlotsBase.get_category_scaling(sp, :fonts)))",
        )

        logscale, base = if (scale = axis[:scale]) ≡ :log10
            "logscale", "10"
        elseif scale ≡ :log2
            "logscale", "2"
        elseif scale ≡ :ln
            "logscale", string(exp(1))
        else  # a scale gnuplot has no log for is drawn linear
            "nologscale", ""
        end
        push!(settings, "set $logscale $letter $base")

        # handle ticks
        if axis[:showaxis] && fs ≢ :none
            if polar
                push!(settings, "set size square; unset $(letter)tics")
            else
                # a rotated x tick label hangs from its tick, as on GR, by its end below the axis and by its start above
                tf = tickfont(axis)
                rot = axis[:rotation] == 0 ? tf.rotation : axis[:rotation]
                tf = font(tf; rotation = rot, (letter ≡ :x && rot != 0 ? (; halign = (rot > 0) == isempty(I) ? :right : :left) : (;))...)
                push!(settings, "set $(letter)$(I)tics $(axis[:tick_direction]) $(gaston_font(tf; scale = PlotsBase.get_category_scaling(sp, :fonts)))")

                # major tick locations
                if axis[:ticks] ≢ :native
                    if axis[:flip]
                        hi, lo = axis_limits(sp, letter)
                    else
                        lo, hi = axis_limits(sp, letter)
                    end
                    push!(settings, "set $(letter)$(I)range [$lo:$hi]")

                    offset = if dims == 2 && letter ≡ :y
                        # ticks appear too close to the border, offset them by 1 character
                        "offset " * string(axis[:mirror] ? 1 : -1)
                    else
                        ""
                    end
                    push!(settings, "set $(letter)$(I)tics border nomirror $offset")

                    ticks = get_ticks(sp, axis)
                    gaston_set_ticks!(settings, ticks, letter, I, "", "")

                    if axis[:minorticks] ≢ :native && !no_minor_intervals(axis)
                        minor_ticks = get_minor_ticks(sp, axis, ticks)
                        gaston_set_ticks!(settings, minor_ticks, letter, I, "m", "add")
                    end
                end
            end
        end
        if fs in (:zerolines, :origin)
            push!(settings, "set $(letter)zeroaxis$(gaston_lw(sp))")
        end
        if !axis[:showaxis] || fs ≡ :none
            push!(settings, "set tics scale 0", "set format x \"\"", "set format y \"\"")
        end

        if axis[:grid]
            push!(settings, "set grid " * (polar ? "polar" : "$(letter)tics") * gaston_lw(sp))
            axis[:minorgrid] &&
                push!(settings, "set grid " * (polar ? "polar" : "m$(letter)tics") * gaston_lw(sp))
        end

        if (ratio = get_aspect_ratio(sp)) ≢ :none
            if dims == 2
                ratio ≡ :equal && (ratio = -1)
                push!(settings, "set size ratio $ratio")
            else
                # ratio and square have no effect on 3D plots,
                # but do affect 3D projections created using set view map
                if ratio ≡ :equal
                    push!(settings, "set view equal xyz")
                end
            end
        elseif dims == 3
            # by default unit x/y aspect ratio in 3d ?
            # push!(settings, "set view equal xy")
            # push!(settings, "set size square")
        end
    end
    gaston_set_legend!(settings, sp, any_label)

    # plots border
    border = if polar
        gp_borders[:polar]
    elseif dims == 2
        bottom = gp_borders[:bottom_left_front]
        left = gp_borders[:bottom_left_back]
        top = gp_borders[:bottom_right_front]
        right = gp_borders[:bottom_right_back]
        if fs ≡ :box
            bottom + left + top + right
        elseif fs ≡ :semi
            bottom + left
        elseif fs ≡ :axes
            (sp[:xaxis][:mirror] ? top : bottom) + (sp[:yaxis][:mirror] ? right : left)
        else
            0
        end
    else  # 3D
        (
            gp_borders[:bottom_left_front] +
                gp_borders[:bottom_left_back] +
                gp_borders[:bottom_right_front] +
                gp_borders[:bottom_right_back] +
                gp_borders[:left_vertical]
        )
    end
    push!(settings, border > 0 ? "set border $border back$(gaston_lw(sp))" : "unset border")

    # the range and scale of the palette, also without a colorbar
    lo, hi = get_clims(sp)
    if lo ≤ hi  # false without colored series
        lo == hi && ((lo, hi) = lo == 0 ? (0.0, 1.0) : minmax(0.0, lo))  # gnuplot rejects an empty range, so as on GR
        push!(settings, "set cbrange [$lo:$hi]")
        scale = gaston_cb_scale(sp, (lo, hi))
        scale ≡ :identity || push!(settings, "set logscale cb $(float(_log_scale_bases[scale]))")
    end

    if hascolorbar(sp)
        push!(
            settings,
            "set colorbox",
            "set cbtics border offset 0 $(gaston_font(font(colorbartitlefont(sp); weight = sp[:colorbar_tick_font_weight]); align = false, scale = PlotsBase.get_category_scaling(sp, :fonts)))",  # centered labels cover the bar
        )
        cticks = sp[:colorbar_ticks]
        # gnuplot places them itself on a log scale it has to draw linear, and on a range which `get_clims` leaves empty
        native = cticks ≡ :native || cticks ≡ :auto && (
            (sp[:colorbar_scale] ∈ _log_scales && !(first(get_clims(sp)) > 0)) ||
                (sp[:colorbar_formatter] ≡ :auto && !(<(get_clims(sp)...)))
        )
        if !native
            ticks = cticks ∈ (:none, nothing, false) ? cticks : get_colorbar_ticks(sp)
            gaston_set_ticks!(settings, ticks, :cb, "", "", "")
            # gnuplot leaves room for its own labels only, about 6 characters, not for longer ones it is given
            width = ticks isa Tuple ? maximum(l -> textwidth(replace(l, r"[\^{}]" => "")), last(ticks); init = 0) : 0
            # without a colorbar drawn the margin would stay empty
            boxed = any(s -> s[:seriestype] ∈ (:surface, :heatmap) || isfilledcontour(s), series_list(sp))
            boxed && width > 6 && push!(settings, "set rmargin $(4 + 3width ÷ 5)")
        end
    else
        push!(settings, "unset colorbox")
    end

    if sp[:title] |> !isempty
        # NOTE: `set title` is hard centered, cannot use `sp[:titlelocation]`
        # on `set label` takes `right`, `center` or `left` justification
        push!(settings, "set title $(gaston_string(sp[:title])) $(gaston_font(titlefont(sp); scale = PlotsBase.get_category_scaling(sp, :fonts)))")
    end

    if polar
        push!(settings, "set polar")
        tmin, tmax = axis_limits(sp, :x, false, false)
        rmin, rmax = axis_limits(sp, :y, false, false)
        rticks = get_ticks(sp, :y)
        gaston_ticks = ["$(gaston_string(l)) $t" for (t, l) in zip(rticks...)]
        push!(
            settings,
            "set rtics ( $(join(gaston_ticks, ", ")) ) $(gaston_font(tickfont(sp[:yaxis]); scale = PlotsBase.get_category_scaling(sp, :fonts)))",
            "set trange [$(min(0, tmin)):$(max(2π, tmax))]",
            "set rrange [$rmin:$rmax]",
            "set ttics 0,30 format \"%g\".GPVAL_DEGREE_SIGN $(gaston_font(tickfont(sp[:xaxis]); scale = PlotsBase.get_category_scaling(sp, :fonts)))",
            "set mttics 3",
        )
    end

    return join(settings, "; ")
end

function gaston_fix_ticks_overflow(ticks::AbstractVector)
    if eltype(ticks) <: Integer
        of = if isdefined(Gaston, :GNUPLOT_VERSION)
            # toggle Int32 - Int64 for older gnuplot version
            Gaston.GNUPLOT_VERSION[] ≥ v"5.4.0" ? Int64 : Int32
        else
            Int32
        end |> typemax
        any(t -> abs(t) > of, ticks) && return float.(ticks)
    end
    return ticks
end

function gaston_set_ticks!(settings, ticks, letter, I, maj_min, add)
    ticks ≡ :auto && return
    if ticks ∈ (:none, nothing, false)
        push!(settings, "unset $(maj_min)$(letter)tics")
        return
    end
    gaston_ticks = if (ttype = PlotsBase.ticks_type(ticks)) ≡ :ticks
        tics = gaston_fix_ticks_overflow(ticks)
        if maj_min == "m"
            map(t -> "'' $t 1", tics)  # see gnuplot manual 'Mxtics'
        else
            map(string, tics)
        end
    elseif ttype ≡ :ticks_and_labels
        tics = gaston_fix_ticks_overflow(first(ticks))
        labs = last(ticks)
        map(i -> "$(gaston_string(gaston_enclose_tick_string(get(labs, i, "")))) $(tics[i])", eachindex(tics))
    else
        @error "Gaston: invalid input for $(maj_min)$(letter)ticks: $ticks ($ttype)"
        nothing
    end
    if gaston_ticks ≢ nothing
        push!(settings, "set $(letter)$(I)tics $add (" * join(gaston_ticks, ", ") * ")")
    end
    return nothing
end

function gaston_set_legend!(settings, sp, any_label)
    if (lp = sp[:legend_position]) ∉ (:none, :inline) && any_label
        if lp isa Tuple
            pos = gaston_legend_at(lp)
        else
            leg_str = string(PlotsBase._guess_best_legend_position(lp, sp))

            pos = occursin("outer", leg_str) ? "outside " : "inside "
            pos *= if occursin("top", leg_str)
                "top "
            elseif occursin("bottom", leg_str)
                "bottom "
            else
                "center "
            end
            pos *= if occursin("left", leg_str)
                "left "
            elseif occursin("right", leg_str)
                "right "
            else
                "center "
            end
        end
        pos *= sp[:legend_column] == 1 ? "vertical" : "horizontal"
        push!(settings, "set key $pos box lw $(PlotsBase.get_category_scaling(sp, :lines)) opaque noautotitle")
        push!(settings, "set key $(gaston_font(legendfont(sp), rot = false, align = false, scale = PlotsBase.get_category_scaling(sp, :fonts)))")
        if sp[:legend_title] ≢ nothing
            # the title takes the font of the terminal, which is set again only for a weight of its own
            terminal = plottitlefont(sp.plt)
            weight = legendtitlefont(sp).weight
            own = weight ≡ terminal.weight ? "" :
                gaston_font(font(terminal; weight); rot = false, align = false, color = false)
            push!(settings, "set key title $(gaston_string(sp[:legend_title])) $own")
        end
    else
        push!(settings, "set key off")
    end
    return nothing
end

# the bottom left corner of the legend at `(x, y)` of the axes, or the legend at an angle
gaston_legend_at((x, y)::Tuple{<:Real, <:Real}) = "at graph $x, $y left bottom "
function gaston_legend_at((θ, inout)::Tuple{<:Real, Symbol})
    s, c = sincosd(θ)
    v = ("bottom", "center", "top")[PlotsBase.legend_anchor_index(s)]
    h = ("left", "center", "right")[PlotsBase.legend_anchor_index(c)]
    inout ≡ :inner || return "outside $v $h "  # gnuplot makes room for it
    x, y = PlotsBase.legend_pos_from_angle(θ, 0.03, 0.5, 0.97, 0.03, 0.5, 0.97)
    return "at graph $x, $y $h $v "
end

# --------------------------------------------
# Helpers
# --------------------------------------------

# the scale of the palette, linear unless the whole range has a log
gaston_cb_scale(sp, (lo, hi)) = sp[:colorbar_scale] ∈ _log_scales && 0 < lo < hi ? sp[:colorbar_scale] : :identity

# only single quotes take a string literally, and they cannot hold a newline
gaston_string(s) = join(("'$(replace(l, "'" => "''"))'" for l in split(string(s), '\n')), " . \"\\n\" . ")

gaston_halign(k) = (left = :left, hcenter = :center, right = :right)[k]

gaston_lc_ls_lw(series::Series, clims, i::Int) = (
    gaston_color(get_linecolor(series, clims, i, gaston_cb_scale(series[:subplot], clims)), get_linealpha(series, i)),
    gaston_linestyle(get_linestyle(series, i)),
    PlotsBase.get_category_scaling(series, :lines) * get_linewidth(series, i),
)

function gaston_mk_ms_mc(series::Series, clims, i::Int)
    ma = get_markeralpha(series, i)
    # gnuplot draws a marker in one color, so one without fill is drawn open in its stroke color
    mc = if ma == 0
        gaston_color(get_markerstrokecolor(series, i), get_markerstrokealpha(series, i))
    else
        gaston_color(get_markercolor(series, clims, i, gaston_cb_scale(series[:subplot], clims)), ma)
    end
    return gaston_marker(_cycle(series[:markershape], i), ma), 0.2PlotsBase.get_category_scaling(series, :markers) * _cycle(series[:markersize], i), mc
end

# the lines of the frame have gnuplot's own width, which is only spelled out to scale it
gaston_lw(sp) = (w = PlotsBase.get_category_scaling(sp, :lines)) == 1 ? "" : " lw $w"

function gaston_font(f; rot = true, align = true, color = true, scale = 1)
    family = f.weight ≡ :bold ? "$(f.family):Bold" : f.family
    font = "font '$family,$(round(Int, scale * f.pointsize))'"
    align && (font *= " $(gaston_halign(f.halign))")
    rot && (font *= " rotate by $(f.rotation)")
    color && (font *= " textcolor $(gaston_color(f.color))")
    return font
end

gaston_palette(gradient) = let palette = ["$(n - 1) $(c.r) $(c.g) $(c.b)" for (n, c) in enumerate(gradient)]
    '(' * join(palette, ", ") * ')'
end

gaston_palette_conf(series) = "; set palette model RGB defined $(gaston_palette(series[:seriescolor]))"

function gaston_marker(marker, alpha)
    # NOTE: :rtriangle, :ltriangle, :hexagon, :heptagon, :octagon seems unsupported by gnuplot
    filled = alpha != 0
    marker ≡ :none && return -1
    marker ≡ :pixel && return 0
    marker ∈ (:+, :cross) && return 1
    marker ∈ (:x, :xcross) && return 2
    marker ≡ :star5 && return 3
    marker ≡ :rect && return filled ? 5 : 4
    marker ≡ :circle && return filled ? 7 : 6
    marker ≡ :utriangle && return filled ? 9 : 8
    marker ≡ :dtriangle && return filled ? 11 : 10
    marker ≡ :diamond && return filled ? 13 : 12
    marker ≡ :pentagon && return filled ? 15 : 14
    # @debug "PlotsBase(Gaston): unsupported marker $marker"
    return 1
end

# gnuplot takes the transparency, where 0 is opaque and 255 (FF) transparent
function gaston_color(col, a = nothing)
    col = single_color(col)  # in case of gradients
    col = PlotUtils.alphacolor(col, 1 - something(a, alpha(col)))
    return "rgbcolor '#$(PlotUtils.hex(col, :aarrggbb))'"
end

function gaston_linestyle(style)
    style ≡ :solid && return 1
    style ≡ :dash && return 2
    style ≡ :dot && return 3
    style ≡ :dashdot && return 4
    style ≡ :dashdotdot && return 5
    return 1
end

function gaston_enclose_tick_string(tick_string)
    findfirst('^', tick_string) ≡ nothing && return tick_string
    base, power = split(tick_string, '^')
    return "$base^{$power}"
end

PlotsBase.closeall(::GastonBackend) = Gaston.closeall()

PlotsBase.@precompile_backend Gaston

end
