const Shapes = PlotsBase.Shapes

@testset "Shapes" begin
    get_xs = Shapes.get_xs
    get_ys = Shapes.get_ys
    vertices = Shapes.vertices
    @testset "Type" begin
        square = Shape([(0, 0.0), (1, 0.0), (1, 1.0), (0, 1.0)])
        @test get_xs(square) == [0, 1, 1, 0]
        @test get_ys(square) == [0, 0, 1, 1]
        @test vertices(square) == [(0, 0), (1, 0), (1, 1), (0, 1)]
        @test isa(square, Shape{Int64, Float64})
        @test coords(square) isa Tuple{Vector{S}, Vector{T}} where {T, S}
        @test Shape(:circle) isa Shape

        @test Shape(Any[], Any[]) isa Shape{Float64, Float64}
        @test vertices(Shape(Any[1, 2], Any[3, 4])) == [(1.0, 3.0), (2.0, 4.0)]

        xs = view([0.0, 1.0, 2.0, 1.25], 1:3)
        ys = view([6 4 7; 9 9 9], 1, :)
        tri = Shape(xs, ys)
        @test isa(tri, Shape{Float64, Int64})
        @test vertices(tri) == [(0.0, 6), (1.0, 4), (2.0, 7)]

        gap = Shape(Union{Missing, Float64}[0, 1, missing, 2], Union{Missing, Float64}[0, 1, 1, 2])
        @test isnan(get_xs(gap)[3]) && get_xs(gap)[[1, 2, 4]] == [0, 1, 2]
    end

    @testset "Copy" begin
        square = Shape([(0, 0), (1, 0), (1, 1), (0, 1)])
        square2 = Shape(square)
        @test square2.x == square.x
        @test square2.y == square.y
    end

    @testset "Center" begin
        square = Shape([(0, 0), (1, 0), (1, 1), (0, 1)])
        @test Shapes.center(square) == (0.5, 0.5)
    end

    @testset "Translate" begin
        square = Shape([(0, 0), (1, 0), (1, 1), (0, 1)])
        squareUp = Shape([(0, 1), (1, 1), (1, 2), (0, 2)])
        squareUpRight = Shape([(1, 1), (2, 1), (2, 2), (1, 2)])

        @test Shapes.translate(square, 0, 1).x == squareUp.x
        @test Shapes.translate(square, 0, 1).y == squareUp.y

        @test Shapes.center(Shapes.translate!(square, 1)) == (1.5, 1.5)
    end

    @testset "Rotate" begin
        # 2 radians rotation matrix
        R2 = [cos(2) sin(2); -sin(2) cos(2)]
        coords = [0 0; 1 0; 1 1; 0 1]'
        coordsRotated2 = R2 * (coords .- 0.5) .+ 0.5

        square = Shape([(0, 0), (1, 0), (1, 1), (0, 1)])

        # make a new, rotated square
        square2 = Shapes.rotate(square, -2)
        @test square2.x ≈ coordsRotated2[1, :]
        @test square2.y ≈ coordsRotated2[2, :]

        # unrotate the new square in place
        Shapes.rotate!(square2, 2)
        @test square2.x ≈ coords[1, :]
        @test square2.y ≈ coords[2, :]
    end

    @testset "Plot" begin
        ang = range(0, 2π, length = 60)
        ellipse(x, y, w, h) = Shape(w * sin.(ang) .+ x, h * cos.(ang) .+ y)
        myshapes = [ellipse(x, rand(), rand(), rand()) for x in 1:4]
        @test coords(myshapes) isa Tuple{Vector{Vector{S}}, Vector{Vector{T}}} where {T, S}
        local pl
        @test_nowarn pl = plot(myshapes)
        @test pl[1][1][:seriestype] ≡ :shape
    end

    @testset "Misc" begin
        @test Shapes.weave([1, 3], [2, 4]) == collect(1:4)
        @test Shapes.makeshape(3) isa Shape
        @test Shapes.makestar(3) isa Shape
        @test Shapes.makecross() isa Shape
        @test Shapes.makearrowhead(10.0) isa Shape

        @test Shapes.rotate(1.0, 2.0, 5.0, (0, 0)) isa Tuple

        star = Shapes.makestar(3)
        star_scaled = Shapes.scale(star, 0.5)

        Shapes.scale!(star, 0.5)
        @test get_xs(star) == get_xs(star_scaled)
        @test get_ys(star) == get_ys(star_scaled)

        @test PlotsBase.extrema_plus_buffer([1, 2], 0.1) == (0.9, 2.1)
    end
