using OffsetArrays
using SparseArrays: sparse

@testset "User recipes" begin
    struct LegendPlot end
    @recipe function f(plot::LegendPlot)
        legend --> :topleft
        (1:3, 1:3)
    end
    let pl = plot(LegendPlot(); legend = :right)
        @test pl[1][:legend_position] ≡ :right
    end
    let pl = plot(LegendPlot())
        @test pl[1][:legend_position] ≡ :topleft
    end
    let pl = plot(LegendPlot(); legend = :inline)
        @test pl[1][:legend_position] ≡ :inline
    end
    let pl = plot(LegendPlot(); legend = :inline, ymirror = true)
        @test pl[1][:legend_position] ≡ :inline
    end

    struct SpyPlot end
    @recipe function f(::SpyPlot)
        seriestype := :spy
        1:3, 1:2, [1 0 0; 0 0 2]
    end
    let pl = plot(SpyPlot())
        @test pl[1][1][:seriestype] ≡ :scatter
        @test pl[1][1][:x] == [1, 3]
        @test pl[1][1][:y] == [1, 2]
    end
    with(:gr) do
        @test spy([1 0; 0 2])[1][:aspect_ratio] == 1
        @test spy([1 0; 0 2]; aspect_ratio = :none)[1][:aspect_ratio] ≡ :none
        @test spy([1 0; 0 2]; aspect_ratio = 2)[1][:aspect_ratio] == 2
    end
end

@testset "Recipe keywords named like an alias (#4427)" begin
    struct AliasKwPlot end
    @recipe function f(::AliasKwPlot; kwarg = 10, nbins = 10)
        label := "$kwarg $nbins"
        1:3
    end
    struct BinsKwPlot end
    @recipe function f(::BinsKwPlot; bins = 10)
        label := "$bins"
        1:3
    end
    label(pl) = pl[1][1][:label]
    @test label(plot(AliasKwPlot(); kwarg = 5, nbins = 5)) == "5 5"
    @test label(plot(AliasKwPlot(); bins = 7)) == "10 7"
    @test label(plot(AliasKwPlot())) == "10 10"
    @test label(plot(BinsKwPlot(); nbins = 5)) == "5"
    @test histogram(1:10; nbins = 5)[1][1][:bins] == 5
end

@testset "histogram of complex numbers counts them over the complex plane (#4280)" begin
    with(:gr) do
        s = histogram([complex(sin(i), cos(2i)) for i in 1:500])[1][1]
        @test s[:seriestype] ≡ :heatmap && sum(filter(!isnan, s[:z].surf)) == 500
    end
end

@testset "histogram draws steps for many bins, whatever the number of points (#3400)" begin
    with(:gr) do
        st(y; kw...) = histogram(y; kw...)[1][1][:seriestype]
        @test st(range(0, 1, length = 100); bins = 1000) ≡ :path
        @test st(1.0:2_000_000; bins = 10) ≡ :shape
    end
end

@testset "A vector of point vectors is one series per vector (#4001)" begin
    xs, ys = [[0.0, 1.0, 1.0], [2.0, 3.0, 3.0]], [[0.0, 0.0, 1.0], [0.0, 0.0, 1.0]]
    for polys in (
            [tuple.(x, y) for (x, y) in zip(xs, ys)],
            [GeometryBasics.Point2.(x, y) for (x, y) in zip(xs, ys)],
        )
        with(:gr) do
            pl = plot(polys)
            @test length(pl.series_list) == 2
            @test [s[:x] for s in pl.series_list] == xs
            @test [s[:y] for s in pl.series_list] == ys
        end
    end
end

@testset "Shapes in 3d (#2845)" begin
    # a concave L, filled as triangles that cover it
    x, y = [0, 2, 2, 1, 1, 0], [0, 0, 1, 1, 2, 2]
    tris = PlotsBase.polygon_triangles(x, y, 0.5x)
    area(a, b, c) = abs((x[b] - x[a]) * (y[c] - y[a]) - (y[b] - y[a]) * (x[c] - x[a])) / 2
    @test length(tris) == 4 && sum(t -> area(t...), tris) ≈ 3
    pl = plot([0, 1, 1, NaN, 2, 3, 3], [0, 0, 1, NaN, 0, 0, 1], zeros(7); seriestype = :shape)
    sts = [s[:seriestype] for s in pl[1].series_list]
    @test :mesh3d in sts && :path3d in sts
    @test length(only(s for s in pl[1].series_list if s[:seriestype] ≡ :mesh3d)[:connections]) == 2
    # a value for each polygon, shared by its triangles
    xs, ys = [0, 1, 1, 0, NaN, 2, 3, 3], [0, 0, 1, 1, NaN, 0, 0, 1]
    pl = plot(xs, ys, zeros(8); seriestype = :shape, fill_z = [1, 2])
    @test only(s for s in pl[1].series_list if s[:seriestype] ≡ :mesh3d)[:fill_z] == [1, 1, 2]
    pl = plot(xs, ys, zeros(8); seriestype = :shape, fillcolor = [:red, :blue])
    @test only(s for s in pl[1].series_list if s[:seriestype] ≡ :mesh3d)[:fillcolor] == PlotsBase.plot_color.([:red, :red, :blue])
    # with no polygon to fill, only the outline is drawn
    pl = plot([0, 1], [0, 1], [0, 1]; seriestype = :shape)
    @test [s[:seriestype] for s in pl[1].series_list] == [:path3d]
end

@testset "Keywords of a type recipe for every argument (#4430)" begin
    struct KwVector
        x::Vector{Float64}
    end
    @recipe function f(::Type{KwVector}, v::KwVector; kwsize = 14)
        tickfontsize := kwsize
        v.x
    end
    v = KwVector(1:3)
    sizes(pl) = map(ax -> PlotsBase.tickfont(pl[1][ax]).pointsize, (:xaxis, :yaxis))
    @test sizes(@test_nowarn plot(v, v; kwsize = 8)) == (8, 8)
    @test sizes(plot(v, v)) == (14, 14)
    @test first(sizes(@test_nowarn plot(v, 1:3; kwsize = 8))) == 8
end

@testset "A type recipe applies to the elements of a vector (#4000)" begin
    struct WrappedSeries
        v::Vector{Int}
    end
    @recipe f(::Type{WrappedSeries}, w::WrappedSeries) = w.v
    a, b = [1, 2, 3], [4, 5, 6]
    wa, wb = WrappedSeries(a), WrappedSeries(b)
    for pl in (plot([wa, wb]), plot(1:3, [wa, wb]), plot(1:3, [a, wb]), plot([wa, wb], [a, b]))
        @test pl.n == 2
        @test pl[1][2][:y] in (a, b)
    end
    @test [s[:y] for s in plot(1:3, [a, wb]).series_list] == [a, b]
    # each element gets the keywords of the type recipe
    struct OffsetSeries
        v::Vector{Int}
    end
    @recipe function f(::Type{OffsetSeries}, o::OffsetSeries; offset = 0)
        o.v .+ offset
    end
    for v in ([OffsetSeries(a), OffsetSeries(b)], [a .+ 1, OffsetSeries(b)])
        pl = @test_logs plot(v; offset = 1)
        @test [s[:y] for s in pl.series_list] == [a .+ 1, b .+ 1]
    end
end

