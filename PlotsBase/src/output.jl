struct PlotsDisplay <: AbstractDisplay end

default_output_format(plt::Plot) = "png"  # COV_EXCL_LINE

# drawn in memory first, so that a plot which cannot be drawn leaves an existing file as it was
function _write_file(draw, fn)
    io = IOBuffer()
    draw(io)
    write(fn, take!(io))
    return fn
end

function png(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("image/png"), plt), addExtension(fn, "png"))
end
png(fn) = png(current(), fn)

png(plt::Plot, io::IO) = show(io, MIME("image/png"), plt)
png(io::IO) = png(current(), io)

function svg(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("image/svg+xml"), plt), addExtension(fn, "svg"))
end

svg(fn) = svg(current(), fn)

svg(plt::Plot, io::IO) = show(io, MIME("image/svg+xml"), plt)
svg(io::IO) = svg(current(), io)

function pdf(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("application/pdf"), plt), addExtension(fn, "pdf"))
end
pdf(fn) = pdf(current(), fn)

pdf(plt::Plot, io::IO) = show(io, MIME("application/pdf"), plt)
pdf(io::IO) = pdf(current(), io)

function pdf(plts::AbstractVector{<:Plot}, fn)
    isempty(plts) && throw(ArgumentError("no plots to save"))
    allequal(backend_name(plt.backend) for plt in plts) ||
        throw(ArgumentError("the plots of one pdf must share their backend"))
    io = IOBuffer()
    with_output_cache() do
        foreach(prepare_output, plts)
        Base.invokelatest(_show_pages, io, first(plts).backend, plts)
    end
    fn = addExtension(fn, "pdf")
    write(fn, take!(io))
    return fn
end

_show_pages(io::IO, backend::AbstractBackend, plts) =
    throw(ArgumentError("the $(backend_name(backend)) backend cannot save several plots in one pdf, use `gr()`"))

function ps(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("application/postscript"), plt), addExtension(fn, "ps"))
end
ps(fn) = ps(current(), fn)

ps(plt::Plot, io::IO) = show(io, MIME("application/postscript"), plt)
ps(io::IO) = ps(current(), io)

function eps(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("image/eps"), plt), addExtension(fn, "eps"))
end
eps(fn) = eps(current(), fn)

eps(plt::Plot, io::IO) = show(io, MIME("image/eps"), plt)
eps(io::IO) = eps(current(), io)

function tex(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("application/x-tex"), plt), addExtension(fn, "tex"))
end
tex(fn) = tex(current(), fn)

tex(plt::Plot, io::IO) = show(io, MIME("application/x-tex"), plt)
tex(io::IO) = tex(current(), io)

function typ(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("text/vnd.typst"), plt), addExtension(fn, "typ"))
end
typ(fn) = typ(current(), fn)

typ(plt::Plot, io::IO) = show(io, MIME("text/vnd.typst"), plt)
typ(io::IO) = typ(current(), io)

function json(plt::Plot, fn)
    return _write_file(io -> show(io, MIME("application/vnd.plotly.v1+json"), plt), addExtension(fn, "json"))
end
json(fn) = json(current(), fn)

json(plt::Plot, io::IO) = show(io, MIME("application/vnd.plotly.v1+json"), plt)
json(io::IO) = json(current(), io)

function html(plt::Plot, fn)
    return _write_file(addExtension(fn, "html")) do io
        # without it a browser guesses the encoding of the file, and can get unicode wrong
        println(io, "<meta charset=\"utf-8\">")
        show(io, MIME("text/html"), plt)
    end
end
html(fn) = html(current(), fn)

html(plt::Plot, io::IO) = show(io, MIME("text/html"), plt)
html(io::IO) = html(current(), io)

function txt(plt::Plot, fn; color::Bool = true)
    return _write_file(io -> show(IOContext(io, :color => color), MIME("text/plain"), plt), addExtension(fn, "txt"))
end
function svgz(plt::Plot, fn)
    fn = addExtension(fn, "svgz")
    svg = codeunits(sprint(show, MIME("image/svg+xml"), plt))
    gz = ccall((:gzopen, Zlib_jll.libz), Ptr{Cvoid}, (Cstring, Cstring), fn, "wb")
    gz == C_NULL && error("cannot write '$fn'")
    n = GC.@preserve svg ccall((:gzwrite, Zlib_jll.libz), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cuint), gz, svg, length(svg))
    ccall((:gzclose, Zlib_jll.libz), Cint, (Ptr{Cvoid},), gz) == 0 && n == length(svg) || error("cannot write '$fn'")
    return fn
end

svgz(fn) = svgz(current(), fn)

txt(fn) = txt(current(), fn)

txt(plt::Plot, io::IO) = show(io, MIME("text/plain"), plt)
txt(io::IO) = txt(current(), io)

