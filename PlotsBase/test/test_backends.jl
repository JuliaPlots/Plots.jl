@testset "GR 3d guide rotation (#3900)" begin
    with(:gr) do
        function img(; kw...)
            fn = tempname() * ".png"
            png(surface([i * j for i in 1:3, j in 1:3]; xlabel = "x", ylabel = "y", zlabel = "z", kw...), fn)
            return load(fn)
        end
        img()  # the first render differs from the next ones
        base = img()
        @test img() == base
        for kw in (:xguidefontrotation, :yguidefontrotation, :zguidefontrotation)
            @test img(; kw => 45) != base
        end
    end
end

@testset "extension registry" begin
    # github.com/JuliaPlots/Plots.jl/issues/5191
    for pkg in TEST_PACKAGES
        ext, concrete = PlotsBase.get_backend_module(pkg)
        @test ext ≡ PlotsBase.extension(Symbol(pkg, :Ext))
        @test nameof(ext) ≡ Symbol(pkg, :Ext)
        @test concrete ≡ typeof(PlotsBase.backend_instance(TEST_BACKENDS[pkg]))
    end
    # a non backend extension registers itself the same way
    @test nameof(PlotsBase.extension(:UnitfulExt)) ≡ :UnitfulExt
    @test PlotsBase.extension(:NotAnExt) ≡ nothing
    @test (@test_logs (:error, r"is not loaded yet") PlotsBase.get_backend_module(:NotAPkg)) ≡
        (nothing, nothing)
end

@testset "UnicodePlots" begin
    with(:unicodeplots) do
        @test backend() == PlotsBase.backend_instance(:unicodeplots)

        io = IOContext(IOBuffer(), :color => true)

        # lets just make sure it runs without error
        pl = plot(rand(10))
        @test show(io, pl) isa Nothing
        @test showable(MIME("image/png"), pl)  # FreeType and FileIO are loaded
        @test !pl[:warn_on_unsupported]  # unless the plot asks for the warnings

        pl = bar(randn(10))
        @test show(io, pl) isa Nothing
        # no marker on the bars, but their annotations are written
        str = sprint(show, MIME("text/plain"), bar(1:3; series_annotations = ["one", "two", "three"]))
        @test !occursin('⚬', str)
        @test !occursin('⚬', sprint(show, MIME("text/plain"), bar(1:3)))
        @test all(a -> occursin(a, str), ("one", "two", "three"))

        # a `Shape` marker falls back to a circle
        circles = sprint(show, MIME("text/plain"), scatter(1:3; markershape = :circle))
        for m in (Shape([(0, 0), (1, 0), (0.5, 1)]), [Shape(:hexagon), :circle, :circle])
            @test sprint(show, MIME("text/plain"), scatter(1:3; markershape = m)) == circles
        end

        # a single color for the values
        for f in (contour, heatmap, wireframe)
            @test show(io, f(1:3, 1:3, [1 2 3; 4 5 6; 7 8 9]; color = :red)) isa Nothing
        end

        # a `heatmap` leaves no cell black, whatever the coordinates of the grid
        cells(args...; kw...) =
            (pl = heatmap(args...; c = :viridis, kw...); show(io, pl); pl.o[1].graphics.colors)
        z = [1 2 3; 4 5 6]
        for colors in (cells(z), cells(10:10:30, 10:10:20, z), cells(0:3, 0:2, z))
            @test size(colors) == (2, 3) && allunique(colors)
        end
        colors = cells(z; xlims = (1.5, 3.5))
        @test size(colors) == (2, 2) && allunique(colors)
        # its corners are labeled with the coordinates
        pl = heatmap(10:10:30, 0.1:0.1:0.4, reshape(1:12, 4, 3))
        show(io, pl)
        @test [pl.o[1].decorations[k] for k in (:bl, :br)] == ["10", "30"]
        @test [pl.o[1].labels_left[i] for i in 1:2] == ["0.4", "0.1"]

        pl = plot([1, 2], [3, 4])
        annotate!(pl, [(1.5, 3.2, PlotsBase.text("Test", :red, :center))])
        hline!(pl, [3.1])
        @test show(io, pl) isa Nothing

        pl = plot([Dates.Date(2019, 1, 1), Dates.Date(2019, 2, 1)], [3, 4])
        hline!(pl, [3.1])
        annotate!(
            pl,
            [(Dates.Date(2019, 1, 15), 3.2, PlotsBase.text("Test", :red, :center))],
        )
        @test show(io, pl) isa Nothing

        pl = plot([Dates.Date(2019, 1, 1), Dates.Date(2019, 2, 1)], [3, 4])
        annotate!(pl, [(Dates.Date(2019, 1, 15), 3.2, :auto)])
        hline!(pl, [3.1])
        @test show(io, pl) isa Nothing

        pl = plot(map(plot, 1:4)..., layout = (2, 2))
        @test show(io, pl) isa Nothing

        pl = contour(1:3, 1:3, [1 2 3; 4 5 6; 7 8 9]; levels = [2, 5])
        @test (@test_logs (:warn, r"spread evenly") show(io, pl)) isa Nothing

        # every series of a polar plot is drawn, with its label, in one frame
        θ = range(0, 2π, 40)
        pl = plot([θ θ], [fill(1, 40) fill(2, 40)]; proj = :polar, label = ["inner" "outer"], title = "ttl")
        str = sprint(show, MIME("text/plain"), pl)
        @test all(s -> occursin(s, str), ("inner", "outer", "ttl"))

        pl = plot(map(plot, 1:3)..., layout = (2, 2))
        @test show(io, pl) isa Nothing

        pl = plot(map(plot, 1:2)..., layout = @layout([° _; _ °]))
        @test show(io, pl) isa Nothing

        redirect_stdout(devnull) do
            show(plot(1:2))
        end

        pl = histogram(randn(100))
        @test !occursin("\e[38;5;0m", sprint(show, MIME("text/plain"), pl; context = :color => true))

        pl = surface([1 2; 1 2], [1 1; 2 2], [1 2; 3 4])
        @test show(io, pl) isa Nothing

        pl = plot(1:3; xscale = :sqrt, yscale = :asinh)
        @test show(io, pl) isa Nothing

        html = sprint(show, MIME("text/html"), plot(1:2; title = "a<b", html_output_format = :txt))
        @test startswith(html, "<pre>")
        @test occursin("a&lt;b", html)

        @test show(io, scatter3d(1:5, 1:5, 1:5)) isa Nothing

        # the canvas of a 3d plot spans the projected points, not the data
        pl = scatter3d(11:13, 11:13, 11:13; series_annotations = ["ann1", "ann2", "ann3"], annotations = (11, 13, 12, "ann4"))
        str = sprint(show, MIME("text/plain"), pl)
        @test all(i -> occursin("ann$i", str), 1:4)
    end
end

is_pkgeval() || @testset "PlotlyJS" begin
    with(:plotlyjs) do
        PlotlyJSExt = PlotsBase.get_backend_module(:PlotlyJS)[1]
        @test backend() == PlotlyJSExt.PlotlyJSBackend()
        pl = plot(rand(10))
        @test pl isa Plot
        @test PlotsBase.labelfunc(:log10, backend())(-2) == "10<sup>−2</sup>"
        # electron can take longer to start than `Blink` waits for it, the second time less
        try
            display(pl)
        catch
            sleep(10)
            display(pl)
        end
    end
end

is_pkgeval() || @testset "Backends $be" for be in TEST_BACKENDS
    callback(mod, pkgname, i) = begin
        save_func = (; pgfplotsx = mod.PlotsBase.pdf, unicodeplots = mod.PlotsBase.txt)  # fastest `savefig` for each backend
        pl = mod.PlotsBase.current()
        fn = Base.invokelatest(
            get(save_func, pkgname, mod.PlotsBase.png),
            pl,
            tempname() * PlotsBase.ref_name(i),
        )
        @test filesize(fn) > (pkgname ≡ :unicodeplots ? 500 : 1_000)  # a small heatmap is a few lines of text
    end
    !(Sys.islinux() && is_latest("release")) && continue
    skip = vcat(PlotsBase._backend_skips[be], skipped_examples, broken_examples)
    with(be) do  # later tests use the default backend
        PlotsBase.test_examples(be; skip, callback, disp = is_ci() && be ≢ :typst, strict = true)  # `ci` display for coverage, `typst` would open a browser
    end
    closeall()
end

@testset "a NamedTuple legend position is drawn at the default position" begin
    for be in (:gr, :pythonplot)
        (be ≡ :gr || haskey(TEST_BACKENDS, :PythonPlot)) && with(be) do
            @test sprint(show, MIME("image/png"), plot(1:3; legend = (at = (0.5, 0.5), anchor = "north"))) isa String
        end
    end
end

@testset "PythonPlot leaves out markers without a size" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for s in ([4.0, NaN, 8.0], [4.0, missing, 8.0], [NaN, NaN, NaN])
            @test sprint(show, MIME("image/png"), scatter(1:3; markersize = s)) isa String
        end
    end
end

@testset "PythonPlot draws no hexagons without data" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for (x, y) in (([NaN, NaN], [1.0, 2.0]), (Float64[], Float64[]))
            pl = hexbin(x, y)
            @test sprint(show, MIME("image/png"), pl) isa String
            cells = pl.o.axes[0].collections[0].get_offsets()
            @test PythonPlot.pyconvert(Int, cells.shape[0]) == 0
        end
    end
end

@testset "GR colorbar_ticks horizontal" begin
    with(:gr) do
        p = heatmap(rand(10, 10); colorbar = :top, colorbar_ticks = [0.3, 0.6, 0.9])
        io = IOContext(IOBuffer(), :color => true)
        @test show(io, p) isa Nothing
    end
end

@testset "PythonPlot takes positive color limits on a log color scale" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x, y = 1:4, 1:3
        z = [10.0i + j for j in y, i in x]
        z[1, 1], z[1, 2] = 0, -1
        function limits(f, args...; kw...)
            pl = f(args...; colorbar_scale = :log10, kw...)
            PlotsBase.prepare_output(pl)
            pl.o.canvas.draw()
            return PythonPlot.pyconvert(Tuple, pl.o.axes[-1].get_ylim())  # of the colorbar
        end
        positive = (12.0, 43.0)
        @test all(limits(heatmap, x, y, z) .≈ positive)
        @test all(limits(surface, x, y, z) .≈ positive)
        @test first(limits(contourf, x, y, z)) > 0  # spans whole decades
        @test all(limits(heatmap, x, y, z; clims = (0, 200)) .≈ (12, 200))
        @test all(limits(heatmap, x, y, z; clims = (-10, -1)) .≈ positive)
        lo, hi = limits(histogram2d, 1:9, 1:9; seriestype = :hexbin, clims = (0, 200))
        @test lo > 0 && hi ≈ 200
        @test all(limits(heatmap, x, y, fill(0.25, 3, 4)) .≈ (0.125, 0.5))
        @test_throws DomainError limits(heatmap, x, y, -abs.(z))
        @test_nowarn PlotsBase.prepare_output(plot(1:3; colorbar_scale = :log10))
    end
end

@testset "GR takes positive color limits on a log color scale" begin
    with(:gr) do
        x, y, z = 1:4, 1:3, [10.0i + j for j in 1:3, i in 1:4]
        z[1, 1], z[1, 2] = 0, -1
        ext = Base.get_extension(PlotsBase, :GRExt)
        clims(; kw...) = ext.gr_clims(heatmap(x, y, z; kw...)[1])
        @test clims(; colorbar_scale = :log10) == (12, 43)
        @test clims(; colorbar_scale = :log10, clims = (0, 200)) == (12, 200)
        @test clims(; clims = (0, 200)) == (0, 200)
        @test ext.gr_clims(heatmap(fill(5.0, 3, 4); colorbar_scale = :log10)[1]) == (2.5, 10)
        for f in (heatmap, contourf, surface)
            @test_nowarn png(f(x, y, z; colorbar_scale = :log10), tempname())
        end
        for f in (heatmap, contourf, surface)
            @test_throws DomainError png(f(x, y, -abs.(z); colorbar_scale = :log10), tempname())
        end
        pl = heatmap(x, y, z; colorbar_scale = :log10, clims = (0, 200), colorbar_ticks = 4)
        @test all(≥(12), first(ext.gr_colorbar_ticks(pl[1])))
    end
end

@testset "PythonPlot draws a rasterized series as an image in vector files (#4667)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        svg(pl) = sprint(show, MIME("image/svg+xml"), pl)
        z = [sin(i / 5) * cos(j / 5) for i in 1:50, j in 1:50]
        for f in (surface, wireframe, heatmap, contourf, contour3d, scatter, plot)
            @test !occursin("<image", svg(f(z[:, 1:3]; colorbar = false)))
            @test occursin("<image", svg(f(z[:, 1:3]; colorbar = false, rasterized = true)))
        end
        full = svg(surface(z; xlabel = "label"))
        small = svg(surface(z; xlabel = "label", extra_kwargs = :series, rasterized = true))
        @test 3length(small) < length(full)
        @test occursin("<!-- label -->", small)
    end
end

@testset "PythonPlot rasterizes contours without a warning" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        warnings = PythonPlot.pyimport("warnings")
        recorder = warnings.catch_warnings(record = true)
        caught = recorder.__enter__()
        try
            warnings.simplefilter("always")
            z = [i^2 + j^2 for i in -4:4, j in -4:4]
            svg(f; kw...) = sprint(show, MIME("image/svg+xml"), f(z; colorbar = false, kw...))
            for f in (contour, contour3d), kw in ((;), (fill = true,), (levels = [10],), (fill = true, levels = [10]))
                @test occursin("<image", svg(f; rasterized = true, kw...))
                @test !occursin("<image", svg(f; rasterized = false, kw...))
            end
            @test !any(w -> occursin("Rasterization", string(w.message)), caught)
        finally
            recorder.__exit__(nothing, nothing, nothing)
        end
    end
end

@testset "PythonPlot colorbar border takes the foreground color (#5030)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = heatmap(rand(3, 3); foreground_color = :red)
        PlotsBase.prepare_output(pl)
        outline = pl[1].attr[:cbar_handle].outline.get_edgecolor()
        @test PythonPlot.pyconvert(Vector{Float64}, outline) == [1, 0, 0, 1]
    end
end

@testset "PythonPlot points the ends of a colorbar (#2266)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        extend(pl) = (PlotsBase.prepare_output(pl); string(pl[1].attr[:cbar_handle].extend))
        z = reshape(1:25, 5, 5)
        for st in (heatmap, surface, contourf), e in (:neither, :min, :max, :both)
            @test extend(st(z; colorbar_extend = e)) == string(e)
            @test extend(st(z; colorbar_extend = e, colorbar = :top)) == string(e)
        end
        for st in (heatmap, surface, contourf),
                (clims, e) in ((1, 25) => "neither", (5, 25) => "min", (1, 20) => "max", (5, 20) => "both")
            @test extend(st(z; clims)) == e
        end
        # `contourf` keeps the ends its values go beyond
        @test extend(contourf(z; clims = (5, 20), colorbar_extend = :min)) == "both"
        @test extend(contourf(z; levels = [10], colorbar_extend = :both)) == "both"
    end
end

@testset "PythonPlot draws a colorbar of a single contour level" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x = -2:0.5:2
        # inside the data, on a log scale, and outside of the data on either side
        for (level, scale) in ((2, :identity), (2, :log10), (100, :identity), (-1, :identity))
            pl = contour(x, x, (x, y) -> x^2 + y^2 + 1; levels = [level], colorbar_scale = scale)
            sprint(show, MIME("image/png"), pl)
            cbar = pl[1].attr[:cbar_handle]
            @test PythonPlot.pyconvert(Tuple, cbar.ax.get_ylim()) == (1, 9)
            marks = [PythonPlot.pyconvert(Float64, l.get_ydata()[0]) for l in cbar.ax.lines]
            @test marks == (level == 2 ? [2] : [])
        end
    end
end

@testset "PythonPlot draws a filled or 3D contour with a single level" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x = 1:5
        render(pl) = (sprint(show, MIME("image/png"), pl); pl)
        # inside the data, and outside of it on either side
        for (level, bounds) in ((5, [2, 5, 10]), (50, [2, 10, 10]), (-1, [2, 2, 10]))
            pl = render(contourf(x, x, +; levels = [level]))
            fill = pl.series_list[1][:serieshandle][end]
            @test PythonPlot.pyconvert(Vector{Float64}, fill.levels) ≈ bounds
            colors = [PythonPlot.pyconvert(Tuple, fill.to_rgba(v)) for v in (3, 9)]
            @test (colors[1] == colors[2]) == (level != 5)
        end
        pl = render(plot(x, x, +; seriestype = :contour3d, levels = [5]))
        @test PythonPlot.pyconvert(Tuple, pl[1].attr[:cbar_handle].ax.get_ylim()) == (2, 10)
    end
end

@testset "PythonPlot draws a filled 3D contour, and one without lines to extrude" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x = 1:5
        render(f; kw...) = (pl = plot(x, x, f; seriestype = :contour3d, kw...); sprint(show, MIME("image/png"), pl); pl)
        # the lines and the bands between them
        @test length(render(+; fill = true).series_list[1][:serieshandle]) == 2
        @test length(render(+; fill = true, levels = [4, 6]).series_list[1][:serieshandle]) == 2
        for fill in (false, true)
            @test length(render((x, y) -> 1; fill).series_list[1][:serieshandle]) == 1 + fill
        end
        @test length(render(+; levels = [20, 30]).series_list[1][:serieshandle]) == 1
    end
end

@testset "PythonPlot draws the colorbar of a polar plot next to its circle" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        θ = 0:0.1:2π
        for side in (:right, :left, :top, :bottom)
            polar = scatter(θ, sin.(θ); proj = :polar, marker_z = θ, colorbar = side)
            pl = plot(polar, plot(1:3))
            sprint(show, MIME("image/png"), pl)
            box(ax) = PythonPlot.pyconvert(NTuple{4, Float64}, ax.get_position(original = false).bounds)
            x, y, w, h = box(pl[1].o)
            cx, cy, cw, ch = box(pl[1].attr[:cbar_ax])
            # the bar is as long as the circle, on its side of it
            along = side in (:top, :bottom) ? (cx, cw, x, w) : (cy, ch, y, h)
            gap = (right = cx - x - w, left = x - cx - cw, top = cy - y - h, bottom = y - cy - ch)[side]
            @test along[1] ≈ along[3] && along[2] ≈ along[4]
            @test 0 < gap < 0.15
        end
    end
end

@testset "GR fills down to zero on a log axis (#6635)" begin
    with(:gr) do
        function fill(fr)
            pl = plot(1:3, [2, 3, 4]; fillrange = fr, yscale = :log10, ylims = (0.5, 9), fillcolor = :red, legend = false)
            return match(r"<path[^>]*d=\"([^\"]*)\"[^>]*fill=\"#ff0000\"", sprint(show, MIME("image/svg+xml"), pl))[1]
        end
        @test fill(0) == fill(0.5) != fill(9)
    end
end

@testset "GR fills an infinite fillrange to the edge of the plot area (#4075)" begin
    with(:gr) do
        function fill(fr)
            pl = plot([1, 2], [1, 1]; fillrange = fr, ylims = (0, 2), fillcolor = :red, legend = false)
            return match(r"<path[^>]*d=\"([^\"]*)\"[^>]*fill=\"#ff0000\"", sprint(show, MIME("image/svg+xml"), pl))[1]
        end
        @test fill(Inf) == fill(2)
        @test fill(-Inf) == fill(0)
    end
end

@testset "series annotations in shapes take the size of their text" begin
    for be in (:gr, :pythonplot)
        (be ≡ :gr || haskey(TEST_BACKENDS, :PythonPlot)) || continue
        with(be) do
            pl = scatter(1:3; series_annotations = (["a", "bb", "cccc"], Shape(:circle)))
            @test sprint(show, MIME("image/png"), pl) isa String
            @test pl[1][1][:markershape] isa Vector{Shape}
            @test pl[1][1][:markersize][3] ≈ PlotsBase.to_pixels(first(PlotsBase.Annotations.text_size("cccc", 14)))
        end
    end
end

@testset "PythonPlot cuts the cells of a polar heatmap at its radial limits" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        θ, z = range(0, 1.75π, 8), reshape(1:32, 4, 8)
        for (r, kw, lims) in ((1:4, (ylims = (1, 3),), (1, 3)), (1:4, (ylims = (1, 3), yflip = true), (1, 3)), (0:3, (;), (0, 3.5)), (1:4, (ylims = (1.2, 3), interpolate = true), (1.2, 3)))
            pl = heatmap(θ, r, z; proj = :polar, kw...)
            PlotsBase.prepare_output(pl)
            corners = pl[1].o.collections[0].get_coordinates()
            radii = PythonPlot.pyconvert(Array{Float64}, corners)[:, :, 2]
            @test extrema(radii) == lims
        end
    end
end

@testset "PythonPlot draws a surface colored by fill_z and a heatmap of categories" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        r = 1:5
        pl = surface(r, r, (x, y) -> x + y; fill_z = [x for x in r, y in r])
        show(IOBuffer(), MIME("image/png"), pl)
        colors = PythonPlot.pyconvert(Matrix{Float64}, first(pl[1][1][:serieshandle]).get_facecolor())
        @test size(colors, 1) == 16 && !allequal(eachrow(colors))
        @test show(IOBuffer(), MIME("image/png"), heatmap(["a" "b"; "b" "c"])) ≡ nothing
    end
end

@testset "PythonPlot draws contours of scattered points (#2290)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x, y = [sin(3i) for i in 1:50], [cos(7i) for i in 1:50]
        z = x .^ 2 .+ y .^ 2
        z[5] = x[9] = NaN  # such points are left out
        for f in (contour, contourf, contour3d)
            pl = f(x, y, z; levels = [0.5, 1.0])
            @test show(devnull, MIME("image/png"), pl) isa Nothing
            @test PythonPlot.pyconvert(Vector{Float64}, first(pl[1][1][:serieshandle]).levels) == [0.5, 1.0]
        end
        @test show(devnull, MIME("image/png"), contourf(x, y, z; levels = [0.5])) isa Nothing
    end
end

@testset "PythonPlot draws a filled contour without a warning" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        warnings = PythonPlot.pyimport("warnings")
        recorder = warnings.catch_warnings(record = true)
        caught = recorder.__enter__()
        try
            warnings.simplefilter("always")
            pl = contourf([i^2 + j^2 for i in -4:4, j in -4:4]; label = "bowl", legend = true)
            plot!(pl, 1:9; label = "line")
            @test show(devnull, MIME("image/png"), pl) isa Nothing
            @test !any(w -> occursin("not used by contour", string(w.message)), caught)
            @test [string(t.get_text()) for t in pl[1].o.get_legend().get_texts()] == ["line"]
        finally
            recorder.__exit__(nothing, nothing, nothing)
        end
    end
end

@testset "PythonPlot colors fills and legend keys on a log colorbar" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        gray = cgrad([:black, :white])
        kw = (colorbar_scale = :log10, clims = (1, 100), fillcolor = gray, label = "a")
        red(c) = PythonPlot.pyconvert(Float64, c[0])
        key(pl) = only(pl[1].o.get_legend().legend_handles)
        drawn(pl) = (show(IOBuffer(), MIME("image/png"), pl); pl)

        pl = drawn(plot(Shape([0, 1, 1], [0, 0, 1]); fill_z = 10, kw...))
        @test red(only(pl[1].o.patches).get_facecolor()) ≈ 0.5 atol = 0.01
        @test red(key(pl).get_facecolor()) ≈ 0.5 atol = 0.01

        pl = drawn(plot(1:2, [1, 1]; fillrange = 0, fill_z = [10, 10], linecolor = :red, kw...))
        @test red(only(pl[1][1][:serieshandle][end].get_facecolor())) ≈ 0.5 atol = 0.01
        @test red(key(pl).get_facecolor()) ≈ 0.5 atol = 0.01

        pl = drawn(mesh3d([0, 1, 0], [0, 0, 1], [0, 0, 0]; connections = [(1, 2, 3)], fill_z = [10], kw...))
        @test red(only(only(pl[1][1][:serieshandle]).get_facecolor())) ≈ 0.5 atol = 0.01

        pl = drawn(plot(1:2; line_z = [10, 10], linecolor = gray, kw...))
        @test red(key(pl).get_color()) ≈ 0.5 atol = 0.01
    end
end

@testset "PythonPlot draws the pixel marker at the size of a pixel" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = scatter(1:3; markershape = :pixel, markersize = 8)
        show(IOBuffer(), MIME("image/png"), pl)
        dots = first(pl[1][1][:serieshandle])
        @test only(PythonPlot.pyconvert(Vector{Float64}, dots.get_sizes())) < 1
        @test only(PythonPlot.pyconvert(Vector{Float64}, dots.get_linewidths())) == 0
    end
end

@testset "PythonPlot draws the markers of a series with one scatter per shape" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        handles(pl) = (show(IOBuffer(), MIME("image/png"), pl); pl[1][1][:serieshandle])
        dots = only(handles(scatter(1:30; marker_z = 1:30, markersize = 1:30)))
        @test length(dots.get_sizes()) == 30
        @test size(PythonPlot.pyconvert(Matrix{Float64}, dots.get_facecolors())) == (30, 4)
        @test length(handles(scatter(1:6; markershape = [:circle, :circle, :rect]))) == 4
        @test length(handles(scatter(1:4; markersize = Real[3, 4.5, 3, 4.5]))) == 1
    end
end

@testset "PythonPlot fills a heatmap with a single color" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = heatmap(rand(2, 3); c = :blue)
        show(IOBuffer(), MIME("image/png"), pl)
        cmap = first(pl[1][1][:serieshandle]).get_cmap()
        colors = PythonPlot.pyconvert(Matrix{Float64}, cmap(PythonPlot.pylist([0.0, 0.5, 1.0])))
        @test all(row -> row == [0, 0, 1, 1], eachrow(colors))
    end
end

@testset "PythonPlot fills a surface with a single color" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for pl in (surface(rand(4, 4); c = :blue), surface(rand(4), rand(4), rand(4); c = :blue))
            show(IOBuffer(), MIME("image/png"), pl)
            cmap = first(pl[1][1][:serieshandle]).get_cmap()
            colors = PythonPlot.pyconvert(Matrix{Float64}, cmap(PythonPlot.pylist([0.0, 0.5, 1.0])))
            @test all(row -> row == [0, 0, 1, 1], eachrow(colors))
        end
    end
end

@testset "PythonPlot draws a heatmap with a palette in its categories" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = heatmap(rand(1:4, 5, 5); c = palette(:tab10, 4))
        show(IOBuffer(), MIME("image/png"), pl)
        cmap = first(pl[1][1][:serieshandle]).get_cmap()
        colors = PythonPlot.pyconvert(Matrix{Float64}, cmap(PythonPlot.pylist([0.1, 0.4, 0.6, 0.9])))
        rgb = reduce(vcat, [Float64[c.r c.g c.b] for c in palette(:tab10, 4)])
        @test colors[:, 1:3] ≈ rgb atol = 0.01
    end
end

@testset "a palette colors a contour, heatmap or surface by its values as categories" begin
    x = range(-2, 2, 10)
    for backend in (:gr, :pythonplot), f in (contour, contourf, contour3d, heatmap, surface)
        haskey(TEST_BACKENDS, backend === :gr ? :GR : :PythonPlot) && with(backend) do
            pl = f(x, x, (x, y) -> x^2 + y^2; c = palette(:tab10))
            @test sprint(show, MIME("image/png"), pl) isa String
            @test pl[1][1][f === contour || f === contour3d ? :linecolor : :fillcolor] isa PlotsBase.PlotUtils.CategoricalColorGradient
        end
    end
