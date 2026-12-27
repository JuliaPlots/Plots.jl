@testset "check_contour_levels" begin
    let check_contour_levels = PlotsBase.Commons.check_contour_levels
        @test check_contour_levels(2) ≡ nothing
        @test check_contour_levels(-1.0:0.2:10.0) ≡ nothing
        @test check_contour_levels([-100, -2, -1, 0, 1, 2, 100]) ≡ nothing
        @test_throws ArgumentError check_contour_levels(1.0)
        @test_throws ArgumentError check_contour_levels((1, 2, 3))
        @test_throws ArgumentError check_contour_levels(-3)
        @test check_contour_levels([3 6]) ≡ nothing
        @test_throws ArgumentError check_contour_levels([3 -1])
    end
end

@testset "Commons.preprocess_attributes!" begin
    function equal_after_pipeline(kw)
        kw′ = deepcopy(kw)
        PlotsBase.Commons.preprocess_attributes!(kw′)
        kw == kw′
    end

    @test equal_after_pipeline(KW(:levels => 1))
    @test equal_after_pipeline(KW(:levels => 1:10))
    @test equal_after_pipeline(KW(:levels => [1.0, 3.0, 5.0]))
    @test_throws ArgumentError PlotsBase.Commons.preprocess_attributes!(KW(:levels => 1.0))
    @test_throws ArgumentError PlotsBase.Commons.preprocess_attributes!(
        KW(:levels => (1, 2, 3)),
    )
    @test_throws ArgumentError PlotsBase.Commons.preprocess_attributes!(KW(:levels => -3))
end