end

@testset "Brush" begin
    @testset "Colors" begin
        baseline = brush(1, RGB(0, 0, 0))
        @test brush(:black) == baseline
        @test brush("black") == baseline
    end
    @testset "Weight" begin
        @test brush(10).size == 10
        @test brush(0.1).size == 1
    end
    @testset "Alpha" begin
        @test brush(0.4).alpha == 0.4
        @test brush(20).alpha ≡ nothing
    end
    @testset "Bad Argument" begin
        # using test_logs because test_warn seems to not work anymore
        @test_logs (:warn, "Unused brush arg: nothing (Nothing)") begin
            brush(nothing)
        end
    end
end

@testset "Arrows" begin
    arrows(pl) = [s[:arrow] for s in pl.series_list]
    y = [1 3; 2 1; 4 2]
    @test arrows(plot(y; arrow = true)) == [arrow(), arrow()]
    @test arrows(plot(y; arrow = (:closed, :both))) == [arrow(:closed, :both), arrow(:closed, :both)]
    # a row gives each series its own, where it used to be skipped and draw both
    @test arrows(plot(y; arrow = [true false])) == [arrow(), nothing]
    @test arrows(plot(y; arrow = [:none arrow(:closed)])) == [nothing, arrow(:closed)]
end

@testset "Text" begin
    t = PlotsBase.PlotText("foo")
    @test length(t) == 3

    f = PlotsBase.font()
    @test PlotsBase.PlotText(nothing).str == "nothing"
    @test text(t).str == "foo"
    @test text(t, f).str == "foo"
    @test text("bar", f).str == "bar"
    @test text(true).str == "true"

    for rotation in -180:5:180
        t = text("foo"; rotation)
        if abs(rotation) ≤ 45 || abs(rotation) ≥ 135
            @test PlotsBase.is_horizontal(t)
        else
            @test !PlotsBase.is_horizontal(t)
        end
    end
end

@testset "Annotation text takes the foreground color of the theme" begin
    @test PlotsBase.font().color ≡ :match
    try
        theme(:dark)
        fg = RGBA(plot()[1][:annotation_font_color])
        @test fg != RGBA(0, 0, 0, 1)
        anncolor(pl) = [RGBA(a[end].font.color) for a in pl[1][:annotations]]
        pl = plot(1:3; annotations = [(1, 1, "s"), (2, 2, PlotsBase.text("t", 12)), (3, 3, "u", font(8)), (2, 1, PlotsBase.text("v", :red))])
        @test anncolor(pl) == [fg, fg, fg, RGBA(1, 0, 0, 1)]
        pl = scatter(1:3; series_annotations = PlotsBase.text.(["a", "b", "c"], 10))
        @test all(a -> RGBA(a[4].color) == fg, PlotsBase.EachAnn(pl[1][1][:series_annotations], 1:3, 1:3))
    finally
        theme(:default)
    end
end

