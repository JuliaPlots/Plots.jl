macro test_save(fmt)
    quote
        let pl = plot(1:2), fn = tempname(), fp = tmpname()  # fp is an AbstractPath from FilePathsBase.jl
            getfield(PlotsBase, $fmt)(pl, fn)
            getfield(PlotsBase, $fmt)(fn)
            getfield(PlotsBase, $fmt)(fp)

            fn_ext = string(fn, '.', $fmt)
            fp_ext = string(fp, '.', $fmt)

            savefig(fn_ext)
            savefig(fp_ext)

            savefig(pl, fn_ext)
            savefig(pl, fp_ext)

            @test isfile(fn_ext)
            @test isfile(fp_ext)

            @test_throws ErrorException savefig(string(fn, ".foo"))
            @test_throws ErrorException savefig(string(fp, ".foo"))
        end

        let pl = plot(1:2), io = PipeBuffer()
            getfield(PlotsBase, $fmt)(pl, io)
            getfield(PlotsBase, $fmt)(io)
            @test length(io.data) > 10
        end
    end |> esc
end

with(:gr) do
    @test PlotsBase.default_output_format(plot()) == "png"
    @test PlotsBase.addExtension("foo", "bar") == "foo.bar"

    @test_save :png
    @test_save :pdf
    @test_save :svg
    @test_save :ps

    let fn = string(tempname(), ".svgz")
        @test savefig(plot(1:2), fn) == fn
        bytes = read(fn)
        @test bytes[1:2] == [0x1f, 0x8b]
        buf = Vector{UInt8}(undef, 100_000)
        gz = ccall((:gzopen, Zlib_jll.libz), Ptr{Cvoid}, (Cstring, Cstring), fn, "rb")
        len = ccall((:gzread, Zlib_jll.libz), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cuint), gz, buf, length(buf))
        ccall((:gzclose, Zlib_jll.libz), Cint, (Ptr{Cvoid},), gz)
        @test contains(String(buf[1:len]), "<svg")
        @test PlotsBase.svgz(plot(1:2), string(tempname(), ".foo")) |> endswith(".foo.svgz")
        @test PlotsBase.svgz(tempname()) |> isfile  # the current plot
    end
end

@testset "GR writes pdf, eps and ps at the true size (#3788)" begin
    with(:gr) do
        # 100 pixels, 72 points per inch
        pl = plot(1:3; size = (600, 400))
        for save in (PlotsBase.eps, PlotsBase.ps)
            io = IOBuffer()
            save(pl, io)
            s = String(take!(io))
            @test startswith(s, "%!PS")
            box = parse.(Int, split(match(r"%%BoundingBox: (.*)", s)[1]))
            @test box[3:4] - box[1:2] == [432, 288]
        end
        page(s) = match(r"/MediaBox \[ *0 +0 +(\d+) +(\d+)", s).captures
        fn = tempname() * ".pdf"
        savefig(pl, fn)
        @test page(read(fn, String)) == ["432", "288"]
        savefig([pl, pl], fn)
        @test page(read(fn, String)) == ["432", "288"]
    end
end

with(:unicodeplots) do
    @test_save :txt
    UnicodePlots = PlotsBase.get_backend_module(:UnicodePlots)[1].UnicodePlots
    if UnicodePlots.get_font_face() ≢ nothing
        @test_save :png
    end
    @test_throws "cannot write `application/pdf`" PlotsBase.pdf(plot(1:3), IOBuffer())
end

if Sys.isunix()
    with(:plotlyjs) do
        @test_save :html
        @test_save :json
        @test_save :pdf
        @test_save :png
        @test_save :svg
        # @test_save :eps
    end

    with(:plotly) do
        @test_save :pdf
        @test_save :png
        @test_save :svg
        @test_save :html

        pl = plot(1:2)
        @test startswith(sprint(io -> PlotsBase.pdf(pl, io)), "%PDF")
        @test startswith(sprint(io -> PlotsBase.svg(pl, io)), "<svg")
        # the dpi scales a png, github.com/JuliaPlots/Plots.jl/issues/3199
        png_width(pl) = ntoh(only(reinterpret(UInt32, codeunits(sprint(io -> PlotsBase.png(pl, io)))[17:20])))
        @test png_width(plot(1:2; size = (300, 200), dpi = 200)) == 600
    end
end

if Sys.islinux() && Sys.which("pdflatex") ≢ nothing
    with(:pgfplotsx) do
        @test_save :tex
        @test_save :png
        @test_save :pdf
    end

    with(:pythonplot) do
        @test_save :pdf
        @test_save :png
        @test_save :svg
        @test_save :eps
        @test_save :ps
    end
end

Sys.islinux() && with(:gaston) do
    @test_save :png
    @test_save :pdf
    @test_save :eps
    @test_save :svg
end

