@testset "Utils" begin
    zipped = (
        [(1, 2)],
        [("a", "b")],
        [(1, "a"), (2, "b")],
        [(1, 2), (3, 4)],
        [(1, 2, 3), (3, 4, 5)],
        [(1, 2, 3, 4), (3, 4, 5, 6)],
        [(1, 2.0), (missing, missing)],
        [(1, missing), (missing, "a")],
        [(missing, missing)],
        [(missing, missing, missing), ("a", "b", "c")],
    )
    for z in zipped
        @test isequal(collect(zip(PlotsBase.unzip(z)...)), z)
        @test isequal(collect(zip(PlotsBase.unzip(GeometryBasics.Point.(z))...)), z)
    end
    op1 = PlotsBase.Colorbars.process_clims((1.0, 2.0))
    op2 = PlotsBase.Colorbars.process_clims((1, 2.0))
    data = randn(100, 100)
    @test op1(data) == op2(data)
    @test PlotsBase.Colorbars.process_clims(nothing) ==
        PlotsBase.Colorbars.process_clims(missing) ==
        PlotsBase.Colorbars.process_clims(:auto)
    # a series finds its color limits as it is added, not again for every series after it
    nfound = Ref(0)
    found(z) = (nfound[] += 1; extrema(z))
    pl = heatmap([1 2; 3 4], clims = found)
    foreach(i -> heatmap!(pl, i .+ [1 2; 3 4]), 1:9)
    @test nfound[] == 10
    @test PlotsBase.get_clims(pl[1]) == (1, 13)
    @test PlotsBase.get_clims(plot!(pl, clims = (0, 5))[1]) == (0, 5)
    # a series left out of the colorbar keeps its own range, whatever the `clims` of the others (#1669, #2301)
    pl = heatmap([1 2; 3 4] .+ 10; colorbar_entry = false)
    heatmap!(pl, [1 2; 3 4] ./ 4; clims = (0, 1))
    @test PlotsBase.get_clims(pl[1], pl[1][1]) == (11, 14)
    @test PlotsBase.get_clims(pl[1], pl[1][2]) == (0, 1)
    # values which only differ by rounding errors take a single color
    for z in (0.3, -0.3)
        @test allequal(PlotsBase.get_clims(heatmap([z prevfloat(z); nextfloat(z) NaN])[1]))
    end
    @test PlotsBase.get_clims(heatmap([1 1 + 1.0e-12])[1]) == (1, 1 + 1.0e-12)

    @test (==)(
        PlotsBase.texmath2unicode(
            raw"Equation $y = \alpha \cdot x + \beta$ and eqn $y = \sin(x)^2$",
        ),
        raw"Equation y = α ⋅ x + β and eqn y = sin(x)²",
    )

    @test PlotsBase.isvector([1, 2])
    @test !PlotsBase.isvector(nothing)
    @test PlotsBase.ismatrix([1 2; 3 4])
    @test !PlotsBase.ismatrix(nothing)
    @test PlotsBase.isscalar(1.0)
    @test !PlotsBase.isscalar(nothing)
    @test PlotsBase.anynan(1, 3, (1, NaN, 3))
    @test PlotsBase.allnan(1, 2, (NaN, NaN, 1))
    @test PlotsBase.makevec([]) isa AbstractVector
    @test PlotsBase.makevec(1) isa AbstractVector
    @test PlotsBase.maketuple(1) == (1, 1)
    @test PlotsBase.maketuple((1, 1)) == (1, 1)
    @test PlotsBase.ok(1, 2)
    @test !PlotsBase.ok(1, 2, NaN)
    @test PlotsBase.ok((1, 2, 3))
    @test !PlotsBase.ok((1, 2, NaN))

    @test PlotsBase.Commons.inch2px(1) isa AbstractFloat
    @test PlotsBase.Commons.px2inch(1) isa AbstractFloat
    @test PlotsBase.Commons.inch2mm(1) isa AbstractFloat
    @test PlotsBase.Commons.mm2inch(1) isa AbstractFloat
    @test PlotsBase.Commons.px2mm(1) isa AbstractFloat
    @test PlotsBase.Commons.mm2px(1) isa AbstractFloat

    pl = plot()
    @test xlims() isa Tuple
    @test ylims() isa Tuple
    @test zlims() isa Tuple

    @test_throws MethodError PlotsBase.inline()

    @test plot(-1:10, xscale = :log10) isa PlotsBase.Plot

    ######################
    PlotsBase.Commons.debug!(true)

    io = PipeBuffer()
    PlotsBase.Commons.debugshow(io, nothing)
    PlotsBase.Commons.debugshow(io, [1])

    pl = plot(1:2)
    PlotsBase.Commons.dumpdict(devnull, first(pl.series_list).plotattributes)
    show(devnull, pl[1][:xaxis])

    # bounding boxes
    with(:gr) do
        show(devnull, plot(1:2))
    end

    PlotsBase.Commons.debug!(false)
    ######################

    let pl = plot(1)
        push!(pl, 1.5)
        push!(pl, 1, 1.5)
        append!(pl, [1.0, 2.0])
        append!(pl, 1, 2.5, 2.5)
        push!(pl, (1.5, 2.5))
        push!(pl, 1, (1.5, 2.5))
        append!(pl, (1.5, 2.5))
        append!(pl, 1, (1.5, 2.5))
    end

    @testset "push! / append!" begin
        # github.com/JuliaPlots/Plots.jl/issues/4825
        y(pl, i = 1) = pl.series_list[i][:y]

        # a range is immutable, so extending it has to replace it rather than drop the result
        pl = plot(1:3)
        append!(pl.series_list[1], [4, 5, 6])
        @test y(pl) == 1:6

        # an integer argument used to be read as the series index
        pl = plot([1.0])
        push!(pl, 4)
        @test y(pl) == [1, 4]

        # pushing `y` alone extends `x` too, and only that of its own series
        pl = plot(1:3)
        push!(pl, 7.0)
        @test pl.series_list[1][:x] == 1:4
        @test y(pl) == [1, 2, 3, 7]

        x = [1.0, 2.0]
        pl = plot(x, [x x])
        push!(pl, 1, 7.0)
        @test pl.series_list[1][:x] == 1:3
        @test pl.series_list[2][:x] == 1:2

        @test_throws "no series 4" push!(pl, 4, 7)
        for args in ((1.0,), (1.0, 2.0))
            pl = plot3d(1:2, 1:2, 1:2)
            @test_throws "`x`, `y` and `z`" push!(pl, args...)
            @test length(pl.series_list[1][:x]) == 2
        end
        pl = plot(1:2)
        @test_throws "got `z` too" push!(pl, 3.0, 3.0, 3.0)
        @test length(y(pl)) == 2

        # `append!` takes a collection per coordinate
        pl = plot([1.0])
        append!(pl, [4, 5, 6])
        @test y(pl) == [1, 4, 5, 6]

        pl = plot([1.0])
        append!(pl, 1, [4, 5, 6])
        @test y(pl) == [1, 4, 5, 6]

        pl = plot([1.0])
        append!(pl, [7, 8], [4, 5])
        @test pl.series_list[1][:x] == [1, 7, 8]
        @test y(pl) == [1, 4, 5]
        # nothing is added when the lengths differ
        @test_throws "different lengths: 2 and 1" append!(pl, [7, 8], [4])
        @test pl.series_list[1][:x] == [1, 7, 8]
        pl = plot3d(1:2, 1:2, 1:2)
        @test_throws "different lengths: 2, 2 and 3" append!(pl, [3, 4], [3, 4], [3, 4, 5])

        # a second series is still reachable by index
        pl = plot([[1.0], [2.0]])
        append!(pl, 2, [5, 6])
        @test y(pl, 1) == [1]
        @test y(pl, 2) == [2, 5, 6]
    end

    pl = scatter(1:2, 1:2)
    push!(pl, 2:3)
    pl = scatter(1:2, 1:2, 1:2)
    push!(pl, 1:2, 2:3, 3:4)

    pl = plot([1, 2, 3], [4, 5, 6])
    @test PlotsBase.Plots.xmin(pl) == 1
    @test PlotsBase.Plots.xmax(pl) == 3
    @test PlotsBase.Commons.ignorenan_extrema(pl) == (1, 3)

    @test PlotsBase.Commons.get_attr_symbol(:x, "lims") ≡ :xlims
    @test PlotsBase.Commons.get_attr_symbol(:x, :lims) ≡ :xlims

    @test contains(PlotsBase._document_argument(:bar_position), "bar_position")

    @test PlotsBase.ticks_type([1, 2]) ≡ :ticks
    @test PlotsBase.ticks_type(["1", "2"]) ≡ :labels
    @test PlotsBase.ticks_type(([1, 2], ["1", "2"])) ≡ :ticks_and_labels
    @test PlotsBase.ticks_type(((1, 2), ("1", "2"))) ≡ :ticks_and_labels
    @test PlotsBase.ticks_type(:undefined) ≡ :invalid

    pl = plot(1:2, 1:2, 1:2, proj_type = :ortho)
    @test PlotsBase.isortho(first(pl.subplots))
    pl = plot(1:2, 1:2, 1:2, proj_type = :persp)
    @test PlotsBase.ispersp(first(pl.subplots))

    let pl = plot(1:2)
        series = first(pl.series_list)
        label = "fancy label"
        PlotsBase.attr!(series; label)
        @test series[:label] == label
        @test PlotsBase.attr(series, :label) == label

        label = "another label"
        PlotsBase.attr!(series, label, :label)
        @test PlotsBase.attr(series, :label) == label

        sp = first(pl.subplots)
        title = "fancy title"
        PlotsBase.attr!(sp; title)
        @test sp[:title] == title
    end