@testset "Annotations" begin
    ann = PlotsBase.series_annotations(missing)

    @test PlotsBase.series_annotations(["1" "2"; "3" "4"]) isa AbstractMatrix
    @test PlotsBase.series_annotations(10).strs[1].str == "10"
    @test PlotsBase.series_annotations(nothing) ≡ nothing
    @test PlotsBase.series_annotations(ann) == ann

    @test PlotsBase.annotations(["1" "2"; "3" "4"]) isa AbstractMatrix
    @test PlotsBase.annotations(ann) == ann
    @test PlotsBase.annotations([ann]) == [ann]
    @test PlotsBase.annotations(nothing) == []

    t = PlotsBase.text("foo")
    sp = plot(1)[1]
    @test PlotsBase.locate_annotation(sp, 1, 2, t) == (1, 2, t)
    @test PlotsBase.locate_annotation(sp, 1, 2, 3, t) == (1, 2, 3, t)
    @test PlotsBase.locate_annotation(sp, (0.1, 0.2), t) isa Tuple
    @test PlotsBase.locate_annotation(sp, (0.1, 0.2, 0.3), t) isa Tuple

    # see github.com/JuliaPlots/Plots.jl/issues/4073
    anns = [(["x", "y"], [10, 20], :hexagon) (["a", "b"], [3, 4], :circle)]
    pl = plot(rand(2, 2), layout = 2, series_annotations = anns)

    # github.com/JuliaPlots/Plots.jl/pull/3634#issue-940055478
    let p = plot(
            plot(rand(10) .* 15, aspect_ratio = :equal),
            plot(rand(10) .* 10, aspect_ratio = :equal),
            legend = false,
            layout = grid(1, 2),
            frame = :box,
        )
        annotate!(sp = 1, (0.03, 0.95), text("Cats&Dogs", :left))
        annotate!(sp = 2, (0.03, 0.95), text("Cats&Dogs", :left))
    end

    pl = plot(1:3, 1:3, 1:3; annotations = (1, 2, 3, "Hej"))
    @test only(pl[1][:annotations])[1:3] == (1, 2, 3)
    @test only(pl[1][:annotations])[4].str == "Hej"

    # a single text goes to all the points
    strs(pl) = [a[end].str for a in pl[1][:annotations]]
    pl = plot(1:3)
    annotate!(pl, 1:3, 1:3, "a")
    @test strs(pl) == ["a", "a", "a"]
    @test strs(plot(1:3; annotations = (1:3, 1:3, PlotsBase.text("b", 8)))) == ["b", "b", "b"]
    @test strs(plot(1:3, 1:3, 1:3; annotations = (1:3, 1:3, 1:3, "c"))) == ["c", "c", "c"]
    @test_throws BoundsError annotate!(plot(1:3), 1:3, 1:3, ["a", "b"])
    @test_throws BoundsError annotate!(plot(1:3), 1:3, 1:3, ["a"])
    pl = plot(1:3; annotations = (1, 2, 3, 12))
    @test only(pl[1][:annotations])[3].str == "3"

    for scale in PlotsBase._log_scales
        pl = plot(xlim = (1, 10), xscale = scale)
        annotate!(pl, (0.5, 0.5), "hello")
    end

    let pl = plot(1:2)
        for loc in
            (:topleft, :topcenter, :topright, :bottomleft, :bottomcenter, :bottomright)
            annotate!(pl, loc, string(loc))
        end
    end
    let pl = plot(1:2)
        for loc in (:N, :NE, :E, :SE, :S, :SW, :W, :NW, :N)
            annotate!(pl, loc, string(loc))
        end
    end

    let p = scatter([4], [4], plot_title = "x", xlims = (0, 10), ylims = (0, 10))
        for sp in p.subplots
            @test sp[:annotations] == []
        end
        annotate!(4, 4, "4")

        for (i, sp) in enumerate(p.subplots)
            if i == p.attr[:plot_titleindex]
                @test sp[:annotations] == []
            else
                @test length(sp[:annotations]) == 1
                @test sp[:annotations][1][1] == 4
                @test sp[:annotations][1][2] == 4
                @test sp[:annotations][1][3].str == "4"
            end
        end
    end

    let p = scatter(
            [4],
            [4],
            plot_title = "x",
            xlims = (0, 10),
            ylims = (0, 10),
            annotations = (4, 4, "4"),
        )
        for (i, sp) in enumerate(p.subplots)
            if i == p.attr[:plot_titleindex]
                @test sp[:annotations] == []
            else
                @test length(sp[:annotations]) == 1
                @test sp[:annotations][1][1] == 4
                @test sp[:annotations][1][2] == 4
                @test sp[:annotations][1][3].str == "4"
            end
        end
    end

    let p = plot(
            scatter([4], [4], xlims = (0, 10), ylims = (0, 10)),
            scatter([4], [4], xlims = (0, 10), ylims = (0, 10)),
            plot_title = "x",
        )
        for sp in p.subplots
            @test sp[:annotations] == []
        end
        annotate!(4, 4, "4")

        for (i, sp) in enumerate(p.subplots)
            if i == p.attr[:plot_titleindex]
                @test sp[:annotations] == []
            else
                @test length(sp[:annotations]) == 1
                @test sp[:annotations][1][1] == 4
                @test sp[:annotations][1][2] == 4
                @test sp[:annotations][1][3].str == "4"
            end
        end
    end
