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
    @testset "simple plots using $pkg" begin
        @eval $(TEST_BACKENDS[pkg])()
        pl = plot(1:2)
        @test pl isa PlotsBase.Plot
        show(devnull, pl)
    end
end

@testset "default backend package is loaded by `using Plots`" begin
    for pkg in TEST_PACKAGES
        be = TEST_BACKENDS[pkg]
        script = "using Plots; exit(Plots.PlotsBase.backend_name() ≡ :$be ? 0 : 1)"
        cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) -e $script`
        @test success(addenv(cmd, "PLOTSBASE_DEFAULT_BACKEND" => string(be)))
    end
end

@testset "lengths and types are reachable from Plots" begin
    @test Plots.mm ≡ PlotsBase.mm && Plots.px ≡ Plots.PlotMeasures.px
    @test plot(1:2; size = (7Plots.cm, 4Plots.cm), margin = 5Plots.mm) isa Plots.Plot
    @test :mm ∉ names(Plots)
end