end

@testset "PythonPlot draws a 3d inset with a colorbar" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; inset = PlotsBase.bbox(0.5, 0.1, 0.4, 0.4))
        surface!(pl, rand(3, 3); subplot = 2)
        @test sprint(show, MIME("image/png"), pl) isa String
    end
end

@testset "PythonPlot puts an outer legend beyond the colorbar on the same side" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        # (x0, y0, x1, y1) in pixels, from the bottom left
        extents(bbox) = PythonPlot.pyconvert(Vector{Float64}, bbox.extents)
        function legend_and_colorbar(pl, leg_sp = pl[1])
            sprint(show, MIME("image/png"), pl)
            return extents(leg_sp.o.get_legend().get_window_extent()), extents(pl[1].attr[:cbar_handle].ax.get_tightbbox())
        end
        for side in (:right, :left, :top, :bottom)
            pl = heatmap(reshape(1:9, 3, 3); legend = Symbol(:outer, side), colorbar = side, colorbar_title = "z")
            plot!(pl, 1:2; label = "a")
            leg, cb = legend_and_colorbar(pl)
            side ≡ :right && @test leg[1] ≥ cb[3]
            side ≡ :left && @test leg[3] ≤ cb[1]
            side ≡ :top && @test leg[2] ≥ cb[4]
            side ≡ :bottom && @test leg[4] ≤ cb[2]
        end
        # the legend of a twin also goes beyond the colorbar of its subplot
        pl = scatter(1:5; marker_z = 1:5, colorbar_title = "z", legend = false)
        plot!(twinx(pl), 10:10:50; label = "a", legend = :outerright)
        leg, cb = legend_and_colorbar(pl, pl.inset_subplots[1])
        @test leg[1] ≥ cb[3]
    end
end

@testset "PythonPlot draws a colorbar of a single value or of NaN" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for pl in (contour(ones(3, 3)), heatmap(fill(NaN, 3, 3)), scatter(1:3; marker_z = fill(NaN, 3)))
            @test sprint(show, MIME("image/png"), pl) isa String
        end
    end
end

@testset "GR fills a ribbon with a gap in two parts (#2923)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), plot(1:5, 1:5; ribbon = [1, 1, NaN, 1, 1], legend = false))
        @test count(r"<path[^>]*fill-opacity=\"0.5\"", svg) == 2
    end
end

@testset "GR draws the start of a text too long for GKS (#2318)" begin
    with(:gr) do
        pl = plot(1:3; xlabel = "word "^100)
        err = mktemp() do path, io
            redirect_stderr(() -> show(IOBuffer(), MIME("image/png"), pl), io)
            flush(io)
            read(path, String)
        end
        @test !occursin("too long", err)
    end
    cut = Base.get_extension(PlotsBase, :GRExt).gr_cut_lines
    @test cut("a"^499) == "a"^499
    @test cut("a"^600 * "\nb") == "a"^499 * "\nb"
    # whole characters only
    @test cut("é"^300) == "é"^249
end

@testset "GR takes the alpha of a marker color (#3144)" begin
    with(:gr) do
        opacities(pl) = [m[1] for m in eachmatch(r"<(?:circle|path)[^>]* fill=\"#ff0000\"[^>]* fill-opacity=\"([\d.]+)\"", sprint(show, MIME("image/svg+xml"), pl))]
        colors = [RGBA(1, 0, 0, 0), RGBA(1, 0, 0, 0.3), RGBA(1, 0, 0, 1)]
        @test opacities(scatter(1:3; color = colors, legend = false)) == ["0", "0.3", "1"]
        @test all(==("0.5"), opacities(scatter(1:3; color = colors, markeralpha = 0.5, legend = false)))
    end
end

@testset "GR draws the segments of a line of varying alpha without overlaps (#4673)" begin
    with(:gr) do
        fn = tempname() * ".png"
        n = 1001
        pl = plot(range(0, 1, n), fill(0.5, n); seriesalpha = range(0.4, 0.6, n), lc = :black, lw = 6, ylims = (0, 1), framestyle = :none, grid = false, legend = false)
        png(pl, fn)
        img = load(fn)
        @test 0.4 < minimum(c -> Float64(Gray(c)), img[:, size(img, 2) ÷ 2]) < 0.6
    end
end

@testset "GR allocates little for each heatmap cell" begin
    with(:gr) do
        draw(pl) = show(devnull, MIME("image/png"), pl)
        # allocations per cell added from 50x50 to 100x100 cells
        function per_cell(x)
            a, b = map((50, 100)) do n
                pl = heatmap(x(n), 1:n, rand(n, n))
                draw(pl)
                @allocations draw(pl)
            end
            return (b - a) / (100^2 - 50^2)
        end
        @test per_cell(n -> 1:n) < 6  # `PlotUtils` makes 2 per cell
        @test per_cell(n -> (1:n) .^ 2) < 2
    end
end

@testset "GR allocates little for each marker of its own color" begin
    with(:gr) do
        draw(pl) = show(devnull, MIME("image/svg+xml"), pl)
        a, b = map((100, 200)) do n
            pl = scatter(1:n, 1:n; marker_z = 1:n)
            draw(pl)
            @allocations draw(pl)
        end
        @test (b - a) / 100 < 40
    end
end

@testset "PythonPlot draws no contour line where the data is flat at its minimum" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        # the number of points of the line of each level
        function points(z; kw...)
            pl = contour(z; kw...)
            PlotsBase.prepare_output(pl)
            return [length(p.vertices) for p in pl[1].o.collections[0].get_paths()]
        end
        z = [max(i - 5, 0) for i in 1:10, j in 1:10]
        for kw in ((;), (; levels = 4), (; fill = true))
            n = points(z; kw...)
            @test n[1] == 0 && any(>(0), n)
        end
        # given levels are drawn as they are
        @test points(z; levels = [0, 2])[1] > 0
        @test all(>(0), points([i - 5 for i in 1:10, j in 1:10]; levels = 3)[2:(end - 1)])
    end
end

@testset "GR draws contour lines with their linealpha (#2228)" begin
    with(:gr) do
        x = range(-3, 3, length = 30)
        pl = contour(x, x, (x, y) -> exp(-(x^2 + y^2)); linealpha = 0.2, levels = 5, colorbar = false, framestyle = :none, grid = false)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        @test unique(m[1] for m in eachmatch(r"<polyline[^>]*stroke-opacity:([\d.]+)", svg)) == ["0.2"]
    end
end

@testset "GR runs dashes through neighboring segments drawn alike" begin
    with(:gr) do
        dashed(args...; kw...) = count(
            r"<polyline[^>]*stroke-dasharray", sprint(show, MIME("image/svg+xml"), plot(args...; framestyle = :none, grid = false, legend = false, colorbar = false, kw...))
        )
        z = repeat(1:2, inner = 4)
        @test dashed(1:8; line_z = z, ls = :dash) == 2
        @test dashed(1:8, 1:8, 1:8; line_z = z, ls = :dash) == 2
        @test dashed(1:8; lc = [:red, :red, :blue], ls = :dot) == 5
        # not across a gap
        @test dashed([1, 2, 3, NaN, 5, 6, 7]; line_z = ones(7), ls = :dash) == 2
        # nor into a segment of another style
        @test dashed(1:8; ls = [:dash, :dash, :dot, :dot]) == 4
    end
end

@testset "GR draws contour3d lines in a single color" begin
    with(:gr) do
        x = range(-3, 3, length = 30)
        function strokes(; kw...)
            pl = contour3d(x, x, (x, y) -> exp(-(x^2 + y^2)); colorbar = false, framestyle = :none, grid = false, kw...)
            svg = sprint(show, MIME("image/svg+xml"), pl)
            return unique(m[1] for m in eachmatch(r"<polyline[^>]*stroke:#(\w{6})", svg))
        end
        @test strokes(c = :blue) == ["0000ff"]
        @test strokes(lc = :red) == ["ff0000"]
        @test strokes(c = :blue, lc = :match) == ["0000ff"]
        @test length(strokes()) > 2
    end
end

@testset "PythonPlot runs dashes through neighboring segments drawn alike" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function paths(args...; kw...)
            pl = plot(args...; kw...)
            show(IOBuffer(), MIME("image/png"), pl)
            # a single line, or the paths of a collection
            lines = PythonPlot.pyconvert(Int, pl[1].o.get_lines().__len__())
            return lines + sum(c -> PythonPlot.pyconvert(Int, c.get_paths().__len__()), pl[1].o.collections; init = 0)
        end
        z = repeat(1:2, inner = 4)
        @test paths(1:8; line_z = z, ls = :dash) == 2
        @test paths(1:8; lc = [:red, :red, :blue], ls = :dot) == 5
        @test paths(1:8; line_z = z) == 7
        @test paths([1, 2, 3, NaN, 5, 6, 7]; line_z = ones(7), ls = :dash) == 2
        @test paths(1:8; ls = [:dash, :dash, :dot, :dot]) == 4
    end
end

@testset "PythonPlot draws the segments and shapes of a series as one collection" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        drawn(pl) = (show(IOBuffer(), MIME("image/png"), pl); only(pl[1][1][:serieshandle]))
        segments = drawn(plot(1:8; line_z = 1:8, lw = 1:8))
        @test length(segments.get_paths()) == 7
        @test length(segments.get_linewidths()) == 7
        for (st, corners) in ((:steppre, 3), (:stepmid, 4), (:steppost, 3))
            steps = drawn(plot(1:8; seriestype = st, line_z = 1:8))
            @test length(steps.get_paths()) == 7
            @test all(path -> length(path.vertices) == corners, steps.get_paths())
        end
        squares = [Shape([i, i + 1, i + 1, i], [0, 0, 1, 1]) for i in 1:3]
        @test length(drawn(plot(squares; fill_z = 1:3)).get_paths()) == 3
        # a collection has one hatch
        hatched = plot(squares; fill_z = 1:3, fillstyle = :/)
        show(IOBuffer(), MIME("image/png"), hatched)
        @test length(hatched[1][1][:serieshandle]) == 6
    end
end

@testset "GR scales the room for text once by thickness_scaling (#4094)" begin
    with(:gr) do
        pad(ts) = (pl = plot(1:3; ylabel = "y", thickness_scaling = ts); PlotsBase.prepare_output(pl); pl[1].minpad[1].value)
        # the text grows threefold, the room it takes not ninefold
        @test pad(3) < 3pad(1)
    end
end

@testset "GR keeps room for the tick labels of a colorbar (#4946)" begin
    with(:gr) do
        function pad(z)
            pl = heatmap(z; size = (800, 200))
            PlotsBase.prepare_output(pl)
            return pl[1].minpad[3]
        end
        @test pad([-0.0004 0.0004]) > pad([0 1])
    end
end

@testset "GR draws a colorbar with `:latex` labels or none" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        cbar(f; kw...) = png(heatmap([1 2; 3 4]; colorbar_formatter = f, kw...))
        for side in (:right, :left, :top, :bottom)
            # drawn as math, where spaces don't count, rather than between literal dollars
            math(s) = cbar(x -> "\$$s$x$s\$"; colorbar = side)
            @test math("") == math(" ")
            @test math("") != cbar(x -> ""; colorbar = side)
        end
        # a command, which `GR.drawaxis` can't draw at all
        times(n) = cbar(x -> "\$$x{\\times}$n\$")
        @test times(1) != times(2)
        @test cbar(:none) == cbar(x -> "")
        polar(; kw...) = png(plot(1:3; proj = :polar, kw...))
        # the angles have no labels either
        @test polar(; formatter = :none) != polar(; yformatter = :none)
    end
end

@testset "GR draws the angle ticks of a polar plot" begin
    with(:gr) do
        polar(; kw...) = sprint(show, MIME("image/png"), plot(1:3; proj = :polar, kw...))
        quarters = 0:(π / 2):(3π / 2)
        given = polar(; xticks = (quarters, ["a", "b", "c", "d"]))
        @test given != polar()
        @test given != polar(; xticks = (quarters, ["e", "f", "g", "h"]))
        # a count divides the turn, and angles given in radians are labelled in degrees
        @test polar(; xticks = (exact = 8,)) == polar() == polar(; xticks = range(0, 2π, 9))
        @test polar(; xticks = (exact = 12,)) != polar()
        # a full turn lands on the first tick, which keeps its label
        @test given == polar(; xticks = (0:(π / 2):2π, ["a", "b", "c", "d", "e"]))
        @test polar(; xformatter = x -> "a") != polar()
        # the formatter takes radians
        degrees = 0:45:315
        @test polar(; xformatter = x -> string(round(Int, rad2deg(x)))) ==
            polar(; xticks = (deg2rad.(degrees), string.(degrees)))
        # no ticks, no spokes either
        @test polar(; xticks = :none) == polar(; xticks = :none, xgrid = false)
        @test polar(; xticks = :none) == polar(; xticks = :none, xformatter = :none)
    end
end

@testset "GR flips the radius of a polar plot with `yflip`" begin
    with(:gr) do
        # without radial labels, a flipped plot looks like one of mirrored data
        png(f, args...; kw...) = sprint(show, MIME("image/png"), f(args...; proj = :polar, yformatter = :none, kw...))
        θ = 0:0.1:2π
        r = θ ./ 7
        lims = (; ylims = (1, 2), legend = false)
        @test png(plot, θ, 1 .+ r; yflip = true, lims...) == png(plot, θ, 2 .- r; lims...)
        @test png(plot, θ, 1 .+ r; fillrange = 1.5, yflip = true, lims...) == png(plot, θ, 2 .- r; fillrange = 1.5, lims...)
        shape(r) = Shape([0, 1, 2], r)
        @test png(plot, shape([1.2, 1.9, 1.4]); yflip = true, lims...) == png(plot, shape([1.8, 1.1, 1.6]); lims...)
        φ, ρ = range(0, 2π, 9), 0:0.25:1
        z = repeat(1:4, 1, 8)
        cells = (; ylims = (0, 1), clims = (1, 4))
        @test png(heatmap, φ, ρ, z; yflip = true, cells...) == png(heatmap, φ, ρ, reverse(z; dims = 1); cells...)
        lines = (; ylims = (0, 1), clims = (0, 1), levels = [0.2, 0.8], colorbar = false)
        @test png(contour, φ, ρ, (a, b) -> b; yflip = true, lines...) == png(contour, φ, ρ, (a, b) -> 1 - b; lines...)
        # the radial labels are flipped too
        labelled(; kw...) = sprint(show, MIME("image/png"), plot(θ, fill(0.5, length(θ)); proj = :polar, ylims = (0, 1), kw...))
        @test labelled(; yflip = true) != labelled()
    end
end

@testset "GR draws the guides of a polar plot" begin
    with(:gr) do
        polar(; kw...) = sprint(show, MIME("image/png"), plot(1:3; proj = :polar, kw...))
        @test polar(; xlabel = "a") != polar(; xlabel = "b")
        @test polar(; ylabel = "a") != polar(; ylabel = "b")
        @test polar(; xlabel = "a") != polar(; xlabel = "a", xguide_position = :top)
        @test polar(; ylabel = "a") != polar(; ylabel = "a", yguide_position = :right)
        # room for long angle labels next to the y guide
        function left(; kw...)
            pl = plot(1:3; proj = :polar, kw...)
            show(devnull, MIME("image/png"), pl)
            return pl[1].minpad[1]
        end
        room(labels) = (xticks = (0:(π / 2):(3π / 2), labels); left(; xticks, ylabel = "a") - left(; xticks))
        @test room(["east end", "north end", "western side", "south end"]) > 2 * room(["a", "b", "c", "d"])
    end
end

@testset "`formatter = :none` on PythonPlot" begin
    z = [1 2; 3 4]
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        texts(labels) = [PythonPlot.pyconvert(String, l.get_text()) for l in labels]
        pl = plot(["a", "b"], 1:2; formatter = :none)
        PlotsBase.prepare_output(pl)
        labels = [texts(pl[1].o.get_xticklabels()); texts(pl[1].o.get_yticklabels())]
        @test !isempty(labels) && all(isempty, labels)
        pl = heatmap(z; colorbar_formatter = :none)
        PlotsBase.prepare_output(pl)
        # the colorbar comes after the plot area
        labels = texts(last(collect(pl.o.axes)).get_yticklabels())
        @test !isempty(labels) && all(isempty, labels)
    end
end

@testset "`formatter = :none` on Plotly" begin
    z = [1 2; 3 4]
    with(:plotly) do
        layout = PlotsBase.plotly_layout(plot(["a", "b"], 1:2; formatter = :none))
        for key in (:xaxis, :yaxis)
            @test layout[key][:ticktext] == fill("", length(layout[key][:tickvals]))
        end
        pl = heatmap(z; colorbar_formatter = :none)
        cbar = first(PlotsBase.plotly_series(pl))[:colorbar]
        @test cbar[:ticktext] == fill("", length(cbar[:tickvals]))
        layout = PlotsBase.plotly_layout(plot(1:3; proj = :polar, formatter = :none))
        @test !layout[:polar][:angularaxis][:showticklabels] && !layout[:polar][:radialaxis][:showticklabels]
    end
end

@testset "GR guide and colorbar title distances" begin
    with(:gr) do
        mm = PlotsBase.mm
        @test ismissing(default(:guide_distance))
        @test PlotsBase.is_extra_kwarg_supported(backend(), :guide_distance)
        svg(pl) = sprint(show, MIME("image/svg+xml"), pl)
        extras(kw...) = Dict(:subplot => Dict(kw))
        width(s) = parse(Float64, match(r"viewBox=\"0 0 ([\d.]+)", s)[1])
        unit(s) = 600PlotsBase.px / mm / width(s)

        function gaps(topright, mirror; kw...)
            # A marker at the labeled corner gives the plot-area edge in SVG coordinates.
            corner = topright ? 1 : 0
            pl = scatter(
                [corner], [corner]; lims = (0, 1), mirror,
                xguide_position = topright ? :top : :bottom, yguide_position = topright ? :right : :left,
                xlabel = "X", ylabel = "Y", xguide_font_color = :red, yguide_font_color = :blue,
                size = (600, 400), legend = false, kw...
            )
            s = svg(pl)
            x, y = parse.(Float64, match(r"<circle[^>]* cx=\"([\d.]+)\" cy=\"([\d.]+)\"", s).captures)
            gy = parse(Float64, match(r"<path[^>]* d=\"M[\d.]+ ([\d.]+)[^>]* fill=\"#ff0000\"", s)[1])
            gx = parse(Float64, match(r"<path[^>]* d=\"M([\d.]+) [\d.]+[^>]* fill=\"#0000ff\"", s)[1])
            return (topright ? -unit(s) : unit(s)) .* [gy - y, x - gx]
        end
        shared = extras(:guide_distance => 12mm)
        custom = extras(:guide_distance => 12mm, :xguide_distance => 18mm, :yguide_distance => 9mm)
        for topright in (false, true)
            # The guides may be on the opposite side from the tick labels.
            base = gaps(topright, topright; extra_kwargs = shared)
            for mirror in (false, true)
                moved = gaps(topright, mirror; extra_kwargs = custom)
                @test isapprox(moved - base, [6, -3]; atol = 0.15)
            end
        end
        @test gaps(false, false; extra_kwargs = :subplot, guide_distance = 12mm) ==
            gaps(false, false; extra_kwargs = shared)
        @test gaps(false, false; extra_kwargs = extras(:guide_distance => :auto)) == gaps(false, false)

        function colorbar_gap(distance, bar_width = 0.06)
            s = svg(
                scatter(
                    1:3; marker_z = 1:3, legend = false, colorbar = true, size = (600, 400),
                    colorbar_width = bar_width, colorbar_border_color = :cyan, colorbar_border_width = 1,
                    colorbar_title = "I", colorbar_title_font_color = :magenta,
                    extra_kwargs = extras(:colorbar_title_distance => distance),
                )
            )
            border = match(r"<polyline[^>]*stroke:#00ffff[^>]* points=\"([^\"]+)", s)[1]
            edge = maximum(parse(Float64, first(split(pt, ','))) for pt in split(border))
            glyph = match(r"<path[^>]* d=\"([^\"]+)\"[^>]* fill=\"#ff00ff\"", s)[1]
            xs = [parse(Float64, m[1]) for m in eachmatch(r"[ML]\s*([-\d.]+)", glyph)]
            @test all(x -> 0 ≤ x ≤ width(s), xs)
            return (minimum(xs) - edge) * unit(s)
        end
        near = colorbar_gap(0mm)
        @test abs(near) < 2  # the glyph can have a small bearing from its anchor
        @test isapprox(colorbar_gap(30mm, 0.12) - near, 30; atol = 0.15)
        @test colorbar_gap(:auto) > 0
        for (key, value) in (
                (:guide_distance, -1mm), (:xguide_distance, Inf * mm),
                (:yguide_distance, 1), (:colorbar_title_distance, :bad),
            )
            pl = scatter(1:3; marker_z = 1:3, xlabel = "x", ylabel = "y", colorbar_title = "I", extra_kwargs = extras(key => value))
            @test_throws ArgumentError svg(pl)
        end
    end
end

@testset "GR puts the colorbar title beyond large tick labels" begin
    with(:gr) do
        # the x coordinates of the text drawn in a color
        function xs(s, color)
            paths = eachmatch(Regex("<path[^>]* d=\"([^\"]+)\"[^>]* fill=\"$color\""), s)
            return [parse(Float64, m[1]) for p in paths for m in eachmatch(r"[ML]\s*([-\d.]+)", p[1])]
        end
        s = sprint(
            show, MIME("image/svg+xml"),
            heatmap(
                [1 2; 3 800]; colorbar_title = "I", colorbar_title_font_color = :magenta,
                colorbar_tick_font_color = :lime, colorbar_tick_font_size = 20,
            ),
        )
        @test minimum(xs(s, "#ff00ff")) > maximum(xs(s, "#00ff00"))
    end
end

@testset "GR arrows on flipped and log axes (#5744)" begin
    with(:gr) do
        function points(x; kw...)
            pl = plot(x, [1, 10]; arrow = :both, framestyle = :none, ticks = false, legend = false, xlims = (1, 10), kw...)
            return [m[1] for m in eachmatch(r"points=\"([^\"]*)\"", sprint(show, MIME("image/svg+xml"), pl))]
        end
        @test points([2, 10]; xflip = true) == points([9, 1])
        @test points([√10, 10]; xscale = :log10) == points([5.5, 10])
    end
end

@testset "GR draws plot_title on the canvas" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), plot(plot(1:3), plot(3:-1:1); plot_title = "Main title"))
        # no glyph above the top of the canvas
        @test minimum(parse(Float64, m[1]) for m in eachmatch(r"[ML]\s*-?[\d.]+[ ,](-?[\d.]+)", svg)) ≥ 0
    end
end
@testset "PythonPlot takes a `guide_position` given to both axes" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for (position, x, y) in ((:top, "top", "left"), (:right, "bottom", "right"))
            pl = plot(1:3; guide = "g", guide_position = position)
            show(devnull, MIME("image/png"), pl)
            ax = pl[1].o
            @test string(ax.xaxis.get_label_position()) == x
            @test string(ax.yaxis.get_label_position()) == y
        end
    end
end

@testset "PythonPlot colors the minor grid with `foreground_color_minor_grid`" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; minorgrid = true, minorgridalpha = 1, foreground_color_minor_grid = :red)
        show(devnull, MIME("image/png"), pl)
        line = first(pl[1].o.xaxis.get_minor_ticks()).gridline
        @test PythonPlot.PythonCall.pyconvert(String, PythonPlot.matplotlib.colors.to_hex(line.get_color())) == "#ff0000"
    end
    @test !(haskey(TEST_BACKENDS, :PythonPlot)) || with(() -> PlotsBase.is_attr_supported(:minorgrid), :pythonplot)
end

@testset "PythonPlot draws plot_xlabel and plot_ylabel" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; plot_xlabel = "shared time", plot_ylabel = "shared value")
        PlotsBase.prepare_output(pl)
        text(i) = PythonPlot.pyconvert(String, pl.subplots[i].o.texts[0].get_text())
        @test text(pl[:plot_xlabelindex]) == "shared time" && text(pl[:plot_ylabelindex]) == "shared value"
        rotation = pl.subplots[pl[:plot_ylabelindex]].o.texts[0].get_rotation()
        @test PythonPlot.pyconvert(Float64, rotation) == 90
    end
end

@testset "GR draws plot_xlabel and plot_ylabel" begin
    with(:gr) do
        # a font GR writes as svg text rather than as outlines
        pl = plot(
            plot(1:3), plot(3:-1:1); plot_xlabel = "shared time", plot_ylabel = "shared value",
            plot_xlabel_font_family = "times", plot_ylabel_font_family = "times",
        )
        svg = sprint(show, MIME("image/svg+xml"), pl)
        @test occursin("shared time</text>", svg)
        @test occursin(r"rotate\(-90,[^>]*>shared value</text>", svg)
    end
end
@testset "GR draws a formula in a font of string precision as outlines (#5208)" begin
    with(:gr) do
        svg(title) = sprint(show, MIME("image/svg+xml"), plot(1:3; title, title_font = (20, "times"), ticks = false))
        @test !occursin("<image", svg(L"\alpha"))
        @test occursin("<text", svg("plain"))  # other text keeps the font
        # as does a character beyond latin-1 in pdf, such as the minus (#3004)
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        needs(s; pdf = true) = (GRExt.gr_printing_pdf[] = pdf; ret = GRExt.gr_needs_outline(s, 0); GRExt.gr_printing_pdf[] = false; ret)
        @test needs("−4") && !needs("−4"; pdf = false) && !needs("4")
        @test !GRExt.gr_needs_outline("−4", 3)
    end
end
@testset "GR arrows on 3d paths (#4953)" begin
    with(:gr) do
        function points(; kw...)
            pl = plot([0, 1, 2], [0, 1, 0], [0, 1, 2]; framestyle = :none, ticks = false, grid = false, legend = false, kw...)
            return [m[1] for m in eachmatch(r"points=\"([^\"]*)\"", sprint(show, MIME("image/svg+xml"), pl))]
        end
        path = only(points())
        # the tip of the head is the end of the path
        @test any(p -> occursin(last(split(path)), p), setdiff(points(arrow = true), [path]))
    end
end
@testset "Arrows of a path colored by line_z (#2925)" begin
    with(:gr) do
        svg(; kw...) = sprint(show, MIME("image/svg+xml"), plot([0, 1, 2], [0, 1, 0]; legend = false, colorbar = false, kw...))
        heads(; kw...) = count("<polyline", svg(; arrow = true, kw...)) - count("<polyline", svg(; kw...))
        # a head at the end of the path, not at the end of each segment
        @test heads(line_z = [1, 2, 3]) == heads()
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = quiver([0, 1], [0, 0]; quiver = ([1, 1], [1, 1]), line_z = [1, 2], c = cgrad([:red, :blue]))
        show(IOBuffer(), MIME("image/png"), pl)
        @test [PythonPlot.pyconvert(Vector{Float64}, t.arrow_patch.get_facecolor()) for t in pl[1].o.texts] == [[1, 0, 0, 1], [0, 0, 1, 1]]
        # the tail head is drawn at the start of the path
        for (side, n) in ((:head, 1), (:tail, 1), (:both, 2))
            pl = plot([0, 1, 2], [0, 1, 0]; arrow = side)
            show(IOBuffer(), MIME("image/png"), pl)
            @test length(pl[1].o.texts) == n
        end
        pl = plot([0, 1, 2], [0, 1, 0]; arrow = :tail, line_z = [1, 2, 3], c = cgrad([:red, :blue]), colorbar = false)
        show(IOBuffer(), MIME("image/png"), pl)
        @test PythonPlot.pyconvert(Vector{Float64}, only(pl[1].o.texts).arrow_patch.get_facecolor()) == [1, 0, 0, 1]
    end