end

@testset "NaN-separated Segments" begin
    segments(args...) = collect(PlotsBase.DataSeries.iter_segments(args...))

    nan10 = fill(NaN, 10)
    @test segments(11:20) == [1:10]
    @test segments([NaN]) == []
    @test segments(nan10) == []
    @test segments([nan10; 1:5]) == [11:15]
    @test segments([1:5; nan10]) == [1:5]
    @test segments([nan10; 1:5; nan10; 1:5; nan10]) == [11:15, 26:30]
    @test segments([NaN; 1], 1:10) == [2:2, 4:4, 6:6, 8:8, 10:10]
    @test segments([nan10; 1:15], [1:15; nan10]) == [11:15]
end

@testset "Invalid scale values" begin
    @test_logs match_mode = :any (:warn, r"Invalid negative or zero value.*") png(
        plot([0, 1], yscale = :log10),
        tempname(),
    )
end

@testset "Triangulation" begin
    x = [0, 1, 2, 0]
    y = [0, 0, 1, 2]
    z = [0, 2, 0, 1]

    i = [0, 0, 0, 1]
    j = [1, 2, 3, 2]
    k = [2, 3, 1, 3]

    X, Y, Z = PlotsBase.mesh3d_triangles(x, y, z, (i, j, k))
    @test length(X) == length(Y) == length(Z) == 4length(i)

    cns = [(1, 2, 3), (1, 3, 2), (1, 4, 2), (2, 3, 4)]

    X, Y, Z = PlotsBase.mesh3d_triangles(x, y, z, cns)
    @test length(X) == length(Y) == length(Z) == 4length(i)