@testset "Series" begin
    pl = plot(1:3, yerror = 1)
    @test plot(pl[1][1])[1][1][:primary] == true
    @test plot(pl[1][2])[1][1][:primary] == false
    @test isequal(plot(pl[1][2])[1][1][:y], pl[1][2][:y])

    # a row of smoothing or error bars gives each series its own
    added(pl) = [s[:series_plotindex] for s in pl.series_list if !s[:primary]]
    y = [1 3; 2 1; 4 2]
    @test added(plot(y; smooth = [true false])) == [1]
    @test added(plot(y; smooth = [false true])) == [2]
    @test added(plot(y; smooth = true)) == [1, 2]
    # the regression is fitted on the axis scales, y = x² is a line on log axes (#2227)
    sm = plot([3, 4, 5, 6, 7], [9, 16, 25, 36, 49]; smooth = true, axis = :log)[1][2]
    @test sm[:x] ≈ [3, 7] && sm[:y] ≈ [9, 49]
    for pl in (
            plot([3, 4, 5, 6, 7], [9, 16, 25, 36, 49]; smooth = true, xscale = :log, yscale = :log),
            scatter!(plot([3, 7], [9, 49]; axis = :log), [3, 4, 5, 6, 7], [9, 16, 25, 36, 49]; smooth = true),
        )
        @test pl[1][end][:y] ≈ [9, 49]
    end
    pl = plot([1 1; 2 4; 3 9; 4 16]; layout = 2, xscale = [:identity :log10], yscale = [:identity :log10], smooth = true)
    @test pl[1][2][:y] ≈ [1, 4] && pl[2][2][:y] ≈ [1, 16]
    @test_throws "2d data only" plot3d(1:5, 1:5, 1:5; smooth = true)
    @test plot([1, 2, 3], [2, 4, 6]; smooth = true)[1][2][:y] ≈ [2, 6]
    # a function as `smooth` fits the curve drawn over the range of the data (#5525)
    seen = []
    square(x, y) = (push!(seen, (x, y)); t -> t^2)
    s = plot([3, 1, NaN, 2, 4, 5], [9, 1, 4, missing, 16, NaN]; smooth = square)[1][2]
    @test only(seen) == ([3.0, 1.0, 4.0], [9.0, 1.0, 16.0])
    @test issorted(s[:x]) && extrema(s[:x]) == (1, 4) && s[:y] == s[:x] .^ 2
    # it gets the data itself, and on a log axis is sampled evenly along it
    empty!(seen)
    s = plot([3, 30, 300], [1, 2, 3]; smooth = square, xscale = :log10)[1][2]
    @test only(seen)[1] == [3, 30, 300]
    @test extrema(s[:x]) == (3, 300) && all(≈(s[:x][2] / s[:x][1]), s[:x][2:end] ./ s[:x][1:(end - 1)])
    empty!(seen)
    plot([-1, 1, 10], [1, 2, 3]; smooth = square, xscale = :log10)
    @test only(seen) == ([1, 10], [2, 3])
    @test added(plot(y; smooth = [square false])) == [1]
    pl = plot(y; smooth = [true square])
    @test length(pl[1][2][:x]) == 2 && length(pl[1][4][:x]) == 200
    empty!(seen)
    pl = scatter(1:6, 1:6; group = [1, 2, 1, 2, 1, 2], smooth = square)
    scatter!(pl, 7:9, 1:3; smooth = square)
    @test first.(seen) == [[1, 3, 5], [2, 4, 6], [7, 8, 9]]
    dates = Date(2020):Day(1):Date(2020, 1, 5)
    s = plot(dates, 1:5; smooth = (x, y) -> t -> first(y))[1][2]
    @test extrema(s[:x]) == Dates.value.((first(dates), last(dates)))
    e, g = [0.1, 0.2, 0.3, 0.4], [1, 2, 1, 2]
    pl = scatter(1:4, 1:4; group = g, yerror = e, xerror = (e, 2e))
    @test [s[:yerror] for s in pl.series_list if s[:seriestype] ≡ :scatter] == [[0.1, 0.3], [0.2, 0.4]]
    @test scatter(1:4, 1:4; group = g, facet = g, yerror = e)[2][end][:yerror] == [0.2, 0.4]
    @test added(plot(y; yerror = [nothing 0.5])) == [2]
    @test added(plot(y; xerror = [0.5 nothing])) == [1]
    @test added(plot(y; yerror = [0.5 1])) == [1, 2]

    # an error bar takes the values of its data point (#5097)
    eb = plot(1:3; yerror = 1, linecolor = [:red, :green, :blue], seriesalpha = [0.2, 0.6, 1])[1][2]
    idx = [s.attr_index for s in PlotsBase.DataSeries.series_segments(eb)]
    @test PlotsBase._cycle.(Ref(eb[:linecolor]), idx) == PlotsBase.plot_color.([:red, :green, :blue])
    @test PlotsBase._cycle.(Ref(eb[:linealpha]), idx) == [0.2, 0.6, 1]

    # markerstrokecolor colors the bar and caps over linecolor, which it takes when not set
    eb = plot(1:3; yerror = 1, linecolor = :red, markerstrokecolor = :blue)[1][2]
    @test eb[:linecolor] == eb[:markercolor] == PlotsBase.plot_color(:blue)
    eb = plot(1:3; yerror = 1, linecolor = :red)[1][2]
    @test eb[:linecolor] == eb[:markercolor] == PlotsBase.plot_color(:red)
    # the caps take the color of the bars, and `errorbar_capsize` for their size (#2156)
    @test plot(1:3; yerror = 1, markerstrokecolor = :red, markercolor = :blue)[1][2][:markercolor] == PlotsBase.plot_color(:red)
    @test plot(1:3; yerror = 1, markersize = 3, errorbar_capsize = 8)[1][2][:markersize] == 8
    @test plot(1:3; yerror = 1, markersize = 3)[1][2][:markersize] == 3

    # an error bar does not carry the annotations of its data points (#5448)
    pl = plot(1:3; yerror = 1, series_annotations = ["a", "b", "c"])
    @test pl[1][1][:series_annotations] !== nothing
    @test pl[1][2][:series_annotations] === nothing

    # a number in a tuple of error bars or arrows stands for every point
    bars(pl) = filter(!isnan, pl[1][2][:y])
    @test bars(plot(1:3; yerror = (0.1, 0.3))) ≈ [0.9, 1.3, 1.9, 2.3, 2.9, 3.3]
    @test bars(plot(1:3; yerror = ([0.1, 0.2, 0.3], 0.5))) ≈ [0.9, 1.5, 1.8, 2.5, 2.7, 3.5]
    @test isequal(quiver(1:3, 1:3; quiver = (1, 0.5))[1][1][:y], quiver(1:3, 1:3; quiver = (ones(3), fill(0.5, 3)))[1][1][:y])
    # a `missing` error leaves its point without a bar, and a `missing` among strings is a gap, not a category (#1706)
    @test bars(plot(1:3; yerror = [0.1, missing, 0.3])) ≈ [0.9, 1.1, 2.7, 3.3]
    @test bars(plot(1:3; yerror = ([0.1, missing, 0.3], 0.5))) ≈ [0.9, 1.5, 2.7, 3.5]
    pl = scatter(["a", missing, "c"], [1, 2, 3])
    @test pl[1][:xaxis][:discrete_values] == ["a", "c"] && isnan(pl[1][1][:x][2])
end
@testset "a group converts only its own rows" begin
    n = 10^5
    x, y, g = collect(1.0:n), collect(n:-1.0:1), repeat(1:100, n ÷ 100)
    pl = scatter(x, y; group = g)
    @test pl[1][2][:x] == x[2:100:n]
    @test scatter(y; group = g)[1][2][:x] == 2:100:n
    # converting all the rows for every group takes 160 MB
    @test (@allocated scatter(x, y; group = g)) < 60_000_000
    # a group without rows is left empty
    pl = scatter(1:3; group = Dict("a" => [1, 2, 3], "b" => Int[]))
    @test isempty(pl[1][2][:y])
    @test_throws "`group` has more values than `y`, which has 3" scatter(1:3; group = [1, 1, 2, 2])
end

@testset "a series does not update its subplot again" begin
    M = rand(10, 200)
    plot(M)
    # which takes 70 allocations for each series
    @test (@allocations plot(M)) < 28_000
    # but for what it brings, here from a series recipe
    D = PlotsBase.Dates
    pl = sticks(D.Date(2020):D.Day(1):D.Date(2020, 1, 10), rand(10); yscale = :log10)
    @test pl[1][:yaxis][:scale] ≡ :log10
    @test pl[1][:xaxis][:formatter] isa Function
end

@testset "annotations are cheap to process again" begin
    pl = plot(1:10)
    foreach(i -> annotate!(pl, i, 1, "a$i"), 1:200)
    anns = pl[1][:annotations]
    plot!(pl)
    @test pl[1][:annotations] == anns
    # processing them as new ones takes 40 allocations for each
    @test (@allocations plot!(pl)) < 5_000
end

@testset "error bars with a ribbon or fillrange" begin
    # the error bars do not take the ribbon or fill of their data series, #4457
    x = 1:10
    for kw in ((; ribbon = 0.5), (; fillrange = 0)), err in (:xerror, :yerror)
        pl = plot(x, x; kw..., err => 0.1)
        data, bars = pl[1].series_list
        @test data[:fillrange] ≢ nothing
        @test bars[:fillrange] ≡ nothing
        @test bars[:ribbon] ≡ nothing
        @test length(bars[:x]) == 3length(x)
    end
end

@testset "a function of two variables without a grid (#3946)" begin
    f(x, y) = x + 2y
    for (plotf, st) in ((surface, :surface), (contour, :contour), (contourf, :contour), (heatmap, :heatmap), (wireframe, :wireframe))
        s = plotf(f)[1][1]
        @test s[:seriestype] ≡ st
        @test extrema(s[:x]) == extrema(s[:y]) == (-5, 5)
        @test s[:z].surf == [f(x, y) for y in s[:y], x in s[:x]]
        s = plotf(f, 0, 1, 2, 3)[1][1]
        @test extrema(s[:x]) == (0, 1) && extrema(s[:y]) == (2, 3)
    end
    s = heatmap(f; xlims = (0, 1), ylims = (2, 3))[1][1]
    @test extrema(s[:x]) == (0, 1) && extrema(s[:y]) == (2, 3)
    pl = scatter([1, 2], [3, 4])
    contour!(pl, f)
    @test extrema(pl[1][2][:x]) == (1, 2)
    @test extrema(plot(sin)[1][1][:x]) == (-5, 5)
end