end

@testset "Fonts" begin
    @testset "Scaling" begin
        sizesToCheck = [
            :title_font_size,
            :legendfontsize,
            :legendtitlefontsize,
            :xtick_font_size,
            :ytick_font_size,
            :ztick_font_size,
            :xguide_font_size,
            :yguide_font_size,
            :zguide_font_size,
        ]
        # get initial font sizes
        initialSizes = [PlotsBase.default(s) for s in sizesToCheck]

        #scale up font sizes
        scalefontsizes(2)

        # get initial font sizes
        doubledSizes = [PlotsBase.default(s) for s in sizesToCheck]

        @test doubledSizes == initialSizes * 2

        # reset font sizes
        resetfontsizes()

        finalSizes = [PlotsBase.default(s) for s in sizesToCheck]

        @test finalSizes == initialSizes
    end

    @testset "Names" begin
        # the canonical names are fully underscored, the compact spellings are aliases
        for (canonical, alias) in (
                (:font_family, :fontfamily),
                (:font_family_subplot, :fontfamily_subplot),
                (:font_weight, :fontweight),
                (:annotation_font_weight, :annotationfontweight),
                (:title_font, :titlefont),
                (:title_font_size, :titlefontsize),
                (:plot_title_font_color, :plot_titlefontcolor),
                (:xtick_font, :xtickfont),
                (:ytick_font_rotation, :ytickfontrotation),
                (:zguide_font_family, :zguidefontfamily),
                (:legend_font_size, :legend_font_pointsize),
                (:legend_title_font_size, :legendtitlefontsize),
                (:annotation_font_size, :annotationfontsize),
                (:annotation_font_halign, :annotationhalign),
            )
            @test alias ∈ PlotsBase.Commons.aliases(canonical)
        end

        pl = plot(
            1:3;
            title_font_size = 21,
            xtick_font_size = 22,
            yguide_font_size = 23,
            plot_title_font_size = 24,
            annotation_font_size = 25,
            legend_font_size = 26,
            legend_title_font_size = 27,
            font_family = "serif",
        )
        sp = pl[1]
        @test sp[:title_font_size] == 21
        @test sp[:xaxis][:tick_font_size] == 22
        @test sp[:yaxis][:guide_font_size] == 23
        @test pl[:plot_title_font_size] == 24
        @test sp[:annotation_font_size] == 25
        @test sp[:legend_font_size] == 26
        @test sp[:legend_title_font_size] == 27
        @test pl[:font_family] == "serif"

        pl = plot(
            1:3;
            titlefontsize = 31,
            xtickfontsize = 32,
            ylabelfontsize = 33,
            plot_titlefontsize = 34,
            annotationfontsize = 35,
            legendfontsize = 36,
            legendtitlefontsize = 37,
            fontfamily = "mono",
        )
        sp = pl[1]
        @test sp[:title_font_size] == 31
        @test sp[:xaxis][:tick_font_size] == 32
        @test sp[:yaxis][:guide_font_size] == 33
        @test pl[:plot_title_font_size] == 34
        @test sp[:annotation_font_size] == 35
        @test sp[:legend_font_size] == 36
        @test sp[:legend_title_font_size] == 37
        @test pl[:font_family] == "mono"

        # the magic names take both spellings, where the underscored ones used to be ignored
        for (magic, compact) in (
                (:title_font, :titlefont),
                (:plot_title_font, :plot_titlefont),
                (:annotation_font, :annotationfont),
                (:tick_font, :tickfont),
                (:guide_font, :guidefont),
            )
            for name in (magic, compact)
                pl = plot(1:3; (name => font(19, :red),)...)
                got = Symbol(magic, :_size)
                value = if got in (:tick_font_size, :guide_font_size)
                    pl[1][:xaxis][got]
                elseif got ≡ :plot_title_font_size
                    pl[got]
                else
                    pl[1][got]
                end
                @test value == 19
            end
        end
    end