end

@testset "Heatmap with an alpha for each cell (#3865)" begin
    alpha = [0.1 0.4 1.0; 1.0 0.7 0.1]
    kw = (; c = :blue, colorbar = false, grid = false, framestyle = :none, size = (300, 200))
    with(:gr) do
        fn = tempname() * ".png"
        png(heatmap(ones(2, 3); alpha, kw...), fn)
        img = FileIO.load(fn)
        painted = findall(c -> red(c) < 0.99, img)
        (r0, r1), (c0, c1) = extrema(first.(Tuple.(painted))), extrema(last.(Tuple.(painted)))
        for i in 1:2, j in 1:3
            row = round(Int, r0 + (r1 - r0) * (2i - 1) / 4)
            col = round(Int, c0 + (c1 - c0) * (2j - 1) / 6)
            @test red(img[row, col]) ≈ 1 - alpha[3 - i, j] atol = 0.05
        end
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = heatmap(ones(2, 3); alpha, kw...)
        show(IOBuffer(), MIME("image/png"), pl)
        @test PythonPlot.pyconvert(Matrix{Float64}, only(pl[1][1][:serieshandle]).get_alpha()) == alpha
    end
    # backends without an alpha for each cell draw it opaque
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        @test occursin("point meta={\\thisrow{meta}}, opacity={1.0}", sprint(show, MIME("application/x-tex"), heatmap(ones(2, 3); alpha, kw...)))
    end
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotlyjs) do
        @test only(PlotsBase.plotly_series(heatmap(ones(2, 3); alpha, kw...)))[:type] == "heatmap"
    end
end

@testset "Heatmap colored between the centers of its cells (#2857)" begin
    z = [1.0 2 3; 4 5 6]
    X, Y, Z = PlotsBase.heatmap_interpolation_grid(1:3, :identity, 1:2, :identity, z)
    @test X == 0.5:0.5:3.5 && Y == 0.5:0.5:2.5
    @test Z == [1 1 1.5 2 2.5 3 3; 1 1 1.5 2 2.5 3 3; 2.5 2.5 3 3.5 4 4.5 4.5; 4 4 4.5 5 5.5 6 6; 4 4 4.5 5 5.5 6 6]
    GRExt = Base.get_extension(PlotsBase, :GRExt)
    xe, ye, zq = GRExt.gr_interpolated_heatmap(1:3, :identity, 1:2, :identity, permutedims(z))
    @test (first(xe), last(xe), first(ye), last(ye)) == (0.5, 3.5, 0.5, 2.5)
    @test zq[1, 1] ≈ 1 && zq[end, end] ≈ 6 && all(v -> 1 ≤ v ≤ 6, zq)
    # sampled evenly on a log axis, where even steps in the data crowd the first decades into a sample
    xe, _, _ = GRExt.gr_interpolated_heatmap([1, 10, 100], :log10, 1:2, :identity, permutedims(z))
    @test diff(log10.(xe)) ≈ fill(3 / 400, 400)
    # a `NaN` cell leaves a hole of its own size, the cells around it colored up to it
    zn = copy(z)
    zn[1, 2] = NaN
    Zn = last(PlotsBase.heatmap_interpolation_grid(1:3, :identity, 1:2, :identity, zn))
    @test findall(isnan, Zn) == [CartesianIndex(1, 4), CartesianIndex(2, 4)]
    xe, ye, zq = GRExt.gr_interpolated_heatmap(1:3, :identity, 1:2, :identity, permutedims(zn); n = 20)
    xm, ym = (xe[1:(end - 1)] .+ xe[2:end]) ./ 2, (ye[1:(end - 1)] .+ ye[2:end]) ./ 2
    @test isnan.(zq) == [1.5 < x < 2.5 && 0.5 < y < 1.5 for x in xm, y in ym]
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = heatmap(z; interpolate = true)
        show(IOBuffer(), MIME("image/png"), pl)
        @test size(PythonPlot.pyconvert(Array, only(pl[1][1][:serieshandle]).get_coordinates()))[1:2] == (5, 7)
    end
end

@testset "An interpolated heatmap takes a matrix alpha" begin
    z, a = [1.0 2 3; 4 5 6], [1.0 0.8 0.6; 0.4 0.3 0.2]
    with(:gr) do
        png(; kw...) = sprint(show, MIME("image/png"), heatmap(z; interpolate = true, kw...))
        @test png(; fillalpha = a) != png()
        # a matrix of one value looks as that value does, apart from the colorbar
        @test png(; fillalpha = fill(0.4, 2, 3), colorbar = false) == png(; fillalpha = 0.4, colorbar = false)
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        cells(x) = begin
            pl = heatmap(x, 1:2, z; interpolate = true, fillalpha = a)
            show(IOBuffer(), MIME("image/png"), pl)
            only(pl[1][1][:serieshandle])
        end
        # an image, as the edges of translucent gouraud triangles show
        image = cells(1:3)
        @test PythonPlot.pyconvert(Tuple, image.get_extent()) == (0.5, 3.5, 0.5, 2.5)
        @test PythonPlot.pyconvert(Array, image.get_alpha()) == a
        # which only takes evenly spaced cells
        alpha = PythonPlot.pyconvert(Array, cells([1, 2, 4]).get_alpha())
        @test size(alpha) == (5, 7)
        @test alpha[2, 2] == 1 && alpha[4, 6] == 0.2
    end
end

@testset "GR takes an alpha in a heatmap with cells of uneven sizes" begin
    with(:gr) do
        z = [1.0 2 3; 4 5 6]
        png_data(x; kw...) = sprint(show, MIME("image/png"), heatmap(x, 1:2, z; colorbar = false, kw...))
        for (x, xscale) in (([1, 2, 4], :identity), (1:3, :log10))
            @test png_data(x; xscale, fillalpha = 0.4) != png_data(x; xscale)
            @test png_data(x; xscale, fillalpha = fill(0.4, 2, 3)) == png_data(x; xscale, fillalpha = 0.4)
        end
        samples = Base.get_extension(PlotsBase, :GRExt).gr_cell_samples
        @test samples([0, 1, 3]; n = 6) == [1, 1, 2, 2, 2, 2]
        @test samples([3, 1, 0]; n = 6) == [1, 1, 1, 1, 2, 2]
        # the cells stay where the opaque ones are drawn
        d, fn = [1, 2, 4, 8], tempname() * ".png"
        for kw in (
                (; xscale = :log10, yscale = :log10),
                (; yscale = :ln, yflip = true, ylims = (1, 40)),
                (; xscale = :log2, xflip = true, xlims = (0.5, 40)),
                (; xflip = true, xlims = (0, 16)),
            )
            pixels = map((nothing, 0.999)) do fillalpha
                png(heatmap(d, d, reshape(1:16, 4, 4); colorbar = false, fillalpha, kw...), fn)
                FileIO.load(fn)
            end
            moved = count(((a, b),) -> abs(red(a) - red(b)) + abs(green(a) - green(b)) > 0.05, zip(pixels...))
            @test moved < 0.01 * length(pixels[1])
        end
    end
end

@testset "A heatmap with descending coordinates has each value at its own" begin
    z, a = [1.0 2 3; 4 5 6], [0.1 0.2 0.3; 0.4 0.5 0.6]
    with(:gr) do
        pl = heatmap([4, 2, 1], 2:-1:1, z; fillalpha = a)
        series = pl[1][1]
        @test series[:x] == [1, 2, 4] && series[:y] == 1:2
        @test series[:z].surf == [6 5 4; 3 2 1]
        @test series[:fillalpha] == [0.6 0.5 0.4; 0.3 0.2 0.1]
        @test xlims(pl) == (0.5, 5) && ylims(pl) == (0.5, 2.5)
        png_data(x, y, z; kw...) = sprint(show, MIME("image/png"), heatmap(x, y, z; kw...))
        for interpolate in (false, true)
            @test png_data(3:-1:1, 2:-1:1, z; interpolate) == png_data(1:3, 1:2, [6 5 4; 3 2 1]; interpolate)
        end
        # as edges of the cells, and as dates
        @test png_data(4:-1:1, 3:-1:1, z) == png_data(1:4, 1:3, [6 5 4; 3 2 1])
        days = Date(2020, 1, 1):Day(1):Date(2020, 1, 3)
        @test png_data(reverse(days), 1:2, z) == png_data(days, 1:2, [3 2 1; 6 5 4])
    end
end

@testset "PythonPlot draws numbers in the font of the ticks" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        png_data(; kw...) = sprint(show, MIME("image/png"), plot(1:2; kw...))
        @test png_data(tick_font_family = "monospace") != png_data()
        pl = plot(1:2; xticks = ([1, 2], ["\$a\$", "b"]))
        PlotsBase.prepare_output(pl)
        labels(axis) = [string(l.get_text()) for l in axis.get_ticklabels()]
        @test labels(pl[1].o.xaxis) == ["\$a\$", "b"]
        @test all(startswith("\$\\mathdefault{"), labels(pl[1].o.yaxis))
    end
end

@testset "GR takes a font family with the extension of its file (#5749)" begin
    with(:gr) do
        font = joinpath(GR.GRPreferences.grdir[], "fonts", "DejaVuSans.ttf")
        show(devnull, MIME("image/png"), plot(1:2; title = "a", titlefontfamily = font))
        @test Base.get_extension(PlotsBase, :GRExt).gr_font_family[lowercase(font)] > 0
    end
end

@testset "bold text on GR (#4131)" begin
    with(:gr) do
        png_data(; kw...) = sprint(show, MIME("image/png"), plot(1:2; title = "a", kw...))
        @test png_data(titlefontweight = :bold) != png_data()
        # Helvetica has no `α`, which the regular sans-serif draws
        alpha(; kw...) = png_data(; title = "α", kw...)
        @test alpha(titlefontweight = :bold) == alpha()
        # nor does a formula lose characters
        for title in ("α 10^{3}", "ж \\alpha")
            @test png_data(; title, titlefontweight = :bold) == png_data(; title)
        end
        @test png_data(title = "10^{3}", titlefontweight = :bold) != png_data(title = "10^{3}")
        cbar(label) = sprint(
            show, MIME("image/png"),
            heatmap([1 2; 3 4]; colorbar_ticks = ([2], [label]), colorbar_tickfontweight = :bold),
        )
        @test cbar("α") != cbar(" ")
        @test_logs (:warn, r"no bold") match_mode = :any png_data(titlefontweight = :bold, titlefontfamily = "computer modern")
    end
end

haskey(TEST_BACKENDS, :PythonPlot) && @testset "bold tick labels on PythonPlot (#4131)" begin
    with(:pythonplot) do
        pl = plot(1:2; fontweight = :bold)
        show(devnull, MIME("image/png"), pl)
        label = first(pl[1].o.get_xticklabels())
        @test occursin("mathbf", string(label.get_text())) && string(label.get_fontweight()) == "bold"
        @test !occursin("mathdefault", string(label.get_text()))
        pl = plot(1:2; fontweight = :bold, label = "l", legendtitle = "lt", annotations = [(1, 1, "a")])
        show(devnull, MIME("image/png"), pl)
        weight(t) = string(t.get_fontweight())
        legend = pl[1].o.get_legend()
        @test weight(legend.get_title()) == weight(first(legend.get_texts())) == weight(first(pl[1].o.texts)) == "bold"
        # two formulas in one label are left as they are
        pl = plot(1:2; xticks = ([1, 2], ["\$a\$ and \$b\$", "x"]), tickfontweight = :bold)
        show(devnull, MIME("image/png"), pl)
        @test string(first(pl[1].o.get_xticklabels()).get_text()) == "\$a\$ and \$b\$"
        # without a weight, the rcParams hold
        rc = Base.get_extension(PlotsBase, :PythonPlotExt).PythonPlot.matplotlib.rcParams
        keys = ("font.weight", "axes.labelweight")
        old = [rc[k] for k in keys]
        foreach(k -> rc[k] = "bold", keys)
        try
            pl = plot(1:2; guide = "g")
            show(devnull, MIME("image/png"), pl)
            @test string(pl[1].o.xaxis.label.get_fontweight()) == "bold"
            @test string(first(pl[1].o.get_xticklabels()).get_fontweight()) == "bold"
        finally
            foreach((k, v) -> rc[k] = v, keys, old)
        end
    end
end

@testset "GR keeps an evenly spaced heatmap in place on flipped axes" begin
    with(:gr) do
        fn = tempname() * ".png"
        # the first and last column and row of the pixels of the one red cell
        function red_box(x, y, z; kw...)
            png(heatmap(x, y, z; color = cgrad([:blue, :red]), clims = (0, 1), colorbar = false, kw...), fn)
            cells = findall(c -> red(c) > 0.8 && blue(c) < 0.2, FileIO.load(fn))
            return [extrema(c -> c[2], cells)..., extrema(c -> c[1], cells)...]
        end
        z = zeros(4, 4)
        z[2, 1] = 1
        near(a, b) = all(abs.(a .- b) .<= 2)
        # a flipped axis looks as the mirrored data does on an axis which is not
        lims = (; xlims = (0, 8), ylims = (0, 8))
        @test near(red_box(4:7, 1:4, z; lims..., xflip = true), red_box(1:4, 1:4, reverse(z; dims = 2); lims...))
        @test near(red_box(1:4, 4:7, z; lims..., yflip = true), red_box(1:4, 1:4, reverse(z; dims = 1); lims...))
        # GR moves the image itself with a log axis
        lims = (; xlims = (0.5, 20), ylims = (-1, 9), xscale = :log10)
        @test near(
            red_box(1:5, 0.5:4.5, z; lims..., xflip = true),
            red_box(10 ./ reverse(1:5), 0.5:4.5, reverse(z; dims = 2); lims...),
        )
        # as it does an image, in the columns of the same cells
        img = map(v -> v == 1 ? RGB(1.0, 0, 0) : RGB(0.0, 0, 1), z)
        png(plot(4:7, 1:4, img; lims..., xflip = true), fn)
        columns = extrema(c -> c[2], findall(c -> red(c) > 0.8 && blue(c) < 0.2, FileIO.load(fn)))
        @test near(columns, red_box(3.5:7.5, 0.5:4.5, z; lims..., xflip = true)[1:2])
    end
end

@testset "GR keeps the dashes of a thick dashed line in its legend key (#4892)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), plot(1:10; ls = :dash, lw = 5, label = "a"))
        widths = [parse(Float64, m[1]) for m in eachmatch(r"stroke-width:([\d.]+);[^\"]*\"\s*stroke-dasharray", svg)]
        # the key is thinner than the line, as the dashes grow with the width
        @test length(widths) == 2 && minimum(widths) < maximum(widths)
    end
end

@testset "GR keeps the line style under an arrow (#4852)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), plot([0, 1], [0, 1]; arrow = true, ls = :dash, legend = false))
        dashed = [parse.(Float64, split(m[1], r"[ ,]+"; keepempty = false)) for m in eachmatch(r"stroke-dasharray=\"[^\"]*\" points=\"([^\"]*)\"", svg)]
        # only the line itself, not a second dashed shaft from the head
        @test count(p -> hypot(p[3] - p[1], p[4] - p[2]) > 1, dashed) == 1
    end
end

@testset "annotations of a polar plot are placed by angle and radius" begin
    polar(anns...) = plot([0, π], [1, 3]; proj = :polar, ylims = (1, 3), annotations = collect(anns), legend = false)
    with(:gr) do
        png(anns...) = sprint(show, MIME("image/png"), polar(anns...))
        # any angle at the lower radial limit is the center, and a full turn comes back to the same point
        @test png((0, 1, "text")) == png((π, 1, "text"))
        @test png((π / 2, 2, "text")) == png((5π / 2, 2, "text"))
        @test png((π / 2, 2, "text")) != png()
    end
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        pl = polar((π / 2, 2, "text"), ((0.1, 0.9), "relative"))
        plot!(pl, [π], [2]; series_annotations = ["series"])
        tex = sprint(show, MIME("application/x-tex"), pl)
        @test occursin("(axis cs:90.0,2", tex)
        @test occursin("(axis cs:180.0,2", tex)
        @test occursin("(axis cs:$(0.2π),2.8", tex)
    end
    with(:plotly) do
        pl = polar((π / 2, 2, text("text", :left, :top)), ((0.1, 0.9), "relative"))
        plot!(pl, [π], [2]; series_annotations = ["series"])
        traces = filter(t -> get(t, :mode, nothing) ≡ :text, PlotsBase.plotly_series(pl))
        @test [(only(t[:theta]), only(t[:r]), only(t[:text])) for t in traces] == [(90, 2, "text"), (180, 2, "series")]
        @test first(traces)[:textposition] == "bottom right"
        @test [a[:text] for a in PlotsBase.plotly_layout(pl)[:annotations]] == ["relative"]
    end
end

@testset "GR keeps the color of the outer circle of a polar plot" begin
    with(:gr) do
        # the many colors of the markers once took the color index of the circle
        pl = plot(scatter(1:20; marker_z = 1:20), plot(1:3; proj = :polar))
        @test occursin("#eeeeee", sprint(show, MIME("image/svg+xml"), pl))
    end
end

@testset "GR draws the polar axes over a polar heatmap (#5759)" begin
    with(:gr) do
        pl = heatmap(range(0, 2π, 10), 0:5, rand(6, 10); projection = :polar, colorbar = false)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        @test first(findlast("<polyline", svg)) > first(findfirst("<image", svg))
    end
end

@testset "GR keeps a polar heatmap within its radial limits" begin
    with(:gr) do
        θ, z = range(0, 2π, 9), [i + j for i in 1:6, j in 1:9]
        png(r, rows; kw...) = sprint(
            show, MIME("image/png"),
            heatmap(θ, r, z[rows, :]; proj = :polar, clims = (0, 15), colorbar = false, yticks = false, kw...)
        )
        # the cells outside the limits are left out
        @test png(1:6, 1:6; ylims = (2.5, 4.5)) == png(3:4, 3:4; ylims = (2.5, 4.5))
        # and the lower limit is at the center
        @test png(3:4, 3:4; ylims = (2.5, 4.5)) == png(1:2, 3:4; ylims = (0.5, 2.5))
    end
end

@testset "GR places the radii of a polar plot by their log on a log axis" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        θ = range(0, 1.5π, 4)
        # a plot of whole decades looks like the linear plot of their exponents
        function same(f, r, exponents; kw...)
            pl(r, lims, ticks; kw...) =
                f(r; proj = :polar, ylims = lims, yticks = (ticks, ["a", "b", "c"]), colorbar = false, kw...)
            return png(pl(r, (1, 100), [1, 10, 100]; yscale = :log10, kw...)) == png(pl(exponents, (0, 2), [0, 1, 2]; kw...))
        end
        for st in (:path, :scatter, :shape)
            @test same((r; kw...) -> plot(θ, r; seriestype = st, kw...), [1, 10, 100, 10], [0, 1, 2, 1])
        end
        # radii below the lower limit, and 0, are left out
        @test same((r; kw...) -> scatter(θ, r; kw...), [0.5, 10, 0, 100], [NaN, 1, NaN, 2])
        line(r; kw...) = plot(θ, r; kw...)
        @test same(line, [10, 100, 10, 100], [1, 2, 1, 2]; fillrange = 0)
        note(r; kw...) = plot(θ, r; annotations = (1.0, last(r), "note"), kw...)
        @test same(note, [1, 10, 100, 10], [0, 1, 2, 1])
        z = [i + j for i in 1:3, j in 1:4]
        for yflip in (false, true)
            @test same((r; kw...) -> heatmap(θ, r, z; kw...), [1, 10, 100], [0, 1, 2]; yflip)
            @test same((r; kw...) -> contour(θ, r, z; kw...), [1, 10, 100], [0, 1, 2]; yflip)
            @test same(line, [1, 10, 100, 10], [0, 1, 2, 1]; yflip)
        end
    end
end

@testset "`foreground_color_title` colors the title" begin
    titlecolor(; kw...) = RGB(PlotsBase.titlefont(plot(1:3; title = "t", kw...)[1]).color)
    @test titlecolor(foreground_color_title = :red) == colorant"red"
    @test titlecolor(foreground_color_title = :red, title_font_color = :green) == colorant"green"
    @test titlecolor(foreground_color_subplot = :blue) == colorant"blue"
end

@testset "GR shows step markers in the legend (#4928)" begin
    with(:gr) do
        for st in (:steppre, :stepmid, :steppost)
            pl = plot(1:3, [1 3; 2 2; 3 1]; seriestype = st, marker = :auto, markercolor = :red, label = ["A" "B"])
            svg = sprint(show, MIME("image/svg+xml"), pl)
            # Each series has three observations and one legend marker, with no markers at the bends.
            @test count(r"<circle[^>]* fill=\"#ff0000\"", svg) == 4
            @test count(r"<path[^>]* fill=\"#ff0000\"", svg) == 4
        end
    end
end

@testset "GR sets the widths of the axis lines and ticks (#1099, #4261)" begin
    with(:gr) do
        widths(; kw...) = [parse(Float64, m[1]) for m in eachmatch(r"stroke=\"#ff0000\"[^>]* stroke-width=\"([\d.]+)\"", sprint(show, MIME("image/svg+xml"), plot(1:2; foreground_color_border = :red, foreground_color_axis = :red, kw...)))]
        w = unique(widths())
        @test unique(widths(border_width = 3, tick_line_width = 3)) ≈ 3w
    end
end

@testset "GR sizes the legend markers by `legend_markersize` (#2655)" begin
    with(:gr) do
        radii(pl) = [parse(Float64, m[1]) for m in eachmatch(r"<circle[^>]* r=\"([\d.]+)\"", sprint(show, MIME("image/svg+xml"), pl))]
        r = radii(scatter(1:2; markersize = 20, label = "a", legend_markersize = 20))
        @test r[3] ≈ r[1] rtol = 0.05
        @test last(radii(scatter(1:2; markersize = 20, label = "a"))) < r[3] / 2  # from the legend font by default
        # a line caps the markers of its key unless their size is given
        line(; kw...) = last(radii(plot(1:2; marker = :circle, markersize = 20, label = "a", kw...)))
        @test line(legend_markersize = 20) ≈ r[3] && line() < r[3] / 2
        # a size given keeps the stroke of the series
        strokes = [parse(Float64, m[1]) for m in eachmatch(r"<circle[^>]* stroke-width=\"([\d.]+)\"", sprint(show, MIME("image/svg+xml"), scatter(1:2; markersize = 4, label = "a", legend_markersize = 20)))]
        @test allequal(strokes)
        # `:series` keeps the size of each series, so the keys tell them apart
        key_radii(lms) = radii(scatter([NaN NaN], [NaN NaN]; markersize = [10 5], label = ["a" "b"], legend_markersize = lms))
        ra, rb = key_radii(:series)
        @test ra ≈ 2rb rtol = 0.05
        @test ≈(key_radii(:auto)...; rtol = 0.1)
    end
end

@testset "GR draws the error bars of a series in its legend key (#2360)" begin
    with(:gr) do
        reds(label; kw...) = count("stroke:#ff0000", sprint(show, MIME("image/svg+xml"), plot(1:3; msc = :red, label, kw...)))
        for err in (:yerror, :xerror)
            @test reds("a"; err => 0.1) == reds(""; err => 0.1) + 3  # the bar and its caps
        end
    end
end

@testset "GR takes the width of the legend lines from `legend_linewidth` (#2655)" begin
    with(:gr) do
        # the stroke widths of the red polylines, the one of the series first
        function widths(; kw...)
            svg = sprint(show, MIME("image/svg+xml"), plot(1:2; label = "a", color = :red, kw...))
            return [parse(Float64, m[1]) for m in eachmatch(r"stroke:#ff0000;[^\"]*stroke-width:([\d.]+)", svg)]
        end
        w = widths(linewidth = 6, legend_linewidth = 6)
        @test length(w) == 2 && allequal(w)
        @test !allequal(widths(linewidth = 1, legend_linewidth = 6))
        @test last(widths(linewidth = 1, legend_linewidth = 6)) ≈ first(w)
        @test length(widths(legend_linewidth = 0)) == 1
        @test allequal(widths(linewidth = 6, legend_linewidth = :series))
        @test last(widths(linewidth = 6)) < first(w)  # capped by default
    end
end

@testset "GR colors marker_z on the scale of the colorbar (#4791)" begin
    with(:gr) do
        pl = scatter(1:3, 1:3; marker_z = [1, 10, 100], colorbar_scale = :log10, colorbar = false)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        fills = [plot_color(m[1]) for m in eachmatch(r"<circle[^>]* fill=\"(#[0-9a-f]{6})\"", svg)]
        # 10 lies halfway between 1 and 100 on a log scale
        c = PlotsBase.get_colorgradient(pl[1][1])[0.5]
        @test all(f -> abs(f(fills[2]) - f(c)) < 0.01, (red, green, blue))
    end
end

@testset "GR shows the fill of a ribbon in the legend when its line can't be seen (#3162)" begin
    with(:gr) do
        fills(la) = count(r"<path[^>]*fill=\"#808080\"", sprint(show, MIME("image/svg+xml"), plot(1:3; ribbon = 1, color = :gray, linealpha = la, label = "r")))
        @test fills(0) == fills(1) + 1
    end
end

@testset "GR draws one legend for twins at the same position (#2417)" begin
    with(:gr) do
        pl = plot(1:2; label = "a", legend_background_color = :red)
        plot!(twinx(pl), 2:3; label = "b", legend_background_color = :red)
        @test count(r"fill=\"#ff0000\"", sprint(show, MIME("image/svg+xml"), pl)) == 1
    end
end

@testset "GR draws no legend without entries" begin
    with(:gr) do
        svg(; kw...) = replace(sprint(show, MIME("image/svg+xml"), plot(1:3; legend_background_color = :red, kw...)), r"clip\d+" => "clip")
        @test !occursin("#ff0000", svg(; legend_column = 2))
        @test svg(; legend = :outerright) == svg(; legend = :none)
        @test occursin("#ff0000", svg(; legend_column = 2, label = "a"))
    end
end

@testset "GR draws a ribbon on a polar plot (#4041)" begin
    with(:gr) do
        pl = plot(range(0, 2π, 20), 2 .+ sin.(range(0, 2π, 20)); projection = :polar, ribbon = 0.5)
        @test sprint(show, MIME("image/svg+xml"), pl) isa String
    end
end

@testset "GR draws a polar plot unflipped after a flipped plot" begin
    with(:gr) do
        sprint(show, MIME("image/svg+xml"), plot(1:3; xflip = true, yflip = true))
        svg = sprint(show, MIME("image/svg+xml"), plot([0, π / 2], [1, 1]; projection = :polar))
        pts = match(r"<polyline[^>]*stroke:#0173b2[^>]* points=\"([\d.]+),([\d.]+) ([\d.]+),([\d.]+)", svg)
        x0, y0, x1, y1 = parse.(Float64, pts.captures)
        # θ = 0 lies right of the center, θ = π / 2 above it
        @test x0 > x1 && y0 > y1
    end
end