end

@testset "SentinelArrays - _cycle" begin
    # discourse.julialang.org/t/plots-borking-on-sentinelarrays-produced-by-csv-read/89505
    # `CSV` produces `SentinelArrays` data
    @test scatter(ChainedVector([[1, 2], [3, 4]]), 1:4) isa Plot
end

@testset "Best legend position" begin
    x = 0:0.01:2
    pl = plot(x, x, label = "linear")
    pl = plot!(x, x .^ 2, label = "quadratic")
    pl = plot!(x, x .^ 3, label = "cubic")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft

    x = OffsetArrays.OffsetArray(0:0.01:2, OffsetArrays.Origin(-3))
    pl = plot(x, x, label = "linear")
    pl = plot!(x, x .^ 2, label = "quadratic")
    pl = plot!(x, x .^ 3, label = "cubic")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft

    x = OffsetArrays.OffsetArray(0:0.01:2, OffsetArrays.Origin(+3))
    pl = plot(x, x, label = "linear")
    pl = plot!(x, x .^ 2, label = "quadratic")
    pl = plot!(x, x .^ 3, label = "cubic")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft

    x = 0:0.01:2
    pl = plot(x, -x, label = "linear")
    pl = plot!(x, -x .^ 2, label = "quadratic")
    pl = plot!(x, -x .^ 3, label = "cubic")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :bottomleft

    x = OffsetArrays.OffsetArray(0:0.01:2, OffsetArrays.Origin(-3))
    pl = plot(x, -x, label = "linear")
    pl = plot!(x, -x .^ 2, label = "quadratic")
    pl = plot!(x, -x .^ 3, label = "cubic")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :bottomleft

    x = [0, 1, 0, 1]
    y = [0, 0, 1, 1]
    pl = scatter(x, y, xlims = [0.0, 1.3], ylims = [0.0, 1.3], label = "test")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright

    pl = scatter(x, y, xlims = [-0.3, 1.0], ylims = [-0.3, 1.0], label = "test")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :bottomleft

    pl = scatter(x, y, xlims = [0.0, 1.3], ylims = [-0.3, 1.0], label = "test")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :bottomright

    pl = scatter(x, y, xlims = [-0.3, 1.0], ylims = [0.0, 1.3], label = "test")
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft

    y1 = [
        0.6640202072697099,
        0.04435946459047402,
        0.4819421561655691,
        0.7812872333045798,
        0.9468591660437995,
        0.5530071466041402,
        0.22969207890925003,
        0.48741164266779236,
        0.0546763558355734,
        0.1432072797975329,
    ]
    y2 = [0.40089741940615464, 0.6687326060649715, 0.6844117863127116]
    pl = plot(1:10, y1)
    pl = plot!(1:3, y2, xlims = (0, 10), ylims = (0, 1))
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright

    # test matrices of x and y
    X, Y = [x for y in 0:4, x in 0:4], [y for y in 0:4, x in 0:4]
    @test PlotsBase._guess_best_legend_position(:best, heatmap(X, Y, X)) ≡ :topright

    # test empty plot
    pl = plot([])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright

    # test that we didn't overlap other placements
    @test PlotsBase._guess_best_legend_position(:bottomleft, pl) ≡ :bottomleft

    # test singleton
    pl = plot(1:1)
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright

    # Test step plot with variable limits
    x = 0:0.001:1
    y = vcat([0.0 for _ in 1:100], [1.0 for _ in 101:200], [0.5 for _ in 201:1001])
    pl = scatter(x, y)
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    pl = scatter(x, y, xlims = [0, 0.25])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft
    pl = scatter(x, y, xlims = [0.1, 0.25])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    pl = scatter(x, y, xlims = [0.18, 0.25])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    pl = scatter(x, y, ylims = [-1, 0.75])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :bottomright
    pl = scatter(x, y, ylims = [0.25, 0.75])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    pl = scatter(-x, y, ylims = [0.25, 0.75])
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    pl = scatter(-x, y)
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft
    pl = scatter(-x, -y)
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topleft
    pl = scatter(x, -y)
    @test PlotsBase._guess_best_legend_position(:best, pl) ≡ :topright
    # the points are gone through without allocating for each of them
    sp = plot(1.0:(10^4))[1]
    PlotsBase._guess_best_legend_position(:best, sp)
    @test (@allocations PlotsBase._guess_best_legend_position(:best, sp)) < 1000
