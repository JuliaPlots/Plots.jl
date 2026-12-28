using MultivariateStats
using Distributions
using Dates
using StableRNGs
using Clustering
using StatsPlots
using StatsBase
using RDatasets
using Interact
using NaNMath
using Plots
using Dates
using Test
import GR

println('='^20 * " StatsPlots " * '='^20)

const PlotsBase = Plots.PlotsBase

const iris = dataset("datasets", "iris")
const singers = dataset("lattice", "singer")

const Widgets = Base.get_extension(StatsPlots, :InteractExt).Widgets
@test Widgets isa Module

@testset "grouped histogram" begin
    gpl = groupedhist(
        rand(StableRNG(1337), 1000),
        yscale = :log10,
        ylims = (1.0e-2, 1.0e4),
        bar_position = :stack,
    )
    @test NaNMath.minimum(gpl[1][1][:y]) ≤ 1.0e-2
    @test NaNMath.minimum(gpl[1][1][:y]) > 0
    gpl = groupedhist(
        rand(StableRNG(1337), 1000),
        yscale = :log10,
        ylims = (1.0e-2, 1.0e4),
        bar_position = :dodge,
    )
    @test NaNMath.minimum(gpl[1][1][:y]) ≤ 1.0e-2
    @test NaNMath.minimum(gpl[1][1][:y]) > 0

    data = [1, 1, 1, 1, 2, 1]
    mask = (collect(1:6) .< 5)
    gpl1 = groupedhist(data[mask], group = mask[mask], color = 1)
    gpl2 = groupedhist(data[.!mask], group = mask[.!mask], color = 2)
    gpl12 = groupedhist(data, group = mask, nbins = 5, bar_position = :stack)
    @test NaNMath.maximum(gpl12[1][end][:y]) == NaNMath.maximum(gpl1[1][1][:y])

    # each group is normalized on its own, as `histogram` does with `group` (#5190)
    data, grp = [1.0, 1.2, 1.7, 2.6, 3.1, 1.1, 2.2], [1, 1, 1, 1, 1, 2, 2]
    for (normalize, binwidth, totals) in ((true, 0.5, [1, 1]), (:pdf, 0.5, [1, 1]), (:probability, 1, [1, 1]), (:density, 0.5, [5, 2]), (:none, 1, [5, 2]))
        gpl = with(() -> groupedhist(data; group = grp, bins = 1:0.5:3.5, normalize), :none)
        @test [binwidth * sum(s[:y]) for s in gpl[1].series_list] ≈ totals
    end
    # a vector is a single group
    with(:gr) do
        for kw in ((;), (; bar_position = :stack), (; yscale = :log10))
            a = groupedbar(["a", "b", "c"], [1, 2, 3]; kw...)[1]
            b = groupedbar(["a", "b", "c"], reshape([1, 2, 3], :, 1); kw...)[1]
            @test length(a.series_list) == length(b.series_list)
            @test isequal(a[1][:x], b[1][:x]) && isequal(a[1][:y], b[1][:y])
        end
        @test isequal(groupedbar([1, 2, 3])[1][1][:y], bar([1, 2, 3])[1][1][:y])
    end

    data = [10 12; 1 1; 0.25 0.25]
    gplr = groupedbar(data)
    @test NaNMath.maximum(gplr[1][1][:y]) == 10
    @test NaNMath.maximum(gplr[1][end][:y]) == 12
    gplr = groupedbar(data, bar_position = :stack)
    @test NaNMath.maximum(gplr[1][1][:y]) == 22
    @test NaNMath.maximum(gplr[1][end][:y]) == 12

    dates = Date(2020):Day(1):Date(2020, 1, 4)
    gpd = groupedbar(dates, rand(4, 2), bar_position = :stack)
    @test gpd[1][:xaxis][:ticks][2] == collect(dates)
    @test gpd[1][:xaxis][:extrema].emax < 5

    gpf = groupedbar(
        repeat(["a", "b"], inner = 2),
        rand(4),
        group = repeat(["x", "y"], 2),
        xformatter = s -> "<$s>",
    )
    @test gpf[1][:xaxis][:ticks][2] == ["<a>", "<b>"]

    for perm in ((:y, :x), (:x, :y))
        gpp = groupedbar(rand(3, 2), permute = perm, ylims = (0, 5))
        @test gpp[1][:xaxis][:lims] == (0, 5)
        @test gpp[1][:yaxis][:lims] ≡ :auto
        gph = groupedhist(randn(100), group = rand(1:2, 100), permute = perm, ylims = (0, 5))
        @test gph[1][:xaxis][:lims] == (0, 5)
    end

    # matrix errors follow their bars into the sorted groups (#5423)
    y, err = [3 2 1; 3 2 1], [0.3 0.2 0.1; 0.3 0.2 0.1]
    for kw in ((; yerror = err), (; yerr = err), (; yerror = (err, err)))
        pl = groupedbar(repeat(["a", "b"], 3), y; group = repeat(["x", "z", "y"], inner = 2), kw...)
        bars = filter(s -> s[:seriestype] ≡ :shape, pl[1].series_list)
        @test [maximum(filter(isfinite, s[:y])) for s in bars] == [3, 1, 2]
        @test [first(vcat(s[:yerror]...)) for s in bars] == [0.3, 0.1, 0.2]
    end

    # each group gets its own annotations (#5398)
    pl = groupedbar(["A", "A", "B"], [1, 2, 3]; group = ["2020", "2021", "2020"], series_annotations = [1, 2, 3])
    anns = [s[:series_annotations] for s in pl[1].series_list]
    @test [[t.str for t in a.strs] for a in filter(!isnothing, anns)] == [["1", "3"], ["2", ""]]

    # the groups of each subplot are dodged and stacked among themselves (#5429)
    with(:gr) do
        x, grp = repeat(["a", "b"], 4), repeat(["p", "q", "r", "s"], inner = 2)
        ends(letter) = [f(filter(isfinite, s[letter])) for s in pl[2].series_list if s[:seriestype] ≡ :shape for f in (minimum, maximum)]
        pl = groupedbar(x, 1:8; group = grp, layout = (2, 1))
        @test ends(:x) ≈ [0.1, 1.5, 0.5, 1.9]
        pl = groupedbar(x, 1:8; group = grp, layout = (2, 1), bar_position = :stack)
        @test ends(:y) ≈ [7, 12, 0, 8]
    end
end # testset

@testset "dendrogram" begin
    # Example from https://en.wikipedia.org/wiki/Complete-linkage_clustering
    wiki_example = [
        0 17 21 31 23
        17 0 30 34 21
        21 30 0 28 39
        31 34 28 0 43
        23 21 39 43 0
    ]
    clustering = hclust(wiki_example, linkage = :complete)

    xs, ys = StatsPlots.treepositions(clustering, true)

    @test xs == [
        2.0 1.0 4.0 1.75
        2.0 1.0 4.0 1.75
        3.0 2.5 5.0 4.5
        3.0 2.5 5.0 4.5
    ]

    @test ys == [
        0.0 0.0 0.0 23.0
        17.0 23.0 28.0 43.0
        17.0 23.0 28.0 43.0
        0.0 17.0 0.0 28.0
    ]

    D = rand(StableRNG(1337), 10, 10)
    D += D'
    pl = hclust(D, linkage = :single)
    @test show(devnull, pl) isa Nothing

    # branches colored by cluster (#5434), merges being (1, 2), (3, (1, 2)), (4, 5) and the root
    with(:gr) do
        colors(; kw...) = [s[:linecolor] for s in plot(clustering; kw...)[1].series_list]
        c = colors(; linecolor = [1 2 :black :gray])
        first_color, second_color, black, gray = c
        @test colors() == fill(black, 4)
        @test colors(; k = 2) == [first_color, first_color, second_color, black]
        @test colors(; h = 20) == [first_color, black, black, black]
        @test colors(; k = 1) == fill(first_color, 4)
        @test colors(; k = 2, linecolor = :gray) == [first_color, first_color, second_color, gray]
    end
end

@testset "histogram" begin
    data = randn(StableRNG(1337), 1_000)
    @test 0.2 < StatsPlots.wand_bins(data) < 0.4
    # without truncation, points outside the grid count in its end bins
    @test StatsPlots.linbin([-1.0, 0.5, 2.0], range(0, 1, length = 3); t_run = false) == [1, 1, 1]
    @test StatsPlots.linbin([-1.0, 0.5, 2.0], range(0, 1, length = 3)) == [0, 1, 0]
end

@testset "`StatsPlots.Plots` is there for packages" begin
    @test StatsPlots.Plots.mm ≡ PlotsBase.mm && StatsPlots.Plots.Plot ≡ PlotsBase.Plot
end