@testset "GR keeps a polar plot inside its radial limits" begin
    with(:gr) do
        png(args...; kw...) = sprint(show, MIME("image/png"), plot(args...; proj = :polar, legend = false, kw...))
        θ = 0:0.1:2π
        r = 1 .+ sin.(θ)
        above = ifelse.(r .< 0.5, NaN, r)
        lims = (; ylims = (0.5, 1.5))
        # below the lower limit a line has a gap, where it was mirrored through the center
        @test png(θ, r; lims...) == png(θ, above; lims...)
        @test png(θ, r; seriestype = :scatter, lims...) == png(θ, above; seriestype = :scatter, lims...)
        @test png(θ, -r; lims...) == png(θ .+ π, r; lims...)
        # a fill and a shape reach the center
        @test png(θ, r; fillrange = 0, lims...) == png(θ, r; fillrange = 0.5, lims...)
        @test png(Shape([0, 1, 2], [0, 1.4, 1]); lims...) == png(Shape([0, 1, 2], [0.5, 1.4, 1]); lims...)
        # nothing is drawn outside the outer circle
        @test png(θ, fill(1.2, length(θ)); ylims = (0, 1)) == png(θ, fill(3, length(θ)); ylims = (0, 1))
        # a shape isn't cut at the limits of the angle and radius, as it is drawn in other coordinates
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        x, y = [0.0, 0, -1], [0.0, -1, -1]
        @test GRExt.gr_clip_polygon(x, y, plot(1:3; proj = :polar, ylims = (2, 3))[1]) == (x, y)
    end
end

@testset "GR turns a polar plot by `theta_offset` (#4223), clockwise with `xflip` (#3396)" begin
    with(:gr) do
        for flip in (false, true)
            pl = plot([0, π / 2], [1, 1]; projection = :polar, theta_offset = π / 2, xflip = flip)
            svg = sprint(show, MIME("image/svg+xml"), pl)
            pts = match(r"<polyline[^>]*stroke:#0173b2[^>]* points=\"([\d.]+),([\d.]+) ([\d.]+),([\d.]+)", svg)
            x0, y0, x1, y1 = parse.(Float64, pts.captures)
            # θ = 0 lies above the center, θ = π / 2 left of it, or right of it clockwise
            @test (x0 > x1) == !flip && y0 < y1
        end
        # a heatmap turns with it, also past 2π
        z = zeros(2, 12)
        z[2, 1] = 1
        for (off, above) in ((π / 2, true), (3π / 2, false))
            fn = tempname() * ".png"
            png(heatmap(range(0, 2π, 13), 0:2, z; projection = :polar, theta_offset = off, colorbar = false), fn)
            img = FileIO.load(fn)
            hot = findall(c -> red(c) > 0.9 && green(c) > 0.9 && blue(c) < 0.8, img)
            rows = first.(Tuple.(hot))
            @test (sum(rows) / length(rows) < size(img, 1) / 2) == above
        end
        cols = map((false, true)) do flip
            fn = tempname() * ".png"
            pl = contourf(
                range(0, 2π, 25), 0:1, (t, r) -> float(t < π / 6); levels = [0, 0.5, 1], color = cgrad([:white, :red]),
                projection = :polar, theta_offset = π / 2, xflip = flip, colorbar = false,
            )
            png(pl, fn)
            hot = findall(c -> red(c) > 0.9 && green(c) < 0.3, FileIO.load(fn))
            sum(last.(Tuple.(hot))) / length(hot)
        end
        @test cols[1] < cols[2]
    end
end

@testset "Plotly and PythonPlot draw in the order of `z_order`" begin
    function reordered()
        pl = plot(1:3; label = "a")
        return plot!(pl, 3:-1:1; label = "b", z_order = :back)
    end
    with(:plotly) do
        @test [t[:name] for t in PlotsBase.Plotly.plotly_series(reordered())] == ["b", "a"]
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = reordered()
        show(devnull, MIME("image/png"), pl)
        a, b = [PythonPlot.PythonCall.pyconvert(Float64, l.get_zorder()) for l in pl[1].o.get_lines()]
        @test b < a
    end
end

@testset "GR draws the stroke of a marker without fill (#4616)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), scatter(1:5; markercolor = :transparent, markerstrokecolor = :red))
        @test count(r"stroke:#ff0000;[^\"]*stroke-opacity:1|stroke=\"#ff0000\" stroke-opacity=\"1\"", svg) == 5
    end
end

@testset "GR draws `markerstrokestyle` (#4877)" begin
    with(:gr) do
        dashes(style) = count("dasharray", sprint(show, MIME("image/svg+xml"), scatter(1:2; markerstrokestyle = style)))
        @test dashes(:solid) == 0
        @test dashes(:dash) > 0
    end
end

@testset "GR places an image on flipped axes (#4903)" begin
    with(:gr) do
        img = OffsetArrays.OffsetArray(fill(Gray(0), 3, 3), 100:102, 100:102)
        for (xflip, yflip) in Iterators.product((false, true), (false, true))
            corner = (xflip ? 102.5 : 99.5, yflip ? 99.5 : 102.5)  # top left of the image on screen
            pl = plot(img; xlim = (0, 150), ylim = (0, 150), xflip, yflip, legend = false)
            scatter!(pl, [corner[1]], [corner[2]])
            svg = sprint(show, MIME("image/svg+xml"), pl)
            x, y = parse.(Float64, match(r"<image[^>]*translate\(([\d.]+), ([\d.]+)\)", svg).captures)
            cx, cy = parse.(Float64, match(r"<circle[^>]* cx=\"([\d.]+)\" cy=\"([\d.]+)\"", svg).captures)
            @test isapprox([x, y], [cx, cy]; atol = 2)
        end
    end
end

@testset "GR mirrors the columns of an image with `xflip`" begin
    with(:gr) do
        img = [RGB(1, 0, 0) RGB(0, 1, 0) RGB(0, 0, 1); RGB(0, 0, 0) RGB(1, 1, 1) RGB(1, 1, 0)]
        png(pl) = sprint(show, MIME("image/png"), pl)
        kw = (framestyle = :none, legend = false)
        @test png(plot(img; xflip = true, kw...)) == png(plot(img[:, end:-1:1]; kw...))
    end
end

@testset "GR leaves room between the lines of a legend of math labels (#4787)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        dy(label) = begin
            pl = plot(1:2; label)
            PlotsBase.prepare_output(pl)
            GRExt.gr_get_legend_geometry(GRExt.GRViewport(0.0, 1.0, 0.0, 1.0), pl[1]).dy
        end
        @test dy(L"\Sigma_{11}^\textrm{IFG}") > 1.5dy("abc")
    end
end

@testset "GR aligns the legend title in the legend box (#3786)" begin
    with(:gr) do
        xs(tag) = [parse(Float64, m[1]) for m in eachmatch(r"([\d.]+)[ ,][\d.]+", tag)]
        gaps(title, halign) = begin
            svg = sprint(
                show, MIME("image/svg+xml"), plot(
                    [0 0]; labels = ["a long label" "b"], legend_title = title, legend_title_font_halign = halign,
                    legend_title_font_color = :red, legend_foreground_color = :blue,
                )
            )
            l, r = extrema(xs(match(r"<polyline[^>]*#0000ff[^>]*>", svg).match))
            tl, tr = extrema(Iterators.flatten(xs(m.match) for m in eachmatch(r"<path[^>]*#ff0000[^>]*>", svg)))
            tl - l, r - tr
        end
        (ll, lr), (rl, rr) = gaps("t", :left), gaps("t", :right)
        @test 0 < ll < lr && 0 < rr < rl
        @test ≈(gaps("t", :hcenter)...; rtol = 0.05)
        # a title wider than the entries sets the width of the box
        @test sum(gaps("a much wider legend title", :hcenter)) < (ll + lr) / 4
    end
end

@testset "GR legend keys stop growing with the plot at a size set by the legend font (#3851)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        span(size; kw...) = begin
            pl = plot(1:2; label = "a", size, kw...)
            PlotsBase.prepare_output(pl)
            maximum(size) * GRExt.gr_get_legend_geometry(GRExt.GRViewport(0.0, 1.0, 0.0, 1.0), pl[1]).span
        end
        @test span((1600, 400)) ≈ span((2400, 600))
        @test span((1600, 400); legend_font_size = 16) ≈ 2span((1600, 400))
        @test span((300, 200)) < span((1600, 400))
    end
end

@testset "GR fits rotated legend labels in the legend box (#3938)" begin
    with(:gr) do
        pl = plot(
            1:3; label = "a rather long label", legend = :outerleft, legend_font_rotation = 90,
            legend_font_color = :red, legend_foreground_color = :blue,
        )
        svg = sprint(show, MIME("image/svg+xml"), pl)
        extents(c) = begin
            p = [parse.(Float64, m.captures) for t in eachmatch(Regex("<(?:path|polyline)[^>]*$c[^>]*>"), svg) for m in eachmatch(r"([\d.]+)[ ,]([\d.]+)", t.match)]
            extrema(first.(p)), extrema(last.(p))
        end
        ((bx0, bx1), (by0, by1)), ((tx0, tx1), (ty0, ty1)) = extents("#0000ff"), extents("#ff0000")
        @test bx0 < tx0 < tx1 < bx1 && by0 < ty0 < ty1 < by1
        @test by0 > 0  # inside the canvas
    end
end

@testset "GR turns the legend keys by `legend_rotation` (#3938)" begin
    with(:gr) do
        polylines(svg, c) = [
            [parse.(Float64, m.captures) for m in eachmatch(r"([\d.]+),([\d.]+)", t.match)]
                for t in eachmatch(Regex("<polyline[^>]*$c[^>]*>"), svg)
        ]
        for θ in (0, 90)
            svg = sprint(show, MIME("image/svg+xml"), plot(1:3; label = "a", lc = :red, legend_rotation = θ, legend_foreground_color = :blue))
            key = only(filter(p -> length(p) == 2, polylines(svg, "#ff0000")))
            ((kx0, kx1), (ky0, ky1)), ((bx0, bx1), (by0, by1)) = map((key, only(polylines(svg, "#0000ff")))) do p
                extrema(first.(p)), extrema(last.(p))
            end
            @test θ == 0 ? ky0 == ky1 : kx0 == kx1
            @test bx0 < kx0 ≤ kx1 < bx1 && by0 < ky0 ≤ ky1 < by1
        end
    end
end

@testset "GR draws the guide of a 3d axis along it (#4413)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), surface(1:3, 1:3, (x, y) -> x + y; xguide = "a long x guide", xguidefontcolor = :red))
        pts = [parse.(Float64, m.captures) for t in eachmatch(r"<path[^>]*#ff0000[^>]*>", svg) for m in eachmatch(r"([\d.]+) ([\d.]+)", t.match)]
        (x0, x1), (y0, y1) = extrema(first.(pts)), extrema(last.(pts))
        @test y1 - y0 > 0.2(x1 - x0)  # slanted as the axis, where a level guide is as high as its letters
        # only logged with `--depwarn=yes`, as under `Pkg.test`
        @test_logs show(devnull, MIME("image/png"), plot(1:3, 1:3, 1:3; zguide = "z"))
    end
end

@testset "GR fades a gradient colorbar by the alpha of what it stands for" begin
    with(:gr) do
        # not svg, where GR leaves the alpha of the colorbar out
        png_(pl) = sprint(show, MIME("image/png"), pl)
        line(; kw...) = png_(plot(1:5; line_z = 1:5, legend = false, kw...))
        markers(; kw...) = png_(scatter(1:5; marker_z = 1:5, legend = false, kw...))
        # the fill alpha is not that of lines and markers
        @test line(fillalpha = 0.2) == line()
        @test markers(fillalpha = 0.2) == markers()
        # nothing but the colorbar is drawn here
        bare = (; markersize = 0, markerstrokewidth = 0)
        both = (; marker_z = 1:5, shape = :circle, linewidth = 0, bare...)
        @test line(linewidth = 0, linealpha = 0.2) != line(linewidth = 0)
        @test markers(; markeralpha = 0.2, bare...) != markers(; bare...)
        # hidden markers keep their colorbar
        @test markers(; markeralpha = 0, bare...) == markers(; bare...)
        # the gradient is that of the markers where a series has both
        @test line(; markeralpha = 0.2, both...) != line(; both...)
    end
end

@testset "GR points the ends of a colorbar (#2266)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        vp = GRExt.GRViewport(0.8, 0.83, 0.1, 0.5)
        body, low, high = GRExt.gr_cbar_ends(vp, false, true, true)
        # the tips are where the colorbar ended
        @test low[2] == (0.815, 0.1) && high[2] == (0.815, 0.5)
        @test body.ymin - 0.1 ≈ 0.5 - body.ymax ≈ 0.05 * (body.ymax - body.ymin)
        body, low, high = GRExt.gr_cbar_ends(vp, false, false, true)
        @test body.ymin == 0.1 && length(low) == 2 && length(high) == 3
        body, low, high = GRExt.gr_cbar_ends(GRExt.GRViewport(0.1, 0.5, 0.8, 0.83), true, true, false)
        @test low[2] == (0.1, 0.815) && body.xmax == 0.5 && length(high) == 2

        png_(pl) = sprint(show, MIME("image/png"), pl)
        z = reshape(1:25, 5, 5)
        for st in (heatmap, surface, contourf), side in (:right, :top)
            images = [png_(st(z; colorbar = side, colorbar_extend = e)) for e in (:neither, :min, :max, :both)]
            @test allunique(images)
            @test first(images) == png_(st(z; colorbar = side))
        end
        # by default at the ends which values go beyond
        for (clims, e) in ((1, 25) => :neither, (5, 25) => :min, (1, 20) => :max, (5, 20) => :both)
            @test png_(heatmap(z; clims)) == png_(heatmap(z; clims, colorbar_extend = e))
        end
        # the border follows the pointed ends
        border(; kw...) = begin
            pl = heatmap(z; colorbar_border_width = 2, colorbar_border_color = :red, kw...)
            m = match(r"stroke:#ff0000[^>]*points=\"([^\"]*)\"", sprint(show, MIME("image/svg+xml"), pl))
            length(split(m[1]))
        end
        for colorbar in (:right, :top)
            @test [border(; colorbar, colorbar_extend = e) for e in (:neither, :min, :max, :both)] == [5, 6, 6, 7]
        end
        # lines have no end colors
        @test png_(contour(z; colorbar_extend = :both)) == png_(contour(z))
        @test_throws ArgumentError png_(heatmap(z; colorbar_extend = :up))
    end
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotlyjs) do
        @test_logs (:warn, r"colorbar_extend not supported") match_mode = :any heatmap(rand(3, 3); colorbar_extend = :both)
    end
end

@testset "GR puts an outer legend beyond the colorbar on the same side" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        canvas = GRExt.GRViewport(0.0, 1.0, 0.0, 2 / 3)
        for side in (:right, :left, :top, :bottom)
            pl = scatter(1:10; marker_z = 1:10, label = "a", legend = Symbol(:outer, side), colorbar = side, colorbar_title = "z")
            PlotsBase.prepare_output(pl)
            sp = pl[1]
            vp, leg = GRExt.gr_plotarea_viewport(sp, 600PlotsBase.px, 400PlotsBase.px, canvas)
            cb = GRExt.gr_set_viewport_cmap(sp, vp)
            x, y = GRExt.gr_legend_pos(sp, leg, vp)
            side ≡ :right && @test x - leg.space - leg.span > cb.xmax
            side ≡ :left && @test x + leg.textw < cb.xmin
            side ≡ :top && @test y - leg.bottom > cb.ymax
            side ≡ :bottom && @test y + leg.top < cb.ymin
        end
    end
end

@testset "GR places legends and colorbar titles on each side" begin
    with(:gr) do
        svg(pl) = sprint(show, MIME("image/svg+xml"), pl)
        # the center of what is drawn in a color, in svg coordinates where y grows downwards
        center(s, color) = begin
            pts = [
                parse.(Float64, m.captures) for t in eachmatch(Regex("<(?:path|polyline)[^>]*$color[^>]*>"), s)
                    for m in eachmatch(r"([\d.]+)[ ,]([\d.]+)", t.match)
            ]
            sum(extrema(first.(pts))) / 2, sum(extrema(last.(pts))) / 2
        end
        legend(lp; kw...) = center(svg(plot(1:3; label = "a", legend = lp, legend_foreground_color = :blue, kw...)), "#0000ff")
        (x45, y45), (x225, y225) = legend(45), legend(225)
        @test x45 > x225 && y45 < y225
        @test first(legend((0, :outer))) > first(legend(0))
        @test first(legend((180, :outer))) < first(legend(180))
        @test last(legend((90, :outer))) < last(legend(90))
        @test last(legend((270, :outer))) > last(legend(270))

        inline(; kw...) = center(svg(plot(1:3; label = "a", legend = :inline, legend_font_color = :red, kw...)), "#ff0000")
        @test first(inline(ymirror = true)) < first(inline())

        title(side) = center(svg(heatmap(rand(3, 3); colorbar = side, colorbar_title = "t", colorbar_titlefontcolor = :red, title = "p")), "#ff0000")
        @test first(title(:left)) < first(title(:right))
        @test last(title(:top)) < last(title(:bottom))

        @test occursin("<pattern", svg(plot(1:3; fillrange = 0, fillstyle = :/)))
        @test_throws DomainError svg(heatmap([0 -1; -2 -3]; colorbar_scale = :log10))
    end
end

@testset "PythonPlot draws hexbins, 3d contours, native ticks and a vector of markers" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        drawn(pl) = (show(IOBuffer(), MIME("image/png"), pl); first(pl[1][1][:serieshandle]))
        pytype(h) = string(PythonPlot.pytype(h))
        @test occursin("PolyCollection", pytype(drawn(plot(sin.(1:200), cos.(1:200); seriestype = :hexbin))))
        r = -1:0.2:1
        @test occursin("ContourSet", pytype(drawn(plot(r, r, (x, y) -> x * y; seriestype = :contour3d))))
        pl = plot(1:3; ticks = :native)
        drawn(pl)
        @test length(PythonPlot.pyconvert(Vector{Float64}, pl[1].o.get_xticks())) > 3
        pl = plot(1:3; xticks = :native, xformatter = x -> "v$x", yticks = :native, yformatter = :plain)
        drawn(pl)
        fmt = pl[1].o.get_xaxis().get_major_formatter()
        @test PythonPlot.pyconvert(Vector{String}, fmt.format_ticks([1, 2])) == ["v1.0", "v2.0"]
        fmt = pl[1].o.get_yaxis().get_major_formatter()
        @test !PythonPlot.pyconvert(Bool, fmt._scientific)
        days = Date(2020):Day(1):Date(2020, 1, 3)
        pl = plot(days, 1:3; xticks = :native, xformatter = d -> "d$(day(d))", yformatter = :scientific, yticks = :native)
        drawn(pl)
        fmt = pl[1].o.get_xaxis().get_major_formatter()
        x = Dates.value(Date(2020, 1, 2))
        @test PythonPlot.pyconvert(Vector{String}, fmt.format_ticks([x])) == ["d2"]
        @test PythonPlot.pyconvert(Vector{Int}, pl[1].o.get_yaxis().get_major_formatter()._powerlimits) == [0, 0]
        # only the first of the markers, a square of 5 vertices
        @test PythonPlot.pylen(drawn(scatter(1:3; markershape = [:rect, :circle, :x])).get_paths()[0].vertices) == 5
    end
end

@testset "UnicodePlots draws plot_xlabel and plot_ylabel next to a layout" begin
    haskey(TEST_BACKENDS, :UnicodePlots) && with(:unicodeplots) do
        pl = plot(plot(1:2), plot(1:2); plot_title = "TTT", plot_xlabel = "XXX", plot_ylabel = "YYY")
        lines = split(sprint(show, MIME("text/plain"), pl), '\n')
        @test contains(first(lines), "YYY") && contains(first(lines), "TTT")
        @test contains(last(lines), "XXX")
        @test count("┌", join(lines)) == 2  # no frame around the labels
        @test allequal(length, lines)
    end
end

@testset "attributes which a backend ignores warn" begin
    for (pkg, be) in ((:GR, :gr), (:PythonPlot, :pythonplot))
        haskey(TEST_BACKENDS, pkg) && with(be) do
            for kw in ((orientation = :h,), (polar = true,))
                empty!(PlotsBase._already_warned)
                @test_logs (:warn, r"neither an attribute") match_mode = :any bar(1:3; kw...)
            end
        end
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for kw in ((bar_edges = true,), (bar_position = :stack,))
            empty!(PlotsBase._already_warned)
            @test_logs (:warn, r"not supported") match_mode = :any bar(1:3; kw...)
        end
    end
end

@testset "UnicodePlots refuses a nested layout" begin
    haskey(TEST_BACKENDS, :UnicodePlots) && with(:unicodeplots) do
        @test_throws "nested layout" show(devnull, plot(plot(1:2), plot(plot(1:2), plot(1:2))))
    end
end

@testset "GR shows a plot inline in the terminal" begin
    with(:gr) do
        out = mktemp() do path, io
            redirect_stdout(() -> PlotsBase._display(plot(1:3; display_type = :inline)), io)
            flush(io)
            read(path, String)
        end
        @test startswith(out, "\e]1337;File=inline=1;")
        @test startswith(String(PlotsBase.Base64.base64decode(match(r":([^:]+)\a", out)[1])), "%PDF")
    end
end

@testset "Plotly colors the axis lines with `foreground_color_border`" begin
    with(:plotly) do
        pl = plot(1:3; framestyle = :box, foreground_color_border = :red)
        layout = PlotsBase.Plotly.plotly_layout(pl)
        @test layout[:xaxis][:linecolor] == layout[:yaxis][:linecolor] == "rgba(255, 0, 0, 1.000)"
    end
end

@testset "Plotly draws a volume (#3194)" begin
    with(:plotly) do
        pl = plot(collect(reshape(1:24, 2, 3, 4)), (0, 1), (0, 2), (0, 3))
        trace = only(PlotsBase.Plotly.plotly_series(pl))
        @test trace[:type] == "volume"
        @test trace[:x][1:13] == [fill(0, 12); 1]
        @test trace[:y][1:5] == [0, 0, 0, 0, 1]
        @test trace[:z][1:5] == [0, 1, 2, 3, 0]
        @test trace[:value][1:5] == [1, 7, 13, 19, 3]
        @test !trace[:showlegend] && !trace[:showscale]
        @test PlotsBase.xlims(pl) == (0, 1)
        thin = plot(rand(1, 3, 4); seriestype = :volume)
        @test only(PlotsBase.Plotly.plotly_series(thin))[:x] == zeros(12)
    end
end

@testset "GR draws a volume (#4689)" begin
    with(:gr) do
        svg(v...) = sprint(show, MIME("image/svg+xml"), plot(v...; seriestype = :volume))
        @test occursin("<image", svg(rand(8, 8, 8)))
        @test occursin("<image", svg(rand(Float32, 8, 8, 8)))
        @test occursin("<image", svg(rand(1:5, 8, 8, 8)))
        @test occursin("<image", svg(rand(8, 8, 8), 1:8, 1:8, 1:8))
    end
end

@testset "contour lines with a label of their own join the legend (#4187)" begin
    with(:gr) do
        r = -1:0.5:1
        f(x, y) = x * y
        series(; kw...) = contour(r, r, f; kw...)[1][1]
        @test PlotsBase.should_add_to_legend(series(label = "line"))
        @test !PlotsBase.should_add_to_legend(series())
        @test !PlotsBase.should_add_to_legend(contourf(r, r, f; label = "fill")[1][1])
        s = series(levels = [0.2], label = "line")
        clims = PlotsBase.get_clims(s[:subplot], s)
        @test PlotsBase.contour_key_color(s, clims) == get(s[:linecolor], 0.2, clims)
        @test PlotsBase.contour_key_color(series(color = :red), clims) == RGBA(1, 0, 0, 1)
    end
end

@testset "GR draws the contour lines of a grid that is not rectangular (#4405)" begin
    with(:gr) do
        x = [i / 4 for j in 0:4, i in 0:4]
        y = [j / 4 * (1 - x / 2) for (j, x) in zip(repeat(0:4, 1, 5), x)]
        z = x .^ 2 .+ y .^ 2
        lines(pl) = count("<polyline", sprint(show, MIME("image/svg+xml"), pl))
        svg = sprint(show, MIME("image/svg+xml"), contour(x, y, z; linealpha = 0.2, levels = 4, colorbar = false, framestyle = :none, grid = false))
        @test unique(m[1] for m in eachmatch(r"<polyline[^>]*stroke-opacity:([\d.]+)", svg)) == ["0.2"]
        @test lines(contour(x, y, z; levels = 4)) > lines(contour(x, y, z; levels = 1))
        @test lines(contourf(x, y, z; levels = 4)) > lines(contourf(x, y, z; levels = 1))
    end
end

@testset "GR draws the next plot after one that threw while drawing" begin
    with(:gr) do
        @test_throws DomainError sprint(show, MIME("image/svg+xml"), heatmap([-1 -2; -3 -4]; colorbar_scale = :log10))
        @test occursin("<svg", sprint(show, MIME("image/svg+xml"), plot(1:3)))
    end
end

@testset "GR draws a polar contour inside the disk (#5760)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        θ, r = range(0, 2π, 40), range(0, 10, 20)
        xs, _, zs = GRExt.gr_polar_contour_grid(θ, r, [ρ for _ in θ, ρ in r], (0, 10), 51)
        @test zs[26, 26] ≈ 0 atol = 1.0e-8  # center
        @test zs[26, 51] ≈ 10 atol = 0.2  # θ = π / 2, on the rim
        @test isnan(zs[1, 1])  # corner of the square, outside the disk
        @test isnan(GRExt.gr_polar_contour_grid(θ, r, [ρ for _ in θ, ρ in r], (2, 8), 51)[3][6, 6])  # ylims narrower than the data
        pl = contourf(θ, r, (a, b) -> b; projection = :polar)
        @test occursin("<svg", sprint(show, MIME("image/svg+xml"), pl))
    end
end

@testset "GR draws the bars of a polar histogram around the center (#1952)" begin
    with(:gr) do
        pl = bar([π], [1]; projection = :polar, legend = false)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        fill = match(r"<path[^>]* d=\"([^\"]*)\"[^>]* fill=\"#0173b2\"", svg)[1]
        xs = [parse(Float64, m[1]) for m in eachmatch(r"[ML]\s*([-\d.e]+)", fill)]
        # the bar points to the left of the center, which is about half of the 2400 wide canvas
        @test maximum(xs) < 1300
    end
end

@testset "GR draws a surface of a single color" begin
    with(:gr) do
        for c in (:red, RGBA(0, 0, 1, 0.5))
            @test sprint(show, MIME("image/png"), surface(rand(3, 4); fillcolor = c)) isa String
        end
    end
end

@testset "GR keeps the corners of a shape reaching below a log axis (#5445)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        pl = plot(Shape([0, 2, 2, 0], [-1, -1, 5, 5]); yscale = :log10, ylims = (1, 10))
        PlotsBase.prepare_output(pl)
        x, y = GRExt.gr_clip_polygon([0, 2, 2, 0, 0], [-1, -1, 5, 5, -1], pl[1])
        @test all(>(0), y) && minimum(y) < 1 && maximum(y) ≈ 5
        @test extrema(x) == (0, 2)
    end
end

@testset "GR allocates little for each shape" begin
    with(:gr) do
        shapes(n) = plot([Shape([i, i + 1, i + 1], [0, 0, 1]) for i in 1:n])
        draw(pl) = show(devnull, MIME("image/svg+xml"), pl)
        a, b = map((100, 200)) do n
            pl = shapes(n)
            draw(pl)
            @allocations draw(pl)
        end
        @test (b - a) / 100 < 100
    end
end