end

@testset "dispatch" begin
    with(:gr) do
        pl = heatmap(rand(10, 10); xscale = :log10, yscale = :log10)
        @test show(devnull, pl) isa Nothing

        pl = plot(PlotsBase.Shape([(1, 1), (2, 1), (2, 2), (1, 2)]); xscale = :log10)
        @test show(devnull, pl) isa Nothing
    end
end

@testset "with shorthands and straight lines through two points" begin
    with(:canvas) do
        @test default(:xticks) ≡ nothing && default(:legend_position) ≡ :none
    end
    with(:leg, :grid) do
        @test default(:legend) ≡ :best && default(:grid)
    end
    default(ygrid = false)
    with(:canvas) do
        @test !default(:xgrid) && !default(:ygrid)
    end
    @test default(:xgrid) && !default(:ygrid)
    default(ygrid = true)
    line(x, y) = PlotsBase.straightline_data(plot(x, y; seriestype = :straightline, xlims = (-1, 2), ylims = (-1, 2))[1][1])
    @test line([0, 1], [0, 1]) == ([-4, 5], [-4, 5])
    @test line([0, 1, NaN, 0, 1, NaN], [0, 1, NaN, 1, 0, NaN])[1][4:5] == [5, -4]
    @test_throws "Two identical points" line([1, 1], [2, 2])
