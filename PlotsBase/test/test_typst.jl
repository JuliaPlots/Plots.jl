haskey(TEST_BACKENDS, :Typst_jll) && with(:typst) do
    code(pl) = sprint(show, MIME("text/vnd.typst"), pl)
    ext = Base.get_extension(PlotsBase, :Typst_jllExt)

    @testset "axes" begin
        src = code(plot(1:3, [1, 10, 100]; yscale = :log10, xflip = true, xlabel = "time", ylabel = "value", title = "title", xlims = (1, 3)))
        @test occursin("xlim: (3.0, 1.0), xscale: \"linear\"", src)
        @test occursin("yscale: \"log\"", src)
        @test occursin("#\"10\"#super(\"2\")", src)
        @test all(s -> occursin("#\"$s\"", src), ("time", "value", "title"))
        @test occursin("xaxis: none", code(plot(1:3; framestyle = :none)))
        @test occursin("position: 0.0", code(plot(-1:1; framestyle = :origin)))
        @test occursin("mirror: (ticks: true)", code(plot(1:3; framestyle = :box)))
        @test occursin("position: right", code(plot(1:3; ymirror = true)))
        @test occursin("rotate(-45.0deg", code(plot(1:3; xrotation = 45)))
        @test occursin("ticks: none", code(plot(1:3; xticks = :none)))
    end

    @testset "text is escaped" begin
        @test ext.ty_text("a \"b\" \\ #c") == "[#\"a \\\"b\\\" \\\\ #c\"]"
        @test ext.ty_text("a\nb") == "[#\"a\"\\ #\"b\"]"
        @test ext.ty_text("10^{-3}") == "[#\"10\"#super(\"-3\")]"
        # as in the tick labels of a `:ln` axis
        @test ext.ty_text("e^3") == "[#\"e\"#super(\"3\")]"
        @test ext.ty_text("10^0.25") == "[#\"10\"#super(\"0.25\")]"
        # escapes which Typst does not know would show in the text
        @test ext.ty_string("\0\u200d😀") == "\"\0\u200d😀\""
    end

    @testset "numbers and colors" begin
        @test ext.ty_nums([1, NaN, -Inf]) == "(1.0, float.nan, -float.inf,)"
        @test ext.ty_nums(Float64[]) == "()"
        @test ext.ty_color(RGB(1, 0, 0)) == "rgb(\"#ff0000\")"
        @test ext.ty_color(RGBA(1, 0, 0, 0.5)) == "rgb(\"#ff000080\")"
        @test ext.ty_stroke(RGB(1, 0, 0), 0) == "none"
    end

    @testset "series" begin
        n(s, pl) = count(s, code(pl))
        @test n("lq.plot(", plot([1, 2, NaN, 3, 4])) == 2
        @test n("lq.path(", bar(1:3)) == 3
        @test n("lq.fill-between(", plot(1:3; ribbon = 1)) == 1
        # markers which look alike share a call
        @test n("lq.plot(", scatter(1:10)) == 1
        @test n("lq.plot(", scatter(1:4; markersize = [3, 3, 5, 5])) == 2
        @test n("tip: tiptoe.stealth", quiver(1:2, 1:2; quiver = ([1, 1], [0, 1]))) == 2
        @test n("tip: tiptoe.stealth", plot(1:5; line_z = 1:5, arrow = true)) == 1
        @test n("#\"note\"", plot(1:3; annotations = (2, 2, "note"))) == 1
        # a bound of zero has no place on a log axis
        @test !occursin("float.nan", code(plot(1:3, [1, 10, 100]; yscale = :log10, fillrange = 0)))
        @test_logs (:warn, r"polar plots are not implemented") match_mode = :any code(plot(0:3, 1:4; projection = :polar))
    end

    @testset "log axes" begin
        # values without a place on the axis leave the plot area, instead of breaking the compilation
        src = code(plot(-2:5, -2:5; yscale = :log10, ylims = (1, 10), annotations = (1, 0, "off")))
        @test occursin("lq.plot((-2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0,), (0.001, 0.001, 0.001, 1.0,", src)
        @test !occursin("#\"off\"", src)
        @test occursin("(2.0, 0.001)", code(plot(Shape([1, 2, 2], [1, 0, 2]); yscale = :log10, ylims = (1, 10))))
    end

    @testset "dashes and scaled text" begin
        @test occursin("dash: (\"dot\", 2.0pt,)", code(plot(1:3; linestyle = :dot)))
        @test occursin("dash: (9.0pt, 9.0pt,)", code(plot(1:3; linestyle = :dash, linewidth = 3)))
        @test occursin("size: 28.0pt", code(plot(1:3; title = "a", titlefontsize = 14, thickness_scaling = 2)))
        # of the texts, without the margin
        function padding(t)
            pl = plot(1:3; xlabel = "x", thickness_scaling = t)
            PlotsBase.prepare_output(pl)
            return (pl[1].minpad[4] - pl[1][:bottom_margin]).value
        end
        @test padding(2) ≈ 2padding(1)
        @test padding(0.5) ≈ padding(1) / 2
    end

    @testset "heatmap" begin
        src = code(heatmap([1 2; NaN 4]))
        # an image with a row for each y, whose `NaN` cell has no color
        @test occursin("lq.colormesh((0.5, 2.5), (0.5, 2.5), image(", src)
        @test occursin("width: 2, height: 2", src)
        @test occursin(",0,0,0,0,", src)
        # cells of different sizes are polygons
        src = code(heatmap([1, 2, 4], [1, 2], [1 2 3; 4 NaN 6]))
        @test !occursin("lq.colormesh", src)
        @test count("lq.path(", src) == 5
        # too many for a polygon each, so they are sampled onto an image
        src = code(heatmap(cumsum(1:60), cumsum(1:60), rand(60, 60)))
        @test occursin("width: 500, height: 500", src) && !occursin("lq.path(", src)
        # a curvilinear grid
        X, Y = [i * cos(j / 6) for j in 1:3, i in 1:4], [i * sin(j / 6) for j in 1:3, i in 1:4]
        @test count("lq.path(", code(heatmap(X, Y, X .+ Y))) == 12
        # evenly spaced on a log axis
        @test occursin("lq.colormesh", code(heatmap([1, 10, 100], [1, 2], rand(2, 3); xscale = :log10)))
        @test occursin("lq.colormesh", code(plot([RGB(1, 0, 0) RGB(0, 0, 1)])))
        # an image between two ends of each axis
        @test occursin("lq.colormesh((-3.0, 3.0), (0.0, 1.0)", code(plot([-3, 3], [0, 1], fill(RGB(1, 0, 0), 4, 6))))
    end

    @testset "contour" begin
        z = [1 2 3; 2 5 2; 3 2 1]
        lines = code(contour(1:3, 1:3, z; levels = [1.5, 4], colorbar = false))
        @test count("lq.plot(", lines) == 3
        @test !occursin("fill-rule", lines)
        filled = code(contourf(1:3, 1:3, z; levels = [2, 4], colorbar = false))
        @test occursin("set std.curve(fill-rule: \"even-odd\")", filled)
        @test count("lq.path(", filled) == 3
        @test count("#000000", filled) > count("#000000", lines)
        @test occursin("#\"mid\"", code(contour(1:3, 1:3, z; levels = [3], contour_labels = x -> "mid")))
        @test_logs (:warn, r"not on a grid") match_mode = :any code(contour([1, 2, 4], [1, 3, 2], [1, 2, 3]))
    end

    @testset "colorbar" begin
        ticks = ([1, 3], ["low", "high"])
        src(; kw...) = code(scatter(1:3; marker_z = 1:3, colorbar_ticks = ticks, colorbar_title = "heat", kw...))
        @test all(s -> occursin("#\"$s\"", src()), ("low", "high", "heat"))
        @test occursin("image(", src())
        @test !occursin("image(", src(colorbar = false))
        padding(side) = (pl = scatter(1:3; marker_z = 1:3, colorbar = side); PlotsBase.prepare_output(pl); pl[1].minpad)
        for (k, side) in enumerate((:left, :top, :right, :bottom))
            @test padding(side)[k] > padding(false)[k]
        end
        # a band of color for each level of a filled contour
        @test count(", rect(width: ", code(contourf(1:3, 1:3, [1 2 3; 2 5 2; 3 2 1]; levels = [2, 4]))) == 4
    end

    @testset "pointed ends of the colorbar" begin
        ends(; kw...) = count("#place(top + left, dx: 0.0mm, dy: 0.0mm, polygon(fill: ", code(heatmap(reshape(1:25, 5, 5); kw...)))
        @test ends() == 0
        @test ends(clims = (5, 20)) == 2
        @test ends(clims = (5, 25)) == 1
        @test ends(colorbar_extend = :max) == 1
        @test ends(colorbar_extend = :both, colorbar = :bottom) == 2
        @test occursin("polygon(stroke: ", code(heatmap([1 2; 3 4]; colorbar_extend = :both, colorbar_border_width = 1)))
        # the lines of a contour have no end colors
        src = code(contour(1:3, 1:3, [1 2 3; 2 5 2; 3 2 1]; colorbar_extend = :both))
        @test !occursin("polygon(fill: rgb", src)
    end

    @testset "fillstyle" begin
        src = code(plot(1:3; fillrange = 0, fillstyle = :/, label = "a"))
        # the area and the key of the legend
        @test count("hatch(rgb(", src) == 2
        for style in (:\, :|, :-, :+, :x)
            @test occursin("fill: hatch(rgb(", code(bar(1:3; fillstyle = style)))
        end
        @test !occursin("fill: hatch(", code(bar(1:3)))
    end

    @testset "legend" begin
        entries(; kw...) = count("std.place(horizon, line(", code(plot([1:3 2:4]; label = ["a" "b"], kw...)))
        @test entries() == 2
        @test entries(legend = false) == 0
        padding(pos) = (pl = plot([1:3 2:4]; label = ["a" "b"], legend = pos); PlotsBase.prepare_output(pl); pl[1].minpad)
        @test padding(:outerright)[3] > padding(:right)[3]
        @test padding(:outerleft)[1] > padding(:left)[1]
        @test padding(:outertop)[2] > padding(:top)[2]
        @test padding(:outerbottom)[4] > padding(:bottom)[4]
        @test occursin("#\"group\"", code(plot(1:3; label = "a", legend_title = "group")))
        @test entries(legend = (0.5, 0.5)) == 2
    end

    @testset "aspect ratio" begin
        pl = plot(1:3; aspect_ratio = 1, xlims = (0, 4), ylims = (0, 2), size = (600, 600))
        PlotsBase.prepare_output(pl)
        _, _, w, h = ext.data_area(pl[1])
        @test w ≈ 2h
    end

    # compiling downloads Lilaq
    is_pkgeval() || @testset "output" begin
        pl = plot(1:3; size = (300, 200), dpi = 100)
        png = PlotsBase.png(pl, tempname())
        @test size(FileIO.load(png)) == (200, 300)
        @test startswith(sprint(show, MIME("application/pdf"), pl), "%PDF")
        @test occursin("<svg", sprint(show, MIME("image/svg+xml"), pl))
        typ = savefig(pl, tempname() * ".typ")
        @test read(typ, String) == code(pl)
        hatched = bar(1:6; fillstyle = [:/, :\, :|, :-, :+, :x])
        @test startswith(sprint(show, MIME("application/pdf"), hatched), "%PDF")
        annotate!(pl, 2, 2, text("x", 0))
        @test_throws "Typst could not compile" ext.compile(IOBuffer(), pl, "nothing")
    end
end