@testset "histogram2d normalized along one direction (#1564)" begin
    # no sample has x in the middle bin
    x, y = [0.5, 0.5, 0.5, 2.5], [0.5, 0.5, 1.5, 1.5]
    bins = (0:3, 0:2)
    z(; kw...) = histogram2d(x, y; bins, kw...)[1][1][:z].surf
    @test isequal(z(normalize = :y), [2 / 3 NaN NaN; 1 / 3 NaN 1])
    @test isequal(z(normalize = :x), [1 NaN NaN; 0.5 NaN 0.5])
    @test z(normalize = :y, show_empty_bins = true) ≈ [2 / 3 0 0; 1 / 3 0 1]
    @test isequal(z(normalize = :y, weights = [1, 1, 6, 5]), [0.25 NaN NaN; 0.75 NaN 1])
    pl = histogram2d(x, y; bins, normalize = :y)
    @test PlotsBase.get_clims(pl[1]) == (1 / 3, 1)
    pl = histogram3d(x, y; bins, normalize = :y)
    @test maximum(s -> maximum(s[:z]), pl[1].series_list) == 1
end

@testset "complex numbers" begin
    # each column of a complex matrix is a series in the complex plane, #4989
    pl = plot([[1 + 0.5im, 0.5 + 1im] [2 + 2im, 3 + 3im]])
    @test length(pl[1].series_list) == 2
    @test pl[1][2][:x] == [2, 3] && pl[1][2][:y] == [2, 3]
    @test pl[1][:xaxis][:guide] == "Re(x)"
    # real x and complex y give the real and imaginary parts of y against x in 3d
    pl = plot(1:2, [1 + 2im, 3 + 4im])
    @test pl[1][1][:y] == [1, 3] && pl[1][1][:z] == [2, 4]
    @test pl[1][:zaxis][:guide] == "Im(y)"
    # also when `y` is given as a function, #1517
    t = range(0, 4pi, 50)
    pl = plot(t, s -> exp(im * s))
    @test pl[1][1][:seriestype] ≡ :path3d && pl[1][1][:x] == t
    @test pl[1][1][:y] ≈ cos.(t) && pl[1][1][:z] ≈ sin.(t)
    @test pl[1][:yaxis][:guide] == "Re(y)" && pl[1][:zaxis][:guide] == "Im(y)"
    pl = plot(t, [s -> exp(im * s), s -> 2im * s]; label = ["a" "b"])
    @test [s[:label] for s in pl[1].series_list] == ["a", "b"]
    @test pl[1][2][:y] == zero(t) && pl[1][2][:z] == 2t
    # a real function stays in 2d
    pl = plot(t, sin)
    @test pl[1][1][:seriestype] ≡ :path && pl[1][1][:z] ≡ nothing
end

@testset "lens!" begin
    pl = plot(1:5)
    lens!(pl, [1, 2], [1, 2], inset = (1, bbox(0.0, 0.0, 0.2, 0.2)), colorbar = false)
    @test length(pl.series_list) == 4
    @test pl[2][:colorbar] ≡ :none
end

@testset "lens! on a permuted series" begin
    pl = bar(1:10; permute = (:x, :y))
    lens!(pl, [2, 4], [2, 5]; inset = (1, bbox(0.5, 0.5, 0.4, 0.4)))
    bars = pl[1].series_list[1]
    drawn = pl[2].series_list[1]
    @test isequal(drawn[:x], bars[:x]) && isequal(drawn[:y], bars[:y])

    pl = plot(1:10, (1:10) .^ 2; permute = (:x, :y), ribbon = 8)
    lens!(pl, [20, 50], [2, 5.5]; inset = (1, bbox(0.5, 0.5, 0.4, 0.4)))
    band, line = pl[2].series_list
    @test band[:x] == pl[1].series_list[1][:x] && line[:fillrange] ≡ nothing
end

@testset "lens! on log and flipped axes" begin
    log = (xscale = :log10, yscale = :log10)
    flip = (xflip = true, yflip = true)
    for kw in ((;), log, (xscale = :log10,), (yscale = :log10,), flip, (; log..., flip...))
        pl = plot(1:100, (1:100) .^ 2; kw...)
        limits = [PlotsBase.xlims(pl[1]), PlotsBase.ylims(pl[1])]
        lens!(pl, [5, 20], [25, 400]; inset = (1, bbox(0.1, 0.1, 0.3, 0.3)))
        @test all(PlotsBase.xlims(pl[1]) .≈ limits[1])
        @test all(PlotsBase.ylims(pl[1]) .≈ limits[2])
        leader = pl[1].series_list[2]
        @test length(pl[1].series_list) == 3
        @test all(pl[2][a][:flip] == pl[1][a][:flip] for a in (:xaxis, :yaxis))
        # where a point is in the plot area, from its left and from its top
        function place(v, letter)
            f = PlotsBase.RecipesPipeline.scale_func(pl[1][Symbol(letter, :axis)][:scale])
            lo, hi = f.(limits[letter ≡ :x ? 1 : 2])
            t = (f(v) - lo) / (hi - lo)
            return (letter ≡ :y) ⊻ pl[1][Symbol(letter, :axis)][:flip] ? 1 - t : t
        end
        # it starts on the magnified region and ends on the edge of the inset
        x, y = leader[:x][1], leader[:y][1]
        @test clamp(x, 5, 20) ≈ x && clamp(y, 25, 400) ≈ y
        @test x ≈ 5 || x ≈ 20 || y ≈ 25 || y ≈ 400
        @test max(abs(place(leader[:x][2], :x) - 0.25), abs(place(leader[:y][2], :y) - 0.25)) ≈ 0.15
    end
end

@testset "hline, vline colors" begin
    colors = [:red, :green, :blue, :yellow]
    expected = [RGBA(colorant"red"), RGBA(colorant"green"), RGBA(colorant"blue"), RGBA(colorant"yellow")]
    for f in (hline, vline)
        sr = f([1, 2, 3, 4]; color = colors)[1][1]
        @test sr[:linecolor][1:3:end] == expected
        @test sr[:linecolor][1:3] == fill(expected[1], 3)
    end
end

@testset "line_z follows the points of hline, vline, sticks and steps" begin
    y = [1, 3, 2]
    for (pl, lz) in (
            hline(y; line_z = 1:3) => repeat(1:3, inner = 3),
            vline(y; line_z = 1:3) => repeat(1:3, inner = 3),
            sticks(1:3, y; line_z = 1:3) => repeat(1:3, inner = 3),
            plot(1:3, y; seriestype = :steppre, line_z = 1:3) => [1, 1, 2, 2, 3],
            plot(1:3, y; seriestype = :stepmid, line_z = 1:3) => [1, 1, 2, 2, 3, 3],
        )
        @test pl[1][1][:line_z] == lz
    end
    # the markers keep one value per point
    pl = plot(1:3, y; seriestype = :steppost, line_z = 1:3, marker = :circle, marker_z = 1:3)
    @test pl[1][1][:line_z] == [1, 1, 2, 2, 3]
    @test pl[1][2][:marker_z] == pl[1][2][:line_z] == 1:3
end

@testset "pie and colors of zeros, NaN or missing" begin
    with(:gr) do
        @test all(s -> all(isfinite, s[:x]), pie(["a", "b"], [0, 0])[1].series_list)
    end
    @test PlotsBase.get_colorbar_ticks(heatmap(fill(NaN, 2, 2))[1]) == (Float64[], String[])
    @test isequal(scatter(1:3; marker_z = [1, missing, 3])[1][1][:marker_z], [1.0, NaN, 3.0])
end

@testset "pie leaves out slices without a value" begin
    slices(y) = with(() -> [(s[:x], s[:y]) for s in pie(1:3, y)[1].series_list], :gr)
    for bad in ([1.0, NaN, 3.0], [1.0, missing, 3.0], [1.0, Inf, 3.0])
        @test slices(bad) == slices([1.0, 0.0, 3.0])
    end
    @test length(slices([NaN, NaN, NaN])) == 3
end

@testset "markersize of NaN or missing" begin
    with(:gr) do
        for s in ([4.0, NaN, 8.0], [4.0, missing, 8.0])
            @test isequal(scatter(1:3; markersize = s)[1][1][:markersize], [4.0, NaN, 8.0])
        end
    end
end

@testset "smooth of no finite points" begin
    with(:gr) do
        for smooth in (true, (x, y) -> identity)
            pl = scatter([NaN, NaN], [1, 2]; smooth)
            @test isempty(pl[1][2][:x]) && isempty(pl[1][2][:y])
        end
    end
end

@testset "series annotations of sticks and steps stay at the given points" begin
    with(:gr) do
        x, y, a = 1:3, [2, 3, 1], ["a", "b", "c"]
        for pl in (
                sticks(x, y; series_annotations = a),
                sticks(x, y; series_annotations = a, marker = :circle),
                plot(x, y; seriestype = :stepmid, series_annotations = a),
                plot(x, y; seriestype = :steppre, series_annotations = a, marker = :circle),
            )
            s = only(filter(s -> s[:series_annotations] ≢ nothing, pl[1].series_list))
            @test s[:x] == x && s[:y] == y
        end
    end
end

@testset "3D plot of a function of two variables" begin
    # a function draws as the matrix of its values does, #4628
    x = 0:0.5:1
    f(x, y) = x^2 + y^2
    z = [f(xi, yi) for yi in x, xi in x]
    for pl in (plot3d(x, x, f), plot(x, x, f))
        @test pl[1][1][:seriestype] ≡ :contour
        @test pl[1][1][:z].surf == z
        @test_nowarn png(pl, tempname() * ".png")
    end
    @test surface(x, x, f)[1][1][:seriestype] ≡ :surface
    # so it does at the points of a grid given as matrices
    X, Y = [xi for yi in x, xi in x], [yi for yi in x, xi in x]
    for plt in (surface, contour)
        @test plt(X, Y, f)[1][1][:z].surf == z
    end
