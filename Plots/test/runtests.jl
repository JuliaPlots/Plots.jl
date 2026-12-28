using Pkg
Pkg.status(; outdated = true, mode = Pkg.PKGMODE_MANIFEST)

const TEST_PACKAGES = let val = get(ENV, "PLOTS_TEST_PACKAGES", "GR,UnicodePlots,PythonPlot")
    Symbol.(strip.(split(val, ",")))
end
const TEST_BACKENDS = NamedTuple(p => Symbol(lowercase(string(p))) for p in TEST_PACKAGES)

using Plots
const PlotsBase = Plots.PlotsBase

println('='^20 * " Plots " * '='^20)

# initialize all backends
for pkg in TEST_PACKAGES
    @eval begin
        import $pkg  # trigger extension
        $(TEST_BACKENDS[pkg])()
    end
end
gr()

using Test

for pkg in TEST_PACKAGES
    @testset "basic plots using $pkg" begin
        @eval $(TEST_BACKENDS[pkg])()
        x, y, z = 1:4, [1, 3, 2, 4], [i * j for i in 1:4, j in 1:4]
        for pl in (
                plot(x, y; title = "t", xlabel = "x", label = "a"),
                plot(sin, 0, 2),
                scatter(x, y),
                bar(x, y),
                histogram([1, 2, 2, 3]),
                heatmap(z),
                contour(x, x, z),
                surface(x, x, z),
                plot(plot(x), scatter(y); layout = (1, 2)),
            )
            @test pl isa PlotsBase.Plot
            @test !isempty(pl.series_list)
            show(devnull, pl)
        end
    end
end
gr()

@testset "shorthands" begin
    x, y, z = 1:4, [1, 3, 2, 4], [i * j for i in 1:4, j in 1:4]
    for (f, f!, args) in (
            (plot, plot!, (x, y)),
            (scatter, scatter!, (x, y)),
            (bar, bar!, (x, y)),
            (barh, barh!, (x, y)),
            (sticks, sticks!, (x, y)),
            (stem, stem!, (x, y)),
            (histogram, histogram!, (y,)),
            (barhist, barhist!, (y,)),
            (stephist, stephist!, (y,)),
            (scatterhist, scatterhist!, (y,)),
            (histogram2d, histogram2d!, (x, y)),
            (hexbin, hexbin!, (x, y)),
            (heatmap, heatmap!, (z,)),
            (contour, contour!, (z,)),
            (contourf, contourf!, (z,)),
            (contour3d, contour3d!, (z,)),
            (surface, surface!, (z,)),
            (wireframe, wireframe!, (z,)),
            (plot3d, plot3d!, (x, y, x)),
            (path3d, path3d!, (x, y, x)),
            (scatter3d, scatter3d!, (x, y, x)),
            (mesh3d, mesh3d!, ([0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1])),
            (pie, pie!, (["a", "b"], [1, 2])),
            (spy, spy!, (z,)),
            (curves, curves!, (x, y)),
            (hline, hline!, ([1, 2],)),
            (vline, vline!, ([1, 2],)),
            (hspan, hspan!, ([1, 2],)),
            (vspan, vspan!, ([1, 2],)),
            (areaplot, areaplot!, (x, [y y])),
            (ohlc, ohlc!, ([OHLC(1, 3, 0, 2), OHLC(2, 4, 1, 3)],)),
        )
        @testset "$f" begin
            pl = f(args...)
            n = length(pl.series_list)
            @test n > 0
            @test f!(pl, args...) ≡ pl
            @test length(pl.series_list) == 2n
            @test f!(args...) ≡ pl  # adds to the current plot
            @test length(pl.series_list) == 3n
        end
    end
    @test quiver(x, y; quiver = (y, y)) isa PlotsBase.Plot
    @test plot(x, y; xerror = 0.1, yerror = 0.2) isa PlotsBase.Plot
    @test xlims(barh(x, 10y)) == ylims(bar(x, 10y))
    pl = plot(x, y)
    @test length(abline!(pl, 1, 0).series_list) == 2
end