@testset "html" begin
    with(:gr) do
        io = PipeBuffer()
        pl = plot(1:2)
        pl.attr[:html_output_format] = :auto
        PlotsBase._show(io, MIME("text/html"), pl)
        pl.attr[:html_output_format] = :png
        PlotsBase._show(io, MIME("text/html"), pl)
        pl.attr[:html_output_format] = :svg
        PlotsBase._show(io, MIME("text/html"), pl)
        pl.attr[:html_output_format] = :txt
        PlotsBase._show(io, MIME("text/html"), pl)
        # several formats, of which html shows the first
        pl.attr[:html_output_format] = (:auto, "pdf")
        @test PlotsBase.html_output_types(pl) == (:png, :pdf)
        @test startswith(sprint(show, MIME("text/html"), pl), "<img src=\"data:image/png")
        pl.attr[:html_output_format] = :foo
        @test_throws ErrorException("only png or svg allowed. got: :foo") PlotsBase._show(io, MIME("text/html"), pl)
    end
    # a saved file states its encoding, github.com/JuliaPlots/Plots.jl/issues/4776
    with(:plotly) do
        fn = PlotsBase.html(plot(1:2; ylabel = "mean ± SE"), tempname())
        @test startswith(read(fn, String), "<meta charset=\"utf-8\">")
        # the page a browser window shows
        page = read(PlotsBase.write_temp_html(plot(1:2; window_title = "wt")), String)
        @test occursin("<title>wt</title>", page) && occursin("Plotly.newPlot(", page)
    end
end

@testset "responsive plotly html" begin
    with(:plotly) do
        html(pl) = sprint(show, MIME("text/html"), pl)
        s = html(plot(1:2; size = (300, 200), extra_plot_kwargs = KW(:responsive => true)))
        @test occursin("width:100%;height:200px;", s)
        @test occursin("{responsive: true}", s)
        @test !occursin(r"\"width\": ?300\b", s)
        s = html(plot(1:2; size = (300, 200)))
        @test occursin("width:300px;height:200px;", s)
        @test occursin(r"\"width\": ?300\b", s)
        @test !occursin("{responsive: true}", s)
    end
end

@testset "PlotlyJS plot fills its window" begin
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotlyjs) do
        ext = PlotsBase.get_backend_module(:PlotlyJS)[1]
        pl = plot(1:2; size = (300, 200))
        PlotsBase.prepare_output(pl)
        layout_size(; kw...) = get.(Ref(ext.plotlyjs_syncplot(pl; kw...).plot.layout.fields), (:width, :height), nothing)
        @test layout_size(responsive = true) == (nothing, nothing)
        @test layout_size() == (300, 200)
        @test ext.shows_in_window()
        # a display above the one of PlotlyJS takes the plot instead, as in VS Code
        pushdisplay(TextDisplay(devnull))
        @test !ext.shows_in_window()
        popdisplay()
    end
end

@testset "plotly autoscale with lines and spans" begin
    with(:plotly) do
        layout(pl) = (PlotsBase.prepare_output(pl); PlotsBase.Plotly.plotly_layout(pl))
        function clips(pl, axis)
            o = layout(pl)[axis][:autorangeoptions]
            return o[:clipmin], o[:clipmax]
        end
        # plotly's autorange stops at the limits, not at the far ends of the lines
        for f in (() -> vline!([1.5]), () -> hline!([1.5]), () -> hspan!([1.5, 2]), () -> vspan!([1.5, 2]))
            pl = plot(1:3, ticks = :native)
            f()
            @test all(clips(pl, :xaxis) .≈ xlims(pl))
            @test all(clips(pl, :yaxis) .≈ ylims(pl))
        end
        @test !haskey(layout(plot(1:3))[:xaxis], :autorangeoptions)
        # all the data with explicit limits
        pl = plot(1:10, xlims = (2, 4))
        hline!([5])
        @test clips(pl, :xaxis) == (1, 10)
    end
end

@testset "title location and gap" begin
    with(:gr) do
        for loc in (:left, :center, :right)
            io = PipeBuffer()
            pl = plot(1:2; title = "t", titlelocation = loc, title_gap = 3PlotsBase.mm)
            PlotsBase._show(io, MIME("image/png"), pl)
            @test length(io.data) > 10
        end
        # twin axes: title must anchor above the top axis (exercises the inset/twin path)
        let io = PipeBuffer()
            pl = plot(1:2; title = "t", legend = false)
            twiny(pl)
            PlotsBase._show(io, MIME("image/png"), pl)
            @test length(io.data) > 10
        end
    end
end

@testset "overwrite" begin
    pl, fn = plot(1:2), tempname() * ".png"
    @test savefig(pl, fn) == fn
    @test savefig(pl, fn) == fn
    @test_throws ArgumentError savefig(pl, fn; overwrite = false)
    @test_throws ArgumentError savefig(pl, first(splitext(fn)); overwrite = false)  # with the extension added
    @test_throws ArgumentError with(() -> savefig(pl, fn), PlotsBase.SAVEFIG_OVERWRITE => false)
    @test with(() -> savefig(pl, fn; overwrite = true), PlotsBase.SAVEFIG_OVERWRITE => false) == fn