end

@testset "contour3d draws its lines at the height of their level" begin
    with(:gr) do
        x = range(-1, 1; length = 20)
        z = [xi^2 + yi^2 for yi in x, xi in x]
        s = contour3d(x, x, z; levels = [0.25, 0.5])[1][1]
        @test s[:seriestype] ≡ :path3d
        @test unique(filter(!isnan, s[:z])) == [0.25, 0.5]
        @test isequal(s[:line_z], s[:z])
        # a number of levels is spread between the finite extrema, leaving a gap at `NaN`
        s = contour3d([1 2 3; 2 3 4; 3 4 NaN]; levels = 1)[1][1]
        @test unique(filter(!isnan, s[:z])) == [2.5]
        @test any(isnan, s[:x])
        # on a grid of matrices `x` and `y` each point of a line has the value of its level
        X = [a + b / 2 for b in 0:2, a in 0:3]
        Y = [b for b in 0:2, a in 0:3]
        s = contour3d(X, Y, X + 10Y; levels = [5])[1][1]
        @test !isempty(s[:x]) && s[:x] + 10s[:y] ≈ s[:z]
    end
end

@testset "vline, vspan" begin
    vl = vline([1], limits_modifiers = :none)
    @test PlotsBase.xlims(vl) == (1, 2)
    @test PlotsBase.ylims(vl) == (1, 2)
    vl = vline([1], xlims = (0, 2), limits_modifiers = :none)
    @test PlotsBase.xlims(vl) == (0, 2)
    vl = vline([1], ylims = (-3, 5), limits_modifiers = :none)
    @test PlotsBase.ylims(vl) == (-3, 5)

    vsp = vspan([1, 3], limits_modifiers = :none)
    @test PlotsBase.xlims(vsp) == (1, 3)
    @test PlotsBase.ylims(vsp) == (0, 1) # TODO: might be problematic on log-scales
    vsp = vspan([1, 3], xlims = (-2, 5), limits_modifiers = :none)
    @test PlotsBase.xlims(vsp) == (-2, 5)
    vsp = vspan([1, 3], ylims = (-2, 5), limits_modifiers = :none)
    @test PlotsBase.ylims(vsp) == (-2, 5)
end

@testset "steps offset" begin
    data = OffsetArray(rand(11), -5:5)
    @test_nowarn plot(data, linetype = :steppre)
    @test_nowarn plot(data, linetype = :stepmid)
    @test_nowarn plot(data, linetype = :steppost)
end

@testset "steps on categories" begin
    @test plot(["a", "b", "c"], [1, 3, 2]; seriestype = :steppre)[1][1][:x] == [0.5, 0.5, 1.5, 1.5, 2.5]
    @test plot([1, 3, 2], ["a", "b", "c"]; seriestype = :steppost)[1][1][:y] == [0.5, 0.5, 1.5, 1.5, 2.5]
end

@testset "sticks of categories" begin
    pl = sticks(["a", "b", "c"], [1, 3, 2])
    @test filter(!isnan, pl[1][1][:x]) == [0.5, 0.5, 1.5, 1.5, 2.5, 2.5]
    @test pl[1][:xaxis][:discrete_values] == ["a", "b", "c"]
end

@testset "series recipes allocate little per point" begin
    x = collect(range(0.0, 1.0, 10_000))
    y = reshape(x, 100, 100)
    shapes = [Shape([0, 1, 1] .+ i, [0, 0, 1]) for i in 1:10_000]
    A = sparse(1:100_000, 1:100_000, rand(100_000))
    for (f, bound) in (
            (() -> sticks(x), 4),
            (() -> quiver(x, x; quiver = (x, x)), 4),
            (() -> plot(y; seriestype = :plots_heatmap), 4),
            (() -> plot(shapes), 30),
            (() -> spy(A), 7),
        )
        f()
        @test (@allocated f()) < bound * 1.0e6
    end
end

@testset "offset axes" begin
    tri = OffsetVector(vcat(1:5, 4:-1:1), 11:19)
    sticks = plot(tri, seriestype = :sticks)
    @test length(sticks) == 1
    # a matrix keeps its indices as x and y
    pl = with(() -> surface(OffsetMatrix(rand(3, 4), 0:2, -1:2)), :gr)
    @test pl[1][1][:x] == -1:2 && pl[1][1][:y] == 0:2
    @test !Base.has_offset_axes(pl[1][1][:z].surf)
    @test sprint(show, MIME("image/png"), pl) isa String
    # values given per point pair with the data in order
    ov = OffsetVector([1.0, 2, 3], -1:1)
    @test first(plot(ov; ribbon = ov)[1][1][:fillrange]) == zeros(3)
end

@testset "offset images" begin
    img = OffsetMatrix(rand(RGB{Colors.N0f8}, 11, 11), -5:5, -5:5)
    plt = plot(img)
    @test length(plt) == 1

    plt = plot(Gray.(img))
    @test length(plt) == 1

    data = OffsetMatrix(rand(11, 11), -5:5, -5:5)
    plt = plot(data)
    @test length(plt.series_list) == 11
    @test plt[1][1][:x] == -5:5
end

@testset "spy of zeros" begin
    pl = spy(zeros(2, 5))
    @test isempty(pl[1][1][:y])
    (xmin, xmax), (ymin, ymax) = xlims(pl), ylims(pl)
    @test xmin ≤ 1 && xmax ≥ 5 && ymin ≤ 1 && 2 ≤ ymax < 5
    with(:gr) do
        @test show(devnull, MIME("image/png"), spy(zeros(2, 5))) ≡ nothing
    end
end

@testset "image axes" begin
    img = rand(RGB, 4, 6)
    # x and y are the pixel centers, as in `plot(img)`
    for m in (img, Gray.(img))
        s = plot(1:6, 1:4, m)[1][1]
        @test extrema(s[:x]) == (0.5, 6.5)
        @test extrema(s[:y]) == (0.5, 4.5)
    end
    @test extrema(plot(0:6, 0:4, img)[1][1][:x]) == (0, 6)
    @test extrema(plot([0, 1], [0, 1], img)[1][1][:x]) == (0, 1)
end

@testset "offset heatmap" begin
    # github.com/JuliaPlots/Plots.jl/issues/4623
    pl = heatmap(OffsetMatrix(rand(11, 11), -5:5, -5:5))
    @test length(pl) == 1
    @test PlotsBase.xlims(pl) == PlotsBase.ylims(pl) == (-5.5, 5.5)

    # offset `x` and `y` vectors, given explicitly
    pl = heatmap(OffsetArray(1:11, -5:5), OffsetArray(1:11, -5:5), rand(11, 11))
    @test length(pl) == 1

    # edges come from the values, so an offset vector matches its 1-based twin
    @test PlotsBase.heatmap_edges(OffsetArray(1:11, -5:5)) ==
        PlotsBase.heatmap_edges(1:11)
    @test PlotsBase.heatmap_edges(OffsetArray([3.0], 7:7)) ==
        PlotsBase.heatmap_edges([3.0])
end

# NOTE: the following test seems to trigger these deprecated warnings:
# WARNING: importing deprecated binding Colors.RGB1 into PlotUtils.
# WARNING: importing deprecated binding Colors.RGB1 into PlotsBase.
@testset "framestyle axes" begin
    pl = plot(-1:1, -1:1, -1:1)
    sp = pl.subplots[1]
    defaultret = PlotsBase.axis_drawing_info_3d(sp, :x)
    for letter in (:x, :y, :z)
        for framestyle in [:box :semi :origin :zerolines :grid :none]
            prevha = UInt64(0)
            push!(sp.attr, :framestyle => framestyle)
            ret = PlotsBase.axis_drawing_info_3d(sp, letter)
            ha = hash(string(ret))
            @test ha != prevha
            prevha = ha
        end
    end
end

@testset "coverage" begin
    # TODO: that should cover all seriestypes without the need to have the extension loaded
    # currently uses plotly seriestypes only
    @test :surface in PlotsBase.all_seriestypes()
    unicode_instance = PlotsBase.backend_instance(:unicodeplots)
    @test PlotsBase.seriestype_supported(unicode_instance, :surface) ≡ :native
    @test PlotsBase.seriestype_supported(unicode_instance, :hspan) ≡ :recipe
    @test PlotsBase.seriestype_supported(PlotsBase.NoneBackend(), :line) ≡ :native
end