@testset "axes and annotations" begin
    pl = plot(1:4)
    title!("title")
    xlabel!("x")
    ylabel!("y")
    xlims!(0, 5)
    ylims!((-1, 6))
    xticks!([1, 2], ["a", "b"])
    yticks!(0:2:4)
    xflip!(true)
    xgrid!(false)
    yaxis!(:log10)
    annotate!(1, 2, text("note", :red, 8))
    sp = pl[1]
    @test current() ≡ pl
    @test sp[:title] == "title"
    @test sp[:xaxis][:guide] == "x" && sp[:yaxis][:guide] == "y"
    @test xlims(pl) == (0, 5) && ylims(pl) == (1, 6)  # a log axis starts at the data
    @test xticks(pl)[1] == ([1, 2], ["a", "b"])
    @test sp[:xaxis][:flip] && !sp[:xaxis][:grid]
    @test sp[:yaxis][:scale] ≡ :log10
    @test length(sp[:annotations]) == 1

    pl = surface([1 2; 3 4])
    zlabel!("z")
    zlims!(0, 5)
    @test pl[1][:zaxis][:guide] == "z" && zlims(pl) == (0, 5)
end

@testset "layouts" begin
    @test length(plot(rand(4, 3); layout = 3).subplots) == 3
    l = @layout [a{0.3w} [b; c]]
    @test length(plot(plot(1:2), plot(1:2), plot(1:2); layout = l).subplots) == 3
    @test length(plot(rand(4, 4); layout = grid(2, 2; heights = [0.3, 0.7])).subplots) == 4

    pl = plot(1:2)
    plot!(twinx(), 2:3)
    @test length(pl.subplots) == 2
    pl = plot(1:2)
    plot!(1:2; inset = bbox(0.1, 0.1, 0.3, 0.3), subplot = 2)
    @test length(pl.subplots) == 2
    pl = plot(1:10)
    lens!([2, 3], [2, 3]; inset = (1, bbox(0.5, 0.0, 0.4, 0.4)))
    @test length(pl.subplots) == 2
end

@testset "defaults, themes and colors" begin
    lw = default(:linewidth)
    default(; linewidth = 3)
    @test plot(1:2)[1][1][:linewidth] == 3
    default(; linewidth = lw)
    @test with(() -> default(:legend), :gr; legend = :topleft) ≡ :topleft
    @test backend_name() ≡ :gr

    theme(:dark)
    @test plot(1:2)[1][:background_color_inside] ≠ RGBA(1, 1, 1, 1)
    theme(:default)
    @test plot(1:2)[1][:background_color_inside] == RGBA(1, 1, 1, 1)

    fs = default(:titlefontsize)
    scalefontsizes(2)
    @test default(:titlefontsize) == 2fs
    resetfontsizes()
    @test default(:titlefontsize) == fs

    @test plot(1:2; color = :red)[1][1][:linecolor] == RGBA(1, 0, 0, 1)
    @test cgrad(:viridis) isa PlotsBase.ColorGradient
    @test palette(:tab10) isa PlotsBase.ColorPalette
    @test scatter(1:2; marker = (Shape([0, 1, 1], [0, 0, 1]), 5, stroke(2, :blue))) isa PlotsBase.Plot
    @test getattr(plot(1:2; label = "a"), :label) == "a"
    @test_nowarn redirect_stdout(() -> plotattr("linewidth"), devnull)
end

@testset "saving" begin
    mktempdir() do dir
        pl = plot(1:2)
        for ext in ("png", "svg", "pdf")
            fn = joinpath(dir, "a.$ext")
            savefig(pl, fn)
            @test filesize(fn) > 0
        end
        savefig(joinpath(dir, "current.png"))
        Plots.png(pl, joinpath(dir, "b"))
        @test isfile(joinpath(dir, "current.png")) && isfile(joinpath(dir, "b.png"))
    end
    with(:plotly) do
        @test_throws "import PlotlyKaleido" show(IOBuffer(), MIME("image/png"), plot(1:2))
    end
end

@testset "animations" begin
    anim = @animate for i in 1:3
        plot(1:i)
    end
    @test anim isa Plots.Animation && length(anim.frames) == 3
    manual = Plots.Animation()
    Plots.frame(manual, plot(1:2))
    @test length(manual.frames) == 1
    mktempdir() do dir
        fn = joinpath(dir, "a.gif")
        animate(anim, fn; fps = 2, show_msg = false)
        @test filesize(fn) > 0
        fn = joinpath(dir, "b.gif")
        Plots.@gif for i in 1:3
            plot(1:i)
        end
        @test Plots.gif(anim, fn; show_msg = false) isa Plots.AnimatedGif
        @test Plots.gif(anim, fn; show_msg = false).filename == fn
    end