@testset "contour[f]" begin
    x = (-2π):0.1:(2π)
    y = (-π):0.1:π
    z = cos.(y) .* sin.(x')

    @testset "Incorrect input" begin
        @test_throws ArgumentError contour(x, y, z, levels = 1.0)
        @test_throws ArgumentError contour(x, y, z, levels = (1, 2, 3))
        @test_throws ArgumentError contour(x, y, z, levels = -3)
    end

    @testset "Default number" begin
        @test contour(x, y, z)[1][1].plotattributes[:levels] ==
            PlotsBase._series_defaults[:levels]
    end

    @testset "Number" begin
        @testset "$n contours" for n in (2, 5, 100)
            p = contour(x, y, z, levels = n)
            attr = p[1][1].plotattributes
            @test attr[:seriestype] ≡ :contour
            @test attr[:levels] == n
        end
    end

    @testset "Range" begin
        levels = -1:0.5:1
        @test contour(x, y, z, levels = levels)[1][1].plotattributes[:levels] == levels
    end

    @testset "Set of levels" begin
        levels = [-1, 0.25, 0, 0.25, 1]
        @test contour(x, y, z, levels = levels)[1][1].plotattributes[:levels] == levels
    end

    @testset "One per series" begin
        pl = contour(x, y, [z, 2z], levels = [3 6])
        @test [s[:levels] for s in pl[1].series_list] == [3, 6]
    end
end

@testset "contour levels given as a range" begin
    # github.com/JuliaPlots/Plots.jl/issues/4806
    z = [x^2 + y^2 for x in -5:5, y in -5:5]  # `maximum(z)` is 50, above every level below
    with(:gr) do
        for levels in (5:5:40, range(5, 40, length = 8), collect(5:5:40))
            @test png(contourf(-5:5, -5:5, z; levels), tempname()) isa AbstractString
        end
    end
end

@testset "drawing does not mutate the given levels" begin
    given = collect(5:5:40)
    pl = contourf(-5:5, -5:5, [x^2 + y^2 for x in -5:5, y in -5:5]; levels = given)
    with(:gr) do
        png(pl, tempname())
    end
    @test given == 5:5:40
    @test pl.series_list[1][:levels] == 5:5:40
end

@testset "GR contour of scattered points (#5042)" begin
    x, y = 10rand(100), 10rand(100)
    with(:gr) do
        for f in (contour, contourf)
            @test png(f(x, y, sin.(x) .* cos.(y)), tempname()) isa AbstractString
        end
        # points on a grid are kept, in any order
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        x, y = repeat(1:4, outer = 3), repeat(1:3, inner = 4)
        @test GRExt.gr_gridit(reverse(x), reverse(y), reverse(x + 10y)) == (1:4, 1:3, x + 10y)
    end
end

@testset "GR colors of contourf" begin
    z = reshape(1.0:100, 10, 10)
    with(:gr) do
        # github.com/JuliaPlots/Plots.jl/issues/4950
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        pl = contourf(1:10, 1:10, z; levels = [0, 20, 30, 45, 100])
        @test GRExt.gr_colorbar_colors(pl[1][1], (1, 100)) == [1_000, 1_085, 1_170, 1_255]
        # github.com/JuliaPlots/Plots.jl/issues/5043
        fn = tempname() * ".png"
        png(contourf(1:10, 1:10, z; c = :inferno, clims = (20, 80), axis = false, grid = false, colorbar = false), fn)
        px = load(fn)[end ÷ 2, end ÷ 8]
        @test all(f -> f(px) < 0.1, (red, green, blue))
    end
end

@testset "GR contourf below the lowest explicit level (#3106)" begin
    # the left of the plot is below the lowest level, `clims` reach it
    z = repeat(range(-2, 0.5, length = 10)', 10)
    with(:gr) do
        fn = tempname() * ".png"
        png(contourf(1:10, 1:10, z; c = :inferno, levels = -1:0.2:1, clims = (-2, 1), axis = false, grid = false, colorbar = false), fn)
        px = load(fn)[end ÷ 2, end ÷ 8]
        @test all(f -> f(px) < 0.1, (red, green, blue))
    end
end

@testset "PythonPlot contourf beyond the outer levels (#2266)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        z = repeat(range(-2, 2, length = 10)', 10)
        function drawn(levels)
            pl = contourf(1:10, 1:10, z; levels)
            PlotsBase.prepare_output(pl)
            return pl[1]
        end
        for (levels, extend) in ((-1:0.5:1, "both"), (-1:0.5:2, "min"), (-2:0.5:1, "max"), (-2:0.5:2, "neither"))
            @test string(last(drawn(levels)[1][:serieshandle]).extend) == extend
        end
        # the colorbar keeps to the levels
        lims = drawn(-1:0.5:1)[:cbar_handle].ax.get_ylim()
        @test PythonPlot.pyconvert(Tuple{Float64, Float64}, lims) == (-1, 1)
        # a number of levels spreads over given `clims`, as on GR
        pl = contourf(1:10, 1:10, z; clims = (-1, 1))
        PlotsBase.prepare_output(pl)
        handle = last(pl[1][1][:serieshandle])
        @test PythonPlot.pyconvert(Vector{Float64}, handle.levels)[[1, end]] == [-1, 1] && string(handle.extend) == "both"
    end
end

@testset "GR contourf draws the outer levels as edges" begin
    # `z` runs from 2 to 18 along `x`
    z = repeat(range(2, 18, length = 65)', 65)
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        for (levels, colors) in (([4, 8, 12, 18], 4), ([4, 8, 12], 4), ([10], 2))
            pl = contourf(2:0.25:18, 2:0.25:18, z; levels, axis = false, grid = false, colorbar = false, linewidth = 0)
            fn = tempname() * ".png"
            png(pl, fn)
            row = load(fn)[end ÷ 2, :]
            # one color in the middle of each band
            at(v) = row[round(Int, (v - 2) / 16 * 0.9length(row) + 0.05length(row))]
            edges = sort(unique([2; levels; 18]))
            @test length(unique(at.((edges[1:(end - 1)] .+ edges[2:end]) ./ 2))) == colors
            @test length(GRExt.gr_colorbar_colors(pl[1][1], (2.0, 18.0))) == colors
        end
    end
end

@testset "contour of data with no finite value" begin
    with(:gr) do
        for f in (contour, contourf)
            @test show(IOBuffer(), MIME("image/png"), f(fill(NaN, 3, 3))) isa Nothing
        end
    end
end