with(:gr) do
    @testset "error bars" begin
        x = y = 1:10
        yerror = fill(1, length(y))
        xerror = fill(0.2, length(x))
        p = PlotsBase.xerror(x, y; xerror, linestyle = :solid)
        plot!(p, x, y; linestyle = :dash)
        yerror!(p, x, y; yerror, linestyle = :dot)
        @test length(p.series_list) == 3
        @test p[1][1][:linestyle] ≡ :solid
        @test p[1][2][:linestyle] ≡ :dash
        @test p[1][3][:linestyle] ≡ :dot
    end

    @testset "parametric" begin
        @test plot(sin, sin, cos, 0, 2π) isa PlotsBase.Plot
        @test plot(sin, sin, cos, collect((-2π):(π / 4):(2π))) isa PlotsBase.Plot
    end

    @testset "dict" begin
        @test_nowarn show(devnull, plot(Dict(1 => 2, 3 => -1)))
    end

    @testset "gray image" begin
        @test_nowarn show(devnull, plot(rand(Gray, 2, 2)))
    end

    @testset "plots_heatmap" begin
        @test_nowarn show(devnull, plots_heatmap(rand(RGBA, 2, 2)))
    end

    @testset "scatter3d" begin
        @test_nowarn show(devnull, scatter3d(1:2, 1:2, 1:2))
    end

    @testset "sticks" begin
        @test_nowarn show(devnull, sticks(1:2, marker = :circle))
    end

    @testset "stephist" begin
        @test_nowarn show(devnull, stephist([1, 2], marker = :circle))
    end

    @testset "bar with logscales" begin
        @test_nowarn show(devnull, bar([1 2 3], [0.02 125 10_000]; yscale = :log10))
        @test_nowarn histogram(randn(100), yscale = :log10)
    end

    @testset "histogram range" begin
        @test histogram(1:10) isa Plot
    end

    @testset "StatsBase histograms" begin
        SB = PlotsBase.StatsBase
        h = SB.fit(SB.Histogram, [1, 2, 2, 3, 3, 3], 0.5:1:3.5)
        @test plot(h)[1][1][:seriestype] ≡ :shape
        bars, points = plot(h; seriestype = :scatter)[1].series_list  # an x error bar across each bin
        @test (points[:x], points[:y]) == ([1, 2, 3], [1, 2, 3])
        @test isequal(bars[:x], [NaN, 0.5, 1.5, NaN, 1.5, 2.5, NaN, 2.5, 3.5])
        @test plot(h; seriestype = :step)[1][1][:y] == [0, 1, 1, 2, 2, 3, 3, 0]
        @test length(plot([h, h])[1].series_list) == 2length(plot(h)[1].series_list)
    end

    @testset "`line_z` of curves" begin
        x, y = [1, 2, 3, NaN, 4, 6], [1, 3, 1, NaN, 2, 4]
        s = plot(x, y; seriestype = :curves, line_z = [0, 4, 2, NaN, 6, 8])[1][1]
        # interpolated along each curve, as its points are
        @test length(s[:line_z]) == length(s[:x])
        @test s[:line_z][[2, 31, 33, 62]] == [0, 2, 6, 8]
        @test all(0 .< s[:line_z][3:30] .< 4)
        s = plot(x, y; seriestype = :curves, line_z = (x, y) -> y)[1][1]
        @test s[:line_z][[2, 31, 33, 62]] == [1, 1, 2, 4]
        @test plot(x, y; seriestype = :curves, line_z = 2)[1][1][:line_z] == 2
    end

    @testset "curves through constant or many points" begin
        pl = plot(1:8, fill(4.5, 8); seriestype = :curves)
        @test all(==(4.5), filter(!isnan, pl[1][1][:y]))
        @test ylims(pl) == ylims(plot(1:8, fill(4.5, 8)))
        y = filter(!isnan, plot(1:70, sin.(1:70); seriestype = :curves)[1][1][:y])
        @test y[1] == sin(1) && y[end] ≈ sin(70) && all(abs.(y) .≤ 1)
    end

    @testset "sticks and curves in 3d" begin
        s = plot(1:2, 1:2, [3, 4]; seriestype = :sticks)[1][1]
        @test s[:seriestype] ≡ :path3d && isequal(s[:z], [0, 3, NaN, 0, 4, NaN])
        @test plot([1, -2]; seriestype = :sticks, markershape = :arrow)[1][1][:markershape] == [:uparrow, :downarrow]
        s = plot([1, 2, 3], [1, 3, 1], [0, 1, 2]; seriestype = :curves)[1][1]
        @test s[:seriestype] ≡ :path3d && filter(!isnan, s[:z])[[1, end]] == [0, 2]
        s = plot([1, 2, 3], [1, 3, 1]; seriestype = :curves, fillrange = 0)[1][1]
        @test length(s[:fillrange]) == length(s[:y]) && all(iszero, filter(!isnan, s[:fillrange]))
    end

    @testset "line sorts a tuple fillrange with x" begin
        pl = plot([3, 1, 2], [1, 2, 3]; seriestype = :line, fillrange = ([0, 0, 0], [5, 6, 7]))
        @test pl[1][1][:fillrange] == ([0, 0, 0], [6, 7, 5])
    end
end

@testset "images on a backend without them" begin
    with(:pgfplotsx) do
        for img in (rand(Gray, 2, 2), rand(RGB, 2, 2))
            @test plot(img)[1][1][:seriestype] ≡ :heatmap
            @test plot(1:2, 1:2, img)[1][1][:seriestype] ≡ :heatmap
        end
    end
end

@testset "plots_heatmap of a matrix" begin
    with(:gr) do
        z = [1 2 3; 4 5 6]
        for pl in (plots_heatmap(z), plots_heatmap(1:3, 1:2, z))
            s = pl[1][1]
            @test s[:seriestype] ≡ :shape
            @test sort(s[:fill_z]) == 1:6
        end
        @test length(PlotsBase.plots_heatmap!(plot(1:2), z).series_list) == 2
    end
end

@testset "Heatmaps on a curvilinear grid" begin
    # `x` and `y` as matrices, github.com/JuliaPlots/Plots.jl/pull/4298
    x = [Float64(i) for j in 1:3, i in 1:4]
    y = [j + i / 2 for j in 1:3, i in 1:4]
    z = reshape(1.0:12.0, 3, 4)
    corners = PlotsBase.heatmap_corners
    for pl in (heatmap(x, y, z), heatmap(corners(x), corners(y), z))  # centers, corners
        @test xlims(pl) == (0.5, 4.5) && ylims(pl) == (0.75, 5.75)
        @test show(IOBuffer(), MIME("image/png"), pl) isa Nothing
    end
    @test_throws ArgumentError heatmap(x[:, 1:2], y[:, 1:2], z)
    with(:plotly) do
        @test_throws ArgumentError heatmap(x, y, z)
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        @test show(IOBuffer(), MIME("image/png"), heatmap(x, y, z)) isa Nothing
    end
end

@testset "Heatmap sizes" begin
    # `x` and `y` give the centers of the cells or their edges, github.com/JuliaPlots/Plots.jl/issues/4874
    z = [1 2 3; 4 5 6]
    pl = heatmap(1:3, 1:2, z)
    @test xlims(pl) == (0.5, 3.5) && ylims(pl) == (0.5, 2.5)
    pl = heatmap(0:3, 0:2, z)
    @test xlims(pl) == (0, 3) && ylims(pl) == (0, 2)
    # swapped, they fit neither
    @test_throws ArgumentError heatmap(1:2, 1:3, z)
    with(:plotly) do
        @test_throws ArgumentError heatmap(1:2, 1:3, z)
    end
end

@testset "Heatmap of long data (#5493)" begin
    x, y = ["b", "a", "b", "a", "c"], [2, 1, 1, 2, 1]
    s = heatmap(x, y, 1:5)[1][1]
    @test isequal(s[:z].surf, [3.0 2.0 5.0; 1.0 4.0 NaN])
    @test s[:x] == heatmap(["b", "a", "c"], 1:2, zeros(2, 3))[1][1][:x]
    @test s[:y] == [1, 2]

    # numbers in ascending order, rows without a position are left out
    s = heatmap([3, 1, NaN, 1, 3], [20, 10, 10, 20, 10], 1:5)[1][1]
    @test s[:x] == [1, 3] && s[:y] == [10, 20]
    @test s[:z].surf == [2 5; 4 1]

    D = PlotsBase.Dates
    days = D.Date(2024, 1, 1) .+ D.Day.([1, 0, 1, 0])
    s = heatmap(days, [1, 1, 2, 2], 1:4)[1][1]
    @test s[:x] == D.value.(days[[2, 1]])
    @test s[:z].surf == [2 1; 4 3]

    # a matrix for each group
    pl = heatmap([1, 2, 3, 4], [1, 1, 1, 1], 1:4; group = [1, 1, 2, 2])
    @test [s[:z].surf for s in pl.series_list] == [[1 2], [3 4]]

    @test_throws "more than one value at x = 1.0, y = 2.0" heatmap([1, 1], [2, 2], [3, 4])
    @test_throws "a grid of 4000 × 4000 cells" heatmap(1:4000, 1:4000, 1:4000)
end

@testset "Contours and wireframes of long data (#5493)" begin
    x, y = [2, 1, 3, 1, 3, 2], [1, 2, 1, 1, 2, 2]
    z = 10 .* y .+ x
    for f in (contour, contourf, wireframe)
        s = f(x, y, z)[1][1]
        @test s[:x] == [1, 2, 3] && s[:y] == [1, 2]
        @test s[:z].surf == [11 12 13; 21 22 23]
    end
    lines(args...) = contour3d(args...)[1][1][:z]
    @test isequal(lines(x, y, z), lines(1:3, 1:2, [11 12 13; 21 22 23]))
    # points which fill no grid, or only part of one, are left as they are, as are surfaces
    for (f, i) in ((contour, 1:5), (contour, [1, 1, 2, 3, 4, 5]), (wireframe, 1:5), (surface, 1:6))
        s = f(x[i], y[i], z[i])[1][1]
        @test s[:x] == x[i] && s[:z] == z[i]
    end
