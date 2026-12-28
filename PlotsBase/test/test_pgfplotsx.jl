using Test, PlotsBase, Unitful, LaTeXStrings
const PGFPlotsX = PlotsBase.get_backend_module(:PGFPlotsX)[1].PGFPlotsX

function create_plot(args...; kwargs...)
    pl = plot(args...; kwargs...)
    return pl, repr("application/x-tex", pl)
end

function create_plot!(args...; kwargs...)
    pl = plot!(args...; kwargs...)
    return pl, repr("application/x-tex", pl)
end

function get_pgf_axes(pl)
    PlotsBase._update_plot_object(pl)
    return PlotsBase.get_backend_module(:PGFPlotsX)[1].pgfx_axes(pl.o)
end

with(:pgfplotsx) do
    @testset "Omit extra option keys" begin
        _, output = create_plot(1:5; size = (560, 360))
        axis_size(key) = Regex("(?:\\[|, )" * key * "=\\{[^}]+\\}")
        tex = String(output)
        @test !occursin("tight background", tex)
        @test occursin(axis_size("width"), tex)
        @test occursin(axis_size("height"), tex)

        _, output = create_plot(
            1:5; extra_kwargs = Dict(:subplot => Dict(:omit => ("width", "height")))
        )
        tex = String(output)
        @test occursin(raw"\begin{axis}", tex)
        @test !occursin(axis_size("width"), tex)
        @test !occursin(axis_size("height"), tex)
        @test !occursin(r"(?:\[|,)\s*omit(?:=|,|\])", tex)

        _, output = create_plot(
            1:5;
            extra_kwargs = Dict(
                :subplot => Dict(:omit => :height, "width" => "5cm"),
            ),
        )
        tex = String(output)
        @test occursin(", width={5cm}", tex)
        @test !occursin(axis_size("height"), tex)

        _, output = create_plot(
            1:5;
            extra_kwargs = Dict(
                :plot => Dict(
                    :omit => :show_background_rectangle,
                    :add => raw"\coordinate (extra) at (0,0);",
                ),
                :subplot => Dict(:omit => ["width", "not an option"], "width" => "5cm"),
                :series => Dict(:omit => :line_width),
            ),
        )
        tex = String(output)
        lines = split(tex, '\n')
        picture = only(filter(l -> startswith(l, raw"\begin{tikzpicture}"), lines))
        axis = only(filter(l -> startswith(l, raw"\begin{axis}"), lines))
        series = only(filter(l -> startswith(lstrip(l), raw"\addplot["), lines))
        @test !occursin("show background rectangle", picture)
        @test occursin("background rectangle/.style", picture)
        @test occursin(raw"\coordinate (extra) at (0,0);", tex)
        @test !occursin(axis_size("width"), axis)
        @test occursin(axis_size("height"), axis)
        @test !occursin("line width", series)
        @test occursin("line width", axis)
        @test_throws ArgumentError create_plot(
            1:5; extra_kwargs = Dict(:subplot => Dict(:omit => 42))
        )
    end

    @testset "Omit options from all elements of one series" begin
        extras = Dict{Symbol, Any}(:omit => :line_width, :line_width => "8pt")
        for omit in (false, true)
            p = plot(1:5; linewidth = 4, label = "retained")
            kwargs = Dict(:series => (omit ? extras : Dict(:line_width => "8pt")))
            create_plot!(p, 1:5, [1, 2, NaN, 4, 5]; linewidth = 3, label = "split", extra_kwargs = kwargs)
            contents = only(get_pgf_axes(p)).contents
            paths = filter(x -> x isa PGFPlotsX.Plot, contents)
            @test length(paths) == 3
            @test haskey(paths[1].options, "line width")
            @test all(x -> haskey(x.options, "line width") == !omit, paths[2:3])
            @test count(x -> x isa PGFPlotsX.LegendEntry, contents) == 2
            !omit && @test paths[3].options["line width"] == "8pt"
        end

        # An empty series must not apply its options to the previous series.
        p = plot(1:5; linewidth = 4, label = "retained")
        create_plot!(
            p, 1:5, fill(NaN, 5); label = "empty",
            extra_kwargs = Dict(:series => Dict(:omit => :line_width)),
        )
        path = only(filter(x -> x isa PGFPlotsX.Plot, only(get_pgf_axes(p)).contents))
        @test haskey(path.options, "line width")
    end

    @testset "Omit options without recomputing layout" begin
        function panel_options(extra_kwargs)
            p = plot(
                hcat(1:5, (1:5) .^ 2); layout = grid(1, 2; widths = [0.3, 0.7]),
                size = (700, 320), legend = false,
            )
            create_plot!(p, 5:-1:1; subplot = 2, extra_kwargs)
            return map(axis -> axis.options, get_pgf_axes(p))
        end

        control = panel_options(Dict())
        omitted = panel_options(Dict(:subplot => Dict(:omit => (:width, :height))))
        @test length(control) == length(omitted) == 2
        @test control[1]["width"] != control[2]["width"]
        @test control[1]["xshift"] != control[2]["xshift"]
        for key in ("width", "height", "xshift", "yshift")
            @test omitted[1][key] == control[1][key]
        end
        @test !haskey(omitted[2], "width")
        @test !haskey(omitted[2], "height")
        @test omitted[2]["xshift"] == control[2]["xshift"]
        @test omitted[2]["yshift"] == control[2]["yshift"]
    end

    @testset "Omit axis options generated by a series" begin
        p, _ = create_plot([1 2; 3 4]; seriestype = :heatmap)
        @test haskey(only(get_pgf_axes(p)).options, "view")
        p, _ = create_plot(
            [1 2; 3 4]; seriestype = :heatmap,
            extra_kwargs = Dict(:subplot => Dict(:omit => :view)),
        )
        @test !haskey(only(get_pgf_axes(p)).options, "view")
    end

    @testset "Omit the look of the Plots theme" begin
        theme(dict...) = Dict(:omit => :theme, dict...)
        extra_kwargs = Dict(:plot => theme(), :subplot => theme(), :series => theme())
        paths(p) = filter(x -> x isa PGFPlotsX.Plot, only(get_pgf_axes(p)).contents)

        p = plot(1:3; title = "t", xlabel = "x", label = "a", legend = :topleft, extra_kwargs)
        axis = only(get_pgf_axes(p)).options
        @test !haskey(axis, "axis background/.style")
        @test !haskey(axis, "x grid style")
        @test !haskey(axis["title style"], "font")
        @test haskey(axis["title style"], "at")
        @test haskey(axis["legend style"], "at") && !haskey(axis["legend style"], "fill")
        @test haskey(axis, "xmin") && axis["xlabel"] == "x"
        path = only(paths(p))
        @test path.incremental
        @test !haskey(path.options, "color") && !haskey(path.options, "line width")
        @test path.options["mark"] == "none"
        _, output = create_plot(1:3; extra_kwargs)
        @test !occursin("background rectangle", String(output))

        # one entry of the cycle list for each series, however many commands it takes
        p = plot([1:4 [1, NaN, 3, 4] 2:5]; label = ["a" "b" "c"], extra_kwargs)
        shifts = filter(x -> x isa String && occursin("cycle list shift", x), only(get_pgf_axes(p)).contents)
        @test length(paths(p)) == 4
        @test shifts == ["\\pgfplotsset{cycle list shift=-1}", "\\pgfplotsset{cycle list shift=0}"]

        # a filled series and its markers take the color of the cycle list too
        bar_path = first(paths(bar(1:3; extra_kwargs)))
        @test haskey(bar_path.options, "fill") && bar_path.options["fill"] ≡ nothing
        @test haskey(bar_path.options, "area legend")

        # colors and sizes which carry data stay
        path = first(paths(scatter(1:3; marker_z = 1:3, extra_kwargs)))
        @test !path.incremental && haskey(path.options, "color")
        @test haskey(first(paths(scatter(1:3; ms = [2, 4, 6], extra_kwargs))).options, "mark size")

        # as do options given next to `:theme`, and names are omitted along with it
        p, _ = create_plot(
            1:3; extra_kwargs = Dict(
                :subplot => theme(:omit => (:theme, :width), "title style" => PGFPlotsX.Options("color" => "blue")),
                :series => theme("line width" => "2pt", :color => "red"),
            ),
        )
        axis = only(get_pgf_axes(p)).options
        @test axis["title style"]["color"] == "blue"
        @test !haskey(axis, "width") && haskey(axis, "height")
        path = only(paths(p))
        @test path.options["line width"] == "2pt" && path.options["color"] == "red"
    end

    pl = plot(1:5)
    axis = first(get_pgf_axes(pl))
    @test pl.o.the_plot isa PGFPlotsX.TikzDocument
    @test pl.series_list[1].plotattributes[:quiver] ≡ nothing
    @test count(x -> x isa PGFPlotsX.Plot, axis.contents) == 1
    @test !haskey(axis.contents[1].options.dict, "fill")
    @test occursin("documentclass", PlotsBase.pgfx_preamble(pl))
    @test occursin("documentclass", PlotsBase.pgfx_preamble())

    @testset "Bold text (#4131)" begin
        tex(; kw...) = String(last(create_plot(1:2; title = "t", kw...)))
        @test !occursin("bfseries", tex())
        @test occursin("\\bfseries\\boldmath", tex(titlefontweight = :bold))
    end

    @testset "Legends" begin
        pl = plot(rand(5, 2), lab = ["1" ""], arrow = true)
        scatter!(pl, rand(5), label = :auto)
        axis_contents = first(get_pgf_axes(pl)).contents
        leg_entries = filter(x -> x isa PGFPlotsX.LegendEntry, axis_contents)
        series = filter(x -> x isa PGFPlotsX.Plot, axis_contents)
        @test length(leg_entries) == 2
        @test length(series) == 5
        @test !haskey(series[1].options.dict, "forget plot")
        @test haskey(series[2].options.dict, "forget plot")
        @test haskey(series[3].options.dict, "forget plot")
        @test haskey(series[4].options.dict, "forget plot")
        @test !haskey(series[5].options.dict, "forget plot")
        reversed(pl) = haskey(first(get_pgf_axes(pl)).options.dict, "reverse legend")
        @test !reversed(plot(rand(5, 2)))
        @test reversed(plot(rand(5, 2), legend_order = :reversed))
        pl = plot(rand(5, 2), legend_order = [2, 1])
        @test_logs (:warn, r"can only reverse") get_pgf_axes(pl)
        # a legend placed by its angle
        leg = first(get_pgf_axes(plot(1:2; label = "a", legend = (0, :outer)))).options["legend style"]
        @test leg["anchor"] == "west"
        leg = first(get_pgf_axes(plot(1:2; label = "a", legend = (at = (0.5, 0.5), anchor = "north")))).options["legend style"]
        @test leg["anchor"] == "north"
    end

    @testset "Outer right legend has room of its own" begin
        function room(; kw...)
            pl = plot(rand(10, 4); layout = 4, label = "a very long legend label here", kw...)
            PlotsBase.prepare_output(pl)
            return PlotsBase.rightpad(pl[1]) / PlotsBase.px
        end
        for legend in (:outerright, :outertopright, :outerbottomright, (1.05, 0.5), (0, :outer))
            # a long label gets a third of the subplot, the rest is left to the axis
            @test room(; legend) ≈ 100
        end
        for legend in (:topright, :outerleft, (180, :outer), (45, :inner))
            @test room(; legend) == 0
        end
        @test 20 < room(; legend = :outerright, label = "data") < 50
        @test room(; legend = :outerright, label = "") == 0
        # the axis keeps a part of a small subplot
        @test room(; legend = :outerright, size = (300, 200)) ≈ 50
        # also in columns of other widths, where pgfplots would fail on a negative one
        for layout in (@layout([a; b c d]), @layout([a{0.2w} b]), @layout([[a b c] d; e f]))
            pl = plot(rand(10, 6); layout, legend = :outerright, label = "a very long legend label here")
            tex = sprint(show, MIME("application/x-tex"), pl)
            widths = [parse(Float64, m[1]) for m in eachmatch(r" width=\{(-?[\d.]+)mm\}", tex)]
            @test length(widths) == length(pl.subplots) && all(≥(30), widths)
        end
    end

    @testset "Insets have the size of their box" begin
        pl = plot(1:3; size = (600, 400))
        plot!(pl, 1:3; inset = (1, bbox(0.5, 0.1, 0.4, 0.3)), subplot = 2)
        PlotsBase.prepare_output(pl)
        parent, inset = get_pgf_axes(pl)
        @test haskey(inset.options, "scale only axis")
        @test !haskey(parent.options, "scale only axis")
        len(x) = parse(Float64, chop(x; tail = 2))
        # 40% of the axis of its parent, which has 45pt less than its width
        @test len(inset["width"]) ≈ 0.4 * (len(parent["width"]) - 45 * 25.4 / 72)
    end

    @testset "Colorbar goes past the ticks of a twin" begin
        pl = heatmap(rand(3, 3))
        @test !haskey(first(get_pgf_axes(pl))["colorbar style"], "xshift")
        plot!(twinx(pl), 1:3, [100, 200, 300])
        PlotsBase.prepare_output(pl)
        axis, twin = get_pgf_axes(pl)
        @test haskey(axis["colorbar style"], "xshift")
        @test axis["width"] == twin["width"]
        @test PlotsBase.rightpad(pl[1]) > 0 * PlotsBase.mm
    end

    @testset "Surface with NaN" begin
        opts = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(surface([1 NaN; 3 4]))).contents)).options
        @test opts["unbounded coords"] == "jump"
    end

    @testset "Colorbar of a single value" begin
        for pl in (heatmap(fill(2.0, 2, 2)), scatter([1], [1]; marker_z = [2]))
            axis = first(get_pgf_axes(pl))
            @test (axis["point meta min"], axis["point meta max"]) == (1.5, 2.5)
        end
        axis = first(get_pgf_axes(scatter(1:2; marker_z = [NaN, NaN])))
        @test (axis["point meta min"], axis["point meta max"]) == (0, 1)
    end

    @testset "Heatmap of cell edges" begin
        # an image too, drawn as a heatmap of its cell edges
        for pl in (heatmap(0:3, [1, 10, 100], rand(2, 3); yscale = :log10), plot(rand(PlotsBase.RGB, 2, 3)))
            opts = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
            @test (opts["mesh/rows"], opts["mesh/cols"]) == (3, 2)
        end
        table = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(heatmap(0:3, [1, 10, 100], rand(2, 3); yscale = :log10))).contents)).data
        @test unique(table.content.data[:, 1]) == [0.5, 1.5, 2.5]
        @test unique(table.content.data[:, 2]) ≈ [sqrt(10), sqrt(1000)]
    end

    @testset "Heatmap colored between the centers of its cells (#2857)" begin
        opt = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(heatmap([1 2 3; 4 5 6]; interpolate = true))).contents)).options
        @test haskey(opt, "surf") && opt["shader"] == "interp" && opt["mesh/rows"] == 7
    end

    @testset "the legend of a path with markevery takes its marker (#2523)" begin
        opt = first(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(plot(1:10; marker = :circle, markevery = 3, label = "a"))).contents)).options
        @test opt["legend image post style"]["mark"] == "*"
    end

    @testset "mesh3d of polygons" begin
        pl = mesh3d([0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5); connections = [(1, 2, 3, 4), (2, 5, 3)])
        table = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents))["patch table"]
        @test split(table, r"\\\\\s*"; keepempty = false) == ["0 1 2", "0 2 3", "1 4 2"]
    end

    @testset "mesh3d with a gradient color" begin
        pl = mesh3d([0, 1, 1, 0], [0, 0, 1, 1], zeros(4); connections = [(1, 2, 3), (1, 3, 4)], c = cgrad([:red, :blue]))
        opt = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
        @test opt["fill"] isa PlotsBase.Colorant && opt["faceted color"] isa PlotsBase.Colorant
    end

    @testset "mesh3d with a palette" begin
        cols = [palette(:tab10)[i] for i in 1:2]
        rgb(c) = "rgb=$(Float64(c.r)),$(Float64(c.g)),$(Float64(c.b))"
        for (fill_z, faces) in ((nothing, cols), ([1, 2], [palette(:tab10)[1], palette(:tab10)[10]]))
            pl = mesh3d([0, 1, 1, 0], [0, 0, 1, 1], zeros(4); connections = [(1, 2, 3), (1, 3, 4)], c = palette(:tab10), fill_z)
            opt = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
            @test split(opt["patch table with point meta"], r"\\\\\s*"; keepempty = false) ==
                ["i j k c", "0 1 2 " * rgb(faces[1]), "0 2 3 " * rgb(faces[2])]
            @test opt["color"] == opt["faceted color"] == PlotsBase.plot_color(cols[1])
            @test occursin("patch table with point meta", sprint(show, MIME("application/x-tex"), pl))
        end
    end

    @testset "mesh3d colored face by face (#3480)" begin
        pl = mesh3d(
            [0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5);
            connections = [(1, 2, 3, 4), (2, 5, 3)], fill_z = [1, 2], fillcolor = cgrad([:red, :blue]),
        )
        opt = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
        @test split(opt["patch table with point meta"], r"\\\\\s*"; keepempty = false) ==
            ["i j k c", "0 1 2 rgb=1.0,0.0,0.0", "0 2 3 rgb=1.0,0.0,0.0", "1 4 2 rgb=0.0,0.0,1.0"]
        @test opt["point meta"] == "explicit symbolic"
        @test !haskey(opt, "fill")
        pl = mesh3d([0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5); connections = [(1, 2, 3, 4), (2, 5, 3)], fillcolor = [:red, :blue])
        opt = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
        @test split(opt["patch table with point meta"], r"\\\\\s*"; keepempty = false) ==
            ["i j k c", "0 1 2 rgb=1.0,0.0,0.0", "0 2 3 rgb=1.0,0.0,0.0", "1 4 2 rgb=0.0,0.0,1.0"]
    end

    @testset "mesh3d with a value for each vertex (#3480)" begin
        mesh(connections, fill_z) = mesh3d([0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5); connections, fill_z, fillcolor = cgrad([:red, :blue]))
        rows(pl) = split(only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options["patch table with point meta"], r"\\\\\s*"; keepempty = false)[2:end]
        # each face takes the color of the mean of its polygon, here 2.5 and 10 / 3 of 1 to 5
        @test rows(mesh([(1, 2, 3, 4), (2, 5, 3)], 1:5)) ==
            ["0 1 2 rgb=0.625,0.0,0.375", "0 2 3 rgb=0.625,0.0,0.375", "1 4 2 rgb=0.4166666666666665,0.0,0.5833333333333335"]
        # as many values as faces color the faces
        ijk = ([0, 0, 0, 1, 1], [1, 2, 3, 2, 4], [2, 3, 1, 3, 2])
        @test rows(mesh(ijk, 1:5))[[1, end]] == ["0 1 2 rgb=1.0,0.0,0.0", "1 4 2 rgb=0.0,0.0,1.0"]
    end

    @testset "Surface of matrix x and y" begin
        u, v = range(0, 2π, 6), range(0, π, 4)
        X, Y, Z = [cos(a) * sin(b) for b in v, a in u], [sin(a) * sin(b) for b in v, a in u], [cos(b) for b in v, a in u]
        for st in (:surface, :wireframe)
            plots = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(plot(X, Y, Z; seriestype = st))).contents)
            @test only(plots)["mesh/rows"] == 6
            @test only(plots).data.content.data == [vec(X) vec(Y) vec(Z)]
        end
    end

    @testset "3D docs example" begin
        n = 100
        ts = range(0, stop = 8π, length = n)
        x = ts .* map(cos, ts)
        y = (0.1ts) .* map(sin, ts)
        z = 1:n
        pl = plot(
            x,
            y,
            z,
            zcolor = reverse(z),
            m = (10, 0.8, :blues, PlotsBase.stroke(0)),
            leg = false,
            cbar = true,
            w = 5,
        )
        pl = plot!(pl, zeros(n), zeros(n), 1:n, w = 10)
        axis = first(get_pgf_axes(pl))
        if @test_nowarn(haskey(axis.options.dict, "colorbar"))
            @test axis["colorbar"] ≡ nothing
        end
    end

    @testset "Quiver limits reach the arrow tips" begin
        pl = quiver([1, 2, 3], [1, 2, 1]; quiver = ([1, 0.5, -1], [0.5, 1, 1]))
        @test PlotsBase.axis_limits(pl[1], :x)[2] ≥ 3 && PlotsBase.axis_limits(pl[1], :y)[2] ≥ 3
        # every form of `quiver` the recipe takes
        for (q, u) in (([(1, 0.5), (0.5, 1), (-1, 1)], [1, 0.5, -1]), ((x, y) -> (x / 2, y / 2), [0.5, 1, 1.5]), (0.5, [0.5, 0.5, 0.5]))
            plots = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(quiver([1, 2, 3], [1, 2, 1]; quiver = q))).contents)
            @test only(plots).data.content.data[:, 3] == u
        end
        pl = quiver(-1:1, -1:1, (x, y) -> (-y, x))
        @test size(only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).data.content.data, 1) == 9
        @test pl[1][:aspect_ratio] ≡ :equal
    end

    @testset "Heatmap with a reversed x keeps the y axis on the left" begin
        # seen from above in 3d, where pgfplots puts the axis on the side of the data
        opt(pl) = first(get_pgf_axes(pl)).options
        z = [1 2 3; 4 5 6]
        @test opt(heatmap(z; xflip = true))["axis y line*"] == "right"
        @test opt(heatmap(z; xflip = true, ymirror = true))["axis y line*"] == "left"
        @test opt(heatmap(z; xflip = true, framestyle = :box))["yticklabel pos"] == "right"
        @test opt(plot(1:3; xflip = true))["axis y line*"] == "left"
    end

    @testset "Wireframe in its line color" begin
        pl = wireframe(1:3, 1:3, [1 2 3; 2 3 4; 3 4 5]; linecolor = :red, linewidth = 2)
        opts = only(first(get_pgf_axes(pl)).contents).options
        @test opts["point meta"] == "{symbolic={1.0,0.0,0.0}}" && opts["line width"] == 2
    end

    @testset "Surface on a log z axis" begin
        # colored by z, not by the log of z that pgfplots takes by default there
        meta(pl) = get(only(first(get_pgf_axes(pl)).contents).options.dict, "point meta", nothing)
        x = y = 1:3
        @test meta(surface(x, y, (a, b) -> a * b; zscale = :log10)) == "rawz"
        @test meta(surface(x, y, (a, b) -> a * b)) ≡ nothing
    end

    @testset "Color docs example" begin
        y = rand(100)
        plot(
            0:10:100,
            rand(11, 4),
            lab = "lines",
            w = 3,
            palette = :grays,
            fill = 0,
            α = 0.6,
        )
        pl = scatter!(
            y,
            zcolor = abs.(y .- 0.5),
            m = (:hot, 0.8, PlotsBase.stroke(1, :green)),
            ms = 10 * abs.(y .- 0.5) .+ 4,
            lab = ["grad", "", "ient"],
        )
        axis = first(get_pgf_axes(pl))
        @test count(x -> x isa PGFPlotsX.LegendEntry, axis.contents) == 6
        @test count(x -> x isa PGFPlotsX.Plot, axis.contents) == 108 # each marker is its own plot, fillranges create 2 plot-objects
        marker = axis.contents[15]
        @test marker isa PGFPlotsX.Plot
        @test marker.options["mark"] == "*"
        @test marker.options["mark options"]["color"] == RGBA{Float64}(colorant"green", 0.8)
        @test marker.options["mark options"]["line width"] == 0.75 # 1px is 0.75pt
    end

    @testset "Marks drawn as lines take the marker color" begin
        pl = scatter(1:2, [1 2; 2 1]; m = [:x :circle], c = [:red :blue], msc = :black)
        plots = filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)
        @test [p["mark options"]["color"] for p in plots] == [RGBA(1, 0, 0, 1), RGBA(0, 0, 0, 1)]
    end

    @testset "Plot in pieces" begin
        pl = plot(rand(100) / 3, reg = true, fill = (0, :green), label = :auto)
        scatter!(pl, rand(100), markersize = 6, c = :orange, label = :auto)
        axis_contents = first(get_pgf_axes(pl)).contents
        leg_entries = filter(x -> x isa PGFPlotsX.LegendEntry, axis_contents)
        series = filter(x -> x isa PGFPlotsX.Plot, axis_contents)
        @test length(leg_entries) == 2
        @test length(series) == 4
        @test haskey(series[1].options.dict, "forget plot")
        @test !haskey(series[2].options.dict, "forget plot")
        @test haskey(series[3].options.dict, "forget plot")
        @test !haskey(series[4].options.dict, "forget plot")
    end

    @testset "Marker types" begin
        markers = filter(
            (
                m -> begin
                    m in PlotsBase.supported_markers()
                end
            ),
            PlotsBase.Commons._shape_keys,
        )
        markers = reshape(markers, 1, length(markers))
        n = length(markers)
        x = (range(0, stop = 10, length = n + 2))[2:(end - 1)]
        y = repeat(reshape(reverse(x), 1, :), n, 1)
        @test scatter(
            x,
            y,
            m = (8, :auto),
            lab = map(string, markers),
            bg = :linen,
            xlim = (0, 10),
            ylim = (0, 10),
        ) isa PlotsBase.Plot
    end

    @testset "Shape markers" begin
        # sized by the mark size, and declared for each series on the plot drawn
        tri, sq = Shape([(-1, -1), (1, -1), (0, 1)]), Shape([-1, 1, 1, -1], [-1, -1, 1, 1])
        pl = plot(scatter(1:2; marker = tri), scatter([1:2 1:2]; marker = [tri sq]))
        marks = [p.options["mark"] for ax in get_pgf_axes(pl) for p in ax.contents if p isa PGFPlotsX.Plot && haskey(p.options.dict, "mark")]
        decls = filter(contains("pgfdeclareplotmark"), pl.o.the_plot.preamble)
        @test length(marks) == 3 && allunique(marks)
        @test all(m -> any(contains("{$m}"), decls), marks)
        @test all(contains("\\pgfplotmarksize"), decls)
    end

    @testset "Layout" begin
        @test plot(
            PlotsBase.fakedata(100, 10),
            layout = 4,
            palette = [:grays :blues :hot :rainbow],
            bg_inside = [:orange :pink :darkblue :black],
        ) isa PlotsBase.Plot
    end

    @testset "Polar plots" begin
        Θ = range(0, stop = 1.5π, length = 100)
        r = abs.(0.1 * randn(100) + sin.(3Θ))
        @test plot(Θ, r, proj = :polar, m = 2) isa PlotsBase.Plot

        # a `polaraxis` has no log mode, the radii are transformed instead
        pl = plot(Θ, exp.(Θ), proj = :polar, yscale = :log10)
        tex = sprint(show, MIME("application/x-tex"), pl)
        @test occursin("y coord trafo", tex)
        @test !occursin("ymode", tex)
        tex = sprint(show, MIME("application/x-tex"), plot(pl; ylims = (1, 100), yflip = true))
        @test occursin("ymin={100", tex) && occursin("($(log(100)))-(\\pgfmathresult)", tex)
        for lims in ((-1, 100), (0, 100))
            pl = plot(Θ, exp.(Θ), proj = :polar, yscale = :log10, ylims = lims)
            tex = sprint(show, MIME("application/x-tex"), pl)
            @test !occursin("Inf", tex) && !occursin("NaN", tex)
        end
    end

    @testset "Drawing shapes" begin
        verts = [
            (-1.0, 1.0),
            (-1.28, 0.6),
            (-0.2, -1.4),
            (0.2, -1.4),
            (1.28, 0.6),
            (1.0, 1.0),
            (-1.0, 1.0),
            (-0.2, -0.6),
            (0.0, -0.2),
            (-0.4, 0.6),
            (1.28, 0.6),
            (0.2, -1.4),
            (-0.2, -1.4),
            (0.6, 0.2),
            (-0.2, 0.2),
            (0.0, -0.2),
            (0.2, 0.2),
            (-0.2, -0.6),
        ]
        x = 0.1:0.2:0.9
        y = 0.7 * rand(5) .+ 0.15
        @test plot(
            x,
            y,
            line = (3, :dash, :lightblue),
            marker = (Shape(verts), 30, RGBA(0, 0, 0, 0.2)),
            bg = :pink,
            fg = :darkblue,
            xlim = (0, 1),
            ylim = (0, 1),
            leg = false,
        ) isa PlotsBase.Plot

        # a bar or shape of its own color for each value (#5278)
        pl = bar(1:3, color = [:red, :green, :blue])
        shapes = filter(x -> x isa PGFPlotsX.Plot && haskey(x.options.dict, "fill"), first(get_pgf_axes(pl)).contents)
        @test [s.options["fill"] for s in shapes] == PlotsBase.plot_color.([:red, :green, :blue])
    end

    @testset "Histogram 2D" begin
        @test histogram2d(randn(10_000), randn(10_000), nbins = 20) isa PlotsBase.Plot
    end

    @testset "Heatmap-like" begin
        xs = [string("x", i) for i in 1:10]
        ys = [string("y", i) for i in 1:4]
        z = float((1:4) * reshape(1:10, 1, :))
        pl = heatmap(xs, ys, z, aspect_ratio = 1)
        axis = first(get_pgf_axes(pl))
        if @test_nowarn(haskey(axis.options.dict, "colorbar"))
            @test axis["colorbar"] ≡ nothing
            @test axis["colormap name"] == "plots1"
        end

        @test wireframe(xs, ys, z, aspect_ratio = 1) isa PlotsBase.Plot
        # TODO: clims are wrong

        # the colormap comes with the axis, so that figures can share one preamble (#2741)
        pl = plot(heatmap(rand(3, 3); color = :reds), heatmap(rand(3, 3); color = :blues))
        maps = [axis["colormap"] for axis in get_pgf_axes(pl)]
        @test startswith(maps[1], "{plots1}{rgb(") && startswith(maps[2], "{plots2}{rgb(")
        @test !occursin("colormap={plots", PlotsBase.pgfx_preamble(pl))

        # the axis shrinks to the aspect ratio, as with the other backends, github.com/JuliaPlots/Plots.jl/issues/4766
        axis = first(get_pgf_axes(heatmap(1:4, 1:4, rand(4, 4); aspect_ratio = :equal, xlims = (0.5, 4.5))))
        @test axis["unit vector ratio"] == "1 1" && axis["unit rescale keep size"] == "false"
        @test !haskey(first(get_pgf_axes(plot(1:3))).options.dict, "unit vector ratio")
    end

    @testset "Axis line and tick widths (#1099, #4261)" begin
        axis = first(get_pgf_axes(plot(1:2; border_width = 2, tick_line_width = 3)))
        @test axis["x axis line style"]["line width"] == 2
        @test axis["y tick style"]["line width"] == 3
        @test !haskey(first(get_pgf_axes(plot(1:2)))["y tick style"].dict, "line width")
    end

    @testset "Colorbar style" begin
        pl = heatmap(
            rand(10, 10);
            colorbar_width = 0.08,
            colorbar_height = 0.5,
            colorbar_border_color = :red,
            colorbar_border_width = 2,
        )
        style = first(get_pgf_axes(pl))["colorbar style"]
        @test style["width"] == "0.08*\\pgfkeysvalueof{/pgfplots/parent axis width}"
        @test style["height"] == "0.5*\\pgfkeysvalueof{/pgfplots/parent axis height}"
        @test style["axis line style"]["color"] == PlotsBase.plot_color(:red)
        @test style["axis line style"]["line width"] == 2

        # backend defaults are kept when nothing is requested
        style = first(get_pgf_axes(heatmap(rand(10, 10))))["colorbar style"]
        @test !haskey(style.dict, "width")
        @test !haskey(style.dict, "height")
        @test !haskey(style.dict, "axis line style")
        @test !haskey(style.dict, "ytick style")
        @test !haskey(style.dict, "yticklabels")

        # tick marks
        style = first(
            get_pgf_axes(
                heatmap(
                    rand(10, 10);
                    colorbar_tick_color = :blue,
                    colorbar_tick_line_width = 2,
                ),
            ),
        )["colorbar style"]
        @test style["ytick style"]["color"] == PlotsBase.plot_color(:blue)
        @test style["ytick style"]["line width"] == 2

        # custom tick labels and a custom formatter must reach the colorbar
        style = first(
            get_pgf_axes(
                heatmap(rand(10, 10); colorbar_ticks = ([0.2, 0.8], ["lo", "hi"])),
            ),
        )["colorbar style"]
        @test style["yticklabels"] == "{lo,hi}"
        style = first(
            get_pgf_axes(heatmap(rand(10, 10); colorbar_formatter = x -> "test")),
        )["colorbar style"]
        @test occursin("test", style["yticklabels"])
        # SI prefixes, without the common factor pgfplots adds to small values or in math mode
        style = first(get_pgf_axes(heatmap(1.0e-6 .* [1 2; 3 4]; colorbar_formatter = :si)))["colorbar style"]
        @test occursin("µ", style["yticklabels"]) && !style["scaled y ticks"]
        axis = first(get_pgf_axes(plot(1:3, [1.0e-6, 1.0e-3, 1]; yscale = :log10, yformatter = :si)))
        @test axis["yticklabels"] == "{1µ,10µ,100µ,1m,10m,100m,1}"
        # `:none` keeps the ticks without labels, also on a log axis
        axis = first(get_pgf_axes(plot(1:3, [1, 10, 100]; yscale = :log10, formatter = :none)))
        @test axis["xticklabels"] == "{,,,,}" && axis["yticklabels"] == "{,,}"
        style = first(get_pgf_axes(heatmap([1 2; 3 4]; colorbar_formatter = :none)))["colorbar style"]
        @test occursin(r"^\{,*\}$", style["yticklabels"])
        axis = first(get_pgf_axes(plot(1:3; proj = :polar, formatter = :none)))
        @test occursin(r"^\{,*\}$", axis["xticklabels"])

        # a log colorbar scale maps the colors, not only the labels
        z = reshape(collect(0.01:0.01:1), 10, 10)
        axis = first(get_pgf_axes(heatmap(z; colorbar_scale = :log10)))
        @test axis["point meta min"] ≈ -2
        @test axis["point meta max"] ≈ 0
        @test axis["colorbar style"]["ytick"] == "{-2.0,-1.0,0.0}"
        axis = first(get_pgf_axes(heatmap(z)))
        @test axis["point meta min"] ≈ 0.01
        @test axis["point meta max"] ≈ 1

        # a colorbar on top goes above the title
        axis = first(get_pgf_axes(heatmap(z; colorbar = :top, title = "t")))
        @test axis["colorbar style"]["at"] == "(parent axis.north |- $(axis["title style"]["name"]).north)"
        @test axis["colorbar shift/.style"] == ""
    end

    @testset "Contours" begin
        x = 1:0.5:20
        y = 1:0.5:10
        f(x, y) = (3x + y^2) * abs(sin(x) + cos(y))
        X = repeat(reshape(x, 1, :), length(y), 1)
        Y = repeat(y, 1, length(x))
        Z = map(f, X, Y)
        p2 = contour(x, y, Z)
        p1 = contour(x, y, f, fill = true)
        p3 = contour3d(x, y, Z)
        @test plot(p1, p2) isa PlotsBase.Plot
        @test_nowarn PlotsBase._update_plot_object(p3)
        # TODO: colorbar for filled contours

        # contour lines of a single color, as on a heatmap
        pl = contour!(heatmap(x, y, Z), x, y, Z; color = :white)
        plots = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)
        @test last(plots)["contour prepared"]["draw color"] == RGBA(1, 1, 1, 1)
        @test first(get_pgf_axes(contour(x, y, Z; color = :black))) isa PGFPlotsX.Axis
    end

    @testset "Varying colors" begin
        t = range(0, stop = 1, length = 100)
        θ = (6π) .* t
        x = t .* cos.(θ)
        y = t .* sin.(θ)
        p1 = plot(x, y, line_z = t, linewidth = 3, legend = false)
        p2 = scatter(x, y, marker_z = (x, y) -> x + y, color = :bwr, legend = false)
        @test plot(p1, p2) isa PlotsBase.Plot
    end

    @testset "A line_z line is one mesh plot" begin
        plots(pl) = filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)
        y = [1.0, 3.0, 2.0, NaN, 4.0, 1.0, 2.0]
        pl = plot(1:7, y; line_z = 1:7, label = "a")
        # the first segment carries the legend entry
        first_segment, mesh = plots(pl)
        @test haskey(mesh.options.dict, "mesh")
        @test mesh.options["shader"] == "flat corner"
        @test mesh.options["point meta"] == "\\thisrow{meta}"
        @test haskey(mesh.options.dict, "forget plot")
        @test count("\\addlegendentry", String(repr("application/x-tex", pl))) == 1
        @test length(plots(plot(1:7, 1:7, 1:7; line_z = 1:7))) == 2
        # what a mesh can't draw stays a plot per segment
        for kw in ((linewidth = 1:6,), (linestyle = :dash,), (markershape = :circle,), (colorbar_scale = :log10,))
            @test length(plots(plot(1:7, 1:7; line_z = 1:7, kw...))) ≥ 6
        end
        # nor the colors of a gradient which the colormap of the axis is not
        pl = plot(1:7, 1:7; line_z = 1:7, c = :viridis)
        plot!(pl, 1:7, 2:8; line_z = 1:7, c = :plasma)
        @test length(plots(pl)) == 2 + 6
    end

    @testset "Framestyles" begin
        # TODO: support :semi
        pl = scatter(
            fill(randn(10), 6),
            fill(randn(10), 6),
            framestyle = [:box :semi :origin :zerolines :grid :none],
            title = [":box" ":semi" ":origin" ":zerolines" ":grid" ":none"],
            color = permutedims(1:6),
            layout = 6,
            label = "",
            markerstrokewidth = 0,
            ticks = -2:2,
        )
        for (i, axis) in enumerate(get_pgf_axes(pl))
            opts = axis.options
            # just check by indexing (not defined -> throws)
            opts["x axis line style"]
            opts["y axis line style"]
            if i == 3
                opts["axis x line*"]
                opts["axis y line*"]
            end
            @test true
        end

        # no ticks of pgfplots' own, and an axis with nothing around it fills its size
        opts = first(get_pgf_axes(plot(1:3; ticks = nothing))).options
        @test opts["xtick"] == opts["ytick"] == "\\empty"
        @test haskey(opts.dict, "scale only axis")
        @test !haskey(first(get_pgf_axes(plot(1:3; ticks = nothing, title = "t"))).options.dict, "scale only axis")
    end

    @testset "draw_arrow keeps the axis styles (#5166)" begin
        for da in (false, true)
            opts = first(get_pgf_axes(plot(1:5, framestyle = :axes, draw_arrow = da))).options
            @test opts["axis y line*"] == "left"
            @test !haskey(opts.dict, "axis y line")
            @test haskey(opts["y axis line style"].dict, "-stealth") == da
        end
    end

    @testset "Quiver" begin
        x = (-2pi):0.2:(2 * pi)
        y = sin.(x)

        u = ones(length(x))
        v = cos.(x)
        pl = plot(x, y, quiver = (u, v), arrow = true)
        @test pl isa PlotsBase.Plot
        # the head is tikz's own scaled by the arrow, not one point long, github.com/JuliaPlots/Plots.jl/issues/4909
        tex = sprint(PGFPlotsX.print_tex, first(get_pgf_axes(plot([1, 2], [2, 2]; arrow = arrow(:closed, :head, 2, 1.5)))))
        @test occursin("Stealth[scale length = 2.0, scale width = 1.5]", tex)
        # a 3d path keeps its z, and its arrow head points in 3d
        plots = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(plot3d(1:3, 1:3, 1:3; arrow = true))).contents)
        @test haskey(first(plots)["quiver"].dict, "w")
        @test size(last(plots).data.content.data, 2) == 3
        # TODO: could adjust limits to fit arrows if too long, but how ?
        # mktempdir() do path
        #    @test_nowarn savefig(pl, path*"arrow.pdf")
        # end

        # pgfplots has no quiver on a log axis, the arrows are paths with tips there
        plots(pl) = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)
        tips(p) = !haskey(p.options.dict, "quiver") && any(k -> occursin("Stealth", k), keys(p.options.dict))
        pl = plot(1:3, 1:3; quiver = ([1, 1, 1], [1, 1, 1]), seriestype = :quiver, xscale = :log10)
        @test length(plots(pl)) == 3 && all(tips, plots(pl))
        @test tips(only(plots(plot([1, 10, 100], [1, 3, 2]; arrow = true, yscale = :log10))))
        # arrows with a color of their own, and one that isn't finite left out (#2925)
        pl = plot(1:3, 1:3; quiver = ([1, NaN, 1], [1, 1, 1]), seriestype = :quiver, line_z = [1, 2, 3], c = cgrad([:red, :blue]))
        @test [p["color"] for p in plots(pl)] == [RGBA(1, 0, 0, 1), RGBA(0, 0, 1, 1)]
        pl = plot(1:3, 1:3; quiver = ([1, NaN, 1], [1, 1, 1]), seriestype = :quiver)
        @test size(only(plots(pl)).data.content.data, 1) == 2
    end

    @testset "Annotations" begin
        y = rand(10)
        ann = (3, y[3], PlotsBase.text("this is \\#3", :left))
        pl = plot(y, annotations = ann, leg = false)
        axis_content = first(get_pgf_axes(pl)).contents
        nodes = filter(x -> !isa(x, PGFPlotsX.Plot), axis_content)
        @test length(nodes) == 1
        mktempdir() do path
            file_path = joinpath(path, "annotations.tex")
            @test_nowarn savefig(pl, file_path)
            open(file_path) do io
                lines = readlines(io)
                @test count(s -> occursin("node", s), lines) == 1
            end
        end
        annotate!(
            [
                (5, y[5], PlotsBase.text("this is \\#5", 16, :red, :center)),
                (10, y[10], PlotsBase.text("this is \\#10", :right, 20, "courier")),
            ]
        )
        axis_content = first(get_pgf_axes(pl)).contents
        nodes = filter(x -> !isa(x, PGFPlotsX.Plot), axis_content)
        @test length(nodes) == 3
        mktempdir() do path
            file_path = joinpath(path, "annotations.tex")
            @test_nowarn savefig(pl, file_path)
            open(file_path) do io
                lines = readlines(io)
                @test count(s -> occursin("node", s), lines) == 3
            end
        end
        pl = scatter!(
            range(2, stop = 8, length = 6),
            rand(6),
            marker = (50, 0.2, :orange),
            series_annotations = [
                "series",
                "annotations",
                "map",
                "to",
                "series",
                PlotsBase.text("data", :green),
            ],
        )
        axis_content = first(get_pgf_axes(pl)).contents
        nodes = filter(x -> !isa(x, PGFPlotsX.Plot), axis_content)
        @test length(nodes) == 9
        mktempdir() do path
            file_path = joinpath(path, "annotations.tex")
            @test_nowarn savefig(pl, file_path)
            open(file_path) do io
                lines = readlines(io)
                @test count(s -> occursin("node", s), lines) == 9
            end
            # test .tikz extension
            file_path = joinpath(path, "annotations.tikz")
            @test_nowarn savefig(pl, file_path)
            @test_nowarn open(file_path) do io
            end
        end

        # no node at a point that is not drawn
        pl = scatter([1, 2, 3], [1, NaN, 3]; series_annotations = ["a", "b", "c"])
        @test count(x -> !isa(x, PGFPlotsX.Plot), first(get_pgf_axes(pl)).contents) == 2
    end

    @testset "Ribbon" begin
        aa = rand(10)
        bb = rand(10)
        cc = rand(10)
        conf = [aa - cc bb - cc]
        pl = plot(collect(1:10), fill(1, 10), ribbon = (conf[:, 1], conf[:, 2]))
        axis_contents = first(get_pgf_axes(pl)).contents
        plots = filter(x -> x isa PGFPlotsX.Plot, axis_contents)
        @test length(plots) == 2
        @test haskey(plots[1].options.dict, "fill")
        @test !haskey(plots[2].options.dict, "fill")
        @test pl.o ≢ nothing
        @test pl.o.the_plot ≢ nothing

        pl = plot(1:3, [2, 3, 2]; fillrange = (0, [1, 1.5, 1]))
        plots = filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)
        @test length(plots) == 2
        @test [c.data[2] for c in plots[1].data.data] == [0, 0, 0, 1, 1.5, 1, 0]

        # a gradient without values to look up fills with one color
        plots = filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(bar(1:3; fillcolor = :viridis))).contents)
        fills = [p["fill"] for p in plots if haskey(p.options.dict, "fill")]
        @test !isempty(fills) && all(c -> c isa PlotsBase.Colorant, fills)
    end

    @testset "Fill styles" begin
        pl = plot(1:3; fillrange = 0, fillstyle = :x, fillcolor = :red)
        fr = first(filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
        @test fr["pattern"] == "crosshatch"
        @test fr["pattern color"] == RGBA(1, 0, 0, 1)
        @test fr["draw"] == "none"
        @test !haskey(fr.dict, "fill")
        pl = bar(1:2; fillstyle = :/)
        @test first(filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents))["pattern"] == "north east lines"
    end

    @testset "Infinite fillrange (#4075)" begin
        function fill_y(fr)
            pl = plot([1, 2], [1, 1]; fillrange = fr, ylims = (0, 2))
            return [c.data[2] for c in first(filter(x -> x isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).data.data]
        end
        @test fill_y(Inf) == [1, 1, 2, 2, 1]
        @test fill_y(-Inf) == [1, 1, 0, 0, 1]
        @test fill_y((0.5, Inf)) == [0.5, 0.5, 2, 2, 0.5]
    end

    @testset "Markers and Paths" begin
        pl = plot(
            5 .- ones(9),
            markershape = [:utriangle, :rect],
            markersize = 8,
            color = [:red, :black],
        )
        axis_contents = first(get_pgf_axes(pl)).contents
        plots = filter(x -> x isa PGFPlotsX.Plot, axis_contents)
        @test length(plots) == 9
    end

    @testset "series annotations of a 3d plot" begin
        pl = scatter3d([0, 1, 0], [0, 0, 1], [0, 1, 2]; series_annotations = ["A", "B", "C"])
        @test occursin("(axis cs:0.0,1.0,2.0) {C}", sprint(show, MIME("application/x-tex"), pl))
    end

    @testset "a marker for each point" begin
        marks(pl) = [m[1] for m in eachmatch(r"mark=\{([a-z*0-9]+)\}", sprint(show, MIME("application/x-tex"), pl))]
        shapes = [:circle, :rect, :utriangle]
        @test marks(scatter([1, 2, 3], [1, 2, 1]; markershape = shapes)) == ["*", "square*", "triangle*"]
        @test marks(plot([1, 2, 3], [1, 2, 1]; markershape = shapes)) == ["*", "square*", "triangle*"]
    end

    @testset "Groups and Subplots" begin
        group = rand(map(i -> "group $i", 1:4), 100)
        pl = plot(
            rand(100),
            layout = @layout([a b; c]),
            group = group,
            linetype = [:bar :scatter :steppre],
            linecolor = :match,
        )
        axis_contents = first(get_pgf_axes(pl)).contents
        legend_entries = filter(x -> x isa PGFPlotsX.LegendEntry, axis_contents)
        @test length(legend_entries) == 2
    end

    @testset "Extra kwargs" begin
        pl = plot(1:5, test = "me")
        @test pl[1][1].plotattributes[:extra_kwargs][:test] == "me"
        pl = plot(1:5, test = "me", extra_kwargs = :subplot)
        @test pl[1].attr[:extra_kwargs][:test] == "me"
        pl = plot(1:5, test = "me", extra_kwargs = :plot)
        @test pl.attr[:extra_plot_kwargs][:test] == "me"
        pl = plot(
            1:5,
            extra_kwargs = Dict(
                :plot => Dict(:test => "me"),
                :series => Dict(:and => "me too"),
            ),
        )
        @test pl.attr[:extra_plot_kwargs][:test] == "me"
        @test pl[1][1].plotattributes[:extra_kwargs][:and] == "me too"
        pl = plot(
            plot(1:5, title = "Line"),
            scatter(
                1:5,
                title = "Scatter",
                extra_kwargs = Dict(:subplot => Dict("axis line shift" => "10pt")),
            ),
        )
        axes = get_pgf_axes(pl)
        @test !haskey(axes[1].options.dict, "axis line shift")
        @test haskey(axes[2].options.dict, "axis line shift")
        pl = plot(
            x -> x,
            -1:1;
            add = raw"\node at (0,0.5) {\huge hi};",
            extra_kwargs = :subplot,
        )
        @test pl[1][:extra_kwargs] == Dict(:add => raw"\node at (0,0.5) {\huge hi};")
        axis_contents = first(get_pgf_axes(pl)).contents
        @test filter(x -> x isa String, axis_contents)[1] ==
            raw"\node at (0,0.5) {\huge hi};"
        plot!(pl)
        @test pl[1][:extra_kwargs] == Dict(:add => raw"\node at (0,0.5) {\huge hi};")
        axis_contents = first(get_pgf_axes(pl)).contents
        @test filter(x -> x isa String, axis_contents)[1] ==
            raw"\node at (0,0.5) {\huge hi};"
    end

    @testset "Extra kwargs on an existing plot (#2741)" begin
        pl = plot(1:3; add = "a", extra_kwargs = :subplot)
        plot!(pl, 1:3)
        @test pl[1][:extra_kwargs] == Dict(:add => "a")

        pl = plot(1:3)
        plot!(pl; colormap_name = "viridis", extra_kwargs = :subplot)
        @test pl[1][:extra_kwargs] == Dict(:colormap_name => "viridis")
        plot!(pl; title = "t")
        @test pl[1][:extra_kwargs] == Dict(:colormap_name => "viridis")

        pl = plot(1:3, layout = 2)
        plot!(pl; test = "me", subplot = 2, extra_kwargs = :subplot)
        @test isempty(pl[1][:extra_kwargs])
        @test pl[2][:extra_kwargs] == Dict(:test => "me")

        pl = plot(1:3; test = "me", extra_kwargs = :plot)
        plot!(pl; more = 1)
        @test pl[:extra_plot_kwargs] == Dict(:test => "me", :more => 1)

        pl = plot(1:3)
        plot!(pl; extra_kwargs = Dict(:subplot => Dict("axis line shift" => "10pt"), :plot => Dict(:test => "me")))
        @test haskey(only(get_pgf_axes(pl)).options.dict, "axis line shift")
        @test pl[:extra_plot_kwargs] == Dict(:test => "me")

        pl = plot(1:3, layout = 2)
        plot!(pl, 1:3; subplot = 2, extra_kwargs = Dict(:subplot => Dict("a" => 1)))
        title!(pl, "t")
        @test isempty(pl[1][:extra_kwargs])
    end

    @testset "Titlefonts" begin
        pl = plot(1:5, title = "Test me", title_font = (2, :left))
        @test pl[1][:title] == "Test me"
        @test pl[1][:title_font_size] == 2
        @test pl[1][:title_font_halign] ≡ :left
        ax_opt = first(get_pgf_axes(pl)).options
        @test ax_opt["title"] == "Test me"
        @test(haskey(ax_opt.dict, "title style")) isa Test.Pass
        pl = plot(1:5, plot_title = "Test me", plot_title_font = (2, :left))
        @test pl[:plot_title] == "Test me"
        @test pl[:plot_title_font_size] == 2
        @test pl[:plot_title_font_halign] ≡ :left
        pl = heatmap(
            rand(3, 3),
            colorbar_title = "Test me",
            colorbar_title_font = (12, :right),
        )
        @test pl[1][:colorbar_title] == "Test me"
        @test pl[1][:colorbar_title_font_size] == 12
        @test pl[1][:colorbar_title_font_halign] ≡ :right
    end

    @testset "Latexify - LaTeXStrings" begin
        @test PlotsBase.pgfx_sanitize_string("A string, with 2 punctuation chars.") ==
            "A string, with 2 punctuation chars."
        @test PlotsBase.pgfx_sanitize_string("Interpolação polynomial") ==
            raw"Interpola$\textnormal{\c{c}}$$\tilde{a}$o polynomial"
        @test PlotsBase.pgfx_sanitize_string("∫∞ ∂x") == raw"$\int$$\infty$ $\partial$x"

        # without a LaTeX command, left to the font of the document
        @test PlotsBase.pgfx_sanitize_string("中 ℝ") == raw"中 $\mathbb{R}$"
        @test occursin(raw"\usepackage{amssymb}", PlotsBase.pgfx_preamble(plot(1:2)))

        # special LaTeX characters
        @test PlotsBase.pgfx_sanitize_string("this is #3").s == raw"this is \#3"
        @test PlotsBase.pgfx_sanitize_string("10% increase").s == raw"10\% increase"
        @test PlotsBase.pgfx_sanitize_string("underscores _a_").s == raw"underscores \_a\_"
        @test PlotsBase.pgfx_sanitize_string("plot 1 & 2 & 3").s == raw"plot 1 \& 2 \& 3"
        @test PlotsBase.pgfx_sanitize_string("GDP in \$").s == raw"GDP in \$"
        @test PlotsBase.pgfx_sanitize_string("curly { test }").s == raw"curly \{ test \}"
        @test PlotsBase.pgfx_sanitize_string("area in m^2").s == raw"area in m\^{}2"
        @test PlotsBase.pgfx_sanitize_string("C:\\Users\\me\\data.csv").s ==
            raw"C:\textbackslash{}Users\textbackslash{}me\textbackslash{}data.csv"
        @test PlotsBase.pgfx_sanitize_string("a\\_b").s == raw"a\_b"
        @test PlotsBase.pgfx_sanitize_string(L"\alpha").s == raw"$\alpha$"
        tex = sprint(
            PGFPlotsX.print_tex,
            only(get_pgf_axes(plot(1:3; title = "C:\\me", annotations = (2, 2, "C:\\me")))),
        )
        @test count("C:\\textbackslash{}me", tex) == 2

        @test PlotsBase.pgfx_sanitize_string(L"this is #5").s == raw"$this is \#5$"
        @test PlotsBase.pgfx_sanitize_string(L"10% increase").s == raw"$10\% increase$"
    end

    @testset "Setting correct plot titles" begin
        plt1 = plot(rand(10, 5))
        plt2 = plot(rand(10))

        @test plot(plt1, plt2, layout = (1, 2), plot_titles = ["(a)" "(b)"]) ≢ nothing
    end

    if Sys.islinux() && Sys.which("pdflatex") ≢ nothing
        @testset "Issues - actually compile `.tex`" begin
            # PlotsBase.jl/issues/4308
            fn = tempname() * ".pdf"
            pl = plot((1:10) .^ 2, (1:10) .^ 2, xscale = :log10)
            PlotsBase.pdf(pl, fn)
            @test isfile(fn)

            fn = tempname() * ".pdf"
            pl = plot(0:6, exp10.(-8:2:4), proj = :polar, yscale = :log10)
            PlotsBase.pdf(pl, fn)
            @test isfile(fn)
        end
    end

    @testset "Guide alignment" begin
        guide_at(letter; kw...) = match(
            Regex("$(letter)label style=\\{.*?ticklabel cs:([\\d.]+)\\)\\}\\}"),
            sprint(show, MIME("application/x-tex"), plot(1:3; xguide = "x", yguide = "y", kw...)),
        ).captures[1]
        @test guide_at(:y; yguide_font_valign = :top) == "1"
        @test guide_at(:y; yguide_font_valign = :bottom) == "0"
        @test guide_at(:y) == "0.5"
        @test guide_at(:x; xguide_font_halign = :right) == "1"

        # `guide_position` moves a guide away from its tick labels, unless they are on that side
        label_at(letter; kw...) = match(
            Regex("$(letter)label style=\\{(.*?), font="),
            sprint(show, MIME("application/x-tex"), plot(1:3; xguide = "x", yguide = "y", kw...)),
        ).captures[1]
        @test label_at(:x; xguide_position = :top) == "at={(0.5,1)},above"
        @test label_at(:y; yguide_position = :right) == "at={(1,0.5)},below"
        @test label_at(:x; xmirror = true, xguide_position = :bottom) == "at={(0.5,0)},below"
        @test guide_at(:x; xmirror = true, xguide_position = :top) == "0.5"
    end

    @testset "Points far outside the limits (#685)" begin
        axis = first(get_pgf_axes(plot(1:100; xlims = (1, 100), ylims = (0, 1))))
        @test axis["restrict y to domain"] == "-10:11" && axis["unbounded coords"] == "jump"
        @test !haskey(axis.options.dict, "restrict x to domain")
        @test !haskey(first(get_pgf_axes(plot(1:100))).options.dict, "restrict y to domain")
    end

    @testset "Empty series" begin
        pl = plot([], [], label = "hello")
        @test sprint(show, MIME("application/x-tex"), pl) isa String
    end

    @testset "Outer bottom legend clears the labels" begin
        tex(pos; kw...) = String(repr("application/x-tex", plot(1:3; legend = pos, kw...)))
        t = tex(:outerbottom; xlabel = "x")
        @test occursin("name={sp1 xlabel}", t)
        @test occursin("at={({axis description cs:0.5,0} |- {sp1 xlabel.south})}", t)
        @test occursin("at={(xticklabel cs:0.5)}", tex(:outerbottom))
        @test !occursin("sp1 xlabel", tex(:outertop; xlabel = "x"))
        # the labels of a mirrored axis are at the top, so the legend stays below the axis
        @test occursin("at={(0.5, -0.02)}", tex(:outerbottom; xlabel = "x", xmirror = true))
    end

    @testset "Nearly constant data" begin
        # pgfplots scales 1000 to 10000, and the unit of the axis, its length over the scaled span, must stay below
        # 16384pt, so a longer axis takes a wider span
        for h in (400, 1600)
            tex = String(repr("application/x-tex", plot(1:4, [1000, 1000, 1000, 999.999]; size = (600, h))))
            lim(k) = parse(Float64, match(Regex("y$(k)=\\{([^}]*)\\}"), tex)[1])
            @test 10(lim("max") - lim("min")) ≈ max(600, h) * PlotsBase.px / PlotsBase.pt / 16384
        end
    end

    @testset "Distinct line styles" begin
        styles = (:dash, :dashdot, :dashdotdot, :dot)
        patterns = map(Base.get_extension(PlotsBase, :PGFPlotsXExt).pgfx_get_linestyle, styles)
        @test allunique(patterns)
        @test count(contains("dash pattern"), patterns) == 3
        tex = sprint(show, MIME("application/x-tex"), plot(rand(5, 4), ls = reshape(collect(styles), 1, :)))
        @test all(p -> occursin(p, tex), patterns)
        # a pattern given in `extra_kwargs` comes after the default one, so it wins
        tex = sprint(
            show, MIME("application/x-tex"),
            plot(1:3; ls = :dash, extra_kwargs = Dict(:series => Dict("dash pattern" => "on 1pt off 8pt")))
        )
        @test occursin(r"dash pattern=on 6\\pgflinewidth.*dash pattern=\{on 1pt off 8pt\}", tex)
    end

    @testset "Unitful interaction" begin
        yreg = r"ylabel=\{((?:[^{}]*\{[^{}]*\})*[^{}]*?)\}"
        pl1 = plot([1u"s", 2u"s"], [1u"m", 2u"m"], xlabel = "t", ylabel = "diameter")
        pl2 = plot([1u"s", 2u"s"], [1u"m/s^2", 2u"m/s^2"])
        pl1_tex = String(repr("application/x-tex", pl1))
        pl2_tex = String(repr("application/x-tex", pl2))
        @test pl1_tex[findfirst(yreg, pl1_tex)] == "ylabel={diameter (\$\\mathrm{m}\$)}"
        @test pl2_tex[findfirst(yreg, pl2_tex)] ==
            "ylabel={\$\\mathrm{m}\\,\\mathrm{s}^{-2}\$}"
    end
end

@testset "PGFPlotsX plot titles, arrows, log surfaces, contour levels, fills and power labels" begin
    with(:pgfplotsx) do
        tex(args...; kw...) = String(last(create_plot(args...; kw...)))
        @test occursin("{Big title}", tex(plot(1:3), plot(1:3); plot_title = "Big title"))
        let t = tex(plot(1:3), plot(1:3); plot_xlabel = "shared time", plot_ylabel = "shared value")
            @test occursin("{shared value}", t)
            # below the plots, so at a negative height
            @test occursin(r"at \([\d.]+mm,-[\d.]+mm\) \{shared time\}", t)
        end
        let t = tex(plot(plot(1:3), plot(1:3; plot_title = "inner"); layout = (2, 1)))
            @test occursin(r"at \([\d.]+mm,-[\d.]+mm\) \{inner\}", t)
        end
        @test all(side -> occursin("Stealth", tex(1:3; arrow = arrow(:closed, side))), (:head, :tail, :both))
        # `matrix plot*` fails on a single row or column, those are a mesh through the edges of the cells
        for z in (reshape(1:3, 1, 3), reshape(1:3, 3, 1), fill(1, 1, 1))
            single = tex(z; seriestype = :heatmap)
            @test occursin("shader={flat corner}", single) && !occursin("matrix plot", single)
        end
        @test occursin("mesh/rows={4}, mesh/cols={2}", tex([0, 1, 3, 7], [2, 5], [1 2 3]; seriestype = :heatmap))
        # nor does it draw cells of different sizes, evenly spaced ones are left to it
        meshed(x, y = [1, 2], z = [1 2 3; 4 5 6]; kw...) = occursin("shader={flat corner}", tex(x, y, z; seriestype = :heatmap, kw...))
        @test meshed([0, 1, 3, 7], [0, 1, 2])
        @test meshed([1, 2, 4]) && meshed([1, 2, 3], [1, 2, 4], [1 2 3; 4 5 6; 7 8 9])
        @test meshed([1, 2, 3]; xscale = :log10) && !meshed([1, 10, 100]; xscale = :log10)
        @test !meshed([1, 2, 3]) && !meshed([0, 1, 2, 3], [0, 1, 2]) && !meshed(0.0f0:0.1f0:0.2f0)
        r = 1:3
        @test occursin("thisrow{meta}", tex(r, r, (x, y) -> x + y; seriestype = :surface, colorbar_scale = :log10))
        @test occursin("levels={-0.5,0.0,0.5}", tex(r, r, (x, y) -> x * y; seriestype = :contourf, levels = [-0.5, 0, 0.5]))
        # a number of levels spreads them over `clims`, pgfplots fails on levels beyond them
        @test occursin("levels={-2.0,-1.0,0.0,1.0,2.0}", tex(r, r, (x, y) -> x * y; seriestype = :contourf, levels = 3, clims = (-2, 2)))
        # the colorbar of filled contours has flat bands with edges at the levels
        cbsamples(; kw...) = parse(Int, match(r"samples=\{(\d+)\}", tex(r, r, (x, y) -> x * y; seriestype = :contourf, kw...))[1])
        @test cbsamples(levels = 3, clims = (-2, 2)) == 5  # four cells
        @test cbsamples(levels = [-2, -1, 0, 0.5, 2], clims = (-2, 2)) == 9  # edges at multiples of 1/8
        # the data reaches beyond the levels, the bar spans the data and the edges sit at 1/4, 3/8, 1/2, 9/16, 3/4
        @test occursin("samples={17}", tex(-2:2, -2:2, (x, y) -> x * y; seriestype = :contourf, levels = [-2, -1, 0, 0.5, 2]))
        @test occursin("colorbar sampled", tex(r, r, (x, y) -> x * y; seriestype = :contourf))
        @test !occursin("colorbar sampled", tex(r, r, (x, y) -> x * y; seriestype = :heatmap))
        # a categorical gradient keeps its last color, the bar has flat bands with edges at the categories
        c = cgrad([:red, :green, :blue], [0.25, 0.5]; categorical = true)
        categories = tex(r, r, (x, y) -> x * y; seriestype = :heatmap, c)
        @test occursin("rgb(1.00000000)=(0.00000000,0.00000000,1.00000000)", categories)
        @test occursin("samples={5}", categories)
        @test count("addplot", tex(1:3; fillrange = (0, [2, 2, 2]))) == count("addplot", tex(1:3, 1:3, 1:3; fillrange = 0)) == 2
        @test occursin("yticklabels={{10^{1},10^{2}}}", tex(1:3; yscale = :log10, yticks = ([1, 2], ["10^1", "10^2"])))
    end
end

@testset "PGFPlotsX draws contours of x and y matrices" begin
    with(:pgfplotsx) do
        X = [a - 2b for b in 0:0.5:1, a in 0:0.5:1]
        Y = [b for b in 0:0.5:1, a in 0:0.5:1]
        for f in (contour, contourf, contour3d)
            @test occursin(r"-1\.0\s+0\.5", sprint(show, MIME("application/x-tex"), f(X, Y, X .+ Y; levels = [-0.5])))
        end
    end
end

@testset "PGFPlotsX leaves a hole in contours at NaNs" begin
    with(:pgfplotsx) do
        z = [NaN 2 3; 2 3 4; 3 4 5]
        for f in (contour, contourf, contour3d)
            pl = f(z; levels = 1)
            opts = only(filter(c -> c isa PGFPlotsX.Plot, first(get_pgf_axes(pl)).contents)).options
            @test opts["unbounded coords"] == "jump"
            # the level halfway between the finite extrema
            f ≡ contourf || @test occursin(r"\s3\.5\s", sprint(show, MIME("application/x-tex"), pl))
        end
    end
end

@testset "PGFPlotsX colors a contour, heatmap or surface with a palette" begin
    with(:pgfplotsx) do
        x = range(-2, 2, 10)
        for f in (contour, contourf, contour3d, heatmap, surface)
            pl = f(x, x, (x, y) -> x^2 + y^2; c = palette(:tab10))
            @test occursin("piecewise const", sprint(show, MIME("application/x-tex"), pl))
        end
    end
end

@testset "PGFPlotsX runs dashes through neighboring segments drawn alike" begin
    with(:pgfplotsx) do
        paths(args...; kw...) = length(collect(eachmatch(r"\\addplot", String(last(create_plot(args...; kw...))))))
        z = repeat(1:2, inner = 4)
        @test paths(1:8; line_z = z, ls = :dash) == paths(1:8, 1:8, 1:8; line_z = z, ls = :dash) == 2
        @test paths(1:8; lc = [:red, :red, :blue], ls = :dot) == 5
        @test paths(1:8; line_z = z) == 2  # the first segment and a mesh of the others
        @test paths([1, 2, 3, NaN, 5, 6, 7]; line_z = ones(7), ls = :dash) == 2
        @test paths(1:8; ls = [:dash, :dash, :dot, :dot]) == 4
        # a fill follows its line, while markers and arrows stay on each segment
        @test paths(1:8; line_z = z, ls = :dash, fillrange = 0) == 2paths(1:8; line_z = z, ls = :dash)
        @test paths(1:8; line_z = z, ls = :dash, marker = :circle) == paths(1:8; line_z = z, marker = :circle)
        @test paths(1:8; line_z = z, ls = :dash, arrow = true) == paths(1:8; line_z = z, arrow = true)
    end
end

@testset "PGFPlotsX positions legends, titles and colorbars, adds series code and scales colors of negative data" begin
    with(:pgfplotsx) do
        axis_options(args...; kw...) = only(get_pgf_axes(plot(args...; kw...))).options
        r = 1:3
        @test axis_options(r)["legend style"]["at"] == "(0.02, 0.98)"  # `:best`, away from the data
        @test axis_options(r; legend_position = (0.2, 0.3))["legend style"]["at"] == "{(0.2, 0.3)}"
        @test axis_options(r; legend_position = (30, :inner))["legend style"]["anchor"] == "north east"
        title = axis_options(r; title = "a", titlelocation = (at = (0.2, 0.9), anchor = :north))["title style"]
        @test (title["at"], title["anchor"]) == ("{(0.2, 0.9)}", "north")
        @test axis_options(r; title = "a", titlelocation = (0.2, 0.9))["title style"]["anchor"] == "south"

        cbar = axis_options(r, r, rand(3, 3); seriestype = :heatmap, colorbar = :top)["colorbar style"]
        @test cbar["at"] == "(0.5, 1.05)"
        cbar = axis_options(r, r, rand(3, 3); seriestype = :heatmap, colorbar_ticks = :none)["colorbar style"]
        @test cbar["ytick style"] == "{draw=none}"
        # a log scale leaves out what is not positive
        opts = axis_options(r, r, [-1 1 2; 3 4 5; 6 7 8]; seriestype = :heatmap, colorbar_scale = :log10)
        @test (opts["point meta min"], opts["point meta max"]) == (0, log10(8))
        # its powers are labelled in math mode, whatever the formatter
        for formatter in (:plain, identity)
            cbar = axis_options(r, r, [1 10 100; 1 10 100; 1 10 100]; seriestype = :heatmap, colorbar_scale = :log10, colorbar_formatter = formatter)["colorbar style"]
            @test cbar["yticklabels"] == "{\$10^{0}\$,\$10^{1}\$,\$10^{2}\$}"
        end
        @test axis_options(r; xscale = :log10, xticks = [1], xformatter = :plain)["xticklabels"] == "{\$10^{0}\$}"

        series = last(only(get_pgf_axes(plot(r; extra_kwargs = Dict(:series => Dict(:add => "\\node at (0,0) {x};"))))).contents)
        @test occursin("\\node at (0,0) {x};", sprint(PGFPlotsX.print_tex, series))

        # polar axes take degrees, also for fills and minor ticks
        opts = axis_options(r, r; proj = :polar, minorticks = true)
        @test startswith(opts["extra x ticks"], "{9.0,") && endswith(opts["extra x ticks"], ",351.0}")
        # angles are labelled in degrees, every 45° unless ticks are given in radians
        angles(; kw...) = (o = axis_options(r, r; proj = :polar, kw...); (o["xtick"], o["xticklabels"]))
        degrees(v) = "{" * join(("\$$d^\\circ\$" for d in v), ',') * "}"
        @test angles() == ("{0.0,45.0,90.0,135.0,180.0,225.0,270.0,315.0}", degrees(0:45:315))
        @test angles(xticks = [0, π / 2, π]) == ("{0.0,90.0,180.0}", degrees(0:90:180))
        @test angles(xticks = ([0, π], ["a", "b"])) == ("{0.0,180.0}", "{a,b}")
        @test angles(xticks = [0, π], xformatter = x -> round(x; digits = 1)) == ("{0.0,180.0}", "{0.0,3.1}")
        fill = first(only(get_pgf_axes(plot(r, r; proj = :polar, fillrange = 0))).contents)
        @test occursin("(57.29577951308232,1)", sprint(PGFPlotsX.print_tex, fill))
        # the radial axis starts at its lower limit
        opts = axis_options(r, r .+ 2; proj = :polar, ylims = (2, 5))
        @test opts["y coord trafo/.code"] == "\\pgfmathparse{#1-(2)}"
        @test opts["y coord inv trafo/.code"] == "\\pgfmathparse{#1+(2)}"
        @test !haskey(axis_options(r, r; proj = :polar, ylims = (0, 5)), "y coord trafo/.code")
        # a flipped one has the upper limit at the center, and leaves the angles alone
        opts = axis_options(r, r .+ 2; proj = :polar, ylims = (2, 5), yflip = true)
        @test !haskey(opts, "y dir")
        @test (opts["ymin"], opts["ymax"]) == (5, 2)
        @test opts["y coord trafo/.code"] == opts["y coord inv trafo/.code"] == "\\pgfmathparse{(5)-(#1)}"
        # a circle in the middle of the plot area, which takes a layout to have a size
        polar(size) = only(get_pgf_axes(first(create_plot(r, r; proj = :polar, size)))).options
        wide, tall, square = polar((600, 300)), polar((300, 600)), polar((300, 300))
        @test all(o -> o["width"] == o["height"], (wide, tall, square))
        @test parse(Float64, chopsuffix(wide["xshift"], "mm")) > parse(Float64, chopsuffix(square["xshift"], "mm")) + 30
        @test length(only(get_pgf_axes(plot(r; seriestype = :straightline, fillrange = 0))).contents) == 2
        # the guides go below and left of the circle, or to the side given by `guide_position`
        opts = axis_options(r, r; proj = :polar, xlabel = "a", ylabel = "r")
        x, y = opts["xlabel style"], opts["ylabel style"]
        @test (x["at"], x["anchor"], x["rotate"]) == ("{(0.5, 0)}", "north", 0)
        @test (y["at"], y["anchor"], y["rotate"]) == ("{(0, 0.5)}", "south", 90)
        @test opts["every axis x label/.style"] == ""
        keys_in_order = collect(keys(opts.dict))
        @test findfirst(==("every axis x label/.style"), keys_in_order) < findfirst(==("xlabel style"), keys_in_order)
        opts = axis_options(r, r; proj = :polar, xguide_position = :top, yguide_position = :right)
        @test (opts["xlabel style"]["at"], opts["ylabel style"]["at"]) == ("{(0.5, 1)}", "{(1, 0.5)}")

        # no ticks of pgfplots' own
        for ticks in (0, [], (max = 0,))
            opts = axis_options(1:10; ticks)
            @test opts["xtick"] == opts["ytick"] == "\\empty"
        end
    end
end

with(:pgfplotsx) do
    @testset "`scaling` by category (#2811)" begin
        function tex(; kw...)
            pl = plot(1:3; lw = 2, title = "t", label = "l", kw...)
            scatter!(pl, 1:3; ms = 8, msw = 1)
            return String(repr("application/x-tex", pl))
        end
        base = tex()
        title_font, fonts2 = "\\fontsize{14 pt}", tex(; scaling = (fonts = 2,))
        @test occursin(title_font, base) && occursin("\\fontsize{28 pt}", fonts2)
        lines = tex(; scaling = (lines = 3,))
        @test occursin("line width={6}", lines) && occursin(title_font, lines)
        # the ticks, which pgfplots draws at a width of its own
        width = "line width={$(0.2 * 3)}"
        @test occursin(width, lines) && !occursin(width, base)
        markers = tex(; scaling = (markers = 2,))
        @test occursin("mark size={12.0 pt}", markers) && occursin("mark size={6.0 pt}", base)
    end

    @testset "surfaces of vectors of points (#2290)" begin
        function mesh(pl)
            s = sprint(show, MIME("application/x-tex"), pl)
            return [parse(Int, match(Regex("mesh/$k=\\{(\\d+)\\}"), s)[1]) for k in ("rows", "cols")]
        end
        pts = [(a, b) for a in 0:0.25:1 for b in 0:2]  # `y` runs fastest
        surf(p) = surface(first.(p), last.(p), first.(p) .^ 2 .+ last.(p))
        @test mesh(surf(pts)) == [5, 3]
        @test mesh(surf(sort(pts; by = reverse))) == [3, 5]  # `x` runs fastest
        # in no order, or with lines which jump back and forth, the points of a grid are sorted
        table(pl) = replace(sprint(show, MIME("application/x-tex"), pl), r"name path=\{\d+\}" => "")
        for order in ([4; 1:3; 5:15], [1:3; 13:15; 4:12], [2; 1; 3; 5; 4; 6; 8; 7; 9; 11; 10; 12; 14; 13; 15])
            @test table(surf(pts[order])) == table(surf(pts))
        end
        @test mesh(surf([(a - 2b, b) for a in 0:0.25:1 for b in 0:2])) == [5, 3]  # sheared
        @test_throws ArgumentError mesh(surf([(sin(i), cos(2i)) for i in 1:15]))
    end

    @testset "contours and wireframes of vectors of points (#2290)" begin
        tex(f, args...) = replace(sprint(show, MIME("application/x-tex"), f(args...)), r"name path=\{\d+\}" => "")
        x = [a - 2b for b in 0:4, a in 0:3]  # sheared
        y = [b for b in 0:4, a in 0:3]
        z = x .^ 2 .+ y
        for f in (contour, contourf, contour3d, wireframe)
            @test tex(f, vec(x), vec(y), vec(z)) == tex(f, x, y, z)
            @test_throws ArgumentError tex(f, [sin(i) for i in 1:15], [cos(2i) for i in 1:15], 1:15)
        end
    end
end