# ----------------------------------------------------------------

const _savemap = Dict(
    "png" => png,
    "svg" => svg,
    "svgz" => svgz,
    "pdf" => pdf,
    "ps" => ps,
    "eps" => eps,
    "tex" => tex,
    "typ" => typ,
    "json" => json,
    "html" => html,
    "tikz" => tex,
    "txt" => txt,
)

for out in Symbol.(unique(values(_savemap)))
    @eval @doc """
        $($out)([plot,], filename)
    Save plot as $($out)-file.
    """ $out
end

const _extension_map = Dict("tikz" => "tex")

"""
    addExtension(filepath, extension)

Change filepath extension according to the extension map
"""
function addExtension(fp, ext::AbstractString)
    dn, fn = splitdir(fp)
    _, oldext = splitext(fn)
    oldext = chop(oldext, head = 1, tail = 0)
    return get(_extension_map, oldext, oldext) == ext ? fp : joinpath(dn, string(fn, ".", ext))
end

# read during precompilation, so that a change of the preference recompiles, as for `DEFAULT_BACKEND`
const SAVEFIG_OVERWRITE = ScopedValue(Preferences.load_preference(PlotsBase, "savefig_overwrite", true))

"""
    savefig([plot,] filename; overwrite = PlotsBase.SAVEFIG_OVERWRITE[])

Save a Plot (the current plot if `plot` is not passed) to file. The file
type is inferred from the file extension, `png` without one. Which of png, pdf, svg,
svgz (gzipped svg), ps, eps, tex, json, txt and typ can be written depends on the backend,
and `html` works with all of them but HDF5.

A vector of plots, as `savefig([p1, p2], "plots.pdf")`, is saved as one pdf with a page for each, for the GR backend.

With `overwrite = false` a file that exists is left alone and an error is thrown.
`SAVEFIG_OVERWRITE` is a scoped value, so `with(PlotsBase.SAVEFIG_OVERWRITE => false) do ... end`
makes that the default within the block. Its own default is the `savefig_overwrite` preference,
so `Preferences.set_preferences!(PlotsBase, "savefig_overwrite" => false)` makes it `false` after a restart.
"""
function savefig(plt::Plot, fn; overwrite = SAVEFIG_OVERWRITE[]) # fn might be an `AbstractString` or an `AbstractPath` from `FilePaths.jl`
    fn = abspath(expanduser(fn))

    # get the extension
    _, ext = splitext(fn)
    ext = chop(ext, head = 1, tail = 0)
    isempty(ext) && (ext = default_output_format(plt))

    # save it
    if haskey(_savemap, ext)
        func = _savemap[ext]
        # the file the save function writes, with the extension it adds
        path = addExtension(fn, get(_extension_map, ext, ext))
        overwrite || !isfile(path) || throw(ArgumentError("'$path' exists, pass `overwrite = true` to replace it"))
        return func(plt, fn)
    else
        error("Invalid file extension: ", fn)
    end
end
savefig(fn; kw...) = savefig(current(), fn; kw...)

function savefig(plts::AbstractVector{<:Plot}, fn; overwrite = SAVEFIG_OVERWRITE[])
    fn = abspath(expanduser(fn))
    ext = splitext(fn)[2]
    ext in ("", ".pdf") || throw(ArgumentError("several plots can only be saved as pages of a pdf, not as $ext"))
    path = addExtension(fn, "pdf")
    overwrite || !isfile(path) || throw(ArgumentError("'$path' exists, pass `overwrite = true` to replace it"))
    return pdf(plts, fn)
end

# ---------------------------------------------------------

"""
    gui([plot]; wait = false)

Display a plot using the backends' gui window.

With `wait = true` it only returns once the window is closed, which keeps the window of a script open. `pythonplot()`
waits for all of its figures to be closed and `plotlyjs()` for the window of the plot. The other backends warn.
"""
function gui(plt::Plot = current(); wait::Bool = false)
    shown = display(PlotsDisplay(), plt)
    wait && _wait_window(plt)
    return shown
end

_wait_window(plt::Plot) =
    @warn "`gui(; wait = true)` cannot wait for the window of the $(backend_name(plt.backend)) backend to close"

function Base.display(::PlotsDisplay, plt::Plot)
    return with_output_cache() do
        prepare_output(plt)
        _display(plt)
    end
end

_do_plot_show(plt, showval::Bool) = showval && gui(plt)
function _do_plot_show(plt, showval::Symbol)
    showval ≡ :gui && gui(plt)
    # `inline` only has a method with IJulia loaded, as not in the notebooks of VS Code
    return showval in (:inline, :ijulia) && (applicable(inline, plt) ? inline(plt) : display(plt))
end

# ---------------------------------------------------------