end

@testset "fillrange with dates" begin
    D = PlotsBase.Dates
    d, f = D.Date.(2022:2023), [D.Date(2021, 1, 1), D.Date(2022, 1, 1)]
    @test D.value.(f) ⊆ bar(1:2, d; fillrange = f)[1][1][:y]
    @test plot(d, 1:2; fillrange = D.Date(2020, 1, 1))[1][1][:fillrange] == D.value(D.Date(2020, 1, 1))
end

@testset "Histograms on log axes" begin
    # the bins are spaced evenly in the log, github.com/JuliaPlots/Plots.jl/pull/2208
    x = 10 .^ range(0, 3, length = 200)
    evenlog(v) = allequal(round.(diff(log10.(v)), digits = 9))
    @test evenlog(PlotsBase._make_hist((x,), 10; scales = (:log10,)).edges[1])
    pl = histogram(x; xscale = :log10)
    @test all(isfinite, xlims(pl)) && first(xlims(pl)) > 0
    @test evenlog(histogram2d(x, reverse(x); xscale = :log10, yscale = :log10)[1][1][:x])
    h = PlotsBase._make_hist((x,), 10; normed = :pdf, scales = (:log10,))
    @test sum(h.weights .* diff(h.edges[1])) ≈ 1
    # what the axis cannot show is dropped along with its weight, as NaNs are
    weights = [5, 5, 1, 1, 1]
    @test sum(PlotsBase._make_hist(([-1, 0, 1, 10, 100],), 3; weights, scales = (:log10,)).weights) == 3
    @test sum(PlotsBase._make_hist(([1, NaN, 2, 3],), 3; weights = ones(4)).weights) == 3
end

@testset "histogram2d keeps uneven bin edges (#6633)" begin
    xe, ye = [1.0, 1.5, 3.0, 5.0], [1.0, 2.0, 4.5, 6.0]
    sp = histogram2d([1.2, 2, 4], [1.5, 3, 5]; bins = (xe, ye))[1]
    @test sp[1][:x] == xe && sp[1][:y] == ye
    @test PlotsBase.xlims(sp) == (1, 5) && PlotsBase.ylims(sp) == (1, 6)
end

@testset "Bars on log axes" begin
    bottom(pl) = minimum(filter(isfinite, pl[1][1][:y]))
    @test bottom(bar([1.5, 1.51]; yscale = :log10)) == 1
    # down to a lower limit that is given, github.com/JuliaPlots/Plots.jl/issues/2922
    @test bottom(bar([1.5, 1.51]; yscale = :log10, ylims = (1.0e-10, 10))) == 1.0e-10
    @test bottom(bar([1.5, 1.51]; yscale = :log10, ylims = (1.2, 10))) == 1
    @test minimum(filter(isfinite, bar([1.5, 1.51]; yscale = :log10, ylims = (1.0e-3, 10), permute = (:x, :y))[1][1][:x])) == 1.0e-3
    # a negative bar takes no part in the baseline
    @test minimum(filter(>(0), bar([1.5, -2, 15]; yscale = :log10)[1][1][:y])) == 1
end

@testset "histogram3d" begin
    # a box for each bin that is not empty, github.com/JuliaPlots/Plots.jl/pull/3507
    x, y = [1, 1, 1, 2], [1, 1, 2, 2]
    pl = histogram3d(x, y; bins = 2)
    boxes = pl[1].series_list
    @test length(boxes) == 3 && all(s -> s[:seriestype] ≡ :mesh3d, boxes)
    @test all(s -> length(s[:connections]) == 5, boxes)  # a top and four sides
    @test count(s -> s[:primary], boxes) == 1
    # drawn from the back, which is large y for the default camera
    @test [maximum(s[:z]) for s in boxes] == [1, 1, 2]
    @test show(IOBuffer(), MIME("image/png"), pl) isa Nothing
    @test minimum(s -> minimum(s[:z]), histogram3d(x, y; bins = 2, zscale = :log10)[1].series_list) > 0
    # a gradient colors the boxes by their height
    @test all(s -> s[:fill_z] ≡ nothing, boxes)
    zpl = histogram3d(x, y; bins = 2, color = :viridis)
    @test [s[:fill_z] for s in zpl[1].series_list] == [fill(1, 5), fill(1, 5), fill(2, 5)]
    @test show(IOBuffer(), MIME("image/png"), zpl) isa Nothing
    # a vector gives each bin a color of its own, running along x first
    cpl = histogram3d(x, y; bins = ([1, 1.5, 2.5], [1, 1.5, 2.5]), fillcolor = [:red, :green, :blue, :black])
    @test [s[:fillcolor] for s in cpl[1].series_list] == PlotsBase.plot_color.([:blue, :black, :red])
    with(:plotly) do
        @test all(s -> length(s[:i]) == 2 * 5, PlotsBase.plotly_series(pl))  # two triangles a face
        @test all(s -> length(s[:intensity]) == 2 * 5, PlotsBase.plotly_series(zpl))
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        @test show(IOBuffer(), MIME("image/png"), histogram3d(x, y; bins = 2, color = :viridis)) isa Nothing
    end
    # backends that draw triangles get two for a quadrilateral
    @test length(first(PlotsBase.mesh3d_triangles(1:4, 1:4, 1:4, [(1, 2, 3, 4)]))) == 2 * 4
    # the connections as a vector of tuples, 1-based
    pl = mesh3d([0, 1, 2, 0], [0, 0, 1, 2], [0, 2, 0, 1]; connections = [(1, 2, 3), (1, 3, 4), (1, 4, 2), (2, 3, 4)])
    @test show(IOBuffer(), MIME("image/png"), pl) isa Nothing
end

@testset "step markers take the color of the path" begin
    for st in (:steppre, :stepmid, :steppost)
        pl = plot(1:3, 1:3; seriestype = st, markershape = :circle, mc = :match, label = "a")
        plot!(pl, 1:3, 3:-1:1; seriestype = st, markershape = :circle, mc = :match, label = "b")
        @test length(pl[1].series_list) == 4
        for (path, marks) in ((pl[1][1], pl[1][2]), (pl[1][3], pl[1][4]))
            @test path[:seriestype] ≡ :path && marks[:seriestype] ≡ :scatter
            @test path[:markershape] ≡ :none
            @test marks[:markercolor] == path[:linecolor] == marks[:seriescolor]
        end
        @test pl[1][1][:linecolor] != pl[1][3][:linecolor]
    end
end

@testset "histogram of no data (#931)" begin
    with(:gr) do
        for pl in (histogram(Float64[]), histogram([NaN]), stephist(Float64[]), histogram(2))
            @test all(iszero, filter(isfinite, pl[1][1][:y]))
        end
        @test length(histogram2d(Float64[], Float64[])[1].series_list) == 1
        # one point, or a constant variable, has no correlation to bin by
        @test length(histogram2d([1.0], [2.0])[1].series_list) == 1
        @test length(histogram2d(1:10, fill(2.0, 10))[1].series_list) == 1
    end
end

@testset "hexbin (#3031)" begin
    with(:gr) do
        x, y = [0.0, 0.1, 1.0, 2.0], [0.0, 0.1, 1.0, 1.0]
        s = hexbin(x, y; bins = 2)[1][1]
        @test s[:seriestype] ≡ :shape
        @test sort(s[:fill_z]) == [1, 1, 2]
        @test count(isnan, s[:x]) == 3
        @test sort(hexbin(x, y; bins = 2, weights = [1, 2, 3, 4])[1][1][:fill_z]) == [3, 3, 4]
        @test length(hexbin(x, y; bins = 2, show_empty_bins = true)[1][1][:fill_z]) == 3 * 2 + 2 * 1
        @test length(hexbin(x, y; bins = (2, 3), show_empty_bins = true)[1][1][:fill_z]) == 3 * 4 + 2 * 3
        @test isempty(hexbin(Float64[], Float64[])[1][1][:fill_z])
    end
end

@testset "quiver of a function" begin
    # the longest arrow spans the smallest grid step
    s = quiver(-1:1, 0:2:4, (x, y) -> (x, y))[1][1]
    @test maximum(hypot.(s[:quiver]...)) ≈ 1
    @test s[:quiver][2] ≈ repeat(0:2:4, outer = 3) / hypot(1, 4)
    @test plot(-1:1, 0:2:4, (x, y) -> (x, y); seriestype = :quiver)[1][1][:quiver] == s[:quiver]
    struct Field end
    @recipe function f(::Field)
        seriestype := :quiver
        0:1, 0:1, (x, y) -> (1, 0)
    end
    @test plot(Field())[1][1][:quiver][1] == ones(4)
    # the grid follows the limits
    s = quiver((x, y) -> (1, 0); xlims = (0, 1))[1][1]
    @test s[:quiver][1] ≈ fill(0.1, 11 * 11)
    @test all(iszero, quiver((x, y) -> (0, 0))[1][1][:quiver][1])
    f(x, y) = (-y, x)
    pl = plot(1:2)
    quiver!(pl, f)
    quiver!(pl, 0:1, 0:1, f)
    @test length(pl.series_list) == 3
    quiver!(f)
    quiver!(0:1, 0:1, f)
    @test length(pl.series_list) == 5
    pl = plot(1:2, layout = 2)
    quiver!(pl[2], f)
    @test length(pl[2].series_list) == 1