@testset "`lighting = false` draws a surface in the colors of its gradient (#4790)" begin
    reds(pl) = (fn = tempname() * ".png"; png(pl, fn); filter(c -> red(c) > 0.5 && green(c) < 0.5, vec(load(fn))))
    flat(x, y, z = (x, y) -> sin(x) * sin(y); kw...) = surface(x, y, z; color = cgrad([:red, :red]), colorbar = false, kw...)
    r = -3:0.1:3
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        defaults = (0.2f0, 0.8f0, 0.7f0, 128.0f0)
        reds(flat(r, r))  # the first image drawn differs in shading
        shaded = reds(flat(r, r))
        @test any(c -> red(c) < 1, shaded)
        try
            @test all(c -> red(c) == 1 && green(c) == 0, reds(flat(r, r; lighting = false)))
            @test GR.gr3.getlightparameters() == defaults
            @test reds(flat(r, r)) == shaded
            # lights set by the user are kept
            GR.gr3.setlightparameters(0.6, 0, 0, 1)
            @test all(c -> red(c) == 1, reds(flat(r, r; lighting = false)))
            @test GR.gr3.getlightparameters() == (0.6f0, 0.0f0, 0.0f0, 1.0f0)
        finally
            ccall(GR.Libdl.dlsym(GR.libGR3_handle[], :gr3_setdefaultlightparameters), Cvoid, ())
        end
    end
    # PythonPlot shades a surface colored by a `fill_z` of its own only
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        c = RGB(0.6, 0.4, 0.2)
        function facecolors(; kw...)
            pl = surface(r, r, (x, y) -> x + y; fill_z = [sin(x) * sin(y) for y in r, x in r], color = cgrad([c, c]), kw...)
            show(IOBuffer(), MIME("image/png"), pl)
            return PythonPlot.pyconvert(Matrix{Float64}, first(pl[1][1][:serieshandle]).get_facecolor())
        end
        unlit(colors) = all(row -> isapprox(row, [0.6, 0.4, 0.2, 1]; atol = 0.01), eachrow(colors))
        @test unlit(facecolors(lighting = false))
        @test !unlit(facecolors())
    end
end

@testset "GR draws a surface on log axes (#4969)" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        kw = (; framestyle = :none, ticks = false, grid = false, colorbar = false, legend = false)
        x, y = [0.0, 1, 2, 3], [1.0, 2, 3, 4, 5]
        z = [a + 2b + 1 for b in y, a in x]
        png(surface(x, y, z; kw...))  # the first image drawn differs in shading
        plain = png(surface(x, y, z; kw...))
        @test png(surface(10 .^ x, y, z; xscale = :log10, kw...)) == plain
        @test png(surface(x, 10 .^ y, z; yscale = :log10, kw...)) == plain
        @test png(surface(x, y, 10 .^ z; zscale = :log10, colorbar_scale = :log10, kw...)) == plain
        @test png(surface(10 .^ x, y, z; kw...)) != plain
        r, θ = range(0, 1, 5), range(0, 2π, 9)
        X, Y = r .* cos.(θ'), r .* sin.(θ')
        Z = X .^ 2 .- Y .^ 2 .+ 2
        plain = png(surface(X, Y, Z; kw...))
        @test png(surface(X, Y, 10 .^ Z; zscale = :log10, colorbar_scale = :log10, kw...)) == plain
        @test png(surface(X, Y, 10 .^ Z; zscale = :log10, kw...)) != plain
    end
end

@testset "GR leaves the cells touching nonpositive values out of a surface on log axes" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        kw = (; framestyle = :none, ticks = false, grid = false, colorbar = false, legend = false)
        x, y = 0:0.5:3, 1:3
        for st in (surface, wireframe)
            pl = st(x, y, (a, b) -> a + b; xscale = :log10, kw...)
            @test pl[1][:xaxis][:extrema].emin == 0.5
            @test png(pl) != png(st(x, y, (a, b) -> NaN; xscale = :log10, kw...))
        end
        pl = surface(1:3, 1:3, (a, b) -> a + b - 3; zscale = :log10, kw...)
        @test pl[1][:zaxis][:extrema].emin == 1
        @test png(pl) != png(surface(1:3, 1:3, (a, b) -> NaN; zscale = :log10, kw...))
    end
end

@testset "PythonPlot sizes the margins of native ticks by the labels drawn" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        area(; kw...) = (pl = plot(1:3, 1000 .* (1:3); kw...); show(devnull, MIME("image/png"), pl); PlotsBase.plotarea(pl[1]))
        for kw in ((;), (xscale = :log10,), (xflip = true, yflip = true))
            bb, native = area(; kw...), area(; xticks = :native, yticks = :native, kw...)
            @test PlotsBase.width(native) > 0.9PlotsBase.width(bb)
            @test PlotsBase.height(native) > 0.9PlotsBase.height(bb)
        end
        # the offset above the y axis needs room too
        pl = plot(1.0e7 .* (1:3); yticks = :native)
        show(devnull, MIME("image/png"), pl)
        offset = pl[1].o.yaxis.get_offset_text().get_window_extent()
        @test PythonPlot.pyconvert(Float64, offset.y1) <= PythonPlot.pyconvert(Float64, pl[1].o.figure.bbox.y1)
    end
end

@testset "PythonPlot keeps a colorbar off the tick labels, guides and title" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        ext = Base.get_extension(PlotsBase, :PythonPlotExt)
        for (side, clear) in (
                :left => (c, ax) -> PlotsBase.right(c) ≤ PlotsBase.left(ext._py_bbox_axis(ax, :y)),
                :top => (c, ax) -> PlotsBase.bottom(c) ≤ PlotsBase.top(ext._py_bbox_title(ax)),
                :bottom => (c, ax) -> PlotsBase.top(c) ≥ PlotsBase.bottom(ext._py_bbox_axis(ax, :x)),
            )
            pl = heatmap([1 2; 3 4]; colorbar = side, title = "t", xlabel = "x", ylabel = "y")
            PlotsBase.prepare_output(pl)
            cax = pl[1][:cbar_handle].ax
            @test clear(ext._py_bbox(cax) + ext._py_bbox_axis(cax, :x) + ext._py_bbox_axis(cax, :y), pl[1].o)
        end
    end
end

@testset "PythonPlot puts the title over the top axis of a twin" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        ext = Base.get_extension(PlotsBase, :PythonPlotExt)
        pl = plot(1:3; title = "t", title_loc = :left)
        plot!(twiny(pl), 1:3; xguide = "x2")
        PlotsBase.prepare_output(pl)
        @test PlotsBase.bottom(ext._py_bbox_title(pl[1].o)) ≤ PlotsBase.top(ext._py_bbox_axis(pl[2].o, :x))
    end
end

@testset "PythonPlot lets matplotlib place a `:best` legend (#4725)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function loc(; kw...)
            pl = plot(1:2; label = "a", kw...)
            PlotsBase.prepare_output(pl)
            return PythonPlot.pyconvert(Int, pl[1].o.get_legend()._loc)
        end
        @test loc() == 0  # matplotlib's "best"
        @test loc(legend = :topright) == 1
    end
end

@testset "PythonPlot keeps an outer legend off the title, tick labels and guides" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        ext = Base.get_extension(PlotsBase, :PythonPlotExt)
        for (pos, clear) in (
                :outertop => (l, ax) -> PlotsBase.bottom(l) ≤ PlotsBase.top(ext._py_bbox_title(ax)),
                :outerbottom => (l, ax) -> PlotsBase.top(l) ≥ PlotsBase.bottom(ext._py_bbox_axis(ax, :x)),
                :outerleft => (l, ax) -> PlotsBase.right(l) ≤ PlotsBase.left(ext._py_bbox_axis(ax, :y)),
            )
            pl = plot(1:2; label = "a", legend = pos, title = "t", xlabel = "x", ylabel = "y")
            PlotsBase.prepare_output(pl)
            @test clear(ext._py_bbox_legend(pl[1].o), pl[1].o)
        end
    end
end

@testset "GR keeps the tick labels of a 3d axis off it when x and y span different ranges" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        t = range(0, 3, 20)
        plain = png(path3d(t, t, t; xlims = (0, 3), xticks = 0:3))
        @test png(path3d(1000t, t, t; xlims = (0, 3000), xticks = (0:1000:3000, string.(0:3)))) == plain
    end
end

@testset "GR puts the title above an outer top legend" begin
    with(:gr) do
        fn = tempname() * ".png"
        pl = plot(1:2; label = "a", legend = :outertop, title = "title", title_font_color = :red, legend_foreground_color = :blue)
        png(pl, fn)
        img = load(fn)
        rows(f) = unique(first.(Tuple.(findall(f, img))))
        title = rows(c -> red(c) > 0.8 && green(c) < 0.3 && blue(c) < 0.3)
        frame = rows(c -> blue(c) > 0.8 && red(c) < 0.3 && green(c) < 0.3)
        @test maximum(title) < minimum(frame)
    end
end

@testset "GR draws a wireframe in its line color" begin
    with(:gr) do
        fn = tempname() * ".png"
        png(wireframe(1:3, 1:3, [1 2 3; 2 3 4; 3 4 5]; linecolor = :red, linewidth = 3, framestyle = :none), fn)
        @test any(c -> red(c) > 0.9 && green(c) < 0.1 && blue(c) < 0.1, load(fn))
    end
end

@testset "GR places the ticks of 3d log axes" begin
    with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        axkw(nt, letters...) = (Symbol(l, k) => v for l in letters for (k, v) in pairs(nt))
        lin = (; lims = (0, 3), ticks = 0:3, formatter = v -> string(round(Int, v)))
        lg = (; scale = :log10, lims = (1, 1000), ticks = 10.0 .^ (0:3), formatter = v -> string(round(Int, log10(v))))
        t = range(0, 3, 20)
        plain = png(path3d(t, t, t; axkw(lin, :x, :y, :z)...))
        @test png(path3d(t, t, 10 .^ t; axkw(lin, :x, :y)..., axkw(lg, :z)...)) == plain
        @test png(path3d(10 .^ t, 10 .^ t, t; axkw(lg, :x, :y)..., axkw(lin, :z)...)) == plain
    end
end

@testset "GR puts the series annotations of a 3d plot at their points" begin
    with(:gr) do
        function svg(ann)
            pl = scatter3d([0, 1, 0], [0, 0, 1], [0, 1, 2]; series_annotations = ann, legend = false, framestyle = :none, grid = false)
            return replace(sprint(show, MIME("image/svg+xml"), pl), r"clip-path=\"url\(#clip\d+\)\" " => "")
        end
        starts(s) = [parse.(Float64, (m[1], m[2])) for m in eachmatch(r"<path d=\"M(-?[\d.]+) (-?[\d.]+)", s)]
        a = svg(["A", "B", "C"])
        labels = setdiff(starts(a), starts(svg(nothing)))
        markers = [parse.(Float64, (m[1], m[2])) for m in eachmatch(r"<circle cx=\"([\d.]+)\" cy=\"([\d.]+)\"", a)]
        @test length(labels) == 3
        @test all(l -> minimum(c -> hypot((l .- c)...), markers) < 100, labels)
    end
end

@testset "GR draws shape markers in 3d" begin
    with(:gr) do
        function red_pixels(marker)
            fn = tempname() * ".png"
            png(scatter3d([1, 3], [1, 3], [1, 3]; marker, mc = :red, msw = 0, ms = 10, lims = (0, 4), framestyle = :none, legend = false), fn)
            return Tuple.(findall(c -> red(c) > 0.9 && green(c) < 0.1, load(fn)))
        end
        center(px) = map(i -> sum(extrema(getindex.(px, i))) / 2, (1, 2))
        circle, tri = red_pixels(:circle), red_pixels(Shape([(-1, -1), (1, -1), (0, 1)]))
        @test !isempty(tri)
        @test all(abs.(center(tri) .- center(circle)) .≤ 2)
    end
end

@testset "PythonPlot keeps the colorbar of a 3D plot clear of an outer legend" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        # (x0, y0, x1, y1) in pixels, from the bottom left
        extents(bbox) = PythonPlot.pyconvert(Vector{Float64}, bbox.extents)
        for (position, title) in ((:outerright, ""), (:outertopright, ""), (:outerbottomright, "value"))
            pl = scatter3d(1:5, 1:5, 1:5; marker_z = 1:5, label = "a", colorbar_title = title, legend = position)
            sprint(show, MIME("image/png"), pl)
            leg = extents(pl[1].o.get_legend().get_window_extent())
            cb = extents(pl[1].attr[:cbar_handle].ax.get_tightbbox())
            @test leg[1] ≥ cb[3]
        end
    end
end

@testset "PythonPlot keeps the colorbar labels of a 3d plot inside the figure" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        extents(bbox) = PythonPlot.pyconvert(Vector{Float64}, bbox.extents)
        for title in ("", "value")
            pl = surface(1:3, 1:3, (x, y) -> -0.25x * y; colorbar_title = title)
            sprint(show, MIME("image/png"), pl)
            cb = pl[1].attr[:cbar_handle].ax
            texts = (cb.get_yticklabels()..., cb.yaxis.label)
            @test all(t -> extents(t.get_window_extent())[3] ≤ extents(pl.o.bbox)[3], texts)
        end
    end
end

@testset "PythonPlot colors and frames the panes of a 3d plot (#1930)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        rgba(c) = PythonPlot.pyconvert(Vector{Float64}, c)
        pl = surface(1:3, 1:3, *; background_color_inside = :red, framestyle = :box, foreground_color_axis = :blue)
        PlotsBase.prepare_output(pl)
        pane = pl[1].o.xaxis.pane
        @test rgba(pane.get_facecolor()) == [1, 0, 0, 1]
        @test rgba(pane.get_edgecolor()) == [0, 0, 1, 1]
        pl = surface(1:3, 1:3, *; background_color_inside = :red)
        PlotsBase.prepare_output(pl)
        @test rgba(pl[1].o.xaxis.pane.get_edgecolor()) == [1, 0, 0, 1]
    end
end

@testset "PythonPlot leaves the guide position of a 3d axis to matplotlib" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = scatter3d(1:3, 1:3, 1:3; yguide = "y", yguideposition = :right)
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(String, pl[1].o.yaxis.get_label().get_text()) == "y"
    end
end

@testset "GR keeps room for tick labels at the ends of the axes (#3223)" begin
    with(:gr) do
        minpad(lim) = begin
            pl = plot(1:10; xlims = lim, ylims = lim, tickfontsize = 30)
            PlotsBase.prepare_output(pl)
            PlotsBase._update_min_padding!(pl[1])
        end
        wide, narrow = minpad((0, 10)), minpad((0, 9.5))
        # the right and top ends hold the labels `10`
        @test wide[3] > narrow[3]
        @test wide[2] > narrow[2]
    end
end

@testset "GR draws a long tick label next to the edge of the figure whole" begin
    with(:gr) do
        png(ticks...; labels = ["a rather long tick label"]) = sprint(
            show, MIME("image/png"),
            plot(1:100; xlims = (0, 103), xticks = (collect(ticks), labels), tick_direction = :none, grid = false)
        )
        # a label cut off by the edge is pushed inwards, so both of these end up in the same place
        @test png(99) == png(100)
        # unless that would run into its neighbor
        labels = fill("a rather long tick label", 2)
        @test png(75, 99; labels) != png(75, 100; labels)
    end
end
@testset "GR draws several scripts and symbols in a text (#3936)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        width(s) = first(GRExt.gr_text_size(s))
        @test width("\\mu_1 = 1, \\mu_2 = 2") > width("\\mu_1 = 1")
        @test width("\\mu_1 = 1, \\mu_2 = 2") ≈ width("\\mu_{1} = 1, \\mu_{2} = 2")
        @test width("\\alpha^1 \\beta^2") > 0
    end
end