end

@testset "`fontsize` scales all fonts (#4131)" begin
    sizes(pl, i = 1) = (
        pl[i][:title_font_size], pl[i][:xaxis][:guide_font_size], pl[i][:yaxis][:tick_font_size], pl[i][:legend_font_size],
    )
    initial = sizes(plot(1:2))
    twice = 2 .* initial
    n = 2default(:xguidefontsize)
    @test sizes(plot(1:2; fontsize = n)) == sizes(plot(; fontsize = n)) == twice
    @test sizes(plot(1:2; fontsize = PlotsBase.pt * n)) == twice
    @test sizes(plot(1:2; fontsize = n, titlefontsize = 9)) == (9, twice[2:end]...)
    @test sizes(plot(1:2; fontsize = n, tickfont = (3, :red))) == (twice[1:2]..., 3, twice[4])
    @test sizes(plot!(plot(1:2); fontsize = n)) == sizes(plot!(plot(1:2), 2:3; fontsize = n)) == twice

    pl = plot([1:2 2:3]; layout = 2, fontsize = [n ÷ 2 n])
    @test sizes(pl, 1) == initial && sizes(pl, 2) == twice
    pl = plot([1:2 2:3]; layout = 2, subplot = 2, fontsize = n)
    @test sizes(pl, 1) == initial && sizes(pl, 2) == twice
    pl = plot(plot(1:2), plot(1:2); fontsize = n, plot_title = "t")
    @test sizes(pl, 1) == sizes(pl, 2) == twice
    @test pl[:plot_title_font_size] == 2default(:plot_title_font_size)

    @test with(() -> sizes(plot(1:2)); fontsize = n) == twice
    default(; fontsize = n)
    @test sizes(plot(1:2)) == twice
    default(; fontsize = n ÷ 2)
    @test sizes(plot(1:2)) == initial

    # a recipe keeps a keyword of that name to itself
    RecipesBase.@recipe f(::Val{:own_fontsize}; fontsize = 7) = (title --> string(fontsize); 1:2)
    pl = plot(Val(:own_fontsize); fontsize = n)
    @test pl[1][:title] == string(n) && sizes(pl) == initial
end