end

@testset "Symmetric matrix" begin
    # github.com/JuliaPlots/Plots.jl/issues/5177
    using LinearAlgebra
    m = Symmetric([1.0 2 3; 2 4 5; 3 5 6])
    pl = heatmap(m)
    @test pl[1][1][:z].surf == m
    @test eltype(pl[1][1][:z].surf) == Float64
end

@testset "quiver label and line_z (#1589, #2925)" begin
    with(:gr) do
        x, y, u, v = [0, 1, 2], [0, 0, 0], [1, 1, 1], [0, 1, 2]
        @test quiver(x, y; quiver = (u, v))[1][1][:label] == ""
        s = quiver(x, y; quiver = (u, v), label = "field", line_z = [1, 2, 3])[1][1]
        @test s[:label] == "field"
        @test length(s[:line_z]) == length(s[:x])
        @test filter(!isnan, s[:line_z]) == [1, 1, 2, 2, 3, 3]
    end
end

@testset "user recipes for a number, tuples and named tuples" begin
    @test length(plot(3).series_list) == length(plot(3; seriestype = :scatter3d).series_list) == 3
    s = plot((1, 2))[1][1]
    @test (s[:x], s[:y]) == ([1], [2])
    sp = plot([(a = 1, b = 2), (a = 2, b = 3)])[1]
    @test (sp[:xaxis][:guide], sp[:yaxis][:guide], sp[1][:y]) == ("a", "b", [2, 3])
    sp = plot([(a = 1, b = 2, c = 3), (a = 2, b = 3, c = 4)])[1]
    @test (sp[:zaxis][:guide], sp[1][:z]) == ("c", [3, 4])
    @test extrema(plot(sin; xlims = (0, 1))[1][1][:x]) == (0, 1)
    @test size(plot(RecipesPipeline.Formatted(rand(3, 4), string, identity); seriestype = :surface)[1][1][:z]) == (3, 4)
    @test_throws "Couldn't process recipe args" plot(1:3, 1:3, 1:3, 1:3)
end

@testset "recipes for named bars, bin modes, step fills, 2d histograms, lenses and shapes" begin
    with(:gr) do
        pl = bar((A = 5, B = 8))
        PlotsBase.prepare_output(pl)
        @test PlotsBase.get_ticks(pl[1], pl[1][:xaxis]) == ([0.5, 1.5], ["A", "B"])
        y = sin.(1:100)
        @test all(bins -> !isempty(histogram(y; bins)[1][1][:x]), (:sqrt, :sturges, :rice, :scott))
        @test isequal(histogram(y; bins = :wand)[1][1][:x], histogram(y)[1][1][:x])  # needs StatsPlots, falls back to `:auto`
        @test_throws "Unknown auto-binning mode" histogram(y; bins = :nope)
        @test last(plot(1:3, [1, 3, 2]; seriestype = :steppre, fillrange = (0, [1, 1, 1]))[1][1][:fillrange]) == ones(5)
        @test plot(PlotsBase.StatsBase.fit(PlotsBase.StatsBase.Histogram, (rand(10), rand(10))))[1][1][:seriestype] ≡ :heatmap
        pl = plot(1:10)
        lens!(pl, [1, 2], [1, 2]; inset = (1, bbox(0.5, 0.5, 0.3, 0.3)), linestyle = :dash, linewidth = 2)
        @test pl[1][2][:linestyle] ≡ :dash && pl[1][2][:linewidth] == 2
        shapes = [Shape([0, 1, 1], [0, 0, 1]), Shape([2, 3, 3], [0, 0, 1])]
        # one series, each shape taking its value of a row or column (#3384)
        for fc in ([:red, :blue], [:red :blue])
            pl = plot(shapes; fillcolor = fc)
            @test length(pl.series_list) == 1 && pl[1][1][:fillcolor] == [RGBA(1, 0, 0, 1), RGBA(0, 0, 1, 1)]
        end
        @test isequal(plot(shapes)[1][1][:x], [0, 1, 1, NaN, 2, 3, 3])
        @test length(plot(permutedims(shapes)).series_list) == 2
    end
end

@testset "ohlc of tuples, with or without x" begin
    o = [(1, 3, 0, 2), (2, 4, 1, 3)]
    ref = plot([PlotsBase.OHLC(t...) for t in o])[1][1]
    s = plot(o; seriestype = :ohlc)[1][1]
    @test isequal(s[:x], ref[:x]) && isequal(s[:y], ref[:y])
    @test isequal(plot([5, 6], o; seriestype = :ohlc)[1][1][:x], ref[:x] .+ 4)
end

@testset "a series type is not supported when a series type it builds on is not" begin
    PlotsBase.series_recipe_dependencies(:needs_nothing, :no_such_type)
    try
        @test PlotsBase.seriestype_supported(PlotsBase.backend(), :needs_nothing) ≡ :no
        @test PlotsBase.seriestype_supported(PlotsBase.backend(), :histogram) ≡ :recipe
    finally
        delete!(PlotsBase._series_recipe_deps, :needs_nothing)
    end
end

@testset "markers on sticks in 3d take the z values and the color of the points" begin
    points, stick = plot(1:3, 1:3, 1:3; seriestype = :sticks, marker = :circle, marker_z = 1:3).series_list
    @test points[:seriestype] ≡ :scatter3d && points[:z] == 1:3
    @test stick[:line_z] == repeat(1:3, inner = 3)
    @test length(plot(1:3, 1:3, 1:3; seriestype = :sticks, series_annotations = ["a", "b", "c"]).series_list) == 2
end

@testset "step bins path" begin
    path = PlotsBase._stepbins_path
    @test_throws "1 longer" path(0.0:3.0, [1.0, 2.0], 0.0, :identity, :identity)
    x, y = path(0.0:3.0, [1.0, NaN, 2.0], 0.0, :identity, :identity)
    @test isequal(x, [0, 0, 1, 1, NaN, 2, 2, 3, 3]) && isequal(y, [0, 1, 1, 0, NaN, 0, 2, 2, 0])
    x, y = path([0.0, 1.0, 10.0], [1.0, 2.0], 0.0, :log10, :identity)  # a log axis starts at 1e-3 for 0
    @test x == [1.0e-3, 1.0e-3, 1, 1, 10, 10] && y == [0, 1, 1, 2, 2, 0]
end

@testset "bars after a gap keep their colors (#6634)" begin
    y = [3, NaN, 4.5, Inf, 2.5]
    @test bar(1:5, y; fill_z = 1:5)[1][1][:fill_z] == [1, 3, 5]
    colors(c) = bar(1:5, y; fillcolor = c)[1][1][:fillcolor]
    @test colors([:red, :green, :blue, :orange, :black]) == plot_color.([:red, :blue, :black])
    @test colors([:red, :green]) == plot_color.([:red, :red, :red])
    @test bar(1:3; fill_z = 1:3)[1][1][:fill_z] == 1:3
end

@testset "error bars in 3d stay positive on log axes" begin
    pos(s, k) = minimum(filter(!isnan, s[k]))
    @test all(>(0), pos(s, :x) for s in plot(1:3, 1:3, 1:3; xerror = 1:3, xscale = :log10).series_list)
    @test all(>(0), pos(s, :y) for s in plot(1:3, 1:3, 1:3; yerror = 1:3, yscale = :log10).series_list)
    @test all(>(0), pos(s, :z) for s in plot(1:3, 1:3, 1:3; zerror = 1:3, zscale = :log10).series_list)
end

@testset "areaplot with gaps (#6635)" begin
    sp = areaplot(1:3, [2 1.5; NaN 2; 2.5 3])[1]
    @test isequal(sp[1][:y], [2, NaN, 2.5])
    @test sp[2][:y] == [3.5, 2, 5.5] && sp[2][:fillrange] == [2, 0, 2.5]
    @test areaplot(1:2, [1 missing; 1 2])[1][1][:y] == [1, 1]
end

@testset "a fill down to zero on a log axis (#6635)" begin
    lims, sp = (0.5, 9.0), plot(1:3; yscale = :log10)[1]
    @test PlotsBase.fill_edge(sp, :y, lims).([0, -1, -Inf, 2, Inf]) == [0.5, 0.5, 0.5, 2, 9]
    @test PlotsBase.fill_edge(plot(1:3)[1], :y, lims).([0, -Inf, Inf]) == [0, 0.5, 9]
end

@testset "error bars with markerstrokecolor = :auto take the color of the line" begin
    pl = plot(1:3; yerror = 1, markerstrokecolor = :auto, linecolor = :red)
    @test pl.series_list[2][:markerstrokecolor] == RGBA(1, 0, 0, 1)
end