@testset "GR draws a surface of matrices as one of vectors (#4794)" begin
    with(:gr) do
        xs, ys = range(-2, 2, 21), [-3, -1, 0, 1, 3]
        z = [x^2 - y for x in xs, y in ys]
        render(args...) = sprint(show, MIME("image/png"), surface(args...; camera = (30, 30)))
        render(xs, ys, z')  # the first gr3 render of a process differs from later ones
        @test render([x for x in xs, _ in ys], [y for _ in xs, y in ys], z) == render(xs, ys, z')
        # a curvilinear grid, whose points meet at the center, is drawn one cell at a time
        r, θ = range(0, 1, 5), range(0, 2π, 9)
        X, Y = r .* cos.(θ'), r .* sin.(θ')
        paths(z) = count("<path", sprint(show, MIME("image/svg+xml"), surface(X, Y, z; zlims = (-1, 1), clims = (-1, 1))))
        @test paths(X .^ 2 .- Y .^ 2) - paths(fill(NaN, size(X))) == 4 * 8
    end
end

@testset "GR draws a surface standing at a constant x or y (#5447)" begin
    with(:gr) do
        t, c, z = [j for i in 1:2, j in 1:5], fill(7, 2, 5), [i == 1 ? 0 : j for i in 1:2, j in 1:5]
        svg(x, y, z; kw...) =
            sprint(show, MIME("image/svg+xml"), surface(x, y, z; zlims = (0, 5), clims = (0, 5), kw...))
        paths(x, y, z; kw...) = count("<path", svg(x, y, z; kw...))
        for (x, y) in ((t, c), (c, t)), fillalpha in (0.5, 1)
            @test paths(x, y, z; fillalpha) - paths(x, y, fill(NaN, 2, 5); fillalpha = 0.5) == 4
        end
    end
end

@testset "`marker_z` left out of the colorbar is colored by its own range" begin
    pl = scatter(1:3; marker_z = 1:3, colorbar_entry = false)
    series = pl[1][1]
    @test PlotsBase.get_markercolor(series, 1) != PlotsBase.get_markercolor(series, 3)
    for (pkg, be, mime) in ((:PythonPlot, :pythonplot, "application/pdf"), (:PGFPlotsX, :pgfplotsx, "application/x-tex"))
        haskey(TEST_BACKENDS, pkg) && with(be) do
            pl = scatter(1:3; marker_z = 1:3, colorbar_entry = false)
            @test !isempty(sprint(show, MIME(mime), pl))
        end
    end
end

@testset "GR colors a series left out of the colorbar by its own range (#1669)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        pl = heatmap([1 2; 3 4] .+ 10; colorbar_entry = false)
        heatmap!(pl, [1 2; 3 4] ./ 4; clims = (0, 1))
        @test GRExt.gr_clims(pl[1], pl[1][1]) == (11, 14)
        @test GRExt.gr_clims(pl[1], pl[1][2]) == (0, 1)
        pl = heatmap(fill(3, 2, 2); colorbar_entry = false)
        heatmap!(pl, [1 2; 3 4] ./ 4; clims = (0, 1))
        @test GRExt.gr_clims(pl[1], pl[1][1]) == (0, 3)  # a flat range is widened
    end
end

@testset "GR measures the colorbar tick labels it draws" begin
    with(:gr) do
        ext = Base.get_extension(PlotsBase, :GRExt)
        labels(; kw...) = last(ext.gr_cbar_drawn_ticks(heatmap(rand(2, 2); kw...)[1]))
        @test labels(clims = (0, 2)) == ["0.00", "0.25", "0.50", "0.75", "1.00", "1.25", "1.50", "1.75", "2.00"]
        @test labels(clims = (0, 2), colorbar_ticks = 0:1) == ["0", "1"]
        @test labels(clims = (0, 10)) == string.(0:10)
        extent(; kw...) = ext.gr_cbar_labels_extent(heatmap(rand(2, 2); clims = (0, 2), kw...)[1])
        @test extent() > extent(colorbar_ticks = 0:0.5:2)
    end
end

@testset "GR draws the colorbar tick labels in their own font (#4413)" begin
    with(:gr) do
        function img(; kw...)
            fn = tempname() * ".png"
            png(heatmap(0:4, 0:4, (x, y) -> 2.5x + y / 4; size = (560, 520), c = [:yellow, :orange], kw...), fn)
            return map(c -> Gray(c) < 0.5, FileIO.load(fn))
        end
        # the labels keep `colorbar_tick_font_size`, so larger axis ticks don't push them off the canvas
        labels_end(dark) = findlast(j -> any(view(dark, :, j)), axes(dark, 2))
        @test labels_end(img(tickfontsize = 12)) == labels_end(img()) < 560
        # with a light colormap, only the tick labels are dark on the right of the plot
        label_rows(dark) = count(i -> any(view(dark, i, 480:size(dark, 2))), axes(dark, 1))
        @test label_rows(img(colorbar_tick_font_size = 12)) > label_rows(img())
        # turned by 90 degrees, the labels are narrower
        @test labels_end(img(colorbar_tick_font_rotation = 90)) < labels_end(img())
        extent(rot) = Base.get_extension(PlotsBase, :GRExt).gr_cbar_labels_extent(
            heatmap(rand(2, 2); clims = (0, 1000), colorbar_tick_font_rotation = rot)[1]
        )
        @test extent(90) < extent(0)
    end
end

@testset "GR colors a surface by its clims (#3289)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        pl = surface(1:4, 1:4, *; clims = (-4, 4))
        PlotsBase.prepare_output(pl)
        GRExt.gr_set_surface_gradient(pl[1][1], (-4, 4))
        # z runs from 1 to 16, so z = 1 is above the middle of the gradient and all from z = 4 its top
        c = PlotsBase.get_colorgradient(pl[1][1])[5 / 8]
        @test GR.inqcolor(1_000) == sum(round.(Int, 255 .* (red(c), green(c), blue(c))) .* (1, 256, 65_536))
        @test GR.inqcolor(1_052) == GR.inqcolor(1_255)
    end
end

@testset "the colorbar of a surface with `fill_z` spans `fill_z`" begin
    x, y = 1:3, 1:2
    z = [i + j for j in y, i in x]
    w = 100 .+ z
    clims(pl) = PlotsBase.Commons.get_clims(pl[1])
    for be in (:gr, :pythonplot, :plotly, :plotlyjs, :pgfplotsx)
        haskey(TEST_BACKENDS, :PythonPlot) || be ≢ :pythonplot || continue
        haskey(TEST_BACKENDS, :PlotlyJS) || be ≢ :plotlyjs || continue
        haskey(TEST_BACKENDS, :PGFPlotsX) || be ≢ :pgfplotsx || continue
        with(be) do
            @test clims(surface(x, y, z; fill_z = w)) == (102, 105)
            @test clims(surface(x, y, z)) == (2, 5)
        end
    end
    with(:gr) do
        @test clims(surface!(surface(x, y, z; fill_z = w), x, y, 10 .* z)) == (20, 105)
        @test clims(surface(x, y, z; fill_z = w, clims = (0, 200))) == (0, 200)
        # where `fill_z` does not color the surface
        @test clims(surface(vec([i for j in y, i in x]), vec([j for j in y, i in x]), vec(z); fill_z = vec(w))) == (2, 105)
        @test clims(wireframe(x, y, z; fill_z = w)) == (102, 105)
        @test clims(heatmap(x, y, z; fill_z = w)) == (2, 105)
    end
end

@testset "PGFPlotsX colors a surface by its `fill_z`" begin
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        x, y, z = 1:4, 1:3, zeros(3, 4)
        w = [10.0i + j for j in y, i in x]
        # the coordinates and the color of each point of the table
        function table(args...; kw...)
            code = sprint(show, MIME("application/x-tex"), surface(args...; kw...))
            rows = split(split(code, "meta  \\\\\n")[2], "}")[1]
            return [parse.(Float64, split(r)[1:4]) for r in split(rows, "\\\\"; keepempty = false) if !isempty(strip(r))]
        end
        for grid in ((x, y), ([i for j in y, i in x], [j for j in y, i in x]))
            @test all(r -> r[4] == 10r[1] + r[2], table(grid..., z; fill_z = w))
        end
        @test count(r -> isnan(r[4]), table(x, y, z; fill_z = w .- 12.5, clims = (1, 100), colorbar_scale = :log10)) == 2
        @test count(r -> isnan(r[4]), table(x, y, z; fill_z = replace(w, 11 => NaN))) == 1
    end
end

@testset "the colors of a surface with `fill_z` follow the colorbar" begin
    x, y, z = 1:4, 1:3, zeros(3, 4)
    w = [10.0i for j in y, i in x]
    with(:plotly) do
        pl = surface(x, y, z; fill_z = w, clims = (0, 200))
        PlotsBase.prepare_output(pl)
        trace = first(PlotsBase.plotly_series(pl))
        @test (trace[:cmin], trace[:cmax]) == (0, 200)
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function colors(; fill_z = w, kw...)
            pl = surface(x, y, z; fill_z, lighting = false, kw...)
            PlotsBase.prepare_output(pl)
            pl.o.canvas.draw()
            rgba = PythonPlot.pyconvert(Matrix{Float64}, pl[1][1][:serieshandle][end].get_facecolor())
            return sortslices(rgba; dims = 1)
        end
        cmap(v) = PlotsBase.plot_color(PlotsBase.cgrad(:inferno)[v])
        expected(values) = sort([Float64(PlotsBase.Colors.red(cmap(v))) for v in values])
        faces = [15.0, 25, 35, 15, 25, 35]
        @test colors(; clims = (0, 40), c = :inferno)[:, 1] ≈ expected(faces ./ 40) atol = 0.01
        @test colors(; clims = (1, 100), colorbar_scale = :log10, c = :inferno)[:, 1] ≈
            expected(log10.(faces) ./ 2) atol = 0.01
        @test all(==(0), colors(; fill_z = -w, clims = (1, 100), colorbar_scale = :log10)[:, 4])
        @test all(≈(0.5), colors(; fillalpha = 0.5)[:, 4])
        holed = copy(w)
        holed[1, 1] = NaN
        @test sort(colors(; fill_z = holed)[:, 4]) == [0; ones(5)]
        @test sort(colors(; fill_z = holed, fillalpha = 0.5)[:, 4]) == [0; fill(0.5, 5)]
        # the light changes the colors alone, and those around the hole too
        lit = colors(; fill_z = holed, fillalpha = 0.5, lighting = true)
        @test sort(lit[:, 4]) ≈ [0; fill(0.5, 5)] && all(isfinite, lit)
        # and they still follow the color limits
        brightness(clims) = sum(colors(; clims, lighting = true, c = :inferno)[:, 1:3])
        @test brightness((0, 200)) < brightness((0, 40)) / 2
    end
end

@testset "GR colors a surface by its `fill_z`" begin
    with(:gr) do
        fills(args...; kw...) = Set(
            m.match for m in eachmatch(
                    r"fill=\"#\w+\"",
                    sprint(show, MIME("image/svg+xml"), surface(args...; colorbar = false, camera = (0, 90), kw...)),
                )
        )
        x, y, z = 1:4, 1:3, zeros(3, 4)
        X, Y = [i for j in y, i in x], [j for j in y, i in x]
        for grid in ((x, y), (X, Y))
            one = length(fills(grid..., z; fill_z = zero(z), clims = (0, 4)))
            @test length(fills(grid..., z; fill_z = X, clims = (0, 4))) == one + 2
            @test length(fills(grid..., z; fill_z = Y, clims = (0, 4))) == one + 1
            # cells without a color are left out
            @test length(fills(grid..., z; fill_z = fill(NaN, 3, 4), clims = (0, 4))) == one - 1
        end
    end
end

@testset "GR colors a surface by a `fill_z` with a value for each face" begin
    with(:gr) do
        x, y, z = 1:5, 1:4, zeros(4, 5)
        X, Y = [i for j in y, i in x], [j for j in y, i in x]
        face = zeros(3, 4)
        face[2, 4] = 1
        for grid in ((x, y), (X .+ 0.3Y, Y))
            svg(w) = sprint(show, MIME("image/svg+xml"), surface(grid..., z; fill_z = w, camera = (0, 90), clims = (0, 1)))
            fills(w) = [m.match for m in eachmatch(r"fill=\"#\w+\"", svg(w))]
            # one cell of the twelve takes another color
            plain, marked = fills(zeros(3, 4)), fills(face)
            @test length(marked) == length(plain) && count(marked .!= plain) == 1
            # a cell without a color is left out
            @test length(fills(replace(face, 1 => NaN))) == length(plain) - 1
        end
        pl = surface(x, y, z; fill_z = 100 .+ face)
        @test PlotsBase.Commons.get_clims(pl[1]) == (100, 101)
    end
end

@testset "GR draws the colorbar of a narrow range" begin
    with(:gr) do
        nimages(z) = count("<image", sprint(show, MIME("image/svg+xml"), heatmap(z)))
        @test nimages([1 1 + 1.0e-11]) == nimages([1 2]) > 0
    end
end

@testset "GR colors a surface on a log z axis by the scale of its colorbar" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        rgb(c) = sum(round.(Int, 255 .* (red(c), green(c), blue(c))) .* (1, 256, 65_536))
        function colored_as(norm; kw...)
            pl = surface(1:4, 1:4, (x, y) -> 10.0^x; zscale = :log10, kw...)
            PlotsBase.prepare_output(pl)
            sp = pl[1]
            clims = PlotsBase.Commons.get_clims(sp)
            GRExt.gr_set_gradient(sp[1])
            GRExt.gr_set_surface_gradient(sp[1], clims)
            # the color a third up the z axis, which is z = 10^(1 + 3 / 3) on the log axis
            return GR.inqcolor(1_000 + 85) == rgb(PlotsBase.get_colorgradient(sp[1])[norm(clims)])
        end
        # a linear colorbar colors by z itself, as a heatmap does
        @test colored_as(cl -> (10^2 - cl[1]) / (cl[2] - cl[1]))
        @test !colored_as(cl -> 1 / 3)
        @test colored_as(cl -> 1 / 3; colorbar_scale = :log10)
    end
end

@userplot CBarDemo
@recipe function f(cb::CBarDemo)
    seriestype := :heatmap
    colorbar_width := 0.15
    colorbar_border_color := :red
    return cb.args[1]
end

@testset "GR cuts a shape reaching far out of the plot area (#5209)" begin
    with(:gr) do
        pl = plot([1000.1, -1000.1, 1000.1], [1000.1, 1000.1, -1000.1]; seriestype = :shape, lims = (-0.1, 0.1))
        svg = sprint(show, MIME("image/svg+xml"), pl)
        d = join(m[1] for m in eachmatch(r"<path[^>]* d=\"([^\"]*)\"[^>]*fill=\"#0173b2\"", svg))
        @test maximum(abs, parse(Float64, m.match) for m in eachmatch(r"-?[\d.]+(e[-+]?\d+)?", d)) < 1.0e4
        # a shape within reach is drawn as it is
        x, y = [0, 1, 0], [0, 0, 1]
        @test Base.get_extension(PlotsBase, :GRExt).gr_clip_polygon(x, y, plot(1:2)[1]) == (x, y)
    end
end

@testset "GR keeps a visible marker stroke around a transparent fill (#1469)" begin
    with(:gr) do
        svg(; kw...) = sprint(show, MIME("image/svg+xml"), scatter(1:1; msc = :red, msw = 6, msa = 1, kw...))
        @test occursin(r"<polyline[^>]*style=\"stroke:#ff0000;[^>]*stroke-opacity:1;", svg(; ma = 0))
        @test occursin(r"<circle[^>]* stroke=\"#ff0000\"", svg(; ma = 1))
    end
end

@testset "GR leaves out a transparent marker stroke (#2494)" begin
    with(:gr) do
        svg(; kw...) = sprint(show, MIME("image/svg+xml"), scatter(1:1; msc = :red, msw = 6, kw...))
        stroke(; kw...) = match(r"<circle[^>]* stroke=\"([^\"]*)\"", svg(; kw...))[1]
        @test stroke() == "#ff0000"
        @test stroke(; msa = 0) == stroke(; msc = :transparent) == "none"
        width(; kw...) = match(r"<line[^>]* stroke-width:([\d.]+)", svg(; markershape = :+, kw...))[1]
        @test width(; msa = 0) == width()
    end
end

@testset "GR draws a marker stroke as wide as a line of the same width (#5765)" begin
    with(:gr) do
        for size in ((300, 200), (600, 400), (1100, 1000))
            pl = plot([0, 1], [0, 0]; lw = 2, size, framestyle = :none, grid = false, legend = false)
            svg = sprint(show, MIME("image/svg+xml"), scatter!(pl, [0.5], [0]; msw = 2))
            line = match(r"<polyline[^>]* stroke-width:([\d.]+)", svg)[1]
            @test match(r"<circle[^>]* stroke-width=\"([\d.]+)\"", svg)[1] == line
        end
    end
end

@testset "GR closes the outline of a shape marker (#4260)" begin
    with(:gr) do
        pl = scatter([1]; markershape = Shape([(-1, -1), (0, 1), (1, -1)]), framestyle = :none, legend = false)
        pts = split(only(m[1] for m in eachmatch(r"<polyline[^>]* points=\"([^\"]*)\"", sprint(show, MIME("image/svg+xml"), pl))))
        @test length(pts) == 4 && first(pts) == last(pts)
    end
end

@testset "GR scales the stroke of a shape marker once by thickness_scaling" begin
    with(:gr) do
        pl = plot([0, 1], [0, 0]; lw = 2, thickness_scaling = 2, framestyle = :none, legend = false)
        scatter!(pl, [0.5], [0]; msw = 2, markershape = Shape([(-1, -1), (0, 1), (1, -1)]))
        line, marker = (m[1] for m in eachmatch(r"<polyline[^>]* stroke-width:([\d.]+)", sprint(show, MIME("image/svg+xml"), pl)))
        @test marker == line
    end
end

@testset "GR leaves out markers of size 0" begin
    with(:gr) do
        circles(ms) = count("<circle", sprint(show, MIME("image/svg+xml"), scatter([1]; markersize = ms, framestyle = :none, legend = false)))
        @test circles(0) == 0
        @test circles(3) == 1
    end
end

@testset "png of the given size (#2303)" begin
    for (pkg, cases) in (
            :GR => (((500, 500), 100), ((112, 400), 100), ((500, 500), 300)),
            :PythonPlot => (((502, 502), 100), ((114, 400), 100), ((502, 502), 150)),
        )
        haskey(TEST_BACKENDS, pkg) && with(TEST_BACKENDS[pkg]) do
            for (sz, dpi) in cases
                fn = tempname() * ".png"
                png(plot(1:2; size = sz, dpi), fn)
                @test reverse(size(load(fn))) == sz .* dpi .÷ 100
            end
        end
    end
end

@testset "GR keeps the transparency of the first lines of a pdf (#4992)" begin
    with(:gr) do
        file = tempname() * ".pdf"
        savefig(plot(; background = :transparent, grid = (:both, :red, :solid, 5, 0.25)), file)
        data, content, i = read(file), IOBuffer(), 1
        # the page content is deflated
        while (r = findnext(codeunits("\nstream\n"), data, i)) ≢ nothing
            stop = findnext(codeunits("\nendstream"), data, last(r))
            src = data[(last(r) + 1):(first(stop) - 1)]
            buf, n = Vector{UInt8}(undef, 100length(src)), Ref(Culong(100length(src)))
            ccall((:uncompress, Zlib_jll.libz), Cint, (Ptr{UInt8}, Ref{Culong}, Ptr{UInt8}, Culong), buf, n, src, length(src)) == 0 &&
                write(content, buf[1:n[]])
            i = last(stop)
        end
        alpha = Dict(m[1] => parse(Float64, m[2]) for m in eachmatch(r"/(GS\d+)\s*<<[^>]*?/CA\s*([\d.]+)", String(copy(data))))
        alphas = [alpha[m[1]] for m in eachmatch(r"/(GS\d+) gs", String(take!(content)))]
        # 6 vertical and 6 horizontal grid lines
        @test count(a -> isapprox(a, 0.25; atol = 0.01), alphas) ≥ 12
    end
end

@testset "the grid is opaque over an opaque background (#4940)" begin
    opacities(s) = sort!(unique(m[1] for m in eachmatch(r"stroke-opacity:([\d.]+)", s)))
    with(:gr) do
        svg(pl) = sprint(show, MIME("image/svg+xml"), pl)
        @test opacities(svg(plot(1:3; minorgrid = true))) == ["1"]
        @test "0.1" in opacities(svg(plot(1:3; background_color = :transparent)))
        @test "0.1" in opacities(svg(heatmap(rand(3, 3))))
        @test opacities(svg(plot(0:0.1:2π, sin; proj = :polar, minorgrid = true))) == ["1"]
    end
    with(:pythonplot) do
        pl = plot(1:3)
        png(pl, tempname())
        line = pl[1].o.xaxis.get_gridlines()[0]
        @test PythonPlot.pyconvert(Float64, line.get_alpha()) == 1
        @test PythonPlot.pyconvert(Vector{Float64}, line.get_color())[1:3] ≈ fill(0.9, 3)
    end
    with(:pgfplotsx) do
        tex = String(repr("application/x-tex", plot(1:3; minorgrid = true)))
        grids = [m[1] for m in eachmatch(r"grid style=\{color=\{[^}]*\}, draw opacity=\{([\d.]+)\}", tex)]
        @test length(grids) == 4 && all(==("1.0"), grids)
    end
    Sys.isunix() && with(:plotly) do
        layout = PlotsBase.plotly_layout(plot(1:3))
        @test layout[:xaxis][:gridcolor] == "rgba(230, 230, 230, 1.000)"
    end
end

@testset "GR leaves out lines of width 0 (#1416)" begin
    with(:gr) do
        lines(pl) = count("<polyline", sprint(show, MIME("image/svg+xml"), pl))
        @test lines(plot(1:3; lw = 0, framestyle = :none, legend = false)) == 0
        @test lines(bar(1:3; lw = 0, framestyle = :none, legend = false)) == 0
        @test lines(bar(1:3; framestyle = :none, legend = false)) == 3
    end
end

@testset "GR fills only the polar area (#3296)" begin
    with(:gr) do
        pl = plot(0:0.1:2π, abs ∘ sin; proj = :polar, background_color_inside = :lightgray)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        d = match(r"<path[^>]* d=\"([^\"]*)\"[^>]* fill=\"#d3d3d3\"", svg)[1]
        @test count('L', d) > 4  # a circle, not the rectangle of the plot area
    end
end

@testset "GR keeps the tick label offsets in wide plots (#5036)" begin
    with(:gr) do
        function pad(w)
            pl = plot(1:3; ylabel = "y", size = (w, 400))
            PlotsBase.prepare_output(pl)
            return pl[1].minpad[1].value
        end
        @test pad(3000) ≈ pad(600)
    end
end

@testset "colorbar styling" begin
    # the backends must keep their own defaults when nothing is requested
    @test PlotsBase.colorbar_border(heatmap(rand(10, 10))[1]) == (colorant"black", :auto)
    @test PlotsBase.colorbar_tick_line(heatmap(rand(10, 10))[1]) == (colorant"black", :auto)
    # setting the tick color alone is enough to request styled tick marks
    @test PlotsBase.colorbar_tick_line(
        heatmap(rand(10, 10); colorbar_tick_color = :blue)[1],
    ) == (:blue, 1)
    @test PlotsBase.colorbar_tick_line(
        heatmap(rand(10, 10); colorbar_tick_line_width = 3)[1],
    )[2] == 3
    @test heatmap(rand(10, 10); cbar_extend = :min)[1][:colorbar_extend] ≡ :min
    let extends(pl) = PlotsBase.Colorbars.colorbar_extends(pl[1])
        @test extends(heatmap([1 2; 3 4])) == extends(plot(1:3; clims = (0, 1))) == (false, false)
        @test extends(heatmap([1 NaN; 3 4]; clims = (2, Inf))) == (true, false)
        @test extends(heatmap([1 2; 3 4]; clims = z -> (1, 3))) == (false, true)
        @test extends(scatter(1:3; marker_z = 1:3, clims = (0, 2))) == (false, true)
        @test extends(scatter(1:3; marker_z = 1:3, clims = (0, 2), colorbar_entry = false)) == (false, false)
    end
    @test PlotsBase.Colorbars.colorbar_extends(heatmap(rand(10, 10); colorbar_extend = :max)[1]) == (false, true)
    # the names used by the maintainer QA script must all resolve
    sp = heatmap(
        rand(10, 10);
        colorbar_tick_color = :blue,
        colorbar_tick_line_width = 2,
        colorbar_bordercolor = :green,
        colorbar_borderlinewidth = 2,
        colorbar_tick_font = (10, :red, 30.0),
    )[1]
    @test PlotsBase.colorbar_tick_line(sp) == (:blue, 2)
    @test PlotsBase.colorbar_border(sp) == (:green, 2)
    # `colorbar_tick_font` is magic and expands into the tick font attributes
    @test sp[:colorbar_tick_font_size] == 10
    @test sp[:colorbar_tick_font_color] == colorant"red"
    @test sp[:colorbar_tick_font_rotation] == 30.0
    # the canonical names are fully underscored, the shorter spellings are aliases
    for (canonical, alias) in (
            (:colorbar_tick_color, :colorbar_tickcolor),
            (:colorbar_tick_line_width, :colorbar_ticklinewidth),
            (:colorbar_border_width, :colorbar_borderlinewidth),
            (:colorbar_tick_font, :colorbar_tickfont),
            (:colorbar_title_font, :colorbar_titlefont),
            (:colorbar_font_family, :colorbar_fontfamily),
            (:colorbar_tick_font_size, :colorbar_tickfontsize),
            (:colorbar_title_font_color, :colorbar_titlefontcolor),
        )
        @test canonical ∈ keys(PlotsBase._subplot_defaults) ∪ PlotsBase.Commons._all_magic_attrs
        @test alias ∈ PlotsBase.Commons.aliases(canonical)
    end
    @test :colorkey_tickcolor ∈ PlotsBase.Commons.aliases(:colorbar_tick_color)
    # the compact font spellings keep working, magic and individual
    sp = heatmap(
        rand(10, 10);
        colorbar_tickfont = (9, :green),
        colorbar_titlefontsize = 14,
        colorbartickfontrotation = 45,
        colorbar_fontfamily = "helvetica",
    )[1]
    @test sp[:colorbar_tick_font_size] == 9
    @test sp[:colorbar_tick_font_color] == colorant"green"
    @test sp[:colorbar_tick_font_rotation] == 45
    @test sp[:colorbar_title_font_size] == 14
    @test sp[:colorbar_font_family] == "helvetica"
    @test PlotsBase.colorbartickfont(sp).pointsize == 9
    @test PlotsBase.colorbartitlefont(sp).pointsize == 14
    # setting the color alone is enough to request a border
    @test PlotsBase.colorbar_border(heatmap(rand(10, 10); colorbar_border_color = :red)[1]) ==
        (:red, 1)
    @test PlotsBase.colorbar_border(
        heatmap(rand(10, 10); colorbar_border_width = 3)[1],
    )[2] == 3
    # aliases
    @test PlotsBase.colorbar_border(heatmap(rand(10, 10); cbborder_width = 2)[1])[2] == 2
    @test heatmap(rand(10, 10); cbwidth = 0.1)[1][:colorbar_width] == 0.1
    @test heatmap(rand(10, 10); cbar_height = 0.5)[1][:colorbar_height] == 0.5

    # the styled colorbar must render for 2d, 3d and horizontal colorbars
    for be in (:gr, :pythonplot)
        be ∈ values(TEST_BACKENDS) || continue
        with(be) do
            io = IOContext(IOBuffer(), :color => true)
            for kw in (
                    (; colorbar_border_color = :red, colorbar_border_width = 2),
                    (; colorbar_width = 0.1, colorbar_height = 0.5),
                    (; colorbar_width = 0.1, colorbar_title = "cbar"),
                    (; colorbar = :top, colorbar_width = 0.5, colorbar_height = 0.05),
                )
                @test show(io, heatmap(rand(10, 10); kw...)) isa Nothing
                @test show(io, surface(1:10, 1:10, (x, y) -> x * y; kw...)) isa Nothing
            end

            kw = (;
                colorbar_width = 0.12,
                colorbar_height = 0.6,
                colorbar_border_color = :red,
                colorbar_border_width = 2,
            )
            z = exp.(10rand(10, 10))
            # log scaled colorbar
            @test show(io, heatmap(z; colorbar_scale = :log10, kw...)) isa Nothing
            # layouts
            @test show(io, plot(heatmap(z; kw...), plot(1:5); layout = (1, 2))) isa Nothing
            # recipes
            @test show(io, cbardemo(rand(10, 10))) isa Nothing
            # a custom formatter must reach the colorbar labels
            @test show(io, heatmap(z; colorbar_formatter = x -> "test")) isa Nothing
            @test show(io, heatmap(z; colorbar_tick_color = :blue, colorbar_tick_line_width = 2)) isa
                Nothing
            # several series sharing a single colorbar
            @test show(io, scatter(rand(10, 3), rand(10, 3); marker_z = rand(10, 3), kw...)) isa
                Nothing
        end
    end
end

@testset "Gaston saves a png at the dpi and a vector image at the size of the plot" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot(1:3; size = (400, 260), dpi = 200)
        opts(term) = PlotsBase.get_backend_module(:Gaston)[1].gaston_saveopts(pl, term)
        @test startswith(opts("png"), "size 800,520 ") && occursin("fontscale 2.0 ", opts("png"))
        @test startswith(opts("pdfcairo"), "size $(400 / 72)in,$(260 / 72)in ") && occursin("fontscale 1 ", opts("pdfcairo"))
    end
end

@testset "Gaston draws a plot once in each output" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot(plot(1:3), plot(1:4))
        svg() = sprint(show, MIME("image/svg+xml"), pl)
        n = count("<path", svg())
        @test count("<path", svg()) == n
        @test length(pl.o.axes) == 2
    end
end

@testset "Gaston writes LaTeX files" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        fn = tempname() * ".tex"
        pl = plot(1:3; size = (720, 360))
        gnuplot = PlotsBase.get_backend_module(:Gaston)[1].Gaston.config.exec
        terminals = read(`$gnuplot -e "set print '-'; print GPVAL_TERMINALS"`, String)
        if occursin("tikz", terminals)  # not every gnuplot has it
            savefig(pl, fn)
            tex = read(fn, String)
            @test occursin("rectangle (25.400,12.700)", tex)  # 10in × 5in
            @test !occursin("sans-serif", tex)
        else
            @test_throws "JULIA_GNUPLOT_EXE" savefig(pl, fn)
        end
    end
end

@testset "Gaston takes colorbar_ticks (#4658)" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        settings(pl) = (PlotsBase.prepare_output(pl); first(pl.o.axes).settings)
        z = reshape(range(0, 1; length = 9), 3, 3)
        @test occursin("set cbtics  ('lo' 0.2, 'hi' 0.5)", settings(heatmap(z; colorbar_ticks = ([0.2, 0.5], ["lo", "hi"]))))
        @test occursin("unset cbtics", settings(heatmap(z; colorbar_ticks = nothing)))
        @test occursin("set cbtics  ('0.0' 0.0, ", settings(heatmap(z)))
        @test occursin("set cbrange [0.0:1.0]", settings(heatmap(z)))
        @test occursin("set cbrange [-2.0:2.0]", settings(surface(z; clims = (-2, 2))))
        @test occursin("set cbrange [0.0:3.0]", settings(heatmap(fill(3, 2, 2))))
        log = settings(heatmap(1 .+ 99z; colorbar_scale = :log10))
        @test occursin("set cbrange [1.0:100.0]", log) && occursin("set logscale cb 10.0", log)
        @test occursin("set cbtics  ('10^{0}' 1.0, '10^{1}' 10.0, '10^{2}' 100.0)", log)
        log = settings(heatmap(z; colorbar_scale = :log10))  # no log of 0
        @test !occursin("set logscale cb", log) && !occursin("set cbtics  (", log)
        @test occursin("set logscale cb 2.718281828459045", settings(heatmap(1 .+ 99z; colorbar_scale = :ln)))
        @test !occursin("set cbtics  (", settings(heatmap(fill(3, 2, 2))))
        @test !occursin("set rmargin", settings(heatmap(z)))
        long = x -> "a long label"
        @test occursin("set rmargin 11", settings(heatmap(z; colorbar_formatter = long)))
        @test !occursin("set rmargin", settings(scatter(1:3; marker_z = 1:3, colorbar_formatter = long)))
        # no log of `marker_z` values below 0
        @test settings(scatter(1:3; marker_z = [-1, 1, 10], colorbar_scale = :log10)) isa String
        # `marker_z` takes its colors on the scale of the colorbar
        pl = scatter(1:3; marker_z = [1, 10, 100], markercolor = cgrad([:black, :white]), colorbar_scale = :log10)
        PlotsBase.prepare_output(pl)
        @test occursin("lc rgbcolor '#00808080'", first(pl.o.axes).plots[2].plotline)
        fmt = settings(heatmap(z; colorbar_formatter = x -> "<$x>"))
        @test occursin("set cbtics  ('<0.0>' 0.0, ", fmt)
        @test occursin("'<1.0>' 1.0)", fmt)
        @test occursin("set cbtics  ('' 0.0, ", settings(heatmap(z; colorbar_formatter = :none)))
    end
end

@testset "Gaston labels each contour level a few times" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        settings(pl) = (PlotsBase.prepare_output(pl); first(pl.o.axes).settings)
        z = [exp(-x^2 - y^2) for y in -2:0.5:2, x in -2:0.5:2]
        @test occursin(r"set cntrlabel font \"[^\"]*\" start \d+ interval \d+", settings(contour(z; contour_labels = true)))
        @test !occursin("cntrlabel", settings(contour(z)))
    end
end

@testset "Gaston draws an inset in its bbox" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        # the sides of the pixels of one color, as fractions of the image
        function extent(pl, drawn)
            fn = tempname() * ".png"
            PlotsBase.png(pl, fn)
            img = FileIO.load(fn)
            found = findall(drawn, img)
            (top, left), (bottom, right) = Tuple.(extrema(found))
            h, w = size(img)
            return [left / w, right / w, top / h, bottom / h]
        end
        isred(c) = red(c) > 0.8 && green(c) < 0.4 && blue(c) < 0.4
        isblue(c) = blue(c) > 0.8 && red(c) < 0.4 && green(c) < 0.4
        kw = (; legend = false, grid = false)
        parent = plot(1:10; lc = :black, kw...)
        x1, x2, y1, y2 = extent(plot!(parent, 1:3; inset = (1, bbox(0.2, 0.2, 0.2, 0.3)), subplot = 2, lc = :red, kw...), isred)
        @test 0.2 < x1 < x2 < 0.5
        @test 0.2 < y1 < y2 < 0.55
        @test x2 - x1 > 0.1
        # in the second of two subplots, one of two insets
        pl = plot(plot(1:10; lc = :black), plot(1:10; lc = :black); kw...)
        plot!(pl, 1:3; inset = (2, bbox(0.5, 0.5, 0.4, 0.4)), subplot = 3, lc = :red, kw...)
        plot!(pl, 1:3; inset = (2, bbox(0.05, 0.05, 0.4, 0.4)), subplot = 4, lc = RGB(0, 0, 1), kw...)
        x1, x2, y1, y2 = extent(pl, isred)
        # @show x1, x2, y1, y2
        @test 0.7 < x1 < x2 < 1
        @test 0.4 < y1 < y2 < 0.9
        x1, x2, y1, y2 = extent(pl, isblue)
        # @show x1, x2, y1, y2
        @test 0.4 < x1 < x2 < 0.9  # FIXME : broken ?
        @test 0.0 < y1 < y2 < 1.0  # FIXME : broken ?
    end
end

@testset "Gaston quotes its strings and saves an empty plot" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot(1:2; title = "Newton's\nlaw", label = "a'b")
        PlotsBase.prepare_output(pl)
        ax = only(pl.o.axes)
        @test occursin("set title 'Newton''s' . \"\\n\" . 'law' ", ax.settings)
        @test startswith(only(ax.plots).plotline, "title 'a''b' ")
        fn = tempname() * ".png"
        savefig(plot(), fn)
        @test filesize(fn) > 0
        pl = plot(plot(1:2), plot(); plot_title = "both")
        PlotsBase.prepare_output(pl)
        @test all(ax -> !isempty(ax.plots), pl.o.axes)
        @test any(ax -> occursin("set label 'both' at graph 0.5, 0.5", ax.settings), pl.o.axes)
        pl = plot(plot(1:2), plot(1:2); plot_title = "title", plot_xlabel = "x")
        savefig(pl, fn)
        @test filesize(fn) > 0
    end
end

@testset "Gaston fills a ribbon between its bounds" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot(1:3, [1, 2, 1]; ribbon = (0.5, 1))
        PlotsBase.prepare_output(pl)
        fill = only(first(pl.o.axes).plots)
        @test startswith(fill.plotline, "using 1:3:4 ")
        @test [parse.(Float64, split(l)) for l in eachline(fill.datafile) if !isempty(l)] == [[1, 1, 0.5, 2], [2, 2, 1.5, 3], [3, 1, 0.5, 2]]

        # an infinite bound fills up to the edge of the plot area (#4075)
        pl = plot(1:3, [1, 2, 1]; fillrange = Inf)
        PlotsBase.prepare_output(pl)
        rows = [parse.(Float64, split(l)) for l in eachline(only(first(pl.o.axes).plots).datafile) if !isempty(l)]
        @test all(r -> r[4] == last(PlotsBase.axis_limits(pl[1], :y)), rows)
    end
end

@testset "Gaston draws a cell of a heatmap for each value" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = heatmap([1 2 3; 4 5 6; 7 8 9])
        PlotsBase.prepare_output(pl)
        ax = first(pl.o.axes)
        xs = unique(parse(Float64, first(split(l))) for l in readlines(first(ax.plots).datafile) if !isempty(l))
        @test xs == [0.5, 1.5, 2.5, 3.5]
        @test occursin("corners2color c1", ax.settings)
    end
end

@testset "GR puts the colorbar on the side of the plot area given by `colorbar` (#4636)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        canvas = GRExt.GRViewport(0.0, 1.0, 0.0, 2 / 3)
        function viewports(; kw...)
            pl = heatmap(rand(5, 5); colorbar_title = "z", xlabel = "x", ylabel = "y", kw...)
            PlotsBase.prepare_output(pl)
            vp = first(GRExt.gr_plotarea_viewport(pl[1], 600PlotsBase.px, 400PlotsBase.px, canvas))
            return vp, GRExt.gr_set_viewport_cmap(pl[1], vp), pl[1].minpad, pl[1]
        end
        vp0, _, pad0 = viewports(colorbar = :none)
        vp, cb = viewports(colorbar = :right)
        @test vp.xmax < cb.xmin < cb.xmax < vp0.xmax
        @test (cb.ymin, cb.ymax) == (vp.ymin, vp.ymax)
        vp, cb, pad = viewports(colorbar = :left)
        @test cb.xmin < cb.xmax < vp.xmin && vp0.xmin < vp.xmin
        @test (cb.ymin, cb.ymax) == (vp.ymin, vp.ymax)
        @test pad[1] > pad0[1] && pad[3] < pad0[3]
        vp, cb, pad = viewports(colorbar = :top)
        @test vp.ymax < cb.ymin < cb.ymax < vp0.ymax
        @test (cb.xmin, cb.xmax) == (vp.xmin, vp.xmax)
        @test pad[2] > pad0[2] && pad[3] < pad0[3]
        # below the x axis, its tick labels and its guide
        vp, cb, pad, sp = viewports(colorbar = :bottom)
        @test cb.ymin < cb.ymax < vp.ymin - GRExt.gr_axis_height(sp, sp[:xaxis])
        @test (cb.xmin, cb.xmax) == (vp.xmin, vp.xmax)
        @test pad[4] > pad0[4] && pad[3] < pad0[3]
        # `colorbar_width` is the length of a horizontal colorbar and `colorbar_height` its thickness
        vp, cb = viewports(colorbar = :top, colorbar_width = 0.5, colorbar_height = 0.1)
        @test GRExt.width(cb) ≈ 0.5GRExt.width(vp) && GRExt.height(cb) ≈ 0.1GRExt.height(vp)
        @test GRExt.xcenter(cb) ≈ GRExt.xcenter(vp)
        # `colorbar = :legend` follows the legend
        @test GRExt.gr_cbar_side(heatmap(rand(5, 5); legend = :bottom)[1]) ≡ :bottom
        @test GRExt.gr_cbar_side(heatmap(rand(5, 5); legend = :best)[1]) ≡ :right
        # but stays when the legend is hidden (#2756)
        sp = heatmap(rand(5, 5); legend = false)[1]
        @test PlotsBase.hascolorbar(sp) && GRExt.gr_cbar_side(sp) ≡ :right
        @test !PlotsBase.hascolorbar(heatmap(rand(5, 5); legend = false, colorbar = false)[1])

        io = IOContext(IOBuffer(), :color => true)
        z = exp.(10rand(10, 10))
        kws = (
            (; title = "title"),
            (; colorbar_scale = :log10),
            (; colorbar_ticks = [1, 100]),
            (; seriestype = :contourf),
            (; seriestype = :contour),
        )
        for colorbar in (:left, :top, :bottom), kw in kws
            @test show(io, heatmap(z; colorbar, colorbar_title = "z", kw...)) isa Nothing
        end
    end
end

@testset "GR makes room for a guide across the plot from its tick labels" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        # the room taken before a colorbar and before an outer legend
        function rooms(letter, side; kw...)
            pl = scatter(1:3; marker_z = 1:3, kw...)
            PlotsBase.prepare_output(pl)
            return GRExt.gr_side_axes_width(pl[1], side), GRExt.gr_axes_side_extent(pl[1], letter, side)
        end
        @test all(>(0), rooms(:y, :right; ylabel = "y", yguide_position = :right))
        @test all(>(0), rooms(:x, :top; xlabel = "x", xguide_position = :top))
        @test rooms(:y, :right; yguide_position = :right) == (0, 0)
        # the tick labels keep theirs on the other side
        @test all(>(0), rooms(:y, :left; ylabel = "y", yguide_position = :right))
        mirrored = rooms(:y, :right; ylabel = "y", ymirror = true)
        @test all(0 .< rooms(:y, :right; ylabel = "y", ymirror = true, yguide_position = :left) .< mirrored)
    end
end

@testset "PythonPlot colorbar_ticks = false hides the colorbar ticks (#4659)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        for ticks in (false, :none)
            pl = heatmap(rand(3, 3); colorbar_ticks = ticks)
            PlotsBase.prepare_output(pl)
            @test !any(t -> PythonPlot.pyconvert(Bool, t.label2.get_visible()), pl[1].attr[:cbar_ax].yaxis.get_major_ticks())
        end
        pl = heatmap(rand(3, 3))
        PlotsBase.prepare_output(pl)
        @test any(t -> PythonPlot.pyconvert(Bool, t.label2.get_visible()), pl[1].attr[:cbar_ax].yaxis.get_major_ticks())
    end
end

@testset "PythonPlot log axis keeps values below 1e-16 apart (#4206)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(0:25, 10.0 .^ (-25:0); yscale = :log10, ylims = (1.0e-25, 1))
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(Float64, pl[1].o.yaxis.get_transform().linthresh) ≤ 1.0e-25
    end
end

@testset "PythonPlot draws the legend key of a marker without fill in the marker color" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = scatter(1:2, [1 2 3; 2 1 3]; m = [:x :vline :circle], c = [:red :blue :green], label = ["a" "b" "c"], legend = true)
        PlotsBase.prepare_output(pl)
        edges = [PythonPlot.pyconvert(Vector{Float64}, h.get_markeredgecolor()) for h in pl[1].o.get_legend().legend_handles]
        @test edges == [[1, 0, 0, 1], [0, 0, 1, 1], [0, 0, 0, 1]]
    end
end

@testset "PythonPlot sets the widths of the axis lines and ticks (#1099, #4261)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:2; xborder_width = 2, tick_line_width = 3)
        PlotsBase.prepare_output(pl)
        width(x) = PythonPlot.pyconvert(Float64, x)
        @test width(pl[1].o.spines["bottom"].get_linewidth()) == 2
        @test width(pl[1].o.spines["left"].get_linewidth()) ≠ 2
        @test width(pl[1].o.yaxis.get_major_ticks()[0].tick1line.get_markeredgewidth()) == 3
        @test (PlotsBase.prepare_output(plot(1:2; proj = :polar, border_width = 2)); true)  # polar axes have other spines
    end
end

@testset "PythonPlot sizes the legend markers by `legend_markersize` (#2655)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function key(; kw...)
            pl = scatter(1:2; label = "a", markersize = 4, markerstrokewidth = 2, kw...)
            PlotsBase.prepare_output(pl)
            h = only(pl[1].o.get_legend().legend_handles)
            return PythonPlot.pyconvert(Float64, h.get_markersize()), PythonPlot.pyconvert(Float64, h.get_markeredgewidth())
        end
        @test all(key(legend_markersize = 20) .≈ (20, 2))  # a size given keeps the stroke of the series
        @test all(key(legend_markersize = :series) .≈ (4, 2))
        @test all(key() .≈ (0.8 * 8, 2 * 0.8 * 8 / 4))  # from the legend font by default
    end
end

@testset "PythonPlot takes the width of the legend lines from `legend_linewidth` (#2655)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function widths(; kw...)
            pl = plot([1:2 2:3 3:4]; linewidth = [5 0 2], seriestype = [:path :scatter :shape], label = ["a" "b" "c"], kw...)
            PlotsBase.prepare_output(pl)
            return [PythonPlot.pyconvert(Float64, h.get_linewidth()) for h in pl[1].o.get_legend().legend_handles]
        end
        @test widths(legend_linewidth = 3) ≈ [3, 0, 3]  # none for a series without a line
        @test widths() ≈ [1, 0, 2]
    end
end

@testset "PythonPlot labels a filled contour in the foreground color (#4888)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        z = [x + y for x in 1:10, y in 1:10]
        pl = contourf(1:10, 1:10, z; contour_labels = true, foreground_color = :red)
        PlotsBase.prepare_output(pl)
        colors = [PythonPlot.pyconvert(Vector{Float64}, PythonPlot.matplotlib.colors.to_rgba(t.get_color())) for t in pl[1].o.texts]
        @test !isempty(colors) && all(==([1, 0, 0, 1]), colors)
        pl = contour(1:10, 1:10, z; contour_labels = true, foreground_color = :red)
        PlotsBase.prepare_output(pl)
        @test !any(t -> PythonPlot.pyconvert(Vector{Float64}, PythonPlot.matplotlib.colors.to_rgba(t.get_color())) == [1, 0, 0, 1], pl[1].o.texts)
    end
end

@testset "PythonPlot draws a log plot with an aspect ratio a second time" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:100, 1:100; aspect_ratio = :equal, xscale = :log10, yscale = :log10)
        drawn() = (
            show(devnull, MIME("image/png"), pl);
            PythonPlot.pyconvert(NTuple{4, Float64}, pl[1].o.get_position(original = false).bounds)
        )
        first_box = drawn()
        @test all(isapprox.(drawn(), first_box; atol = 1.0e-3))
    end
end

@testset "contour labels scale with the fonts" begin
    z = [x + y for x in 1:10, y in 1:10]
    labelled(; kw...) = contour(1:10, 1:10, z; contour_labels = true, kw...)
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        tex(; kw...) = (pl = labelled(; kw...); PlotsBase.prepare_output(pl); sprint(PGFPlotsX.print_tex, pl.o.the_plot))
        @test !occursin("contour label style", tex())
        for kw in ((scaling = (fonts = 2,),), (thickness_scaling = 2,))
            @test occursin(r"contour label style=\{\s*every node/\.append style=\{\s*scale=\{2", tex(; kw...))
        end
    end
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotlyjs) do
        contours(; kw...) = only(PlotsBase.plotly_series(labelled(; kw...)))[:contours]
        @test !haskey(contours(), :labelfont)
        @test contours(scaling = (fonts = 2,))[:labelfont][:size] == 24
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function fontsize(; kw...)
            pl = labelled(; kw...)
            PlotsBase.prepare_output(pl)
            return PythonPlot.pyconvert(Float64, pl[1].o.texts[0].get_fontsize())
        end
        @test fontsize(scaling = (fonts = 2,)) == fontsize(thickness_scaling = 2) == 2fontsize()
    end