@testset "distributions" begin
    @testset "univariate" begin
        pbern = plot(Bernoulli(0.25))
        @test pbern[1][1][:x][1:2] == zeros(2)
        @test pbern[1][1][:x][4:5] == ones(2)
        @test pbern[1][1][:y][[1, 4]] == zeros(2)
        @test pbern[1][1][:y][[2, 5]] == [0.75, 0.25]

        # github.com/JuliaPlots/Plots.jl/issues/5404
        x = plot(LogNormal(0, 1.0e-3))[1][1][:x]
        @test 0.98 < first(x) && last(x) < 1.01
        @test StatsPlots.default_range(Beta(2, 5)) == (0, 1)

        pdirac = plot(Dirac(0.25))
        @test pdirac[1][1][:x][1:2] == [0.25, 0.25]
        @test pdirac[1][1][:y][1:2] == [0, 1]

        ppois_unbounded = plot(Poisson(1))
        @test ppois_unbounded[1][1][:x] isa AbstractVector
        @test ppois_unbounded[1][1][:x][1:2] == zeros(2)
        @test ppois_unbounded[1][1][:x][4:5] == ones(2)
        @test ppois_unbounded[1][1][:y][[1, 4]] == zeros(2)
        @test ppois_unbounded[1][1][:y][[2, 5]] ==
            pdf.(Poisson(1), ppois_unbounded[1][1][:x][[1, 4]])

        pnonint = plot(Bernoulli(0.75) - 1 // 2)
        @test pnonint[1][1][:x][1:2] == [-1 // 2, -1 // 2]
        @test pnonint[1][1][:x][4:5] == [1 // 2, 1 // 2]
        @test pnonint[1][1][:y][[1, 4]] == zeros(2)
        @test pnonint[1][1][:y][[2, 5]] == [0.25, 0.75]

        pmix = plot(
            MixtureModel([Bernoulli(0.75), Bernoulli(0.5)], [0.5, 0.5]);
            components = false,
        )
        @test pmix[1][1][:x][1:2] == zeros(2)
        @test pmix[1][1][:x][4:5] == ones(2)
        @test pmix[1][1][:y][[1, 4]] == zeros(2)
        @test pmix[1][1][:y][[2, 5]] == [0.375, 0.625]

        dzip = MixtureModel([Dirac(0), Poisson(1)], [0.1, 0.9])
        pzip = plot(dzip; components = false)
        @test pzip[1][1][:x] isa AbstractVector
        @test pzip[1][1][:y][2:3:end] == pdf.(dzip, Int.(pzip[1][1][:x][1:3:end]))
    end

    dist = Gamma(2)
    scatter(dist, leg = false)
    bar!(dist, func = cdf, alpha = 0.3)
end

@testset "mixtures and vectors of distributions" begin
    with(:gr) do
        m = MixtureModel([Normal(0, 1), Normal(3, 1)])
        @test length(plot(m)[1].series_list) == 2  # one per component
        @test length(plot(m; components = false)[1].series_list) == 1

        # the components are drawn with their weights
        c, w = [Normal(0, 1), Normal(4, 2)], [0.2, 0.8]
        ys(; kw...) = [s[:y] for s in plot(MixtureModel(c, w); kw...)[1].series_list]
        @test maximum.(ys()) ≈ w .* pdf.(c, mean.(c)) rtol = 1.0e-2
        @test last.(ys(func = cdf)) ≈ w rtol = 1.0e-3
        @test last.(ys(func = ccdf)) ≈ [0, 0] atol = 1.0e-3
        @test maximum(only(ys(components = false))) ≈ maximum(x -> pdf(MixtureModel(c, w), x), 0:0.01:4) rtol = 1.0e-2
        @test length(plot([Normal(), Poisson(3)])[1].series_list) == 2
    end
end

@testset "ordinations" begin
    @testset "MDS" begin
        X = randn(StableRNG(1337), 4, 100)
        M = fit(MultivariateStats.MDS, X; maxoutdim = 3, distances = false)
        Y = MultivariateStats.predict(M)'

        mds_plt = plot(M)
        @test mds_plt[1][1][:x] == Y[:, 1]
        @test mds_plt[1][1][:y] == Y[:, 2]
        @test PlotsBase.get_guide(mds_plt[1][:xaxis]) == "MDS1"
        @test PlotsBase.get_guide(mds_plt[1][:yaxis]) == "MDS2"

        mds_plt2 = plot(M; mds_axes = (3, 1, 2))
        @test mds_plt2[1][1][:x] == Y[:, 3]
        @test mds_plt2[1][1][:y] == Y[:, 1]
        @test mds_plt2[1][1][:z] == Y[:, 2]
        @test PlotsBase.get_guide(mds_plt2[1][:xaxis]) == "MDS3"
        @test PlotsBase.get_guide(mds_plt2[1][:yaxis]) == "MDS1"
        @test PlotsBase.get_guide(mds_plt2[1][:zaxis]) == "MDS2"
    end
end

@testset "errorline takes missing as NaN" begin
    nans = reshape(float.(1:12), 4, 3)
    nans[2, 2] = NaN
    miss = replace(nans, NaN => missing)
    x = repeat(1:4, 3)
    ints = replace(nans, NaN => missing)
    ints = map(v -> ismissing(v) ? v : Int(v), ints)
    with(:gr) do
        for (args, nargs) in (
                ((miss,), (nans,)), ((1:4, miss), (1:4, nans)), ((x, vec(miss)), (x, vec(nans))),
                ((ints,), (nans,)), ((x, vec(ints)), (x, vec(nans))),
            )
            a, b = errorline(args...)[1][1], errorline(nargs...)[1][1]
            @test isequal(a[:y], b[:y]) && isequal(a[:ribbon], b[:ribbon])
        end
    end
end

@testset "errorline" begin
    @testset "input types" begin
        x = 1:10
        # test for floats
        y = rand(StableRNG(1337), 10, 100) .* collect(1:2:20)
        @test errorline(x, y)[1][1][:x] == x # x-input
        @test all(
            round.(errorline(x, y)[1][1][:y], digits = 3) .==
                round.(mean(y, dims = 2), digits = 3),
        ) # mean of y
        @test all(
            round.(errorline(x, y)[1][1][:ribbon], digits = 3) .==
                round.(std(y, dims = 2), digits = 3),
        ) # std of y
        # test for ints
        y = reshape(1:100, 10, 10)
        @test all(errorline(x, y)[1][1][:y] .== mean(y, dims = 2))
        @test all(
            round.(errorline(x, y)[1][1][:ribbon], digits = 3) .==
                round.(std(y, dims = 2), digits = 3),
        )
        # test colors
        y = rand(StableRNG(1337), 10, 100, 3) .* collect(1:2:20)
        c = palette(:default)
        e = errorline(x, y)
        @test PlotsBase.Colors.colordiff(c[1], e[1][1][:linecolor]) == 0.0
        @test PlotsBase.Colors.colordiff(c[2], e[1][2][:linecolor]) == 0.0
        @test PlotsBase.Colors.colordiff(c[3], e[1][3][:linecolor]) == 0.0
    end

    @testset "options" begin
        y = reshape(1.0:50, 10, 5)
        with(:gr) do
            s = errorline(1:10, y; centertype = :median, errortype = :percentile, percentiles = [10, 90])[1][1]
            @test s[:y] == vec(median(y; dims = 2))
            @test [s[:fillrange][1][1], s[:fillrange][2][1]] ≈ percentile(y[1, :], [10, 90])
            @test errorline(y)[1][1][:x] == 1:10
            @test errorline(1:5, y)[1][1][:x] == 1:5  # y transposed to match x
            sticks = errorline(1:10, y; errorstyle = :stick, secondarycolor = :red)[1].series_list
            @test length(sticks) == 2 && sticks[1][:linecolor] == plot_color(:red)
            # one series holds all the sticks, apart by NaN, except with dates
            @test count(isnan, sticks[1][:x]) == 10
            dates = Date(2020, 1, 1):Day(1):Date(2020, 4, 10)
            @test length(errorline(dates, rand(101, 3); errorstyle = :stick)[1].series_list) == 102
            @test length(errorline(1:10, y; errorstyle = :plume, numsecondarylines = 2)[1].series_list) == 3
            @test length(errorline(1:10, cat(y, y; dims = 3); groupcolor = :red)[1].series_list) == 2
            @test_throws "2 colors given for a matrix with 3 groups" errorline(1:10, cat(y, y, y; dims = 3); groupcolor = [:red, :blue])
            @test_throws "Invalid error type" errorline(1:10, y; errortype = :foo)
            @test_throws "Invalid error style" errorline(1:10, y; errorstyle = :foo)
            @test_throws "Size of x and y do not match" errorline(1:3, y)
        end
    end

    @testset "example" begin
        rng = StableRNG(1337)
        x = 1:10
        y = fill(NaN, 10, 100, 6)
        for i in axes(y, 3)
            y[:, :, i] =
                collect(1:2:20) .+ 5rand(rng, 10, 100) .* collect(1:2:20) .+ 100rand(rng)
        end

        pl = errorline(x, y[:, :, 1], errorstyle = :ribbon, label = "Ribbon")
        errorline!(
            x,
            y[:, :, 2],
            errorstyle = :stick,
            label = "Stick",
            secondarycolor = :matched,
        )
        errorline!(x, y[:, :, 3], errorstyle = :plume, label = "Plume")
        errorline!(x, y[:, :, 4], errortype = :sem)
        errorline!(x, y[:, :, 5], errortype = :percentile)
        errorline!(x, y[:, :, 6], errortype = :percentile, errorstyle = :stick)
        @test show(devnull, pl) isa Nothing
    end

    # date x values stay dates, github.com/JuliaPlots/Plots.jl/issues/5290
    t = DateTime(2000):Hour(1):DateTime(2000, 1, 2)
    pl = plot(t, randn(StableRNG(1), length(t)))
    errorline!(t[10:20], randn(StableRNG(2), 11, 5))
    @test isempty(pl[1][:xaxis][:discrete_values])
    @test show(devnull, MIME("image/png"), pl) isa Nothing
end

@testset "errorline with long form data and statistics given as functions" begin
    x, y = [3, 1, 2, 3, 1, 2, 3], [10, 2, 4, 14, 4, 6, 18]  # unsorted, two or three values per `x`
    g = ["b", "a", "a", "a", "b", "b", "b"]
    with(:gr) do
        s = errorline(x, y)[1][1]
        @test s[:x] == 1:3 && s[:y] == [3, 5, 14]
        @test s[:ribbon] ≈ [std([2, 4]), std([4, 6]), std([10, 14, 18])]
        s = errorline(Date(2000) .+ Day.(x), y)[1][1]
        @test s[:y] == [3, 5, 14]
        s = errorline(string.(x), y)[1][1]
        @test s[:y] == [3, 5, 14]

        a, b = errorline(x, y; group = g).subplots[1].series_list
        @test a[:x] == 1:3 && a[:y] == [2, 4, 14] && a[:label] == "a"
        @test b[:x] == 1:3 && b[:y] == [4, 6, 14]
        @test isequal(b[:ribbon], [NaN, NaN, std([10, 18])])
        @test a[:linecolor] != b[:linecolor]
        a, b = errorline(x, y; group = g, groupcolor = [:red, :blue])[1].series_list
        @test a[:linecolor] == plot_color(:red) && b[:linecolor] == plot_color(:blue)
        df = DataFrame(; x, y, g)
        @test (@df df errorline(:x, :y; group = :g))[1][2][:y] == [4, 6, 14]

        # one value per `x` in each group is drawn as before
        @test errorline([2, 1, 2, 1], 1:4; group = [1, 1, 2, 2])[1][1][:x] == [2, 1]

        s = errorline(x, y; centertype = maximum, errortype = length)[1][1]
        @test s[:y] == [4, 6, 18] && s[:ribbon] == [2, 2, 3]
        s = errorline([1, 2], [1 2 3; 4 5 NaN]; centertype = median, errortype = length)[1][1]
        @test s[:y] == [2, 4.5] && s[:ribbon] == [3, 2]
    end
end

@testset "qqplot" begin
    rng = StableRNG(1337)
    x = rand(rng, Normal(), 100)
    y = rand(rng, Cauchy(), 100)
    pl = plot(
        qqplot(x, y, qqline = :fit),  # qqplot of two samples, show a fitted regression line
        qqplot(Cauchy, y),            # compare with a Cauchy distribution fitted to y; pass an instance (e.g. Normal(0,1)) to compare with a specific distribution
        qqnorm(x, qqline = :R),        # the :R default line passes through the 1st and 3rd quartiles of the distribution
    )
    @test show(devnull, pl) isa Nothing
end

@testset "qqplot leaves out NaN and missing" begin
    x, y = randn(StableRNG(1), 50), randn(StableRNG(2), 40)
    bad = Union{Missing, Float64}[x; NaN; missing; Inf]
    with(:gr) do
        for (args, kept) in (((bad, y), (x, y)), ((y, bad), (y, x)))
            a, b = qqplot(args...; qqline = :fit), qqplot(kept...; qqline = :fit)
            @test all(i -> a[1][i][:x] == b[1][i][:x] && a[1][i][:y] == b[1][i][:y], 1:2)
        end
        @test qqnorm(bad)[1][2][:y] == qqnorm(x)[1][2][:y]
        @test_throws "at least one finite value" qqnorm([NaN])
        @test_throws "at least one finite value" qqplot(x, Float64[])
    end
end

@testset "marginalhist" begin
    rng = StableRNG(1337)
    pl = marginalhist(rand(rng, 100), rand(rng, 100))
    @test show(devnull, pl) isa Nothing
    @test first(xlims(pl[3])) == 0  # the right histogram lies along y
    for f in (marginalhist, marginalscatter, marginalkde)
        pl = f(randn(rng, 100), randn(rng, 100); aspect_ratio = 1)
        @test [sp[:aspect_ratio] for sp in pl.subplots] == [:auto, 1, :auto]
    end
end

@testset "marginalhist leaves out NaN and missing with their weights" begin
    x, y, w = randn(StableRNG(1), 50), randn(StableRNG(2), 50), rand(StableRNG(3), 50)
    bad = Vector{Union{Missing, Float64}}(x)
    bad[3], bad[7] = NaN, missing
    keep = setdiff(1:50, [3, 7])
    with(:gr) do
        a, b = marginalhist(bad, y; weights = w), marginalhist(x[keep], y[keep]; weights = w[keep])
        @test all(i -> isequal(a[i][1][:y], b[i][1][:y]), 1:3)
        @test marginalhist(fill(NaN, 50), y) isa PlotsBase.Plot
    end
end

@testset "ticks and border color of the user reach every panel" begin
    x, red = randn(StableRNG(1), 100), PlotsBase.plot_color(:red)
    yticks(p) = [sp[:yaxis][:ticks] for sp in p.subplots]
    border(p) = [sp[:yaxis][:foreground_color_border] for sp in p.subplots]
    for f in (marginalhist, marginalscatter, marginalkde)
        @test all(==([0]), yticks(f(x, x; ticks = [0])))
        # the third panel may be permuted, so only the other two are sure to take `yticks`
        @test all(==([0]), yticks(f(x, x; yticks = [0]))[1:2])
        @test nothing in yticks(f(x, x))
    end
    @test all(==(red), border(marginalhist(x, x; foreground_color_border = :red)))
    M = randn(StableRNG(1), 100, 3)
    for f in (cornerplot, corrplot)
        @test all(==([0]), yticks(f(M; ticks = [0])))
        @test all(==(red), border(f(M; foreground_color_border = :red)))
    end
    @test Set(yticks(cornerplot(M))) == Set([nothing, :auto])
end

@testset "given limits are not those of the marginal counts" begin
    x, y = 1:100, 1:100
    with(:gr) do
        for f in (marginalhist, marginalscatter), density in (false, true)
            count_lims(; kw...) = (pl = f(x, y; density, kw...); (ylims(pl[1]), xlims(pl[3])))
            pl = f(x, y; density, xlims = (20, 60), ylims = (30, 70))
            @test (xlims(pl[1]), xlims(pl[2]), ylims(pl[2]), ylims(pl[3])) == ((20, 60), (20, 60), (30, 70), (30, 70))
            top, right = count_lims(; xlims = (20, 60), ylims = (30, 70))
            # a density keeps to the part in view, so its limits can differ from the default ones
            @test density ? max(last(top), last(right)) < 0.1 : (top, right) == count_lims()
        end
    end
end

@testset "`marginalhist` with non-finite values and no colorbar" begin
    rng = StableRNG(1337)
    x, y = randn(rng, 100), randn(rng, 100)
    x[3] = NaN
    with(:gr) do
        @test !PlotsBase.hascolorbar(marginalhist(y, y)[2])
        for x in (x, replace(x, NaN => missing))
            pl = marginalhist(x, y)
            @test show(devnull, MIME("image/png"), pl) isa Nothing
            @test !PlotsBase.hascolorbar(pl[2])
        end
        @test PlotsBase.hascolorbar(marginalhist(x, y; colorbar = true)[2])
    end
end

@testset "`marginalscatter` keeps the points of the right strip inside it" begin
    with(:gr) do
        pl = marginalscatter(1:10, 1:10)
        @test xlims(pl[3]) == ylims(pl[1]) == (0.95, 1.05)
    end
end

@testset "marginalscatter" begin
    rng = StableRNG(1337)
    pl = marginalscatter(rand(rng, 100), rand(rng, 100))
    @test show(devnull, pl) isa Nothing
    # the densities are those of the samples, as in `marginalhist` (#5397)
    pl = marginalscatter(rand(rng, 100), rand(rng, 100); density = true)
    @test !allequal(pl[1][1][:y]) && !allequal(pl[3][1][:x])
end

@testset "marginalkde" begin
    rng = StableRNG(1337)
    x = randn(rng, 1024)
    y = randn(rng, 1024)
    pl = marginalkde(x, x + y)
    @test show(devnull, pl) isa Nothing
    k = StatsPlots.KernelDensity.kde((x, x + y))
    ps = [pdf(k, a, b) for (a, b) in zip(x, x + y)]
    @test pl[2][1][:levels] ≈ quantile(ps, range(0.1, 0.9, length = 9))

    # the right density lies along y, starting at 0
    with(:gr) do
        side = marginalkde(x, x + y)
        @test xlims(side[3])[1] == 0
        @test xlims(side[3])[2] ≈ 1.1 * maximum(StatsPlots.KernelDensity.kde(x + y).density)
        @test ylims(side[3]) == ylims(side[2])
    end

    # the limits of the edge densities follow their `bandwidth` and `kernel`
    with(:gr) do
        g = repeat(["a", "b"], 512)
        for kw in ((bandwidth = 0.05,), (kernel = StatsPlots.Uniform,), (group = g, bandwidth = [0.05 0.5]))
            edges = marginalkde(x, y; kw...)
            for (sp, key) in ((1, :y), (3, :x))
                peak = maximum(maximum(filter(isfinite, s[key])) for s in edges[sp].series_list)
                limit = (key ≡ :y ? ylims : xlims)(edges[sp])[2]
                @test limit ≈ 1.1 * peak rtol = 0.02
            end
        end
    end

    # github.com/JuliaPlots/Plots.jl/issues/5310
    with(:gr) do
        g = repeat(["b", "a"], 512)
        x2 = x .+ 10 .* (g .== "b")
        gpl = marginalkde(x2, y; group = g)
        @test show(devnull, MIME("image/png"), gpl) isa Nothing
        @test length.(getproperty.(gpl.subplots, :series_list)) == [2, 2, 2]
        @test [s[:label] for s in gpl[2].series_list] == ["a", "b"]
        @test all(s -> isempty(s[:label]), [gpl[1].series_list; gpl[3].series_list])
        colors = [s[:linecolor] for s in gpl[2].series_list]
        @test allunique(colors)
        for i in (1, 3)
            @test [s[:linecolor] for s in gpl[i].series_list] == colors
        end
        rows = marginalkde(x2, y; group = g, label = ["A" "B"], linestyle = [:solid :dash])
        @test [s[:label] for s in rows[2].series_list] == ["A", "B"]
        for sp in rows.subplots
            @test [s[:linestyle] for s in sp.series_list] == [:solid, :dash]
        end
        # the axes hold every group
        alone = [marginalkde(x2[g .== l], y[g .== l]) for l in ("a", "b")]
        @test xlims(gpl[2]) == (xlims(alone[1][2])[1], xlims(alone[2][2])[2])
        @test ylims(gpl[2])[1] == minimum(p -> ylims(p[2])[1], alone)
        @test ylims(gpl[2])[2] == maximum(p -> ylims(p[2])[2], alone)
        @test ylims(gpl[1])[2] == maximum(p -> ylims(p[1])[2], alone)
        @test xlims(gpl[3])[2] == maximum(p -> xlims(p[3])[2], alone)
        # groups added later take new colors
        marginalkde!(gpl, x2, y; group = g)
        @test allunique(s[:linecolor] for s in gpl[2].series_list)
        @test [s[:linecolor] for s in gpl[1].series_list] ==
            [s[:linecolor] for s in gpl[2].series_list]
    end
    # pairs with a `NaN` or `missing` are left out, with their weights
    with(:gr) do
        a = Vector{Union{Missing, Float64}}(x)
        b = copy(y)
        a[3], b[7] = missing, NaN
        keep = setdiff(eachindex(x), [3, 7])
        w = rand(StableRNG(6), length(x))
        g = repeat(["a", "b"], 512)
        for (kw, kept) in (((;), (;)), ((; weights = w), (; weights = w[keep])), ((; group = g), (; group = g[keep])))
            p, q = marginalkde(a, b; kw...), marginalkde(x[keep], y[keep]; kept...)
            @test xlims(p[2]) == xlims(q[2]) && ylims(p[2]) == ylims(q[2])
            for i in 1:3, (s, r) in zip(p[i].series_list, q[i].series_list)
                @test s[:x] == r[:x] && s[:y] == r[:y]
            end
        end
    end

    # github.com/JuliaPlots/Plots.jl/issues/5384
    @test_throws "has only 1 subplot" marginalkde!(plot(), x, y)
    @test marginalkde!(pl, x, y) isa PlotsBase.Plot
end

@testset "violin" begin
    y = [i * randn(StableRNG(1337), 100) for i in 1:4]
    violin(y, show_median = true)
    violin(y, quantiles = [0.1, 0.5, 0.9], linecolor = :white, linewidth = 3)
    violin(y, quantiles = 3, show_mean = true)
    # one category for each column, as in the tutorial
    @test show(devnull, violin(["a" "b"], rand(StableRNG(1337), 100, 2))) isa Nothing
end

@testset "violin df" begin
    pl = violin(
        repeat([0.1, 0.2, 0.3], outer = 100),
        randn(StableRNG(1337), 300),
        side = :right,
    )
    @test show(devnull, pl) isa Nothing

    @df singers violin(
        string.(:VoicePart),
        :Height,
        side = :right,
        linewidth = 0,
        label = "Scala",
    )
    @df singers dotplot!(
        string.(:VoicePart),
        :Height,
        side = :right,
        marker = (:black, stroke(0)),
        label = "",
    )
end

@testset "groupedviolin" begin
    df = DataFrame(
        x = repeat(["A", "B"], inner = 10),
        y = (1:20) .+ randn(20),
        g = repeat(["Group 1", "Group 2"], inner = 5, outer = 2),
    )
    @df df groupedviolin(:x, :y; group = :g)
end

@testset "violin with values far apart" begin
    with(:gr) do
        y = randn(StableRNG(1337), 200)
        far = [y; 1000]
        for plotfunc in (violin, density)
            letter = plotfunc ≡ violin ? :y : :x
            pl = plotfunc(far; trim = false)
            vals = filter(isfinite, pl[1][1][letter])
            @test count(v -> -2 < v < 2, vals) > 20
            @test maximum(vals) ≥ 1000
            @test length(vals) < 2000  # the empty stretch is left out
        end
        weighted = violin(far; weights = ones(201))[1][1][:y]
        @test count(v -> -2 < v < 2, weighted) > 20
    end
end

@testset "violin sides and numeric groups" begin
    with(:gr) do
        y = randn(StableRNG(1337), 100)
        for (side, op) in ((:left, ≤), (:right, ≥))
            sp = violin(y; side, show_median = true, quantiles = [0.25, 0.75])[1]
            @test all(s -> all(x -> isnan(x) || op(x, 1), s[:x]), sp.series_list)  # on its side of the center
        end
        sp = groupedviolin(repeat([1, 2], inner = 20), y[1:40]; group = repeat(["g1", "g2"], 20))[1]
        shapes = filter(s -> any(!isnan, s[:x]), sp.series_list)
        @test [collect(extrema(filter(!isnan, s[:x]))) for s in shapes] ≈ [[0.62, 1.98], [1.02, 2.38]]
    end
end

@testset "density" begin
    pl = density(rand(StableRNG(1337), 100_000), label = "density(rand())")
    @test show(devnull, pl) isa Nothing

    # github.com/JuliaPlots/Plots.jl/issues/5509, a distribution is drawn as its pdf
    with(:gr) do
        for d in (Normal(), Poisson(3))
            a, b = density(d)[1][1], plot(d)[1][1]
            @test isequal(a[:x], b[:x]) && isequal(a[:y], b[:y])
        end
    end

    # samples of two variables give the contours of their 2D density (#5501), one variable keeps its 1D density
    with(:gr) do
        a, b = randn(StableRNG(1), 500), randn(StableRNG(2), 500)
        s, k = density(a, b)[1][1], StatsPlots.KernelDensity.kde((a, b))
        @test s[:seriestype] ≡ :contour
        @test s[:x] == k.x && s[:y] == k.y
        @test all(s[:seriestype] ≡ :path for s in density(b; group = repeat(1:2, 250)).series_list)
        @test plot(a, b; seriestype = :density)[1][1][:seriestype] ≡ :path
    end

    # the kernel of the estimate (#5418)
    with(:gr) do
        y = randn(StableRNG(3), 200)
        for kernel in (Uniform, SymTriangularDist)
            @test density(y; kernel)[1][1][:y] ≈ StatsPlots.KernelDensity.kde(y; kernel, npoints = 200).density
        end
        @test violin(y; kernel = Uniform)[1][1][:x] != violin(y)[1][1][:x]
    end

    # `NaN` and `missing` are left out, with their weights
    with(:gr) do
        y, w = randn(StableRNG(4), 50), rand(StableRNG(5), 50)
        bad = Vector{Union{Missing, Float64}}(y)
        bad[3], bad[7] = NaN, missing
        keep = setdiff(1:50, [3, 7])
        for f in (density, cdensity, ea_histogram)
            @test isequal(f(bad)[1][1][:y], f(y[keep])[1][1][:y])
        end
        for f in (density, cdensity)
            @test f(bad; weights = w)[1][1][:y] == f(y[keep]; weights = w[keep])[1][1][:y]
        end
        a, b = density(bad, y; weights = w)[1][1], density(y[keep], y[keep]; weights = w[keep])[1][1]
        @test a[:x] == b[:x] && a[:z].surf == b[:z].surf
        @test isempty(density([NaN, NaN])[1][1][:y])
        @test isempty(cdensity([NaN, NaN])[1][1][:y])
        @test cornerplot([bad y]; seriestype = :density) isa PlotsBase.Plot
        # the points are colored by the correlation of the complete rows
        color(pl) = pl[3][1][:markercolor]
        @test color(corrplot([bad y])) == color(corrplot([y[keep] y[keep]]))
    end

    # the axis of the samples takes the formatter or unit of their type (#5637)
    days = Date(2020) .+ Day.([0, 1, 1, 2, 5])
    for f in (density, cdensity, ecdfplot, ea_histogram)
        sp = f(days)[1]
        @test sp[:xaxis][:formatter] ≢ :auto
        @test sp[:yaxis][:formatter] ≡ :auto
    end
end

@testset "permute" begin
    # on their side with `permute`, as any series, where `orientation` is no attribute
    y = randn(StableRNG(1337), 100)
    D = rand(StableRNG(1337), 10, 10)
    hc = hclust(D + D', linkage = :single)
    for f in (kw -> density(y; kw...), kw -> boxplot(y; kw...), kw -> plot(hc; kw...))
        s, sp = f((;))[1][1], f((; permute = (:x, :y)))[1][1]
        @test isequal(sp[:x], s[:y]) && isequal(sp[:y], s[:x])
    end
    pl = @test_logs (:warn, r"orientation is neither") density(y; orientation = :h)
    @test pl[1][1][:x] == density(y)[1][1][:x]
end

@testset "covellipse" begin
    pl = covellipse([0, 2], [2 1; 1 4]; n_std = 2, showaxes = true, label = "cov1")
    @test show(devnull, pl) isa Nothing

    # an MvNormal in place of μ and Σ (#5392)
    with(:gr) do
        μ, Σ = [0.0, 2.0], [2.0 1.0; 1.0 4.0]
        for (d, C) in ((MvNormal(μ, Σ), Σ), (MvNormal(μ, [2.0 0; 0 4]), [2 0; 0 4]), (MvNormalCanon(μ, inv(Σ)), inv(inv(Σ))))
            m = d isa MvNormalCanon ? mean(d) : μ
            pls = covellipse(d; n_std = 2, showaxes = true), covellipse(m, C; n_std = 2, showaxes = true)
            a, b = (p[1].series_list for p in pls)
            @test all(s[:x] ≈ t[:x] && s[:y] ≈ t[:y] for (s, t) in zip(a, b))
        end
        @test_throws "mean of length 2" covellipse(MvNormal(zeros(3), [2.0 0 0; 0 2 0; 0 0 2]))
    end
end

@testset "ecdf" begin
    pl = plot(StatsBase.ecdf(randn(StableRNG(1337), 100)), label = "Normal")
    ecdfplot!(rand(Cauchy(), 100); label = "Cauchy")
    @test show(devnull, pl) isa Nothing

    # github.com/JuliaPlots/Plots.jl/issues/5292
    with(:gr) do
        pl = ecdfplot(1:100; group = repeat(["A", "B"]; inner = 50))
        @test extrema(pl[1][1][:x]) == (1, 50) && pl[1][1][:y][end] == 1
        @test extrema(pl[1][2][:x]) == (51, 100) && pl[1][2][:y][end] == 1
    end
end

@testset "ecdfplot leaves out NaN and missing" begin
    with(:gr) do
        for bad in ([2.0, NaN, 1.0], [2.0, missing, 1.0])
            a, b = ecdfplot(bad)[1][1], ecdfplot([2.0, 1.0])[1][1]
            @test a[:x] == b[:x] && a[:y] == b[:y]
        end
        for none in (Float64[], [NaN])
            @test isempty(ecdfplot(none)[1][1][:y])
        end
        @test_throws "needs data" ecdfplot(Float64[], Normal())
    end
end

@testset "ecdf against a distribution" begin
    with(:gr) do
        x = rand(StableRNG(1337), 40)
        # band, CDF and ECDF, with one legend entry
        pl = @test_logs ecdfplot(x, Uniform())
        band, ref, data = pl[1].series_list
        @test data[:x] == ecdfplot(x)[1][1][:x] && data[:y] == ecdfplot(x)[1][1][:y]
        @test ref[:y] == clamp.(ref[:x], 0, 1)
        @test band[:y] == quantile.(Binomial.(40, ref[:y]), 0.025) ./ 40
        @test band[:fillrange] == quantile.(Binomial.(40, ref[:y]), 0.975) ./ 40
        @test count(series -> series[:primary], pl[1].series_list) == 1

        # the difference reaches its largest value on both sides of the jumps
        for d in (Uniform(), Normal(), Poisson(3))
            s = d isa Poisson ? rand(StableRNG(1), d, 40) : x
            diff = @test_logs ecdfplot(s, d; difference = true, band = false)
            @test length(diff[1].series_list) == 2
            left(t) = d isa Poisson ? cdf(d, t) - pdf(d, t) : cdf(d, t)
            ks = maximum(max(abs(count(≤(t), s) / 40 - cdf(d, t)), abs(count(<(t), s) / 40 - left(t))) for t in [s; 0:20])
            @test maximum(abs, diff[1][end][:y]) ≈ ks
        end

        # the range follows the data, not the whole support
        d = Binomial(1000, 0.01)
        @test maximum(ecdfplot(rand(StableRNG(1), d, 40), d)[1][1][:x]) < 50

        # a band per group, from its own size
        pl = ecdfplot(x, Uniform(); group = [fill("a", 10); fill("b", 30)], difference = true)
        @test [maximum(pl[1][i][:fillrange]) for i in (1, 4)] ≈
            [maximum(quantile.(Binomial.(n, pl[1][i][:x]), 0.975) ./ n .- pl[1][i][:x]) for (i, n) in ((1, 10), (4, 30))]
        @test ecdfplot(StatsBase.ecdf(x), Uniform())[1][3][:y] == data[:y]

        @test_throws ArgumentError ecdfplot(x; difference = true)
        @test_throws ArgumentError ecdfplot(x, Uniform(); band = 95)
        @test_throws ArgumentError ecdfplot(x, Uniform(); weights = x)
        @test_throws ArgumentError ecdfplot(StatsBase.ecdf(x; weights = x), Uniform())
    end
end

@testset "corrplot / cornerplot point colors" begin
    M = randn(StableRNG(1), 90, 3)
    g = repeat(["a", "b", "c"], 30)
    colors = repeat([:red, :green, :blue], inner = 30)
    rgb = PlotsBase.plot_color.([:red, :green, :blue])
    # the colors of each point cloud, leaving out the markers of the histograms
    clouds(pl) = [
        [s[:markercolor] for s in sp.series_list if s[:seriestype] ≡ :scatter && length(s[:x]) ≥ 30]
            for sp in pl.subplots if any(s -> s[:seriestype] ≡ :scatter && length(s[:x]) ≥ 30, sp.series_list)
    ]
    with(:gr) do
        for f in (corrplot, cornerplot)
            # each group has the same color of the palette in every panel, github.com/JuliaPlots/Plots.jl/issues/5524
            grouped = clouds(f(M; group = g, label = ["x", "y", "z"], color_palette = [:red, :green, :blue]))
            @test !isempty(grouped) && all(==(rgb), grouped)
            @test all(c -> c[1] == PlotsBase.plot_color.(colors), clouds(f(M; markercolor = colors)))
            split = clouds(f(M; group = g, label = ["x", "y", "z"], markercolor = colors))
            @test all(==([PlotsBase.plot_color.(colors[g .== x]) for x in ["a", "b", "c"]]), split)
            # a gradient still colors by correlation, also when it is as short as a list of colors
            for gradient in (:viridis, [:red, :white, :blue])
                plain = clouds(f(M; markercolor = gradient))
                @test allunique(first.(plain[1:2])) || allunique(first.(plain[2:3]))
                bygroup = clouds(f(M; group = g, label = ["x", "y", "z"], markercolor = gradient))
                @test all(c -> allequal(c), bygroup) && first.(bygroup) == first.(plain)
            end
        end
        # the name of a group is not taken for the names of the columns
        guides(pl) = [(sp[:xaxis][:guide], sp[:yaxis][:guide]) for sp in pl.subplots]
        @test guides(corrplot(M; group = g)) == guides(corrplot(M))
        @test guides(cornerplot(M; group = g)) == guides(cornerplot(M))
        for f in (corrplot, cornerplot)
            named = guides(f(M; group = g, label = ["u", "v", "w"]))
            @test named == guides(f(M; label = ["u", "v", "w"])) && any(==("w") ∘ first, named)
        end
        t = (a = M[:, 1], b = M[:, 2], c = M[:, 3], g = g)
        @test guides(@df t corrplot([:a :b :c], group = :g)) == guides(@df t corrplot([:a :b :c]))
        @test guides(@df t cornerplot([:a :b :c], group = :g)) == guides(@df t cornerplot([:a :b :c]))
        # the colors of `group` leave no correlations for a colorbar to show
        @test length(corrplot(M; group = g, colorbar = true).subplots) == 9
        pl = corrplot(M; group = g, colorbar = true, markercolor = :viridis)
        @test length(pl.subplots) == 10 && PlotsBase.Commons.get_clims(pl[10]) == (-1, 1)
    end
end

@testset "`cornerplot` densities take `bandwidth` and `kernel`" begin
    rng = StableRNG(1337)
    m = randn(rng, 100, 2)
    g = repeat(["a", "b"], 50)
    curve(sample; kw...) = (d = first(StatsPlots.violin_coords(sample; trim = true, kw...)); d ./ maximum(d))
    with(:gr) do
        for kw in ((bandwidth = 0.05,), (kernel = StatsPlots.Uniform,))
            @test cornerplot(m; density = true, kw...)[1][1][:y] ≈ curve(m[:, 1]; kw...)
        end
        pl = cornerplot(m; density = true, group = g, bandwidth = [0.05 0.5])
        @test pl[1][2][:y] ≈ curve(m[g .== "b", 1]; bandwidth = 0.5)
        # a tuple is the `bandwidth` of the 2D densities, so the edges keep their own
        pl = cornerplot(m; density = true, seriestype = :density, bandwidth = (0.5, 0.5))
        @test pl[1][1][:y] ≈ curve(m[:, 1])
    end
end

@testset "`bandwidth` and `kernel` of densities are not reported as unused" begin
    m = randn(StableRNG(1337), 100, 2)
    x, y = m[:, 1], m[:, 2]
    function reported(f)
        empty!(StatsPlots.PlotsBase._already_warned)
        logger = Test.TestLogger(respect_maxlog = false)
        Base.CoreLogging.with_logger(f, logger)
        found = (match(r"^Keyword argument (\w+) is neither", l.message) for l in logger.logs)
        return sort!(unique(Symbol(first(k)) for k in found if k ≢ nothing))
    end
    kw = (bandwidth = 0.3, kernel = StatsPlots.Uniform)
    with(:gr) do
        for f in (
                () -> marginalkde(x, y; kw...),
                () -> marginalhist(x, y; density = true, kw...),
                () -> marginalscatter(x, y; density = true, kw...),
                () -> cornerplot(m; density = true, quantiles = true, kw...),
                () -> cornerplot(m; seriestype = (:scatter, :density), bandwidth = (0.3, 0.3), kernel = StatsPlots.Uniform),
                () -> cornerplot(m; diagonal = true, density = true, quantiles = true, kw...),
                () -> cornerplot(m; diagonal = true, upper = :density, bandwidth = (0.3, 0.3), kernel = StatsPlots.Uniform),
            )
            @test isempty(reported(f))
        end
        # where no series makes a density that takes them, they are still reported
        for f in (
                () -> marginalhist(x, y; kw...),
                () -> marginalscatter(x, y; kw...),
                () -> cornerplot(m; kw...),
                () -> cornerplot(m; diagonal = true, kw...),
                () -> cornerplot(m; compact = true, upper = :density, bandwidth = (0.3, 0.3), kernel = StatsPlots.Uniform),
            )
            @test reported(f) == [:bandwidth, :kernel]
        end
        @test reported(() -> cornerplot(m; seriestype = (:scatter, :density), kw...)) == [:bandwidth]
    end
end

@testset "`cornerplot` with `diagonal` and `upper`" begin
    M = randn(StableRNG(1), 200, 3)
    types(sp) = first(sp.series_list)[:seriestype]
    with(:gr) do
        pl = cornerplot(M; diagonal = true, seriestype = :density, upper = :scatter, label = ["a", "b", "c"])
        @test length(pl.subplots) == 9
        @test types.(pl.subplots[[1, 2, 4, 5]]) == [:shape, :scatter, :contour, :shape]
        @test pl[2][1][:x] == M[:, 2] && pl[2][1][:y] == M[:, 1]
        # the histograms keep their own counts, the pairs of a row share the values
        @test ylims(pl[4]) == ylims(pl[6]) != ylims(pl[5])
        @test xlims(pl[2]) == xlims(pl[5]) == xlims(pl[8])
        @test [sp[:xaxis][:guide] for sp in pl.subplots[7:9]] == ["a", "b", "c"]

        pl = cornerplot(M; diagonal = true, compact = true, upper = :histogram2d)
        @test types.(pl.subplots) == [:shape, :scatter, :shape, :scatter, :scatter, :shape]
        @test ylims(pl[4]) == ylims(pl[5]) != ylims(pl[6])

        # the quantile lines keep the axis of the last diagonal panel
        for compact in (false, true)
            pl = cornerplot(M; diagonal = true, compact, quantiles = 3, label = ["a", "b", "c"])
            axis = pl.subplots[end][:xaxis]
            @test axis[:guide] == "c" && axis[:formatter] ≡ :auto
        end

        # `upper` works with the histograms along the edges too
        pl = cornerplot(M[:, 1:2]; upper = :histogram2d)
        @test types(pl[4]) == :heatmap && types(pl[6]) == :scatter
    end
end

@testset "corrplot / cornerplot" begin
    M = randn(StableRNG(1337), 1_000, 4)
    @. M[:, 2] += 0.8sqrt(abs(M[:, 1])) - 0.5M[:, 3] + 5
    @. M[:, 3] -= 0.7M[:, 1]^2 + 2
    pl = corrplot(M; label = ["x$i" for i in 1:4])
    @test show(devnull, pl) isa Nothing
    # the 2d histograms keep their gradient, only the histograms take the foreground color
    @test pl[2][1][:fillcolor] isa PlotsBase.ColorGradient
    @test pl[1][1][:fillcolor] == PlotsBase.plot_color(:black)

    # a vector of columns gives the same plot as the matrix, github.com/JuliaPlots/Plots.jl/issues/5513
    pl = corrplot([M[:, 1], M[:, 2]])
    @test length(pl.subplots) == 4
    @test pl[3][1][:x] == M[:, 1] && pl[3][1][:y] == M[:, 2]
    pl = cornerplot([M[:, 1], M[:, 2]]; label = ["a", "b"])
    scatters = [sp for sp in pl.subplots if sp.series_list[1][:seriestype] ≡ :scatter]
    @test [(sp[:xaxis][:guide], sp[:yaxis][:guide]) for sp in scatters] == [("", "a"), ("", ""), ("a", "b"), ("b", "")]
    @test scatters[2][1][:x] == M[:, 2] && scatters[2][1][:y] == M[:, 1]

    # `colorbar` gives one bar, for the correlations, next to the panels, github.com/JuliaPlots/Plots.jl/issues/5470
    pl = corrplot(M; colorbar = true)
    @test length(pl.subplots) == 17
    @test PlotsBase.Commons.get_clims(pl[17]) == (-1, 1)
    @test pl[17][:colorbar] ≢ :none && all(sp -> sp[:colorbar] ≡ :none, pl.subplots[1:16])
    @test all(sp -> sp[:colorbar] ≡ :none, corrplot(M).subplots)

    pl = cornerplot(M)
    @test show(devnull, pl) isa Nothing
    # the histograms in the right column lie along y, github.com/JuliaPlots/Plots.jl/issues/5007
    right = filter(sp -> any(s -> s[:permute] ≢ :none, sp.series_list), pl.subplots)
    @test length(right) == 4 && all(sp -> first(xlims(sp)) == 0, right)

    with(:gr) do
        margins(pl) = [sp[:margin] for sp in pl.subplots]
        @test all(==(PlotsBase.mm), margins(corrplot(M)))
        @test all(==(5PlotsBase.mm), margins(corrplot(M; margin = 5PlotsBase.mm)))
    end
    # one color for all the points, rather than a gradient, github.com/JuliaPlots/Plots.jl/issues/5442
    with(:gr) do
        for f in (corrplot, cornerplot), color in (:steelblue, "#4682b4", PlotsBase.colorant"steelblue")
            for pl in (f(M; markercolor = color), f(M; markercolor = color, group = rand(StableRNG(1), 1:2, 1_000)))
                colors = [s[:markercolor] for sp in pl.subplots for s in sp.series_list if s[:seriestype] ≡ :scatter && length(s[:x]) > 100]
                @test !isempty(colors) && all(==(PlotsBase.plot_color(:steelblue)), colors)
            end
        end
        @test length(corrplot(M; markercolor = :black, colorbar = true).subplots) == 16
    end

    # `histpct = 0` leaves the histograms out, github.com/JuliaPlots/Plots.jl/issues/5491
    with(:gr) do
        for (compact, n) in ((false, 16), (true, 6))
            pl = cornerplot(M; histpct = 0, compact, label = ["a", "b", "c", "d"])
            @test length(pl.subplots) == n
            @test all(sp -> sp.series_list[1][:seriestype] ≡ :scatter, pl.subplots)
            @test pl[n][:xaxis][:guide] == (compact ? "c" : "d") && pl[n][:yaxis][:guide] == ""
        end
        pl = cornerplot(M[:, 1:2]; histpct = 0, compact = true)
        @test only(pl.subplots).series_list[1][:x] == M[:, 1]
    end

    # densities, quantiles and other panels, github.com/JuliaPlots/Plots.jl/issues/5491 and 5442
    with(:gr) do
        types(sp) = [s[:seriestype] for s in sp.series_list]
        N = M[:, 1:2]  # the panels are: top, top, scatter, scatter, right, scatter, scatter, right
        pairs = [3, 4, 6, 7]
        for (st, drawn) in (
                :density => [:contour], :histogram2d => [:heatmap], :hist2d => [:heatmap],
                (:histogram2d, :density) => [:heatmap, :contour],
                (:scatter, :density) => [:scatter, :path, :contour],
            )
            pl = cornerplot(N; seriestype = st)
            @test length(pl[1].series_list) == length(cornerplot(N)[1].series_list)
            @test all(==(drawn), types.(pl.subplots[pairs]))
            @test all(sp -> sp[:colorbar] ≡ :none, pl.subplots[pairs])
            @test pl[3][:yaxis][:guide] == "x1" && pl[7][:xaxis][:guide] == "x2"
        end
        @test types(cornerplot(N; smooth = false)[3]) == [:scatter]
        @test_throws ArgumentError cornerplot(N; seriestype = [:scatter, :density])

        pl = cornerplot(N; density = true)
        @test all(i -> types(pl[i]) == [:path], (1, 2, 5, 8))
        @test all(i -> maximum(pl[i][1][:y]) == 1, (1, 2))
        @test all(i -> maximum(pl[i][1][:x]) == 1, (5, 8))
        @test all(i -> all((minimum(M[:, i]) .≤ pl[i][1][:x]) .& (pl[i][1][:x] .≤ maximum(M[:, i]))), (1, 2))  # trimmed

        q = quantile(M[:, 2], [0.25, 0.75])
        for density in (false, true)
            pl = cornerplot(N; quantiles = [0.25, 0.75], density)
            @test filter(isfinite, unique(pl[2][end][:x])) ≈ q  # vertical on top
            @test filter(isfinite, unique(pl[8][end][:y])) ≈ q  # and horizontal on the right
            @test collect(ylims(pl[3])) ≈ collect(ylims(pl[5]))  # the right panels keep the rows' limits
        end

        # the rows of each group, in its color
        g = repeat([1, 2], 500)
        pl = cornerplot(N; group = g, quantiles = true, density = true, seriestype = (:scatter, :density))
        @test [first(s[:x]) for s in pl[1].series_list[2:2:end]] ≈ [median(M[g .== i, 1]) for i in 1:2]
        colors = [s[:markercolor] for s in pl[3].series_list if s[:seriestype] ≡ :scatter]
        @test [s[:linecolor] for s in pl[3].series_list if s[:seriestype] ≡ :contour] == colors
        @test [s[:linecolor] for s in pl[1].series_list[1:2:end]] == colors
        @test [s[:linecolor] for s in pl[1].series_list[2:2:end]] == colors
        pl = cornerplot(N; group = g, color = :red, seriestype = (:scatter, :density))
        @test all(s -> s[:markercolor] == PlotsBase.plot_color(:red), filter(s -> s[:seriestype] ≡ :scatter, pl[3].series_list))
    end

    # `@df` names the panels of a vector of columns
    pl = @df (a = M[:, 1], b = M[:, 2]) corrplot([:a, :b])
    @test (pl[1][:yaxis][:guide], pl[4][:xaxis][:guide]) == ("a", "b")
end

@testset "layout order (#2047)" begin
    M = randn(StableRNG(1337), 100, 3)
    # what each cell of the figure shows
    cells(l::PlotsBase.GridLayout) = map(cells, l.grid)
    cells(sp::PlotsBase.Subplot) = [s[:y] for s in sp.series_list]
    cells(l) = nothing
    for f in (
            () -> corrplot(M), () -> corrplot(M; colorbar = true), () -> cornerplot(M),
            () -> cornerplot(M; compact = true), () -> marginalhist(M[:, 1], M[:, 2]),
            () -> marginalscatter(M[:, 1], M[:, 2]), () -> marginalkde(M[:, 1], M[:, 2]),
        )
        column = PlotsBase.with(f, PlotsBase.LAYOUT_ORDER => :column)
        @test isequal(cells(column.layout), cells(f().layout))
    end
end

@testset "boxplot / dotplot / violin" begin
    @df singers violin(string.(:VoicePart), :Height, show_mean = true, show_median = true)
    @df singers boxplot!(string.(:VoicePart), :Height, fillalpha = 0.75, linewidth = 2)
    @df singers dotplot!(string.(:VoicePart), :Height, marker = (:black, stroke(0)))
    @test true

    # github.com/JuliaPlots/Plots.jl/issues/5306
    x = ones(7)
    x[2] -= 1.0e-16
    with(:gr) do
        @test all(==(1), dotplot(x)[1][1][:x])
    end

    # the points of a dotplot are drawn with the markers of a scatter
    with(:gr) do
        for mode in (:density, :uniform, :none)
            s = dotplot(["a", "a", "b"], [1.0, 2.0, 3.0]; mode)[1][1]
            @test s[:seriestype] ≡ :scatter
            @test s[:markershape] ≡ :circle
        end
        @test dotplot(["a"], [1.0, 2.0]; markershape = :none)[1][1][:markershape] ≡ :none
    end

    # a dotplot or boxplot of the same data sits on the violin (#4958)
    with(:gr) do
        y = randn(StableRNG(1337), 30, 3)
        center(s) = sum(extrema(filter(!isnan, s[:x]))) / 2
        for data in (y[:, 1], y), pl in (dotplot!(violin(data), data; mode = :none), boxplot!(violin(data), data))
            n = size(data, 2)
            sl = filter(s -> s[:primary], pl.series_list)
            @test center.(sl[1:n]) ≈ center.(sl[(n + 1):(2n)])
        end
        boxes = filter(s -> s[:seriestype] ≡ :shape, boxplot(y; primary = false).series_list)
        @test center.(boxes) ≈ 1:3
    end

    # dotplot skips NaN and missing values
    with(:gr) do
        for y in ([1.0, 2.0, NaN, 3.0, 2.5], [1.0, 2.0, missing, 3.0, 2.5])
            s = dotplot(["a"], y; mode = :none)[1][1]
            @test sort(s[:y]) == [1.0, 2.0, 2.5, 3.0]
            @test length(s[:x]) == 4
        end
    end

    # the points of the groups are found in one pass, many groups took seconds
    with(:gr) do
        g, y = repeat(1:500, 100), repeat(1.0:100, inner = 500)
        for f in (boxplot, violin, dotplot)
            f(g, y)
            @test (@allocated f(g, y)) < 200_000_000
        end
    end

    # weighted quartiles and median (#5514)
    with(:gr) do
        y, w = 1.0:10, [ones(9); 10]
        ys = filter(isfinite, boxplot(y; weights = w)[1][1][:y])
        @test all(q -> any(≈(q), ys), quantile(y, weights(w), [0.25, 0.5, 0.75]))
        @test !any(q -> any(≈(q), ys), quantile(y, [0.25, 0.75]))
    end

    # whiskers at two quantiles (#5415)
    with(:gr) do
        y = collect(1.0:101)
        box, out = boxplot(y; whisker_range = (0.05, 0.9))[1].series_list
        @test extrema(filter(isfinite, box[:y])) == (6, 91)
        @test out[:y] == [1:5; 92:101]
        sl = boxplot(y; whisker_range = (0.05, 0.9), outliers = false)[1].series_list
        @test !any(s -> s[:seriestype] ≡ :scatter, sl)
        inner = boxplot(y; whisker_range = (0.4, 0.6))[1][1]
        @test extrema(filter(isfinite, inner[:y])) == (26, 76)
        w = [ones(100); 100]
        ws = filter(isfinite, boxplot(y; weights = w, whisker_range = (0.05, 0.9))[1][1][:y])
        @test collect(extrema(ws)) ≈ quantile(y, weights(w), [0.05, 0.9])
        for r in ((5, 95), (0.9, 0.1), (0.1, 0.5, 0.9))
            @test_throws ArgumentError boxplot(y; whisker_range = r)
        end
    end
end

@testset "raincloud" begin
    with(:gr) do
        x, y = repeat(["a", "b"], outer = 20), randn(StableRNG(1337), 40)
        shapes(pl) = filter(s -> s[:seriestype] ≡ :shape && any(isfinite, s[:x]), pl.series_list)
        dots(pl) = filter(s -> s[:seriestype] ≡ :scatter, pl.series_list)
        for (side, sgn) in ((:right, 1), (:left, -1))
            pl = raincloud(x, y; side)
            violins, box = shapes(pl)
            d = only(dots(pl))
            @test length(d[:y]) == 40
            centers = repeat([0.5, 1.5], inner = 20)  # the dots come category by category
            @test all(sgn .* (d[:x] .- centers) .≤ 0) && all(abs.(d[:x] .- centers) .≤ 0.3)
            @test collect(extrema(filter(isfinite, violins[:x]))) ≈ (sgn > 0 ? [0.5, 1.9] : [0.1, 1.5])
            @test collect(extrema(filter(isfinite, box[:x]))) ≈ [0.425, 1.575]
            # one color and one legend entry for the three
            @test count(s -> s[:primary], pl.series_list) == 1
            @test allequal(s[:fillcolor] for s in pl.series_list)

            pl = raincloud(x, y; side, box_bar_width = 0.1, dot_bar_width = 0.2, boxshift = 0.1, dotshift = 0.2)
            moved, box = shapes(pl)
            @test isequal(moved[:x], violins[:x])
            @test collect(extrema(filter(isfinite, box[:x]))) ≈ [0.45, 1.55] .- 0.1sgn
            @test all(0.2 .≤ sgn .* (centers .- only(dots(pl))[:x]) .≤ 0.3)
        end

        # the keywords of one part do not reach the backend with the others
        pl = raincloud(x, y; notch = true, whisker_width = :match, outliers = true, mode = :density, trim = false, show_median = true)
        @test all(s -> isempty(s[:extra_kwargs]), pl.series_list)

        @test raincloud(x, y)[1][1][:linewidth] == 0
        @test raincloud(x, y; show_median = true)[1][1][:linewidth] == 1

        # without `x` each column is a category
        pl = raincloud([y y])
        @test length(dots(pl)) == 2
        for (i, d) in enumerate(dots(pl))
            @test all(i - 0.3 .≤ d[:x] .≤ i) && d[:y] == y
        end

        s, sp = raincloud(x, y; mode = :none)[1], raincloud(x, y; mode = :none, permute = (:x, :y))[1]
        @test all(i -> isequal(sp[i][:x], s[i][:y]) && isequal(sp[i][:y], s[i][:x]), eachindex(s.series_list))

        pl = @df DataFrame(; x, y, g = repeat(["g1", "g2"], inner = 20)) raincloud(:x, :y; group = :g)
        @test [length(d[:y]) for d in dots(pl)] == [20, 20]
        @test unique(s[:label] for s in pl.series_list if !isempty(s[:label])) == ["g1", "g2"]
        @test allunique(d[:markercolor] for d in dots(pl))
        @test allequal(s[:fillcolor] for s in pl.series_list[1:(end ÷ 2)])
    end
end

@testset "groupedboxplot / groupeddotplot" begin
    with(:gr) do
        g = ["g1", "g2", "g1", "g2"]
        s1, s2 = groupeddotplot([1, 1, 2, 2], 1:4; group = g)[1].series_list
        @test all(s1[:x] .< [1, 2]) && all(s2[:x] .> [1, 2])  # each group on its side of the category
        boxes = filter(s -> s[:seriestype] ≡ :shape, groupedboxplot([1, 1, 2, 2], 1:4; group = g)[1].series_list)
        @test [collect(extrema(filter(!isnan, b[:x]))) for b in boxes] ≈ [[0.62, 1.98], [1.02, 2.38]]
        for f in (groupedboxplot, groupeddotplot)
            @test f(["a", "a", "b", "b"], 1:4; group = g)[1][:xaxis][:ticks] == (0.5:1.0:1.5, ["a", "b"])
        end
        @test_logs (:warn, r"notch went outside hinges") boxplot([1, 2, 3, 4]; notch = true)
    end
end

@testset "groupedhist leaves out NaN and missing with their weights" begin
    x, w = randn(StableRNG(1), 50), rand(StableRNG(2), 50)
    # interleaved groups of different sizes
    g = [i % 3 == 0 ? "a" : "b" for i in 1:50]
    nans = copy(x)
    nans[[3, 40]] .= NaN
    function reference(v, l)
        k = (g .== l) .& isfinite.(v)
        return fit(Histogram, v[k], Weights(w[k]), -4:4; closed = :left).weights
    end
    heights(pl) = [s[:y] for s in pl[1].series_list]
    with(:gr) do
        for bad in (x, nans, replace(nans, NaN => missing))
            pl = groupedhist(bad; group = g, weights = w, bins = -4:4)
            shapes = filter(s -> s[:seriestype] ≡ :shape, pl[1].series_list)
            v = coalesce.(bad, NaN)
            for (s, l) in zip(shapes, ("a", "b"))
                @test maximum(filter(!isnan, s[:y])) ≈ maximum(reference(v, l))
            end
            keep = isfinite.(v)
            @test isequal(heights(groupedhist(bad; weights = w)), heights(groupedhist(x[keep]; weights = w[keep])))
        end
    end
end

@testset "groupedbar with missing values" begin
    nans = [1.0 2.0; NaN 3.0; 4.0 5.0]
    miss = replace(nans, NaN => missing)
    with(:gr) do
        a, b = groupedbar(miss; bar_position = :stack), groupedbar(nans; bar_position = :stack)
        @test all(i -> isequal(a[1][i][:y], b[1][i][:y]), eachindex(a[1].series_list))
        for y in (nans, miss)
            pl = groupedbar(y; yscale = :log10)
            shapes = filter(s -> s[:seriestype] ≡ :shape, pl[1].series_list)
            @test all(s -> minimum(filter(isfinite, s[:y])) == 0.01, shapes)
        end
        @test groupedbar(fill(missing, 3, 2); yscale = :log10) isa PlotsBase.Plot
    end
end

@testset "boxplot and dotplot of empty groups and missing labels" begin
    g, y = repeat(["a", "b", "c"], 10), randn(StableRNG(1), 30)
    nob = findall(!=("b"), g)
    empty_b = [gi == "b" ? missing : yi for (gi, yi) in zip(g, y)]
    nolabel = [i == 3 ? missing : gi for (i, gi) in enumerate(g)]
    keep = setdiff(1:30, 3)
    with(:gr) do
        @test sort(dotplot(g, empty_b)[1][1][:y]) == sort(dotplot(g[nob], y[nob])[1][1][:y])
        @test isempty(dotplot(g, fill(NaN, 30))[1][1][:y])
        for f in (boxplot, dotplot)
            @test sort(filter(isfinite, f(nolabel, y)[1][1][:y])) ==
                sort(filter(isfinite, f(g[keep], y[keep])[1][1][:y]))
        end
        nanx = [i == 3 ? NaN : 1.0 + i % 3 for i in 1:30]
        @test length(dotplot(nanx, y)[1][1][:y]) == 29
    end
end

@testset "ea_histogram" begin
    rng = StableRNG(1337)
    a = [randn(rng, 100); randn(rng, 100) .+ 3; randn(rng, 100) ./ 2 .+ 3]
    pl = ea_histogram(a, bins = :scott, fillalpha = 0.4)
    @test show(devnull, pl) isa Nothing
end

@testset "andrewsplot" begin
    @df iris andrewsplot(:Species, cols(1:4), legend = :topleft)
    # rows with a `missing` label make up a group of their own
    pl = with(() -> andrewsplot(["a", missing, "a"], [1 2; 3 4; 5 6]), :gr)
    @test unique(s[:label] for s in pl[1].series_list if s[:label] != "") == ["a", "missing"]
end

@testset "interaction" begin
    with(:gr) do
        dv = dataviewer(iris)
        dv[:x][] = [:SepalLength]
        dv[:plot_type][] = StatsPlots.histogram
        dv[:plot_button][] = 1
        bins = map((3, 80)) do nbins
            dv[:nbins][] = nbins
            sleep(1)  # the slider is throttled
            length(dv.output[].series_list[1][:x])
        end
        @test bins[1] < bins[2]
        dv[:x][] = [:SepalLength, :SepalWidth]
        dv[:plot_type][] = StatsPlots.plot
        dv[:plot_button][] = 2
        @test [s[:label] for s in dv.output[].series_list] == ["SepalLength", "SepalWidth"]
        io = IOBuffer()
        show(io, MIME("image/png"), dv.output[])
        @test position(io) > 0
    end
end

@testset "boxplot" begin
    # credits to stackoverflow.com/a/71467031
    boxed = [
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            3,
            7,
            26,
            80,
            170,
            322,
            486,
            688,
            817,
            888,
            849,
            783,
            732,
            624,
            500,
            349,
            232,
            130,
            49,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            2,
            28,
            83,
            181,
            318,
            491,
            670,
            761,
            849,
            843,
            862,
            799,
            646,
            481,
            361,
            225,
            98,
            50,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            2,
            8,
            28,
            80,
            179,
            322,
            493,
            660,
            753,
            803,
            832,
            823,
            783,
            657,
            541,
            367,
            223,
            121,
            62,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1,
            7,
            23,
            84,
            171,
            312,
            463,
            640,
            778,
            834,
            820,
            763,
            752,
            655,
            518,
            374,
            244,
            133,
            52,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1,
            21,
            70,
            169,
            342,
            527,
            725,
            808,
            861,
            857,
            799,
            688,
            622,
            523,
            369,
            232,
            115,
            41,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            2,
            9,
            28,
            76,
            150,
            301,
            492,
            660,
            760,
            823,
            862,
            790,
            749,
            646,
            525,
            352,
            223,
            116,
            54,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1,
            6,
            21,
            64,
            165,
            290,
            434,
            585,
            771,
            852,
            847,
            785,
            739,
            630,
            535,
            354,
            230,
            114,
            42,
        ],
        [
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1,
            2,
            4,
            19,
            76,
            190,
            337,
            506,
            680,
            775,
            851,
            853,
            816,
            705,
            588,
            496,
            388,
            232,
            127,
            54,
        ],
    ]

    boxes = -0.002:0.0001:0.0012

    xx = repeat(boxes, outer = length(boxed))
    yy = collect(Iterators.flatten(boxed))

    xtick = collect(-0.002:0.0005:0.0012)

    pl = boxplot(xx * 20_000, yy, xticks = (xtick * 20_000, xtick))
    @test show(devnull, pl) isa Nothing
end

@testset "boxplot and violin with missing values" begin
    # github.com/JuliaPlots/Plots.jl/issues/5401
    x, y = repeat(["a", "b"], 5), [1.0, 2.0, 3.0, 4.0, NaN, 5.0, missing, 6.0, 7.0, 8.0]
    with(:gr) do
        @test show(devnull, boxplot(x, y)) isa Nothing
        @test show(devnull, violin(x, y)) isa Nothing
    end
end

@testset "@df expressions" begin
    t = (t0 = 1:3, var"a b" = [1.0, 2, 3], a = [1.0, 2, 3], b = [4.0, 5, 6])
    pl = @df t plot(:t0, Symbol("a b"))
    @test pl[1][1][:y] == t.a
    @test (@df t zip(:a, :b) |> collect .|> sum) == [5.0, 7.0, 9.0]
end

@testset "@df axis labels" begin
    t = (a = [1.0, 2, 3], b = [2.0, 1, 3], c = [3.0, 1, 2], g = ["u", "u", "v"])
    guides(pl, letters = (:x, :y)) = map(l -> pl[1][Symbol(l, :axis)][:guide], letters)
    with(:gr) do
        @test guides(@df t scatter(:a, :b)) == ("a", "b")
        @test guides(@df t violin(:g, :b)) == ("g", "b")
        @test guides(@df t scatter(:a, :b; plot_title = "T")) == ("a", "b")
        @test guides(@df t plot(Symbol("a"), cols(2))) == ("a", "b")
        @test guides((@df t plot(:a, :b, :c)), (:x, :y, :z)) == ("a", "b", "c")
        @test guides(@df t scatter(:a, :b; permute = (:x, :y))) == ("b", "a")

        # labels given win
        @test guides(@df t plot(:a, :b; ylab = "Y")) == ("a", "Y")
        @test guides(@df t plot(:a, :b; xlabel = "")) == ("", "b")
        @test guides(@df t plot(:a, :b; xaxis = ("X", :log10))) == ("X", "b")
        @test guides(@df t plot(:a, :b; guide = "G")) == ("G", "G")

        # nothing to name the axes after
        for pl in (
                (@df t plot(:a)), (@df t histogram(:a)), (@df t plot(sin, :a)), (@df t plot(:a ./ 2, :b)),
                (@df t scatter(:a, [:b :c])), (@df t andrewsplot(:g, cols(1:3))), (@df t pie(:g, :a)),
            )
            @test guides(pl) == ("", "")
        end

        # series types whose axes show something else than the two columns
        for pl in (
                (@df t histogram(:a, :b)), (@df t plot(:a, :b; st = :hist)), (@df t stephist(:a, :b)),
                (@df t plot(:a, :b; seriestype = :density)),
                (@df t plot(:a, :b; seriestype = :vline)), (@df t cdensity(:a, :b)), (@df t ecdfplot(:a, :b)),
                (@df t gantt(:g, :a, :b)),
            )
            @test guides(pl) == ("", "")
        end
        @test guides(@df t plot(:a, :b; seriestype = :scatter)) == ("a", "b")
        @test guides(@df t density(:a, :b)) == ("a", "b")

        # `plot!` leaves the axes as they are, as do calls with several subplots
        @test guides((plot(t.a, t.b); @df t plot!(:a, :c))) == ("", "")
        pl = @df t scatter(:a, :b)
        @df t plot!(pl, :a, :c)
        @test guides(pl) == ("a", "b")
        @test all(sp -> sp[:xaxis][:guide] == "", (@df t marginalhist(:a, :b)).subplots)

        # the axes are named by the time the plot is shown
        shown = []
        display_guides(x, y; kw...) = (pl = plot(x, y; kw...); push!(shown, guides(pl)); pl)
        @df t display_guides(:a, :b)
        @test shown == [("a", "b")]

        # other plots which the function makes are not of these two columns
        composed(x, y) = plot(scatter(x, y), histogram(x))
        @test [sp[:yaxis][:guide] for sp in (@df t composed(:a, :b)).subplots] == ["b", ""]
        @test guides(@df t qqplot(:a, :b)) == ("a", "b")
    end
end

@testset "@df heatmap of long data (#5493)" begin
    t = (x = iris.Species[[51, 1, 51]], y = ["p", "p", "q"], z = [1, 2, 3])
    pl = @df t heatmap(:x, :y, :z)
    @test isequal(pl[1][1][:z].surf, [2.0 1.0; NaN 3.0])
end

@testset "2d density, equal area bins and wand scales" begin
    x, y = sin.(1:50), cos.(1:50)
    with(:gr) do
        pl = plot(1:2)
        density!(pl, x, y)
        @test pl[1][2][:seriestype] ≡ :contour
        density!(x, y)
        @test length(pl.series_list) == 3
        @test length(ea_histogram(x; bins = 5.0)[1][1][:x]) == length(ea_histogram(x; bins = 5)[1][1][:x])
    end
    @test_throws "cannot specify edge locations" ea_histogram(x; bins = [0, 1])
    @test_throws "Only integer or symbol values" ea_histogram(x; bins = 2.5)
    @test all(s -> StatsPlots.wand_bins(x, s) > 0, (:stdev, :iqr))
end

@testset "errorline percentiles with NaN, plumes, sticks and the shape of y" begin
    y = [sin(i + j) for i in 1:10, j in 1:20]
    y[3, 5] = NaN
    with(:gr) do
        @test !any(isnan, errorline(1:10, y; errortype = :percentile)[1][1][:y])
        # an `x` without values has no band, as with `:std`
        lower, upper = errorline(1:2, [1 2 3; NaN NaN NaN]; errortype = :percentile)[1][1][:ribbon]
        @test isequal(vec(lower), [0.5, NaN]) && isequal(vec(upper), [0.5, NaN])
        @test length(errorline(1:10, y; errorstyle = :plume, color_palette = :Set1_3).series_list) == 21
        @test length(errorline(1:10, y; errorstyle = :stick, secondarycolor = :red).series_list) > 1
    end
    @test_throws "axes must be [x, repeat, group]" errorline(1:10, rand(4, 10, 2))
    sem = errorline(1:2, [1 2 3 NaN; 1 2 3 6]; errortype = :sem)[1][1][:ribbon]
    @test vec(sem) ≈ [std(1:3) / sqrt(3), std([1, 2, 3, 6]) / 2]
end

@testset "gantt" begin
    # the bars of a series as `(row, from, to)`
    bars(s) = [((s[:y][i] + s[:y][i + 2]) / 2, s[:x][i + 1], s[:x][i]) for i in 1:6:length(s[:x])]
    shapes(pl) = [s for s in pl[1].series_list if s[:seriestype] ≡ :shape]
    rows(pl) = PlotsBase.get_ticks(pl[1], pl[1][:yaxis])[2]
    names = ["design", "build", "test"]
    start, stop = Date.(2021, [1, 4, 9]), Date.(2021, [5, 10, 12])
    days = Dates.value
    with(:gr) do
        pl = gantt(names, start, stop)
        @test bars(only(shapes(pl))) == collect(zip([0.5, 1.5, 2.5], days.(start), days.(stop)))
        @test rows(pl) == names
        @test pl[1][:yaxis][:flip] && !pl[1][:xaxis][:flip]
        @test pl[1][:legend_position] ≡ :none
        @test PlotsBase.get_ticks(pl[1], pl[1][:xaxis])[2][1] == "2021-02-01"

        # a duration instead of an end
        pl = gantt(names, start, Month.([4, 6, 3]))
        @test bars(only(shapes(pl))) == bars(only(shapes(gantt(names, start, stop))))

        # dates and datetimes together
        for (a, b) in ((start, DateTime.(stop)), (DateTime.(start), stop))
            @test bars(only(shapes(gantt(names, a, b)))) ==
                collect(zip([0.5, 1.5, 2.5], days.(DateTime.(start)), days.(DateTime.(stop))))
        end

        # numeric names are rows too, and a name given twice has one row
        pl = gantt([3, 1, 3], [11, 14, 16], [13, 18, 19])
        @test bars(only(shapes(pl))) == [(0.5, 11, 13), (1.5, 14, 18), (0.5, 16, 19)]
        @test rows(pl) == ["3", "1"]

        # the rows keep the order of `names`, each group its own starts
        pl = gantt(names, start, stop; group = ["a", "b", "a"])
        a, b = shapes(pl)
        @test bars(a) == [(0.5, days(start[1]), days(stop[1])), (2.5, days(start[3]), days(stop[3]))]
        @test bars(b) == [(1.5, days(start[2]), days(stop[2]))]
        @test [a[:label], b[:label]] == ["a", "b"]
        @test rows(pl) == names
        @test pl[1][:legend_position] ≢ :none

        pl = gantt(names, [1, 4, 6], [3, 8, 9])
        gantt!(pl, ["design"], [5], [7])
        @test bars(shapes(pl)[2]) == [(0.5, 5, 7)]
        @test pl[1][:yaxis][:flip]

        # `xflip` acts on the rows, since `bar` is permuted
        pl = gantt(names, [1, 4, 6], [3, 8, 9]; xflip = false, color = :red, bar_width = 0.8)
        @test !pl[1][:yaxis][:flip]
        s = only(shapes(pl))
        @test s[:fillcolor] == PlotsBase.plot_color(:red)
        @test s[:y][3] - s[:y][1] ≈ 0.8
    end
    @test_throws "same length, got 3, 2 and 3" gantt(names, [1, 4], [3, 8, 9])
    @test_throws "same length, got 3, 3 and 1" gantt(names, start, [Day(1)])
end

@testset "a row does not start over in grouped and helper series" begin
    y = [1 2 3; 4 5 6]
    cycled = Plots.PlotsBase.cycle([:red :blue])
    red, blue = PlotsBase.plot_color(:red), PlotsBase.plot_color(:blue)
    colors(pl) = [s[:fillcolor] for s in pl.series_list if s[:primary]]
    @test_throws ArgumentError groupedbar(y; color = [:red :blue])
    @test colors(groupedbar(y; color = cycled)) == [red, blue, red]
    @test colors(groupedbar(y; color = [:red :blue :red])) == [red, blue, red]
    # the outliers and whiskers of a box need no column of their own
    @test length(colors(boxplot(y; color = [:red :blue :red]))) == 3
end
