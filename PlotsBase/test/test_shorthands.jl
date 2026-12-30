@testset "Set Lims" begin
    pl = plot(rand(10))

    xlims!((1, 20))
    @test xlims(pl) == (1, 20)
    xlims!(pl, (1, 21))
    @test xlims(pl) == (1, 21)
    ylims!((-1, 1))
    @test ylims(pl) == (-1, 1)
    ylims!(pl, (-2, 2))
    @test ylims(pl) == (-2, 2)
    zlims!((-1, 1))
    @test zlims(pl) == (-1, 1)
    zlims!(pl, (-2, 2))
    @test zlims(pl) == (-2, 2)
    xlims!(-1, 11)
    @test xlims(pl) == (-1, 11)
    xlims!(pl, -2, 12)
    @test xlims(pl) == (-2, 12)
    ylims!((-10, 10))
    @test ylims(pl) == (-10, 10)
    ylims!(pl, (-11, 9))
    @test ylims(pl) == (-11, 9)
    zlims!((-10, 10))
    @test zlims(pl) == (-10, 10)
    zlims!(pl, (-9, 8))
    @test zlims(pl) == (-9, 8)
end

@testset "Set Title / Labels" begin
    pl = plot()
    title!(pl, "Foo")
    sp = pl[1]
    @test sp[:title] == "Foo"
    xlabel!(pl, "xlabel")
    @test PlotsBase.get_guide(sp[:xaxis]) == "xlabel"
    ylabel!(pl, "ylabel")
    @test PlotsBase.get_guide(sp[:yaxis]) == "ylabel"
    zlabel!(pl, "zlabel")
    @test PlotsBase.get_guide(sp[:zaxis]) == "zlabel"
end

@testset "Misc" begin
    pl = plot()
    sp = pl[1]

    xflip!(pl)
    @test sp[:xaxis][:flip]
    xflip!(false)
    @test !sp[:xaxis][:flip]
    yflip!(pl)
    @test sp[:yaxis][:flip]
    yflip!(false)
    @test !sp[:yaxis][:flip]
    xgrid!(pl, true)
    @test sp[:xaxis][:grid]
    xgrid!(pl, false)
    @test !sp[:xaxis][:grid]
    xgrid!(true)
    @test sp[:xaxis][:grid]
    ygrid!(pl, true)
    @test sp[:yaxis][:grid]
    ygrid!(pl, false)
    @test !sp[:yaxis][:grid]
    ygrid!(true)
    @test sp[:yaxis][:grid]

    # multiple annotations
    ann = [(7, 3, "(7,3)"), (3, 7, text("hey", 14, :left, :top, :green))]
    annotate!(pl, ann)
    show(devnull, pl)
    annotate!(pl, ann...)
    show(devnull, pl)
    annotate!(ann...)
    show(devnull, pl)

    # single annotation
    ann = (3, 7, text("hey", 14, :left, :top, :green))
    annotate!(pl, ann)
    show(devnull, pl)
    annotate!(pl, ann...)
    show(devnull, pl)
    annotate!(ann...)

    xaxis!(pl, true)
    @test sp[:xaxis][:showaxis]
    xaxis!(pl, false)
    @test !sp[:xaxis][:showaxis]
    xaxis!(true)
    @test sp[:xaxis][:showaxis]
    yaxis!(pl, true)
    @test sp[:yaxis][:showaxis]
    yaxis!(pl, false)
    @test !sp[:yaxis][:showaxis]
    yaxis!(true)
    @test sp[:yaxis][:showaxis]
    # their keywords set that axis only (#2768)
    xaxis!(pl; formatter = x -> "", tickfontsize = 3, title = "t")
    @test sp[:xaxis][:formatter] isa Function && sp[:yaxis][:formatter] ≡ :auto
    @test sp[:xaxis][:tick_font_size] == 3 && sp[:yaxis][:tick_font_size] ≠ 3
    @test sp[:title] == "t"
    pl2 = plot(plot(1:2), plot(1:2))
    xaxis!(pl2; link = :y)
    @test pl2[:link] ≡ :y
    ygrid!(pl, true; gridlinewidth = 4)
    @test sp[:yaxis][:gridlinewidth] == 4 && sp[:xaxis][:gridlinewidth] ≠ 4

    pl = plot3d([1, 2], [1, 2], [1, 2])
    plot3d!(pl, [3, 4], [3, 4], [3, 4])
    @test PlotsBase.series_list(pl[1])[1][:seriestype] ≡ :path3d
end