end

@testset "PythonPlot colorbar spans a plot with a numeric aspect ratio" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        bounds(ax) = PythonPlot.pyconvert(NTuple{4, Float64}, ax.get_position(original = false).bounds)
        for side in (:right, :left, :top, :bottom), ratio in (0.5, 2)
            pl = heatmap(reshape(1:16, 4, 4); aspect_ratio = ratio, colorbar = side)
            PlotsBase.prepare_output(pl)
            pl.o.canvas.draw()
            plot_area, bar = bounds(pl[1].o), bounds(pl[1].attr[:cbar_ax])
            # position and length along the bar, then the gap to the plot
            i, j = side in (:right, :left) ? (2, 1) : (1, 2)
            @test all(isapprox.(bar[[i, i + 2]], plot_area[[i, i + 2]]; atol = 1.0e-6))
            gap = max(bar[j] - plot_area[j] - plot_area[j + 2], plot_area[j] - bar[j] - bar[j + 2])
            @test 0 < gap < 0.1
        end
    end
end

@testset "PythonPlot colorbar spans a plot with an aspect ratio on a log axis" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        bounds(ax) = PythonPlot.pyconvert(NTuple{4, Float64}, ax.get_position(original = false).bounds)
        x = 10 .^ range(0, 2, 10)
        drawn(; kw...) = (pl = scatter(x, x; marker_z = x, kw...); PlotsBase.prepare_output(pl); pl.o.canvas.draw(); pl)
        for side in (:right, :top), ratio in (:equal, 2), scales in ((xscale = :log10,), (yscale = :log10,), (xscale = :log10, yscale = :log2))
            alone = bounds(drawn(; aspect_ratio = ratio, colorbar = false, scales...)[1].o)
            pl = drawn(; aspect_ratio = ratio, colorbar = side, scales...)
            plot_area, bar = bounds(pl[1].o), bounds(pl[1].attr[:cbar_ax])
            @test plot_area[3] / plot_area[4] ≈ alone[3] / alone[4] rtol = 1.0e-3
            i, j = side === :right ? (2, 1) : (1, 2)
            @test all(isapprox.(bar[[i, i + 2]], plot_area[[i, i + 2]]; atol = 1.0e-6))
            @test 0 < bar[j] - plot_area[j] - plot_area[j + 2] < 0.1
        end
    end
end

@testset "GR fits an aspect ratio beside the colorbar (#2424)" begin
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        x = range(-2, 2; length = 30)
        z = [a^2 + b^2 for b in x, a in x]
        for f in (contour, heatmap), side in (:right, :left, :top, :bottom)
            pl = plot(f(x, x, z; aspect_ratio = 1, colorbar = side), plot(1:3); size = (800, 400))
            PlotsBase.prepare_output(pl)
            w, h = pl[:size] .* PlotsBase.px
            canvas = GRExt.GRViewport(0.0, 1.0, 0.0, h / w)
            vp(sp) = first(GRExt.gr_plotarea_viewport(sp, w, h, canvas))
            area = GRExt.gr_viewport_from_bbox(pl[1], PlotsBase.plotarea(pl[1]), w, h, canvas)
            GRExt.gr_update_viewport_cbar!(area, pl[1])
            drawn = vp(pl[1])
            corners(v) = [v.xmin, v.xmax, v.ymin, v.ymax]
            @test corners(drawn) ≈ corners(area)
            side in (:right, :left) && @test corners(drawn)[3:4] ≈ corners(vp(pl[2]))[3:4]
            dx, dy = -(-(PlotsBase.xlims(pl[1])...)), -(-(PlotsBase.ylims(pl[1])...))
            @test dx / dy ≈ (drawn.xmax - drawn.xmin) / (drawn.ymax - drawn.ymin)
        end
    end
end

@testset "an inset in data coordinates follows the plot area as drawn (#2359)" begin
    # a colorbar and an aspect ratio narrow the plot area of the parent
    function inset(; kw...)
        pl = plot(1:10; xlims = (0, 10), ylims = (0, 10), zcolor = 1:10, m = :circle, colorbar = true, kw...)
        plot!(pl, 1:3; inset = (1, (x = (2, 4), y = (5, 8))), subplot = 2)
        PlotsBase.prepare_output(pl)
        return pl
    end
    expected(p) = [p[1] + 0.2 * p[3], p[2] + 0.5 * p[4], 0.2 * p[3], 0.3 * p[4]]
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        for kw in ((;), (; aspect_ratio = 2))
            pl = inset(; kw...)
            w, h = pl[:size] .* PlotsBase.px
            canvas = GRExt.GRViewport(0.0, 1.0, 0.0, h / w)
            vp(sp) = (v = first(GRExt.gr_plotarea_viewport(sp, w, h, canvas)); [v.xmin, v.ymin, v.xmax - v.xmin, v.ymax - v.ymin])
            @test vp(pl[2]) ≈ expected(vp(pl[1]))
        end
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = inset()
        sprint(show, MIME("image/png"), pl)
        position(sp) = PythonPlot.pyconvert(Vector{Float64}, sp.o.get_position(original = false).bounds)
        @test position(pl[2]) ≈ expected(position(pl[1]))
    end
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        pl = inset()
        PlotsBase._update_plot_object(pl)
        parent, child = Base.get_extension(PlotsBase, :PGFPlotsXExt).pgfx_axes(pl.o)
        # an axis in mm from the bottom left, `yshift` being that of its top
        function position(axis)
            v(key) = parse(Float64, chopsuffix(axis.options[key], "mm"))
            return [v("xshift"), v("yshift") - v("height"), v("width"), v("height")]
        end
        @test position(child) ≈ expected(position(parent))
        @test all(a -> haskey(a.options, "scale only axis"), (parent, child))
        # a twin of the parent keeps to its size
        pl = plot(1:3)
        plot!(twinx(pl), 3:-1:1)
        plot!(pl, 1:3; inset = (1, (x = (1, 2), y = (1, 2))), subplot = 3)
        @test count("scale only axis", sprint(show, MIME("application/x-tex"), pl)) == 3
    end
    haskey(TEST_BACKENDS, :PlotlyJS) && with(:plotly) do
        layout = PlotsBase.plotly_layout(inset())
        function position(i)
            (x0, x1), (y0, y1) = layout[Symbol(:xaxis, i)][:domain], layout[Symbol(:yaxis, i)][:domain]
            return [x0, y0, x1 - x0, y1 - y0]
        end
        @test position(2) ≈ expected(position(1))
    end
end

@testset "texts of contour labels (#4531)" begin
    z = [x + y for x in 1:10, y in 1:10]
    clab(contour_labels) = contour(1:10, 1:10, z; levels = [5, 10, 15], contour_labels)
    text(l) = "z=$(round(Int, l))"
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        texts(pl) = (PlotsBase.prepare_output(pl); sort!(unique([PythonPlot.pyconvert(String, t.get_text()) for t in pl[1].o.texts])))
        @test texts(clab(text)) == ["z=10", "z=15", "z=5"]
        @test texts(clab(["low", "mid", "high"])) == ["high", "low", "mid"]
        @test texts(clab(["low"])) == texts(clab(true))
    end
    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        tex = sprint(show, MIME("application/x-tex"), clab(["10%", "mid_1", "high"]))
        @test all(t -> occursin("\\node {$t};", tex), ("10\\%", "mid\\_1", "high"))
        @test occursin("\\node {z=15};", sprint(show, MIME("application/x-tex"), clab(text)))
    end
    # GR only writes the values of the levels
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        @test png(clab(text)) == png(clab(true)) != png(clab(false))
    end
end

@testset "positions of contour labels (#4531)" begin
    z = [x + y for x in 1:10, y in 1:10]
    clab(; kw...) = contour(1:10, 1:10, z; levels = [5, 10, 15], kw...)
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function labels(pl)
            PlotsBase.prepare_output(pl)
            return [(PythonPlot.pyconvert(String, t.get_text()), PythonPlot.pyconvert(Tuple, t.get_position())) for t in pl[1].o.texts]
        end
        near((text, pos), expected, point) = text == expected && all(isapprox.(pos, point; atol = 0.2))
        points = [(2, 3), (7, 8), (8, 2)]
        for (contour_labels, expected) in (
                (false, ["5", "15", "10"]),
                (l -> "z=$(round(Int, l))", ["z=5", "z=15", "z=10"]),
                (["low", "mid", "high"], ["low", "high", "mid"]),
            )
            drawn = labels(clab(; contour_labels, contour_label_positions = points))
            @test length(drawn) == 3 && all(near.(drawn, expected, points))
        end
        @test isempty(labels(clab(contour_label_positions = Tuple{Int, Int}[])))
        # 3d contours have no labels
        @test isempty(labels(contour3d(1:10, 1:10, z; contour_labels = true)))
        @test isempty(labels(contour3d(1:10, 1:10, z; contour_label_positions = points)))
        @test isempty(labels(clab(levels = [100, 200], contour_label_positions = points)))
        @test length(labels(clab(contour_label_positions = [(NaN, 1), (2, 3)]))) == 1
        # the nearest line as drawn, on a linear axis it would be the other one
        x = 10 .^ range(0, 3, 100)
        pl = contour(x, 1:10, (x, y) -> x; levels = [10, 100], xscale = :log10, contour_label_positions = [(40, 5)])
        @test first(only(labels(pl))) == "100"
        days = Date(2024, 1, 1):Day(1):Date(2024, 1, 31)
        z_days = [day(d) + y for y in 1:10, d in days]
        pl = contour(days, 1:10, z_days; levels = [10, 25], contour_label_positions = [(Date(2024, 1, 20), 5)])
        @test first(only(labels(pl))) == "25"
        pl = contour((1:10)u"m", (1:10)u"s", permutedims(z); levels = [5, 15], contour_label_positions = [(800u"cm", 7u"s")])
        @test first(only(labels(pl))) == "15"
    end
    # other backends place the labels themselves
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        png(pl) = sprint(show, MIME("image/png"), pl)
        @test png(clab(contour_label_positions = [(2, 3)])) == png(clab(contour_labels = true)) != png(clab())
    end
end

@testset "PythonPlot draws one legend for twins at the same position (#2417)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:2; label = "a")
        plot!(twinx(pl), 2:3; label = "b")
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(Any, pl[1].o.get_legend()) ≡ nothing
        @test PythonPlot.pyconvert(Vector{String}, [t.get_text() for t in pl[2].o.get_legend().get_texts()]) == ["a", "b"]
    end
end

@testset "legend of twins with a series colored by values" begin
    for be in (:gr, :pythonplot)
        be ≡ :pythonplot && !haskey(TEST_BACKENDS, :PythonPlot) && continue
        with(be) do
            pl = scatter(1:3; marker_z = 1:3, label = "a")
            plot!(twinx(pl), 3:-1:1; label = "b")
            @test sprint(show, MIME("image/png"), pl) isa String
        end
    end
end

@testset "PythonPlot keeps the minor ticks of the x axis" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:4; minorgrid = true, xminorticks = 1, yminorticks = 3)
        PlotsBase.prepare_output(pl)
        ndivs(axis) = PythonPlot.pyconvert(Any, axis.get_minor_locator().ndivs)
        @test ndivs(pl[1].o.xaxis) == 2
        @test ndivs(pl[1].o.yaxis) == 4
    end
end

@testset "PythonPlot draws the error bars of a series in its legend key (#2360)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; yerror = 0.1, msc = :red, label = "a", marker = :circle)
        PlotsBase.prepare_output(pl)
        bar = first(pl[1].o.get_legend().legend_handles)
        @test PythonPlot.pyconvert(String, bar.get_marker()) == "|"
        @test PythonPlot.pyconvert(Vector{Float64}, PythonPlot.matplotlib.colors.to_rgba(bar.get_color())) == [1, 0, 0, 1]
    end
end

@testset "PythonPlot takes a number as the aspect ratio of a 3d plot" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = scatter3d(1:3, 1:3, 1:3; aspect_ratio = 2)
        PlotsBase.prepare_output(pl)
        x, y, z = PythonPlot.pyconvert(Vector{Float64}, pl[1].o.get_box_aspect())
        @test y / x ≈ 2 && z / x ≈ 1
    end
end

@testset "PythonPlot takes the middle color of a gradient without values" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        PlotsBase.prepare_output(bar(1:3; fillcolor = :viridis))
        pl = scatter(1:3; markercolor = :viridis)
        PlotsBase.prepare_output(pl)
        rgb = PythonPlot.pyconvert(Matrix{Float64}, pl[1].o.collections[0].get_facecolors())[1, 1:3]
        mid = PlotsBase.single_color(pl[1][1][:markercolor])
        @test rgb ≈ [PlotsBase.Colors.red(mid), PlotsBase.Colors.green(mid), PlotsBase.Colors.blue(mid)]
    end
end

@testset "Gaston rotates the tick labels by `rotation`" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        function settings(; kw...)
            pl = plot(1:5; kw...)
            PlotsBase.prepare_output(pl)
            return only(pl.o.axes).settings
        end
        @test occursin(r"set xtics in font '[^']*' right rotate by 45.0 ", settings(xrotation = 45))
        @test occursin(r"set xtics in font '[^']*' left rotate by -45.0 ", settings(xrotation = -45))
        @test occursin(r"set ytics in font '[^']*' center rotate by 30.0 ", settings(yrotation = 30))
        @test occursin(r"set xtics in font '[^']*' right rotate by 30.0 ", settings(xtickfontrotation = 30))
    end
end

@testset "Gaston prints its settings and plot lines in debug mode" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        PlotsBase.Commons.debug!(true)
        out = try
            mktemp() do path, io
                redirect_stdout(io) do
                    PlotsBase.prepare_output(plot(1:3; label = "a"))
                end
                flush(io)
                read(path, String)
            end
        finally
            PlotsBase.Commons.debug!(false)
        end
        @test occursin("set xlabel", out) && occursin(r"== n°1 ==\ntitle 'a' w lines", out)
    end
end

@testset "Gaston sets the log scale, 3d aspect ratio, polar ticks and legend position" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        function settings(pl)
            PlotsBase.prepare_output(pl)
            return only(pl.o.axes).settings
        end
        @test occursin("set logscale x 2;", settings(plot(1:3; xscale = :log2)))
        @test occursin("set logscale y 2.718281828459045;", settings(plot(1:3; yscale = :ln)))
        @test occursin("set view equal xyz;", settings(surface(rand(3, 3); aspect_ratio = :equal)))
        @test occursin("set rtics ( '1' 1.0, '2' 2.0, '3' 3.0 )", settings(plot(1:3, 1:3; projection = :polar, yticks = [1, 2, 3])))
        @test occursin("set key at graph 0.97, 0.97 right top vertical ", settings(plot(1:3; label = "a", legend_position = (45, :inner))))
        @test occursin("set key outside top right vertical ", settings(plot(1:3; label = "a", legend_position = (45, :outer))))
    end
end

@testset "Gaston draws contour labels, hatched fills and 3d paths" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        function plotlines(pl)
            PlotsBase.prepare_output(pl)
            return [p.plotline for p in only(pl.o.axes).plots]
        end
        @test occursin("w labels notitle", last(plotlines(contour(rand(5, 5); contour_labels = true))))
        @test occursin("fs pattern 5 ", only(plotlines(plot(Shape([(0, 0), (1, 0), (0, 1)]); fillstyle = :/))))
        @test occursin("fs pattern 4 ", only(plotlines(plot(Shape([(0, 0), (1, 0), (0, 1)]); fillstyle = Symbol('\\')))))
        # gnuplot cannot fill a 3d curve
        @test only(plotlines(path3d(1:3, 1:3, 1:3; fillrange = 0))) == only(plotlines(path3d(1:3, 1:3, 1:3)))
        @test PlotsBase.get_backend_module(:Gaston)[1].gaston_linestyle(:unknown) == 1
    end
end

@testset "Gaston warns about ticks and series types it cannot handle" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        @test_logs (:error, r"invalid input for xticks: \(1, 2\)") PlotsBase.prepare_output(plot(1:3; xticks = (1, 2)))
        @test_logs (:warn, r"ysticks is not implemented yet") PlotsBase.prepare_output(plot(1:3; seriestype = :ysticks))
    end
end

@testset "PythonPlot surface stays inside the axis limits (#2475)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        x = y = range(-3, 3, 20)
        pl = surface(x, y, [exp(-a^2 - b^2) for b in y, a in x]; xlims = (-1, 1), ylims = (-1, 1))
        PlotsBase.prepare_output(pl)
        verts = PythonPlot.pyconvert(Array, pl[1][1][:serieshandle][1]._vec)
        @test all(v -> -1 ≤ v ≤ 1, filter(!isnan, verts[1:2, :]))
    end
end

@testset "PythonPlot contourf keeps a categorical gradient flat (#4425)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = contourf(rand(8, 8); c = cgrad([:red, :green, :blue], categorical = true), levels = 10)
        PlotsBase.prepare_output(pl)
        fc = PythonPlot.pyconvert(Array, pl[1][1][:serieshandle][end].get_facecolor())
        @test size(unique(eachrow(fc))) == (3,)
    end
end

@testset "Gaston gives gnuplot the transparency of a color" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot([0, 1], [0 1 2; 1 2 3]; la = [1 0.2 0], c = :red)
        PlotsBase.prepare_output(pl)
        @test [match(r"lc rgbcolor '#(..)", p.plotline)[1] for p in first(pl.o.axes).plots] == ["00", "cc", "ff"]
        pl = scatter(1:2; ma = 1)
        PlotsBase.prepare_output(pl)
        @test occursin("pt 7 ", only(first(pl.o.axes).plots).plotline)  # a filled circle
        pl = scatter(1:2; ma = 0, msa = 1, msc = :red)
        PlotsBase.prepare_output(pl)
        @test occursin("pt 6 ps 0.8 lc rgbcolor '#00ff0000'", only(first(pl.o.axes).plots).plotline)  # an open red circle
    end
end

@testset "Gaston legend positions, scales, tick labels and mesh3d" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        settings(pl) = (PlotsBase.prepare_output(pl); first(pl.o.axes).settings)
        @test occursin("set key at graph 0.5, 0.5 left bottom", settings(plot(1:3; label = "a", legend = (0.5, 0.5))))
        @test occursin("set key outside bottom left", settings(plot(1:3; label = "a", legend = (200, :outer))))
        @test occursin("set nologscale x", settings(plot(1:3; xscale = :sqrt)))
        @test occursin("set xtics  ('' 1.0", settings(plot(1:3; formatter = :none)))
        @test_throws ArgumentError PlotsBase.prepare_output(mesh3d([0, 1, 0], [0, 0, 1], [0, 0, 0]))
        pl = surface([1 2; 1 2], [1 1; 2 2], [1 2; 3 4])  # matrix x and y
        PlotsBase.prepare_output(pl)
        @test only(first(pl.o.axes).plots) isa Gaston.Plot
    end