end

@testset "a failed save leaves the file as it was" begin
    with(:gr) do
        pl = plot(1:3)
        for ext in ("svg", "html")
            fn = savefig(pl, tempname() * ".$ext")
            content = read(fn)
            bad = plot(1:3)
            bad[1][1][:y] = ["a", "b", "c"]
            @test_throws MethodError savefig(bad, fn)
            @test read(fn) == content
            new = tempname() * ".$ext"
            @test_throws MethodError savefig(bad, new)
            @test !isfile(new)
        end
    end
end

@testset "several plots as pages of one pdf (#2908)" begin
    with(:gr) do
        pls = [plot(1:2), plot(1:3, size = (300, 500))]
        fn = savefig(pls, tempname() * ".pdf")
        @test count(r"/Type\s*/Page\b", String(read(fn))) == 2
        @test endswith(savefig(pls, tempname()), ".pdf")
        @test_throws ArgumentError savefig(pls, fn; overwrite = false)
        @test_throws ArgumentError savefig(pls, tempname() * ".png")
        @test_throws ArgumentError savefig(empty(pls), fn)
    end
    with(:unicodeplots) do
        @test_throws ArgumentError savefig([plot(1:2)], tempname() * ".pdf")
    end
end

@testset "size error handling" begin
    plt = plot(size = ())
    @test_throws ArgumentError savefig(plt, tempname())
    plt = plot(size = (1))
    @test_throws ArgumentError savefig(plt, tempname())
    plt = plot(size = (1, 2, 3))
    @test_throws ArgumentError savefig(plt, tempname())
end

@testset "a plot shown with a juno plot size keeps its dpi" begin
    with(:gr) do
        pl = plot(1:3)
        dpi = pl[:dpi]
        png(ratio) = sprint(show, MIME("image/png"), pl; context = (:juno_plotsize => (400, 300), :juno_dpi_ratio => ratio))
        @test startswith(png(1), "\x89PNG") && length(png(2)) > length(png(1))
        @test pl[:dpi] == dpi
    end
end

@testset "a backend without `_display` warns" begin
    pl = with(() -> plot(1:3), :gr)
    @test_logs (:warn, r"_display is not defined") invoke(PlotsBase._display, Tuple{PlotsBase.Plot}, pl)
end

# stand in for the window of electron, which does not start on every machine
if haskey(TEST_BACKENDS, :PlotlyJS)
    let Blink = PlotsBase.get_backend_module(:PlotlyJS)[1].PlotlyJS.Blink
        @eval struct NoShell <: $(Blink.AtomShell.Shell) end
        @eval mutable struct OpenPage
            open::Bool
        end
        @eval $Blink.active(page::OpenPage) = page.open
    end
end

@testset "`gui(; wait = true)` waits for the window to close (#4920)" begin
    with(:unicodeplots) do
        redirect_stdout(devnull) do
            @test_logs (:warn, r"cannot wait") match_mode = :any gui(plot(1:3); wait = true)
        end
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pyplot = PlotsBase.get_backend_module(:PythonPlot)[1].PythonPlot.pyplot
        # the first figure loads the gui backend of matplotlib, which looks at `pyplot.show`
        gui(plot(1:3))
        show, blocked = pyplot.show, Bool[]
        pyplot.show = (; block) -> (push!(blocked, Bool(block)); nothing)
        try
            gui(plot(1:3))
            @test isempty(blocked)
            gui(plot(1:3); wait = true)
            @test blocked == [true]
        finally
            pyplot.show = show
        end
    end
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotlyjs) do
        pl = plot(1:3)
        # a display above the one of PlotlyJS takes the plot, so there is no window
        pushdisplay(TextDisplay(devnull))
        @test_logs (:warn, r"cannot wait") match_mode = :any gui(pl; wait = true)
        popdisplay()
        page = OpenPage(true)
        Blink = PlotsBase.get_backend_module(:PlotlyJS)[1].PlotlyJS.Blink
        pl.o.window = Blink.Window(1, NoShell(), page, nothing)
        waiting = @async PlotsBase._wait_window(pl)
        sleep(1)
        @test !istaskdone(waiting)
        page.open = false
        @test timedwait(() -> istaskdone(waiting), 60) ≡ :ok
        @test !istaskfailed(waiting)
        pl.o.window = nothing
    end
end

struct ShownPlots <: AbstractDisplay
    plots::Vector{Any}
end
Base.display(d::ShownPlots, plt::PlotsBase.Plot) = push!(d.plots, plt)

@testset "`show = :inline` displays the plot without IJulia (#4494)" begin
    d = ShownPlots([])
    pushdisplay(d)
    try
        for show in (:inline, :ijulia)
            pl = plot(1:3; show)
            @test pop!(d.plots) === pl
        end
    finally
        popdisplay(d)
    end
end