end

@testset "temporary directory, paragraph wrapping and framestyle aliases" begin
    withenv("PLOTSBASE_TMPDIR" => "/some/dir") do
        @test PlotsBase.tmpdir_name() == "/some/dir"
    end
    withenv("PLOTSBASE_TMPDIR" => nothing) do
        @test PlotsBase.tmpdir_name() == tempdir()
    end
    fmt = PlotsBase._fmt_paragraph
    @test fmt("aaaaaaaaaaaaaaaaaaaa"; fillwidth = 15, leadingspaces = 2) == "\n  aaaaaaaaaaaaaaaaaaaa"
    @test fmt("a aaaaaaaaaaaaaaaaaaaa"; fillwidth = 15, leadingspaces = 2) == "a \n  aaaaaaaaaaaaaaaaaaaa"
    @test plot(1:3; framestyle = :frame)[1][:framestyle] ≡ :box
end

@testset "the contour lines of a contour plot are not in the legend unless labeled" begin
    @test contour(1:3, 1:3, rand(3, 3)).series_list[1][:label] == ""
    @test contour(1:3, 1:3, rand(3, 3); label = "c").series_list[1][:label] == "c"
end

@testset "tick and guide fonts of all axes" begin
    pl = plot(1:3; tickfont = (7, :red), guidefont = 9)
    @test pl[1][:xaxis][:tick_font_size] == pl[1][:yaxis][:tick_font_size] == 7
    @test pl[1][:xaxis][:guide_font_size] == pl[1][:yaxis][:guide_font_size] == 9
end

@testset "markerstrokecolor = :auto takes the color of the marker" begin
    pl = scatter(1:3; markerstrokecolor = :auto, markercolor = :red)
    @test pl[1][1][:markerstrokecolor] == pl[1][1][:markercolor]
end

@testset "Commons cycles a matrix by column and a color list by index" begin
    C = PlotsBase.Commons
    m = [1 2 3; 4 5 6]
    @test C._cycle(m, 4) == [1, 4] && C._cycle(m, 0) == [3, 6]
    @test C._cycle(m, [1, 2, 4]) == [[1, 4], [2, 5], [1, 4]]
    @test C._cycle([1 2 3], 5) == 2
    cl = PlotsBase.palette([:red, :green])
    @test C._cycle(cl, [1, 2, 3]) == [cl[1], cl[2], cl[1]]
end

@testset "Commons turns palettes into gradients" begin
    C = PlotsBase.Commons
    cp = PlotsBase.palette([:red, :green])
    @test C._as_gradient(cp) isa PlotsBase.PlotUtils.CategoricalColorGradient
    @test C.get_gradient(cp) isa PlotsBase.PlotUtils.CategoricalColorGradient
    @test C.get_gradient(:red) == PlotsBase.cgrad()
end

@testset "check_aspect_ratio rejects anything but a number, a vector or a known symbol" begin
    C = PlotsBase.Commons
    @test C.check_aspect_ratio(:equal) && C.check_aspect_ratio(2) ≡ nothing
    @test_throws ArgumentError("Invalid `aspect_ratio` = foo") C.check_aspect_ratio(:foo)
    @test_throws ArgumentError C.check_aspect_ratio("equal")
end

@testset "ignorenan_mean skips NaN in floats" begin
    C = PlotsBase.Commons
    @test C.ignorenan_mean([1.0, NaN, 3.0]) == 2.0
    @test C.ignorenan_mean(1:4) == 2.5
end