@testset "font weight (#4131)" begin
    weights(pl, i = 1) = map(
        f -> f.weight, (
            PlotsBase.titlefont(pl[i]), PlotsBase.guidefont(pl[i][:xaxis]), PlotsBase.tickfont(pl[i][:yaxis]),
            PlotsBase.legendfont(pl[i]), PlotsBase.legendtitlefont(pl[i]), PlotsBase.colorbartitlefont(pl[i]),
            PlotsBase.colorbartickfont(pl[i]), PlotsBase.Annotations._annotationfont(pl[i]),
        )
    )
    normal, bold = ntuple(_ -> :normal, 8), ntuple(_ -> :bold, 8)

    @test font().weight ≡ font(8).weight ≡ :match
    @test font(:bold).weight ≡ font(8, :red; weight = :bold).weight ≡ text("a", :bold).font.weight ≡ :bold
    @test font(font(:bold), 9).weight ≡ PlotsBase.Fonts.match_color(font(:bold), :red).weight ≡ :bold
    @test PlotsBase.Font("serif", 8, :left, :top, 0.0, :match).weight ≡ :match
    @test_throws ArgumentError font(weight = :heavy)

    @test weights(plot(1:2)) == normal
    @test weights(plot(1:2; font_weight = :bold)) == weights(plot(1:2; fontweight = :bold)) == bold
    @test weights(plot!(plot(1:2); fontweight = :bold)) == bold
    @test with(() -> weights(plot(1:2)); fontweight = :bold) == bold
    pl = plot(1:2; fontweight = :bold, tickfontweight = :normal, legendfontweight = :normal)
    @test weights(pl) == (:bold, :bold, :normal, :normal, :bold, :bold, :bold, :bold)
    pl = plot([1:2 2:3]; layout = 2, fontweight_subplot = [:normal :bold])
    @test weights(pl, 1) == normal && weights(pl, 2) == bold
    # a font of another size leaves the weight to `fontweight`
    @test weights(plot(1:2; fontweight = :bold, tickfont = font(8), titlefont = font(14))) == bold

    for (i, k) in enumerate(
            (
                :titlefontweight, :guidefontweight, :tickfontweight, :legendfontweight, :legendtitlefontweight,
                :colorbar_titlefontweight, :colorbar_tickfontweight, :annotationfontweight,
            )
        )
        @test weights(plot(1:2; (k => :bold,)...)) == ntuple(j -> j == i ? :bold : :normal, 8)
    end
    for k in (:titlefont, :guidefont, :tickfont, :legendfont)
        @test count(==(:bold), weights(plot(1:2; (k => :bold,)...))) == 1
    end
    # an explicit `:normal` wins, in each of the ways to give a font
    with(; fontweight = :bold) do
        for kw in ((; titlefont = font(14; weight = :normal)), (; titlefont = (14, :normal)), (; title = text("a", :normal)))
            @test PlotsBase.titlefont(plot(1:2; kw...)[1]).weight ≡ :normal
        end
    end
    pl = plot(1:2; title = text("a", :bold), yguide = text("y", :bold))
    @test PlotsBase.titlefont(pl[1]).weight ≡ PlotsBase.guidefont(pl[1][:yaxis]).weight ≡ :bold
    pl = plot(1:2; ytickfontweight = :bold)
    @test PlotsBase.tickfont(pl[1][:xaxis]).weight ≡ :normal && PlotsBase.tickfont(pl[1][:yaxis]).weight ≡ :bold

    pl = plot(plot(1:2), plot(1:2); plot_title = "t", plot_titlefontweight = :bold)
    @test PlotsBase.titlefont(pl[pl[:plot_titleindex]]).weight ≡ PlotsBase.plottitlefont(pl).weight ≡ :bold
    @test PlotsBase.titlefont(pl[1]).weight ≡ :normal

    pl = plot(1:2; annotationfontweight = :bold, annotations = [(1, 1, "a"), (2, 2, text("b"))])
    @test [last(a).font.weight for a in pl[1][:annotations]] == [:bold, :match]

    @test_throws ArgumentError plot(1:2; fontweight = :heavy)
    @test_throws ArgumentError plot(1:2; titlefontweight = "bold")
    @test_throws ArgumentError plot(1:2; xtickfontweight = :light)
    @test_throws ArgumentError default(; legendfontweight = :heavy)
end

@testset "combined plots keep their font family and weight (#4131)" begin
    fonts(pl) = [
        (sp[:title_font_weight], sp[:yaxis][:tick_font_weight], sp[:legend_font_family], sp[:yaxis][:guide_font_family])
            for sp in pl.subplots
    ]
    plain, set = (:normal, :normal, "sans-serif", "sans-serif"), (:bold, :bold, "times", "times")
    a, b = plot(1:2), plot(1:2; fontweight = :bold, fontfamily = "times")

    @test fonts(plot(a, b)) == fonts(plot(a, b; layout = (2, 1), link = :x)) == [plain, set]
    @test fonts(plot(b, a)) == [set, plain]
    @test fonts(plot(a, b; inset = (1, bbox(0.5, 0.5, 0.4, 0.4)))) == [plain, set]
    pl = plot(a, b)
    @test fonts(plot(pl, a)) == [plain, set, plain]
    plot!(pl, 2:3; subplot = 2)
    @test fonts(pl) == [plain, set]
    # the combining call wins
    @test fonts(plot(a, b; fontweight = :normal, fontfamily = "sans-serif")) == [plain, plain]
    @test fonts(plot(a, b; fontweight = :bold, fontfamily = "times")) == [set, set]
end