end

struct UserType
    y::Vector{Int}
end
@recipe function f(u::UserType)
    label --> "user type"
    u.y
end

@userplot TwoLines
@recipe function f(t::TwoLines)
    y, = t.args
    @series begin
        label := "first"
        y
    end
    label := "second"
    2y
end

@testset "examples" begin
    @test Plots.test_examples(:gr, 1; disp = false) isa PlotsBase.Plot
end

@testset "recipes" begin
    @test plot(UserType([1, 2]))[1][1][:label] == "user type"
    pl = twolines([1, 2])
    @test [s[:label] for s in pl.series_list] == ["first", "second"]
    @test length(twolines!(pl, [1, 2]).series_list) == 4
end

@testset "default backend package is loaded by `using Plots`" begin
    for pkg in TEST_PACKAGES
        be = TEST_BACKENDS[pkg]
        script = "using Plots; exit(Plots.PlotsBase.backend_name() ≡ :$be ? 0 : 1)"
        cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) -e $script`
        @test success(addenv(cmd, "PLOTSBASE_DEFAULT_BACKEND" => string(be)))
    end
end

@testset "the environment variable selects GR over a stored default" begin
    mktempdir() do dir
        # a stacked environment, so that no preferences of the user are changed
        write(joinpath(dir, "Project.toml"), "[extras]\nPlotsBase = \"$(Base.PkgId(PlotsBase).uuid)\"\n")
        write(joinpath(dir, "LocalPreferences.toml"), "[PlotsBase]\ndefault_backend = \"unicodeplots\"\n")
        script = """using Plots; exit(Plots.PlotsBase.DEFAULT_BACKEND == "unicodeplots" && Plots.PlotsBase.backend_name() ≡ :gr ? 0 : 1)"""
        cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) -e $script`
        load_path = join(("@", dir, "@stdlib"), Sys.iswindows() ? ';' : ':')
        @test success(addenv(cmd, "JULIA_LOAD_PATH" => load_path, "PLOTSBASE_DEFAULT_BACKEND" => "gr"))
    end
end

@testset "each backend which is not loaded warns" begin
    @test_logs (:warn, r"import PGFPlotsX") (:warn, r"import Gaston") match_mode = :any begin
        PlotsBase.pgfplotsx()
        PlotsBase.gaston()
    end
    @test backend_name() ≡ :gr
end

@testset "lengths and types are reachable from Plots" begin
    @test Plots.mm ≡ PlotsBase.mm && Plots.px ≡ Plots.PlotMeasures.px
    @test plot(1:2; size = (7Plots.cm, 4Plots.cm), margin = 5Plots.mm) isa Plots.Plot
    @test Plots.partialcircle(0, 2π, 5) == PlotsBase.Shapes.partialcircle(0, 2π, 5)
    @test isdisjoint((:mm, :partialcircle, :translate), names(Plots))
end

@testset "few color names are exported (#3626)" begin
    exported = filter(names(Plots)) do name
        isdefined(PlotsBase.PlotUtils, name) &&
            getfield(PlotsBase.PlotUtils, name) ≡ getfield(Plots, name) &&
            name ∈ names(PlotsBase.PlotUtils)
    end
    @test sort(exported) == [Symbol("@colorant_str"), :RGB, :RGBA, :cgrad, :palette, :plot_color]
    @test Plots.Colors.red(colorant"red") == 1
end

@testset "file formats and animation savers are not exported (#3626)" begin
    formats = (:png, :svg, :svgz, :pdf, :ps, :eps, :tex, :json, :html, :txt)
    savers = (:gif, :mp4, :mov, :webm, :apng, :frame, :Animation, Symbol("@gif"), Symbol("@apng"))
    for name in (formats..., savers...)
        @test name ∉ names(Plots) && getfield(Plots, name) ≡ getfield(PlotsBase, name)
    end
    @test all(∈(names(Plots)), (:savefig, :animate, Symbol("@animate")))
end

@testset "internals are not exported (#3626)" begin
    for name in (:KW, :PlotText, :coords, :backend_object, :test_examples, :AbstractLayout)
        @test name ∉ names(Plots) && isdefined(Plots, name)
    end
end