end

@testset "Gaston resets the settings of the plot before each subplot" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        pl = plot(plot(1:3; annotations = (2, 2, "A")), plot(1:3; grid = false))
        PlotsBase.prepare_output(pl)
        @test all(ax -> startswith(ax.settings, "reset; "), pl.o.axes)
    end
end

@testset "PythonPlot draws negative polar radii without changing the data" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        r = [1.0, -1, 2]
        pl = plot(range(0, π, 3), r; projection = :polar)
        PlotsBase.prepare_output(pl)
        @test pl[1][1][:y] == r
        line = pl[1][1][:serieshandle][1][0]
        @test PythonPlot.pyconvert(Vector{Float64}, line.get_ydata()) == [1, 1, 2]
        @test PythonPlot.pyconvert(Vector{Float64}, line.get_xdata()) ≈ [0, -π / 2, π]
    end
end

@testset "PythonPlot turns a polar plot by `theta_offset` (#4223)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; projection = :polar, theta_offset = π / 2, xflip = true)
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(Float64, pl[1].o.get_theta_offset()) ≈ π / 2
        @test PythonPlot.pyconvert(Int, pl[1].o.get_theta_direction()) == -1
    end
end

@testset "PythonPlot puts the series annotations of a 3d plot at their points" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = scatter3d([0, 1, 2], [0, 1, 2], [0, 5, 10]; series_annotations = ["A", "B", "C"])
        PlotsBase.prepare_output(pl)
        @test [PythonPlot.pyconvert(Float64, t._z) for t in pl[1].o.texts] == [0, 5, 10]
    end
end

@testset "PythonPlot draws `markerstrokestyle` (#4877)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function dashes(style)
            pl = scatter(1:2; markerstrokestyle = style)
            PlotsBase.prepare_output(pl)
            return PythonPlot.pyconvert(Any, pl[1].o.collections[0].get_linestyle()[0][1])
        end
        @test dashes(:solid) ≡ nothing
        @test dashes(:dash) isa AbstractVector
    end
end

@testset "PythonPlot lays out a plot the same at any dpi (#733)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function bounds(dpi; kw...)
            pl = plot(1:3; dpi, title = "T", xlabel = "x", ylabel = "y", label = "a", kw...)
            PlotsBase.prepare_output(pl)
            return collect(PythonPlot.pyconvert(Any, pl[1].o.get_position().bounds))
        end
        for kw in ((;), (; legend = :outerright), (; margin = 5PlotsBase.mm))
            @test maximum(abs, bounds(300; kw...) .- bounds(100; kw...)) < 0.01
        end
    end
end

@testset "PythonPlot fills an infinite fillrange to the edge of the plot area (#4075)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function heights(fr)
            pl = plot([1, 2], [1, 1]; fillrange = fr, ylims = (0, 2), legend = false)
            PlotsBase.prepare_output(pl)
            fills = pl[1].o.collections
            PythonPlot.pyconvert(Int, PythonPlot.pybuiltins.len(fills)) == 0 && return nothing
            return extrema(PythonPlot.pyconvert(Matrix{Float64}, fills[0].get_paths()[0].vertices)[:, 2])
        end
        @test heights(Inf) == heights(2) == (1, 2)
        @test heights(-Inf) == heights(0) == (0, 1)
    end
end

@testset "PythonPlot shows the exponent of a log tick as a superscript" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(10 .^ (0:2); yscale = :log10)
        @test PlotsBase.get_ticks(pl[1], :y)[2] == ["\$\\mathdefault{10^{$e}}\$" for e in 0:2]
    end
end

@testset "PythonPlot draws a natural log axis" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:10; xscale = :ln)
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(Float64, pl[1].o.xaxis.get_transform().base) ≈ ℯ
    end
end

@testset "a backend that is not supported or not loaded is reported" begin
    struct OtherBackend <: PlotsBase.AbstractBackend end
    PlotsBase.backend_name(::OtherBackend) = :other
    current = PlotsBase.backend()
    @test_logs (:error, "Unsupported backend other") PlotsBase.backend(OtherBackend())
    @test_logs (:error, "Unsupported backend bogus") PlotsBase.backend(:bogus)
    @test PlotsBase.backend() ≡ current
    initialized = :gaston ∈ PlotsBase._initialized_backends
    delete!(PlotsBase._initialized_backends, :gaston)
    try
        @test_logs (:warn, r"`:gaston` is not initialized") match_mode = :any PlotsBase.backend(:gaston)
        @test PlotsBase.backend() ≡ current
    finally
        initialized && push!(PlotsBase._initialized_backends, :gaston)
    end
end

@testset "showing a plot without a backend asks for one" begin
    with(:none) do
        @test_logs (:warn, r"No backend activated yet") match_mode = :any PlotsBase._display(plot(1:3))
    end
end

@testset "GR draws constant heatmaps, mesh3d of polygon vectors and other less common plots" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        png(pl) = sprint(show, MIME("image/png"), pl)
        # a constant z gets a range of one next to it
        @test GRExt.gr_clims(heatmap(zeros(2, 2))[1]) == (0, 1)
        @test GRExt.gr_clims(heatmap(fill(-1.0, 2, 2))[1]) == (-1, 0)
        svg = sprint(show, MIME("image/svg+xml"), mesh3d([0, 1, 1, 0], [0, 0, 1, 1], zeros(4); connections = [[1, 2, 3], [1, 3, 4]], fillcolor = :blue))
        @test count("fill=\"#0000ff\"", svg) == 2
        pl = contour(rand(5, 5); levels = 3)
        contour!(pl, rand(5, 5); levels = 5)
        @test_logs (:warn, r"different levels share a colorbar") match_mode = :any png(pl)
        @test_logs (:warn, r"transparency not supported") match_mode = :any png(heatmap(0:2, 0:1, rand(2, 3); proj = :polar, fillalpha = 0.5))
        for pl in (
                heatmap([1, 2, 4], 1:2, rand(2, 3); fillalpha = 0.5),
                heatmap([1, 2, 4], 1:2, rand(2, 3) .+ 1; colorbar_scale = :log10),
                plot3d(1:3, 1:3, 1:3; annotations = (2, 2, 2, "a")),
                plot3d(1:3, 1:3, 1:3; xguide = "x", yguide = "y", camera = (-60, 30)),
                plot(1:3; yrotation = 45),
                plot(range(0, 2π, 8), 1 .+ rand(8); proj = :polar, fillrange = 0.5),
            )
            @test png(pl) isa String
        end
    end
end

@testset "GR draws a wireframe with matrices for x and y" begin
    with(:gr) do
        svg(pl) = sprint(show, MIME("image/svg+xml"), pl)
        u, v = range(0, 2π, 7), range(0, π, 5)
        X = [cos(a) * sin(b) for b in v, a in u]
        Y = [sin(a) * sin(b) for b in v, a in u]
        Z = [cos(b) for b in v, a in u]
        # a cell of a curvilinear grid each, filled with the background and outlined
        @test count("fill=\"#ffffff\"", svg(wireframe(X, Y, Z))) ≥ 24
        # a rectangular grid is drawn as from vectors
        xs, ys, zs = 1:3, 1:4, [i + j^2 for j in 1:4, i in 1:3]
        xg, yg = [i for j in ys, i in xs], [j for j in ys, i in xs]
        lines(pl) = [m.match for m in eachmatch(r" (?:points|d)=\"[^\"]*\"", svg(pl))]
        @test lines(wireframe(xg, yg, zs)) == lines(wireframe(xs, ys, zs))
    end
end

@testset "GR draws the front faces of a mesh3d last" begin
    with(:gr) do
        cns = ([0, 0, 0, 1], [1, 2, 3, 2], [2, 3, 1, 3])
        for projection_type in (:ortho, :persp)
            pl = mesh3d([0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]; connections = cns, c = [:red, :green, :blue, :orange], projection_type)
            svg = sprint(show, MIME("image/svg+xml"), pl)
            drawn = [m[1] for m in eachmatch(r"fill=\"#(ff0000|008000|0000ff|ffa500)\"", svg)]
            @test drawn == ["ff0000", "008000", "ffa500", "0000ff"]
        end
    end
end

@testset "a shape takes a value for each corner in `fill_z` (#3044)" begin
    x, y, v = [0, 1, 1, 0], [0, 0, 1, 1], [1, 2, 3, 6]
    two = [Shape(x, y), Shape(x .+ 2, y)]
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        img(shape, fill_z) = sprint(show, MIME("image/png"), plot(shape; fill_z, clims = (1, 6)))
        img(Shape(x, y), [3])  # the first render differs from the next ones
        @test img(Shape(x, y), v) == img(Shape(x, y), [3])
        @test img(two, [v; reverse(v)]) == img(two, [3, 3])
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        shaded(shape, fill_z; kw...) = begin
            pl = plot(shape; fill_z, kw...)
            sprint(show, MIME("image/png"), pl)
            [c for c in pl[1].o.collections if occursin("TriMesh", string(c))]
        end
        mesh = only(shaded(Shape(x, y), v))
        @test PythonPlot.pyconvert(Matrix{Int}, mesh._triangulation.triangles) == [0 1 2; 0 2 3]
        @test length(shaded(two, [v; v])) == 2
        @test isempty(shaded(Shape(x, y), [3]))
        @test isempty(shaded(two, [3, 4]))
        @test isempty(shaded(Shape(Float64[], Float64[]), [1]))
        @test isempty(shaded(Shape(x .+ 1, y), v; xscale = :log10))
    end
end

@testset "mesh3d with a value for each vertex colors a face by their mean (#3480)" begin
    x, y, z = [0, 1, 0, 1, 0, 1], [0, 0, 1, 1, 2, 2], [0, 0, 1, 1, 0, 0]
    tris = [(1, 2, 3), (2, 4, 3), (3, 4, 5), (4, 6, 5)]
    ijk = ([0, 1, 2, 3], [1, 3, 3, 5], [2, 2, 4, 4])
    values, means = [1, 2, 3, 4, 5, 12], [2.0, 3.0, 4.0, 7.0]
    for pkg in (:GR, :PythonPlot)
        haskey(TEST_BACKENDS, pkg) && with(Symbol(lowercase(string(pkg)))) do
            img(connections, fill_z) = sprint(show, MIME("image/png"), mesh3d(x, y, z; connections, fill_z, clims = (1, 12)))
            img(tris, means)  # the first render differs from the next ones
            for connections in (tris, ijk)
                @test img(connections, values) == img(connections, means)
            end
            # as many triangles found as points: their order is unknown, so the values stay with the vertices
            found(fill_z) = sprint(
                show, MIME("image/svg+xml"),
                mesh3d([0, 4, 2, 1.5, 2.5], [0, 0, 4, 1, 1.5], zeros(5); fill_z, c = cgrad([:black, :red]), clims = (1, 100), colorbar = false),
            )
            red = r"fill(=\"|: )#ff0000"
            @test occursin(red, found(fill(100, 5)))
            @test !occursin(red, found([1, 1, 1, 1, 100]))
            # fewer vertices than faces
            faces = [(1, 2, 3), (1, 3, 4), (1, 4, 2), (2, 3, 4), (1, 2, 4)]
            pl = mesh3d([0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]; connections = faces, fill_z = 1:4)
            @test !isempty(sprint(show, MIME("image/png"), pl))
        end
    end
end

@testset "GR mirrors meshes, markers, annotations and arrows on flipped 3d axes" begin
    with(:gr) do
        # the faces, markers, arrows and annotations in the order they are drawn
        function drawn(pl)
            svg = sprint(show, MIME("image/svg+xml"), pl)
            pattern = r"<path [^>]*?fill=\"#(?:ff0000|008000|0000ff|ffa500)\"[^>]*?/>|<polyline [^>]*?stroke:#0000ff;[^>]*?/>"
            return [m.match for m in eachmatch(pattern, replace(svg, r"clip-path=\"[^\"]*\" " => ""))]
        end
        x, y, z = [0, 1, 0, 0], [0, 0, 1, 0], [1, 1, 1, 10]
        connections, c = ([0, 0, 0, 1], [1, 2, 3, 2], [2, 3, 1, 3]), [:red, :green, :blue, :orange]
        mesh(x, y, z; kw...) = mesh3d(x, y, z; connections, c, kw...)
        @test drawn(mesh(x, y, z; xflip = true, yflip = true)) == drawn(mesh(1 .- x, 1 .- y, z))
        @test drawn(mesh(x, y, z; zflip = true)) == drawn(mesh(x, y, 11 .- z))
        @test drawn(mesh(x, y, z; zscale = :log10, zflip = true)) == drawn(mesh(x, y, 10 ./ z; zscale = :log10))
        markers(x, z; kw...) = scatter3d(
            x, [0, 0, 1], z; marker = Shape([(-1, -1), (1, -1), (-1, 1)]), c = :blue, xlims = (0, 1),
            series_annotations = [text("a", :red), text("b", :red), text("c", :red)], annotations = (x[2], 1, z[2], text("d", :green)), kw...
        )
        @test drawn(markers([0, 1, 0.2], [1, 2, 4]; xflip = true)) == drawn(markers([1, 0, 0.8], [1, 2, 4]))
        arrow(x; kw...) = plot3d(x, [0, 0, 1], [0, 0, 1]; arrow = true, c = :blue, xlims = (0, 1), kw...)
        @test drawn(arrow([0, 1, 0.8]; xflip = true)) == drawn(arrow([1, 0, 0.2]))
        # a log axis keeps the flip of a surface too
        xs, ys, zs = 1:3, 1:3, [i^2 + j^2 for i in 1:3, j in 1:3]
        # the paths which aren't black or white are the cells
        faces(pl) = sort([m.match for m in eachmatch(r"d=\"[^\"]*\" fill=\"#(?!000000|ffffff)[0-9a-f]{6}\"", sprint(show, MIME("image/svg+xml"), pl))])
        surf(xs, zs; kw...) = surface(xs, ys, zs; zscale = :log10, fillalpha = 0.5, framestyle = :none, colorbar = false, kw...)
        @test faces(surf(xs, zs; xflip = true)) == faces(surf(xs, reverse(zs; dims = 2)))
        # a cell keeps its color on a flipped z axis
        colors(pl) = sort([parse.(Int, (m[1], m[2], m[3]); base = 16) for m in eachmatch(r"fill=\"#(?!000000|ffffff)(..)(..)(..)\"", sprint(show, MIME("image/svg+xml"), pl))])
        for zscale in (:identity, :log10)
            # within a step of the 256 colors
            flipped, plain = colors(surf(xs, zs; zscale, zflip = true)), colors(surf(xs, zs; zscale))
            @test all(((a, b),) -> maximum(abs.(a .- b)) ≤ 3, zip(flipped, plain))
        end
    end
end

@testset "PythonPlot draws log colorbar scales, hatched shapes, a right title and contours of given colors" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pc(T, x) = PythonPlot.pyconvert(T, x)
        drawn(pl) = (show(IOBuffer(), MIME("image/png"), pl); pl)
        handle(pl) = only(pl[1][1][:serieshandle])
        pl = drawn(heatmap(rand(3, 3) .+ 1; colorbar_scale = :log10))
        @test pc(String, handle(pl).norm.__class__.__name__) == "LogNorm"
        pl = drawn(plot(PlotsBase.Shape([0, 1, 1], [0, 0, 1]); fillstyle = :/))
        @test "/" in [pc(Any, p.get_hatch()) for p in pl[1].o.patches]
        @test pc(String, drawn(plot(1:3; title = "t", titlelocation = :right))[1].o._right_title.get_text()) == "t"
        edges = pc(Matrix{Float64}, handle(drawn(contour(rand(5, 5); linecolor = [:red, :blue]))).get_edgecolor())
        @test edges[1:2, :] == [1 0 0 1; 0 0 1 1]
        # a surface with its contours on the three planes
        @test length(drawn(surface(1:5, 1:5, rand(5, 5); contours = true))[1][1][:serieshandle]) == 4
    end
end

@testset "PythonPlot draws a gray image with ColorVectorSpace loaded" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(PlotsBase.Colors.Gray.(rand(3, 3)))
        show(IOBuffer(), MIME("image/png"), pl)
        @test PythonPlot.pyconvert(String, only(pl[1][1][:serieshandle]).get_array().dtype.name) == "float64"
    end
end

@testset "PythonPlot keeps the marker of a path with markevery in its key (#2523)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:10; marker = :circle, markevery = 3, label = "a")
        show(IOBuffer(), MIME("image/png"), pl)
        @test PythonPlot.pyconvert(String, only(pl[1].o.get_legend().legend_handles).get_marker()) == "o"
    end
end

@testset "a formula with \\\\ row breaks is drawn one formula per line (#3883)" begin
    @test PlotsBase.tex_rows(L"a_1 \\ b") == "\$a_1\$\n\$b\$"
    @test PlotsBase.tex_rows(
        L"""
        \begin{split}
            Some\\
            text
        \end{split}
        """
    ) == "\$Some\$\n\$text\$"
    @test PlotsBase.tex_rows(L"α \\ β") == "\$α\$\n\$β\$"
    @test PlotsBase.tex_rows(
        L"""
        \begin{aligned}
        a &= b \\
        c \& d +
            e
        \end{aligned}
        """
    ) == "\$a = b\$\n\$c \\& d + e\$"
    @test PlotsBase.tex_rows(L"a_1") == "\$a_1\$" && PlotsBase.tex_rows("a \\\\ b") == "a \\\\ b"
    @test PlotsBase.tex_rows(:auto) ≡ :auto
    for t in (L"\begin{matrix} a \\ b \end{matrix}", "\$a\$ \\\\ \$b\$")
        @test PlotsBase.tex_rows(t) == t
    end
    with(:gr) do
        img(t) = (fn = tempname() * ".png"; png(plot(1:3; title = t), fn); load(fn))
        img(L"a")  # the first render differs from the next ones
        @test img(L"a_1 \\ b") == img(latexstring("a_1") * "\n" * latexstring("b"))
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; title = L"a_1 \\ b", xguide = L"x \\ y", label = L"c \\ d", annotation = (2, 2, L"e \\ f"))
        PlotsBase.prepare_output(pl)
        @test PythonPlot.pyconvert(String, pl[1].o.title.get_text()) == "\$a_1\$\n\$b\$"
        label = only(pl[1].o.get_legend().get_texts()).get_text()
        @test PythonPlot.pyconvert(String, label) == "\$c\$\n\$d\$"
    end
end

@testset "GR writes figures without a temporary file (#3513)" begin
    with(:gr) do
        mktempdir() do dir
            missing_dir = joinpath(dir, "missing")
            withenv("TMPDIR" => missing_dir, "TMP" => missing_dir, "TEMP" => missing_dir) do
                for (mime, head) in ("image/png" => "\x89PNG", "image/svg+xml" => "<?xml", "application/pdf" => "%PDF")
                    @test startswith(String(repr(MIME(mime), plot(1:3))), head)
                end
            end
        end
    end
end

@testset "GR leaves no file behind when drawing throws (#3513)" begin
    with(:gr) do
        pl = plot(1:3; annotations = (1, 2, 3, "a z coordinate in 2d"))
        mktempdir() do dir
            withenv("TMPDIR" => dir, "TMP" => dir, "TEMP" => dir) do
                @test_throws Exception show(devnull, MIME("image/png"), pl)
                @test isempty(readdir(dir))
            end
        end
    end
end

@testset "GR draws only the heatmap cells within the axis limits (#2816)" begin
    GRExt = Base.get_extension(PlotsBase, :GRExt)
    e = 0.5:1:20.5
    @test GRExt.gr_visible_cells(e, 0.5, 20.5) == 1:20
    @test GRExt.gr_visible_cells(e, 3.7, 10.2) == 4:10
    @test GRExt.gr_visible_cells(e, -5, 30) == 1:20
    @test isempty(GRExt.gr_visible_cells(e, 30, 40))
    @test GRExt.gr_visible_cells([0.0, 1, 3, 10], 0.5, 5) == 1:3
    @test GRExt.gr_visible_cells(e, NaN, 5) == 1:20
    z = reshape(collect(1.0:400.0), 20, 20)
    png(p) = (io = IOBuffer(); show(io, MIME("image/png"), p); take!(io))
    with(:gr) do
        kw = (; clims = (1, 400), xlims = (0.5, 10.5), size = (400, 300))
        @test png(heatmap(1:20, 1:20, z; kw...)) == png(heatmap(1:10, 1:20, z[:, 1:10]; kw...))
        a = rand(20, 20)
        @test png(heatmap(1:20, 1:20, z; fillalpha = a, kw...)) ==
            png(heatmap(1:10, 1:20, z[:, 1:10]; fillalpha = a[:, 1:10], kw...))
        # `drawimage` ignores the flip, so a heatmap wider than the limits was mirrored onto the wrong cells
        kw = (; kw..., xflip = true)
        @test png(heatmap(1:20, 1:20, z; kw...)) == png(heatmap(1:10, 1:20, z[:, 1:10]; kw...))
    end
end

@testset "GR legend key of a `Shape` marker" begin
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        function reds(; kw...)
            fn = tempname() * ".png"
            png(scatter(1:3; mc = :red, msw = 0, ms = 8, kw...), fn)
            return count(c -> c.r > 0.9 && c.g < 0.1 && c.b < 0.1, load(fn))
        end
        shape = Shape([(-1, -1), (0, 1), (1, -1)])
        for m in (shape, [shape, :circle, :circle])
            @test reds(; m, label = "s") > reds(; m, label = "")
        end
    end
end

@testset "GR scales fonts, lines and markers by category (#2811)" begin
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        function img(pl)
            fn = tempname() * ".png"
            png(pl, fn)
            return load(fn)
        end
        reds(pl) = count(c -> c.r > 0.9 && c.g < 0.1 && c.b < 0.1, img(pl))
        line(; kw...) = plot(1:3; lw = 4, lc = :red, legend = false, kw...)
        marker(; kw...) = scatter(1:3; mc = :red, msw = 0, ms = 10, legend = false, kw...)
        note(; kw...) = plot(1:3; lc = :white, annotations = (2, 2, text("MMM", 20, :red)), legend = false, kw...)

        @test img(line(; scaling = (fonts = 1, lines = 1, markers = 1))) == img(line())
        @test reds(line(; scaling = (lines = 2,))) > 1.6reds(line())
        @test reds(line(; scaling = (markers = 2,))) == reds(line())
        @test reds(marker(; scaling = (markers = 2,))) > 3reds(marker())
        @test reds(marker(; scaling = (lines = 2,))) == reds(marker())
        @test reds(note(; scaling = (fonts = 2,))) > 2.5reds(note())
        @test reds(note(; scaling = (lines = 2, markers = 2))) == reds(note())
        # the room for the text follows its size
        area(; kw...) = (pl = plot(1:3; title = "t", xguide = "x", kw...); img(pl); pl[1].plotarea)
        @test PlotsBase.width(area(; scaling = (fonts = 2,))) < PlotsBase.width(area())
        @test area(; scaling = (lines = 2, markers = 2)) == area()
        @test area(; thickness_scaling = 2, scaling = (fonts = 0.5,)) == area()
    end
end

@testset "PythonPlot scales fonts, lines and markers by category (#2811)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function sizes(; kw...)
            pl = plot(1:3; lw = 2, title = "t", xguide = "x", label = "l", kw...)
            scatter!(pl, 1:3; ms = 5, msw = 1)
            show(IOBuffer(), MIME("image/png"), pl)
            ax = pl[1].o
            float(x) = PythonPlot.PythonCall.pyconvert(Float64, x)
            return (
                fonts = float.((ax.title.get_fontsize(), ax.xaxis.label.get_fontsize(), ax.get_legend().get_texts()[0].get_fontsize())),
                lines = float.((ax.get_lines()[0].get_linewidth(), ax.collections[0].get_linewidths()[0])),
                markers = float(ax.collections[0].get_sizes()[0]),
            )
        end
        base = sizes()
        @test sizes(; scaling = (fonts = 2,)) == (; base..., fonts = 2 .* base.fonts)
        @test sizes(; scaling = (lines = 2,)) == (; base..., lines = 2 .* base.lines)
        @test sizes(; scaling = (markers = 2,)) == (; base..., markers = 4base.markers)
        @test sizes(; thickness_scaling = 2, scaling = (fonts = 0.5,)).fonts == base.fonts

        # shapes holding their annotations follow the text
        boxes(; kw...) = (pl = bar(1:2; series_annotations = PlotsBase.series_annotations(["a", "b"], :rect), kw...); show(IOBuffer(), MIME("image/png"), pl); PythonPlot.PythonCall.pyconvert(Float64, pl[1].o.collections[0].get_sizes()[0]))
        @test boxes(; scaling = (fonts = 2,)) ≈ 4boxes()
        @test boxes(; scaling = (markers = 2,)) == boxes()
    end
end

@testset "Gaston scales fonts, lines and markers by category (#2811)" begin
    haskey(TEST_BACKENDS, :Gaston) && with(:gaston) do
        function confs(; kw...)
            pl = plot(1:3; lw = 2, label = "l", title = "t", kw...)
            scatter!(pl, 1:3; ms = 5)
            show(IOBuffer(), MIME("image/png"), pl)
            gsp = pl[1].o
            return gsp.settings, join((c.plotline for c in gsp.plots), '\n')
        end
        settings, curves = confs()
        @test confs(; scaling = (fonts = 1, lines = 1, markers = 1)) == (settings, curves)
        s, c = confs(; scaling = (fonts = 2,))
        @test c == curves && occursin(",28'", s) && !occursin(",28'", settings)
        s, c = confs(; scaling = (lines = 3,))
        @test occursin("lw 6", c) && occursin("set key", s) && occursin("box lw 3", s)
        @test occursin("ps 2.0", last(confs(; scaling = (markers = 2,)))) && occursin("ps 1.0", curves)
    end
end

@testset "GR leaves out an inset outside the figure" begin
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        drawn(pl) = sprint(show, MIME("image/png"), pl)
        for inset in ((1, (x = (8, 12), y = (6, 9))), (1, (x = (12, 15), y = (6, 9))), (1, bbox(0.8, 0.3, 0.4, 0.3)))
            pl = plot(1:10)
            plot!(pl, 1:10; inset, subplot = 2)
            @test (@test_logs (:warn, r"outside the figure") match_mode = :any drawn(pl)) == drawn(plot(1:10))
        end
    end
end

@testset "a `line_z` with too few values says so" begin
    haskey(TEST_BACKENDS, :GR) && with(:gr) do
        drawn(pl) = sprint(show, MIME("image/png"), pl)
        @test_throws "`line_z` has 2 values, too few to color segment 3" drawn(plot(1:6; marker = :o, line_z = [1, 2]))
        @test_throws "`line_z` has 0 values" drawn(plot(1:6; line_z = Float64[]))
        # a value for each segment between the gaps, and for each shape
        @test drawn(plot(1:6; line_z = 1:5)) isa String
        @test drawn(plot([1, 2, 3, 4, 5, NaN]; line_z = 1:4)) isa String
        @test drawn(plot(Shape([0, 1, 1], [0, 0, 1]); line_z = [1])) isa String
    end
end

@testset "an empty series with a `line_z` draws" begin
    for backend in values(TEST_BACKENDS)
        with(backend) do
            pl = plot(Float64[]; line_z = Float64[], label = "a")
            plot!(pl, 1:3; label = "b")
            mime = get((unicodeplots = "text/plain", pgfplotsx = "application/x-tex"), backend, "image/png")
            @test sprint(show, MIME(mime), pl) isa String
        end
    end
end