@testset "Series Annotations" begin
    get_xs = Shapes.get_xs
    get_ys = Shapes.get_ys
    vertices = Shapes.vertices
    square = Shape([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)])
    @test_logs (:warn, "Unused SeriesAnnotations arg: triangle (Symbol)") begin
        pl = plot(
            [1, 2, 3],
            series_annotations = (
                ["a"],
                2,    # pass a scale factor
                (1, 4), # pass two scale factors (overwrites first one)
                square, # pass a shape
                font(:courier), # pass an annotation font
                :triangle,  # pass an incorrect argument
            ),
        )
        sa = pl.series_list[1].plotattributes[:series_annotations]
        @test only(sa.strs).str == "a"
        @test sa.font.family == "courier"
        @test sa.baseshape == square
        @test sa.scalefactor == (1, 4)
    end
    spl = scatter(
        4.53 .* [1 / 1 1 / 2 1 / 3 1 / 4 1 / 5],
        [0 0 0 0 0],
        layout = (5, 1),
        ylims = (-1.1, 1.1),
        xlims = (0, 5),
        series_annotations = permutedims([["1/1"], ["1/2"], ["1/3"], ["1/4"], ["1/5"]]),
    )
    for i in 1:5
        @test only(spl.series_list[i].plotattributes[:series_annotations].strs).str ==
            "1/$i"
    end

    series_anns(pl, series) = pl.series_list[series].plotattributes[:series_annotations]
    ann_strings(ann) = [s.str for s in ann.strs]
    ann_pointsizes(ann) = [s.font.pointsize for s in ann.strs]

    let pl = plot(ones(3, 2), series_annotations = ["a" "d"; "b" "e"; "c" "f"])
        ann1 = series_anns(pl, 1)
        @test ann_strings(ann1) == ["a", "b", "c"]

        ann2 = series_anns(pl, 2)
        @test ann_strings(ann2) == ["d", "e", "f"]
    end

    let pl = plot(ones(2, 2), series_annotations = (["a" "c"; "b" "d"], square))
        ann1 = series_anns(pl, 1)
        @test ann_strings(ann1) == ["a", "b"]

        ann2 = series_anns(pl, 2)
        @test ann_strings(ann2) == ["c", "d"]

        @test ann1.baseshape == ann2.baseshape == square
    end

    let pl = plot(
            ones(3, 2),
            series_annotations = (
                permutedims(
                    [
                        (["x", "y", "z"], [10, 20, 30], (14, 15), square),
                        [("a", 42), "b", "c"],
                    ]
                ),
                (12, 13),
            ),
        )
        ann1 = series_anns(pl, 1)
        @test ann1.baseshape == square
        @test ann1.scalefactor == (14, 15)
        @test ann_strings(ann1) == ["x", "y", "z"]
        @test ann_pointsizes(ann1) == [10, 20, 30]

        ann2 = series_anns(pl, 2)
        @test ann2.scalefactor == (12, 13)
        @test ann_strings(ann2) == ["a", "b", "c"]
        @test ann2.strs[1].font.pointsize == 42
    end

    @test_throws ArgumentError plot(ones(2, 2), series_annotations = [([1],) 2; 3 4])

    # `nothing` leaves a series without annotations, which also reads back
    let pl = plot(ones(3, 2), series_annotations = permutedims(Any[nothing, ["a", "b", "c"]]))
        back = plot(ones(3, 2), series_annotations = getattr(pl, :series_annotations))
        for p in (pl, back)
            @test series_anns(p, 1) ≡ nothing
            @test ann_strings(series_anns(p, 2)) == ["a", "b", "c"]
        end
    end

    pl = plot([1, 2], annotations = (1.5, 2, text("foo", :left)))
    x, y, txt = only(pl.subplots[end][:annotations])
    @test (x, y) == (1.5, 2)
    @test txt.str == "foo"

    pl = plot([1, 2], annotations = ((0.1, 0.5), :auto))
    pos, txt = only(pl.subplots[end][:annotations])
    @test pos == (0.1, 0.5)
    @test txt.str == "(a)"
end

@testset "Bezier" begin
    curve = PlotsBase.BezierCurves.BezierCurve([(0.0, 0.0), (0.5, 1.0), (1.0, 0.0)])
    @test curve(0.75) == (0.75, 0.375)
    @test length(coords(curve, 10)) == 10
end
