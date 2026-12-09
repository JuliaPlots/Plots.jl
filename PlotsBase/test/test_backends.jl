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
        @test concrete ≡ typeof(PlotsBase.backend_instance(Symbol(lowercase(string(pkg)))))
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

        pl = plot(map(plot, 1:3)..., layout = (2, 2))
        @test show(io, pl) isa Nothing

        pl = plot(map(plot, 1:2)..., layout = @layout([° _; _ °]))
        @test show(io, pl) isa Nothing

        redirect_stdout(devnull) do
            show(plot(1:2))
        end

        pl = histogram(randn(100))
        @test !occursin("\e[38;5;0m", sprint(show, MIME("text/plain"), pl; context = :color => true))
    end
end

is_pkgeval() || @testset "PlotlyJS" begin
    with(:plotlyjs) do
        PlotlyJSExt = PlotsBase.get_backend_module(:PlotlyJS)[1]
        @test backend() == PlotlyJSExt.PlotlyJSBackend()
        pl = plot(rand(10))
        @test pl isa Plot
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
        @test filesize(fn) > 1_000
    end
    !(Sys.islinux() && is_latest("release")) && continue
    skip = vcat(PlotsBase._backend_skips[be], skipped_examples, broken_examples)
    PlotsBase.test_examples(be; skip, callback, disp = is_ci(), strict = true)  # `ci` display for coverage
    closeall()
end

@testset "GR colorbar_ticks horizontal" begin
    with(:gr) do
        p = heatmap(rand(10, 10); colorbar = :top, colorbar_ticks = [0.3, 0.6, 0.9])
        io = IOContext(IOBuffer(), :color => true)
        @test show(io, p) isa Nothing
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

@testset "GR fills a ribbon with a gap in two parts (#2923)" begin
    with(:gr) do
        svg = sprint(show, MIME("image/svg+xml"), plot(1:5, 1:5; ribbon = [1, 1, NaN, 1, 1], legend = false))
        @test count(r"<path[^>]*fill-opacity=\"0.5\"", svg) == 2
    end
end

@testset "GR takes the alpha of a marker color (#3144)" begin
    with(:gr) do
        opacities(pl) = [m[1] for m in eachmatch(r"<circle[^>]* fill-opacity=\"([\d.]+)\"", sprint(show, MIME("image/svg+xml"), pl))]
        colors = [RGBA(1, 0, 0, 0), RGBA(1, 0, 0, 0.3), RGBA(1, 0, 0, 1)]
        @test opacities(scatter(1:3; color = colors, legend = false)) == ["0", "0.3", "1"]
        @test all(==("0.5"), opacities(scatter(1:3; color = colors, markeralpha = 0.5, legend = false)))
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

@testset "GR draws the polar axes over a polar heatmap (#5759)" begin
    with(:gr) do
        pl = heatmap(range(0, 2π, 10), 0:5, rand(6, 10); projection = :polar, colorbar = false)
        svg = sprint(show, MIME("image/svg+xml"), pl)
        @test first(findlast("<polyline", svg)) > first(findfirst("<image", svg))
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
        pts = match(r"<polyline[^>]*stroke:#009af9[^>]* points=\"([\d.]+),([\d.]+) ([\d.]+),([\d.]+)", svg)
        x0, y0, x1, y1 = parse.(Float64, pts.captures)
        # θ = 0 lies right of the center, θ = π / 2 above it
        @test x0 > x1 && y0 > y1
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

@testset "GR draws a volume (#4689)" begin
    with(:gr) do
        svg(v...) = sprint(show, MIME("image/svg+xml"), plot(v...; seriestype = :volume))
        @test occursin("<image", svg(rand(8, 8, 8)))
        @test occursin("<image", svg(rand(Float32, 8, 8, 8)))
        @test occursin("<image", svg(rand(1:5, 8, 8, 8)))
        @test occursin("<image", svg(rand(8, 8, 8), 1:8, 1:8, 1:8))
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
        fill = match(r"<path[^>]* d=\"([^\"]*)\"[^>]* fill=\"#009af9\"", svg)[1]
        xs = [parse(Float64, m[1]) for m in eachmatch(r"[ML]\s*([-\d.e]+)", fill)]
        # the bar points to the left of the center, which is about half of the 2400 wide canvas
        @test maximum(xs) < 1300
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
        @test png(surface(x, y, 10 .^ z; zscale = :log10, kw...)) == plain
        @test png(surface(10 .^ x, y, z; kw...)) != plain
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

@userplot CBarDemo
@recipe function f(cb::CBarDemo)
    seriestype := :heatmap
    colorbar_width := 0.15
    colorbar_border_color := :red
    return cb.args[1]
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

@testset "GR closes the outline of a shape marker (#4260)" begin
    with(:gr) do
        pl = scatter([1]; markershape = Shape([(-1, -1), (0, 1), (1, -1)]), framestyle = :none, legend = false)
        pts = split(only(m[1] for m in eachmatch(r"<polyline[^>]* points=\"([^\"]*)\"", sprint(show, MIME("image/svg+xml"), pl))))
        @test length(pts) == 4 && first(pts) == last(pts)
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

@testset "PythonPlot keeps the minor ticks of the x axis" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:4; minorgrid = true, xminorticks = 1, yminorticks = 3)
        PlotsBase.prepare_output(pl)
        ndivs(axis) = PythonPlot.pyconvert(Any, axis.get_minor_locator().ndivs)
        @test ndivs(pl[1].o.xaxis) == 2
        @test ndivs(pl[1].o.yaxis) == 4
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