const _best_html_output_type = KW(
    :unicodeplots => :png,  # FIXME: https://github.com/fredrikekre/Literate.jl/issues/276
    :pythonplot => :png,
    :pgfplotsx => :png,
    :plotlyjs => :html,
    :plotly => :html,
    :gaston => :png,
    :gr => :png,
)

# `html_output_format` takes one format or several, of which an html page shows the first
function html_output_types(plt::Plot)
    formats = plt.attr[:html_output_format]
    formats isa Union{Tuple, AbstractVector} || (formats = (formats,))
    return map(f -> _html_output_type(plt, Symbol(f)), formats)
end
html_output_type(plt::Plot) = first(html_output_types(plt))

function _html_output_type(plt::Plot, output_type::Symbol)
    output_type ≡ :auto || return output_type
    output_type = get(_best_html_output_type, backend_name(plt.backend), :svg)
    # unicodeplots needs FreeType and FileIO for png
    return output_type ≡ :png && !showable(MIME("image/png"), plt) ? :txt : output_type
end

# a backup for html... passes to svg or png depending on the html_output_format arg
function _show(io::IO, ::MIME"text/html", plt::Plot)
    output_type = html_output_type(plt)
    return if output_type ≡ :png
        # @info "writing png to html output"
        print(
            io,
            "<img src=\"data:image/png;base64,",
            Base64.base64encode(show, MIME("image/png"), plt),
            "\" />",
        )
    elseif output_type ≡ :svg
        # @info "writing svg to html output"
        show(io, MIME("image/svg+xml"), plt)
    elseif output_type ≡ :txt
        txt = sprint(show, MIME("text/plain"), plt)
        print(io, "<pre>", replace(txt, '&' => "&amp;", '<' => "&lt;", '>' => "&gt;"), "</pre>")
    else
        error("only png or svg allowed. got: $(repr(output_type))")
    end
end

# delegate showable to _show instead
Base.showable(m::M, ::P) where {M <: MIME, P <: Plot} = showable(m, P)
Base.showable(::M, ::Type{P}) where {M <: MIME, P <: Plot} = hasmethod(_show, Tuple{IO, M, P})

_display(plt::Plot) = @maxlog_warn "_display is not defined for this backend."

Base.show(io::IO, ::MIME"text/plain", plt::Plot) = show(io, plt)

# for writing to io streams... first prepare, then callback
for mime in (
        "application/vnd.plotly.v1+json",
        "application/postscript",
        "application/x-tex",
        "application/pdf",
        "application/eps",
        "image/svg+xml",
        "text/latex",
        "text/vnd.typst",
        "image/png",
        "image/eps",
        "text/html",
    )
    @eval function Base.show(io::IO, m::MIME{Symbol($mime)}, plt::Plot)
        with_output_cache() do
            if haskey(io, :juno_plotsize)
                showjuno(io, m, plt)
            else
                if !hasmethod(_show, Tuple{typeof(io), typeof(m), typeof(plt)})
                    hint = ""
                    if plt.backend isa NoneBackend
                        hint = ", activate one first, e.g. `import GR; gr()`"
                    elseif plt.backend isa PlotlyBackend &&
                            $mime in ("application/pdf", "image/eps", "image/png", "image/svg+xml")
                        hint = ", `import PlotlyKaleido` to save images"
                    end
                    throw(ArgumentError("the $(backend_name(plt.backend)) backend cannot write `$m`$hint"))
                end
                prepare_output(plt)
                Base.invokelatest(_show, io, m, plt)
            end
        end
        return nothing
    end
end

"Close all open gui windows of the current backend"
closeall() = closeall(backend())

# COV_EXCL_START

# Base.showable(::MIME"text/html", ::Plot{UnicodePlotsBackend}) = false  # Pluto

Base.show(io::IO, m::MIME"application/prs.juno.plotpane+html", plt::Plot) =
    showjuno(io, MIME("text/html"), plt)

"""
    inline([plot])

Show a plot in the notebook. It only has a method with IJulia loaded.
"""
function inline end  # for IJulia

function hdf5plot_write end
function hdf5plot_read end

# Atom PlotPane
function showjuno(io::IO, m, plt)
    dpi = plt[:dpi]

    plt[:dpi] = get(io, :juno_dpi_ratio, 1) * PlotsBase.DPI

    prepare_output(plt)
    return try
        _showjuno(io, m, plt)
    finally
        plt[:dpi] = dpi
    end
end

_showjuno(io::IO, m::MIME"image/svg+xml", plt) =
if Symbol(plt.attr[:html_output_format]) ≠ :svg
    throw(MethodError(show, (typeof(m), typeof(plt))))
else
    _show(io, m, plt)
end

Base.showable(::MIME"application/prs.juno.plotpane+html", ::Plot) = false

_showjuno(io::IO, m, plt) = _show(io, m, plt)

# COV_EXCL_STOP