@testset "a pole far beyond `ylims` does not coarsen a function (#4893)" begin
    f(x) = x^-6
    for pl in (plot(f, ylims = (0, 10)), plot([f], -5, 5, ylims = (0, 10)))
        x, y = pl[1][1][:x], pl[1][1][:y]
        @test count(v -> 0 ≤ v ≤ 10, y) > 100
        @test y == f.(x)
    end
    y = plot(sqrt, -1, 1, ylims = (0, 1))[1][1][:y]
    @test any(isnan, y) && all(v -> isnan(v) || v ≥ 0, y)
end

@testset "the pixel series type scatters a dot per point" begin
    series = plot(1:3, 4:6; st = :pixel)[1][1]
    @test series[:seriestype] ≡ :scatter
    @test series[:markershape] ≡ (PlotsBase.is_marker_supported(:pixel) ? :pixel : :circle)
    @test series[:markerstrokewidth] == 0
end

@testset "decimate thins a long line (#1597)" begin
    xy(pl, i = 1) = (pl.series_list[i][:x], pl.series_list[i][:y])
    x = 1:1000
    y = [sinpi(i / 7) * (1 + i / 1000) for i in x]
    y[555] = 100
    y0 = copy(y)

    pl = plot(x, y; decimate = 10)
    xs, ys = xy(pl)
    @test length(ys) ≤ 40
    @test issorted(xs) && ys == y[xs] && y == y0
    for c in 0:9
        chunk = (100c + 1):(100c + 100)
        @test extrema(y[xs[in.(xs, Ref(chunk))]]) == extrema(y[chunk])
    end
    full = plot(x, y)
    @test xlims(pl) == xlims(full) && ylims(pl) == ylims(full)
    @test xy(plot(pl)) == (xs, ys)  # not thinned again

    # gaps inside a chunk, across a chunk border and of whole chunks
    ym = Vector{Union{Missing, Float64}}(y)
    gaps = [30:30, 95:105, 201:400]
    foreach(g -> ym[g] .= missing, gaps)
    xs, ys = xy(plot(ym; decimate = 10))
    @test all(i -> isnan(ys[i]) == any(g -> xs[i] in g, gaps), eachindex(ys))
    for g in gaps
        @test count(in(g), xs) ≥ 1
        @test first(g) - 1 in xs && last(g) + 1 in xs
    end

    # a curve which goes back and forth keeps the limits of both axes
    t = range(0, 20π, 1000)
    pl, full = plot(t .* cos.(t), t .* sin.(t); decimate = 10), plot(t .* cos.(t), t .* sin.(t))
    @test length(xy(pl)[1]) ≤ 60
    @test xlims(pl) == xlims(full) && ylims(pl) == ylims(full)

    # a log axis leaves out values ≤ 0, so the smallest positive one is kept
    z = [0.0; range(1, 100, 999)]
    @test ylims(plot(z; yscale = :log10, decimate = 10)) == ylims(plot(z; yscale = :log10))

    # the chunks of a log axis are equally wide on it
    v = -1:10_000
    w = [sinpi(i / 7) + i / 10_000 for i in v]
    xs, = xy(plot(v, w; xscale = :log10, decimate = 10))
    for c in 1:10
        chunk = filter(i -> 10^(0.4(c - 1)) < v[i] ≤ 10^(0.4c), eachindex(v))
        @test extrema(w[chunk]) == extrema(w[filter(i -> v[i] in xs, chunk)])
    end

    u = reverse(x)
    xs, ys = xy(plot(u, y; st = :line, decimate = 10))
    @test issorted(xs) && ys == y[1001 .- Int.(xs)] && length(ys) ≤ 40

    @test length.(last.(xy.(Ref(plot([y y]; decimate = [10 1000])), 1:2))) == [length(xy(plot(y; decimate = 10))[2]), 1000]
    @test with(() -> length(xy(plot(y))[2]), :gr; decimate = 10) ≤ 40

    grouped = plot(y; group = isodd.(x), label = ["odd"], decimate = 10).series_list
    @test all(s -> length(s[:y]) ≤ 40, grouped)

    # left as they are
    for kw in (
            (; decimate = 200), (; st = :scatter), (; marker = :circle), (; line_z = x), (; ribbon = 1),
            (; fillrange = zero(y)), (; series_annotations = string.(x)), (; yerror = y), (; linewidth = x),
        )
        @test length(plot(x, y; decimate = 10, kw...).series_list[end][:y]) ≥ 1000
    end
    @test length(plot(x, y, y; decimate = 10).series_list[1][:y]) == 1000
    for bad in (true, 0, 2.5)
        @test_throws ArgumentError plot(y; decimate = bad)
    end
end

@testset "decimate reduces a heatmap to at most n cells per side (#702)" begin
    cells(pl) = pl.series_list[1][:z].surf
    z = [sinpi(i / 7) * cospi(j / 11) for i in 1:30, j in 1:1000]
    z[17, 555], z[4, 111] = 100, -100
    z0 = copy(z)

    pl, full = heatmap(z; decimate = 100), heatmap(z)
    @test size(cells(pl)) == (30, 100) && z == z0
    @test 100 in cells(pl) && -100 in cells(pl)
    @test cells(pl)[17, 56] == 100 && cells(pl)[4, 12] == -100
    @test xlims(pl) == xlims(full) && ylims(pl) == ylims(full)
    @test PlotsBase.get_clims(pl[1]) == PlotsBase.get_clims(full[1])
    @test cells(plot(pl)) == cells(pl)  # not reduced again

    # a single peak is kept wherever it is
    for j in 1000:1030
        w = fill(0.1, 3, 5000)
        w[2, j] = 1
        @test maximum(cells(heatmap(w; decimate = 500))) == 1
    end

    # `f` reduces a block, the last of which can be smaller
    for f in (maximum, minimum, PlotsBase.Statistics.mean)
        r = cells(heatmap(z; decimate = (7, f)))
        @test size(r) == (6, 7)
        @test r[1, 1] ≈ f(vec(z[1:5, 1:143]))
        @test r[end, end] ≈ f(vec(z[26:30, 859:1000]))
    end

    # edges, uneven centers and a log axis keep their limits
    for (x, y, kw) in ((0:1000, 0:30, (;)), ((1:1000) .^ 2, 1:30, (;)), (1:1000, 1:30, (; xscale = :log10)))
        a, b = heatmap(x, y, z; decimate = 7, kw...), heatmap(x, y, z; kw...)
        @test all(xlims(a) .≈ xlims(b)) && ylims(a) == ylims(b)
    end
    dates = Date(2000) .+ Day.(0:999)
    @test xlims(heatmap(dates, 1:30, z; decimate = 7)) == xlims(heatmap(dates, 1:30, z))
    pl = heatmap(z; permute = (:x, :y), decimate = 100)
    @test size(cells(pl)) == (100, 30) && ylims(pl) == xlims(full)

    # `NaN` only where a whole block is, and a log colorbar skips what it cannot show
    w = [fill(NaN, 2, 2) [1 NaN; NaN NaN]; -5 0 3 4; 1 2 -1 -2]
    @test isequal(cells(heatmap(w; decimate = (2, maximum))), [NaN 1; 2 4])
    @test isequal(cells(heatmap(w; decimate = 2, colorbar_scale = :log10)), [NaN 1; 1 4])

    pl = heatmap(["a", "b", "c", "d"], 1:2, [1 2 3 4; 5 6 7 8]; decimate = 2)
    @test size(cells(pl)) == (2, 2) && xlims(pl) == (0, 4)

    # left as they are
    @test size(cells(heatmap(z; decimate = 1000))) == (30, 1000)
    @test size(cells(heatmap(z; decimate = 10, fillalpha = fill(0.5, size(z))))) == (30, 1000)
    @test size(cells(surface(z; decimate = 10))) == (30, 1000)
    @test size(cells(heatmap(z; decimate = 10, c = palette(:viridis, 5)))) == (10, 10)
    @test with(() -> size(cells(heatmap(z))), :gr; decimate = 10) == (10, 10)
    for bad in (true, 0, 2.5, (0, maximum))
        @test_throws ArgumentError heatmap(z; decimate = bad)
    end
    @test length(plot(1:1000, z[1, :]; decimate = (10, maximum)).series_list[1][:y]) ≤ 40
end

@testset "lens! on a categorical axis" begin
    cats = ["a", "b", "c", "d", "e"]
    pl = plot(cats, [1, 3, 2, 4, 3])
    lens!(pl, ["b", "d"], [1.5, 3]; inset = (1, bbox(0.5, 0.0, 0.4, 0.4)))
    region = pl[1].series_list[end]
    @test extrema(region[:x]) == (1.5, 3.5)
    @test PlotsBase.xlims(pl[2]) == (1.5, 3.5)
    @test PlotsBase.xticks(pl[2])[2] == ["b", "c", "d"]
    @test pl[1][:xaxis][:discrete_values] == cats
    pl = plot(1:5, cats)
    lens!(pl, [1.5, 3], ["b", "d"]; inset = (1, bbox(0.5, 0.0, 0.4, 0.4)))
    @test PlotsBase.ylims(pl[2]) == (1.5, 3.5)
    @test PlotsBase.yticks(pl[2])[2] == ["b", "c", "d"]
end
