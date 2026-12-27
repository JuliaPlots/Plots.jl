module PlotlyJSExt

import PlotsBase: PlotsBase, PrecompileTools, Plot
using PlotsBase.Commons
using PlotsBase.Plotly
using PlotsBase.Plots

import PlotlyJS: PlotlyJS, WebIO

struct PlotlyJSBackend <: PlotsBase.AbstractBackend end

function PlotsBase.extension_init(::PlotlyJSBackend)
    return if Base.get_bool_env("PLOTSBASE_PLOTLYJS_UNSAFE_ELECTRON", false)
        (Sys.islinux() && isdefined(PlotlyJS, :unsafe_electron)) &&
            PlotlyJS.unsafe_electron()
    end
end

PlotsBase.@extension_static PlotlyJSBackend plotlyjs
PlotsBase.is_extra_kwarg_supported(::PlotlyJSBackend, k) = true  # COV_EXCL_LINE
PlotsBase.Colorbars.colors_surface_by_fill_z(::PlotlyJSBackend, zsize, wsize) = true  # COV_EXCL_LINE
PlotsBase.labelfunc(scale::Symbol, ::PlotlyJSBackend) = PlotsBase.labelfunc(scale, PlotsBase.PlotlyBackend())
PlotsBase._update_min_padding!(sp::PlotsBase.Subplot{PlotlyJSBackend}) = PlotsBase.Plotly.plotly_update_min_padding!(sp)

const _plotlyjs_attrs = PlotsBase.Plotly._plotly_attrs
const _plotlyjs_seriestypes = PlotsBase.Plotly._plotly_seriestypes
const _plotlyjs_styles = PlotsBase.Plotly._plotly_styles
const _plotlyjs_markers = PlotsBase.Plotly._plotly_markers
const _plotlyjs_scales = PlotsBase.Plotly._plotly_scales

function plotlyjs_syncplot(plt::Plot{PlotlyJSBackend}; responsive = false)
    plt[:overwrite_figure] && PlotsBase.closeall()
    plt.o = PlotlyJS.plot()
    traces = PlotlyJS.GenericTrace[]
    for series_dict in plotly_series(plt)
        plotly_type = pop!(series_dict, :type)
        series_dict[:transpose] = false
        push!(traces, PlotlyJS.GenericTrace(plotly_type; series_dict...))
    end
    PlotlyJS.addtraces!(plt.o, traces...)
    layout = plotly_layout(plt)
    w, h = plt[:size]
    size = (width = w, height = h)
    if responsive
        # plotly only follows the window when the layout has no size
        delete!(layout, :width)
        delete!(layout, :height)
        size = (;)
    end
    PlotlyJS.relayout!(plt.o, layout; size...)
    return plt.o
end

# `PlotlyJS` opens a Blink window only if no display above its own takes the plot, as VS Code does
function shows_in_window()
    displays = Base.Multimedia.displays
    i = findlast(d -> hasmethod(display, Tuple{typeof(d), PlotlyJS.SyncPlot}), displays)
    return i ≢ nothing && displays[i] isa PlotlyJS.PlotlyJSDisplay
end

function open_window(plt::Plot{PlotlyJSBackend})
    o = plotlyjs_syncplot(plt; responsive = true)
    # Electron ignores a size which is not an integer
    w, h = round.(Int, plt[:size])
    # `display` would open the window larger than the plot, which now fills it
    o.window = PlotlyJS.Blink.Window(Dict("width" => w, "height" => h, "useContentSize" => true))
    PlotlyJS.Blink.body!(o.window, o.scope)
    return
end

# ------------------------------------------------------------------------------

for (mime, fmt) in (
        "application/pdf" => "pdf",
        "image/png" => "png",
        "image/svg+xml" => "svg",
        "image/eps" => "eps",
    )
    @eval PlotsBase._show(io::IO, ::MIME{Symbol($mime)}, plt::Plot{PlotlyJSBackend}) =
        PlotlyJS.savefig(
        io, plotlyjs_syncplot(plt);
        format = $fmt, width = plt[:size][1], height = plt[:size][2],
        scale = $fmt == "png" ? plt[:dpi] / PlotsBase.DPI : 1,
    )
end

# Use the Plotly implementation for json and html:
PlotsBase._show(
    io::IO,
    mime::MIME"application/vnd.plotly.v1+json",
    plt::Plot{PlotlyJSBackend},
) = plotly_show_js(io, plt)

PlotsBase.html_head(plt::Plot{PlotlyJSBackend}) = PlotsBase.Plotly.plotly_html_head(plt)
PlotsBase.html_body(plt::Plot{PlotlyJSBackend}) = PlotsBase.Plotly.plotly_html_body(plt)

PlotsBase._show(io::IO, ::MIME"text/html", plt::Plot{PlotlyJSBackend}) =
    write(io, PlotsBase.embeddable_html(plt))

PlotsBase._display(plt::Plot{PlotlyJSBackend}) =
    shows_in_window() ? open_window(plt) : display(plotlyjs_syncplot(plt))

function PlotsBase._wait_window(plt::Plot{PlotlyJSBackend})
    window = plt.o.window
    # another display took the plot, as in VS Code
    window ≡ nothing && return invoke(PlotsBase._wait_window, Tuple{Plot}, plt)
    # the socket of the page closes with its window, polling `Blink.active(window)` can hang
    while PlotlyJS.Blink.active(window.content)
        sleep(0.1)
    end
    return nothing
end

WebIO.render(plt::Plot{PlotlyJSBackend}) = WebIO.render(plotlyjs_syncplot(plt))

PlotsBase.closeall(::PlotlyJSBackend) =
if !PlotsBase.isplotnull() && isa(PlotsBase.current().o, PlotlyJS.SyncPlot)
    close(PlotsBase.current().o)
end

Base.showable(::MIME"application/prs.juno.plotpane+html", plt::Plot{PlotlyJSBackend}) = true  # COV_EXCL_LINE

PlotsBase.@precompile_backend PlotlyJS

end