@testset "Set Ticks" begin
    pl = plot([0, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    sp = pl[1]

    xticks = 2:6
    xticks!(xticks)
    @test sp.attr[:xaxis][:ticks] == xticks

    xticks = 1:5
    xticks!(pl, xticks)
    @test sp.attr[:xaxis][:ticks] == xticks

    yticks = 0.2:0.1:0.7
    yticks!(yticks)
    @test sp.attr[:yaxis][:ticks] == yticks

    yticks = 0.1:0.5
    yticks!(pl, yticks)
    @test sp.attr[:yaxis][:ticks] == yticks

    xticks = [5, 6, 7.5]
    xlabels = ["a", "b", "c"]
    xticks!(xticks, xlabels)
    @test sp.attr[:xaxis][:ticks] == (xticks, xlabels)

    xticks = [5, 2]
    xlabels = ["b", "a"]
    xticks!(pl, xticks, xlabels)
    @test sp.attr[:xaxis][:ticks] == (xticks, xlabels)

    yticks = [0.5, 0.6, 0.75]
    ylabels = ["z", "y", "x"]
    yticks!(yticks, ylabels)
    @test sp.attr[:yaxis][:ticks] == (yticks, ylabels)

    yticks = [0.5, 0.1]
    ylabels = ["z", "y"]
    yticks!(pl, yticks, ylabels)
    @test sp.attr[:yaxis][:ticks] == (yticks, ylabels)
end

struct ScalarVLine end
@recipe function f(::ScalarVLine)
    seriestype := :vline
    return 0.73
end

struct IntegerVLine end
@recipe function f(::IntegerVLine)
    seriestype := :vline
    return 3
end

@testset "hline / vline with a scalar" begin
    # github.com/JuliaPlots/Plots.jl/issues/2129
    xy(pl, i = 1) = (pl.series_list[i][:x], pl.series_list[i][:y])

    for v in (0.73, 3, -2, 1 // 2, 2.5f0), f in (hline, vline)
        pl = f(v)
        @test length(pl.series_list) == 1
        @test isequal(xy(pl), xy(f([v])))  # `isequal`, the separators are `NaN`
    end

    # an integer used to fall through to "add `n` empty series", so `vline(100)`
    # drew a hundred lines instead of one
    @test length(vline(100).series_list) == 1
    @test all(==(100.0), filter(isfinite, xy(vline(100))[1]))
    @test all(==(3.0), filter(isfinite, xy(hline(3))[2]))

    # `plot(n)` still means `n` empty series
    @test length(plot(3).series_list) == 3

    pl = plot(1:5)
    hline!(pl, 2.5)
    vline!(pl, 3.5)
    @test length(pl.series_list) == 3

    plot(1:5)
    hline!(2.5)
    @test length(PlotsBase.current().series_list) == 2

    # the shorthands are not the only way in: a recipe that sets the seriestype, or a
    # direct `plot(x; seriestype = ...)`, reaches the pipeline without passing through them
    for st in (:hline, :vline, :hspan, :vspan)
        @test RecipesPipeline.takes_positions(st)
    end
    @test !RecipesPipeline.takes_positions(:path)

    for st in (:hline, :vline, :hspan, :vspan), v in (0.73, 3)
        pl = plot(v; seriestype = st)
        @test length(pl.series_list) == 1
        @test isequal(xy(pl), xy(plot([v]; seriestype = st)))
    end

    pl = plot(ScalarVLine())
    @test length(pl.series_list) == 1
    @test all(==(0.73), filter(isfinite, xy(pl)[1]))

    pl = plot(IntegerVLine())
    @test length(pl.series_list) == 1
    @test all(==(3.0), filter(isfinite, xy(pl)[1]))
end

@testset "stem draws sticks (#4754)" begin
    series(pl) = [(s[:seriestype], s[:x], s[:y]) for s in pl.series_list]
    @test isequal(series(stem(1:3; marker = :circle)), series(sticks(1:3; marker = :circle)))
    pl = plot(1:3)
    stem!(pl, 1:3)
    @test isequal(series(pl)[2:end], series(sticks(1:3)))
end

@testset "spans with an infinite bound (#6636)" begin
    spans = ((hspan, :y), (vspan, :x))
    for (f, letter) in spans, v in ([3, Inf], [-Inf, 3], Any[3, Inf], [3 1; Inf 2])
        sp = f(v; xlims = (0, 10), ylims = (0, 10))[1]
        @test sp[1][letter] |> x -> any(isinf, x) && !isnan(x[1])
        x, y = PlotsBase.shape_data(sp[1])
        lo, hi = PlotsBase.ignorenan_extrema(letter ≡ :y ? y : x)
        @test v[1] == -Inf ? lo ≤ 0 && hi == 3 : lo == 3 && hi ≥ 10
    end
    @test isequal(plot([1, Inf, 3])[1][1][:y], [1, NaN, 3])
    @test PlotsBase.ylims(hspan!(plot(1:5), [2, Inf])) == PlotsBase.ylims(plot(1:5))
end
