# miscellaneous tests (not fitting into other test files)
using PlotsBase
import GR
using PlotsBase: JSON, RecipesPipeline
using Test

@testset "Infrastructure" begin
    @test_nowarn JSON.parse(
        String(read(joinpath(dirname(pathof(PlotsBase)), "..", "..", ".zenodo.json"))),
    )
end

@testset "Plotly standalone" begin
    @test PlotsBase._plotly_local_file_path[] ≡ nothing
    @test startswith(PlotsBase.Plotly.plotly_url(), "https://")
    withenv("PLOTSBASE_HOST_DEPENDENCY_LOCAL" => true) do
        PlotsBase._plots_plotly_defaults()
        @test isfile(PlotsBase._plotly_local_file_path[])
        @test startswith(PlotsBase.Plotly.plotly_url(), "data:text/javascript;base64,")
    end
    PlotsBase._plotly_local_file_path[] = nothing
end

@testset "NoFail" begin
    with(:unicodeplots) do
        @test backend() == PlotsBase.backend_instance(:unicodeplots)

        dsp = TextDisplay(IOContext(IOBuffer(), :color => true))

        @testset "plot" begin
            for pl in [
                    histogram([1, 0, 0, 0, 0, 0]),
                    plot([missing]),
                    plot([missing, missing]),
                    plot(fill(missing, 10)),
                    plot([missing; 1:4]),
                    plot([fill(missing, 10); 1:4]),
                    plot([1 1; 1 missing]),
                    plot(["a" "b"; missing "d"], [1 2; 3 4]),
                ]
                display(dsp, pl)
            end
            @test_nowarn plot(x -> x^2, 0, 2)
        end

        @testset "bar" begin
            p = bar([3, 2, 1], [1, 2, 3])
            @test p isa PlotsBase.Plot
            @test display(dsp, p) isa Nothing
        end

        @testset "gui" begin
            open(tempname(), "w") do io
                redirect_stdout(io) do
                    gui(plot())
                end
            end
        end

        @testset "axis scales" begin
            pl = plot(1:5, xscale = :log2, yscale = :ln)
            @test pl[1][:xaxis][:scale] ≡ :log2
            @test pl[1][:yaxis][:scale] ≡ :ln
        end
    end
end

@testset "Themes" begin
    @test showtheme(:dark) isa PlotsBase.Plot
end

@testset "maths" begin
    @test PlotsBase.floor_base(15.0, 10.0) ≈ 10
    @test PlotsBase.ceil_base(15.0, 10.0) ≈ 10^2
    @test PlotsBase.floor_base(4.2, 2.0) ≈ 2^2
    @test PlotsBase.ceil_base(4.2, 2.0) ≈ 2^3
    @test PlotsBase.floor_base(1.5 * ℯ, ℯ) ≈ ℯ
    @test PlotsBase.ceil_base(1.5 * ℯ, ℯ) ≈ ℯ^2
end

@testset "plotattr" begin
    tmp = tempname()
    open(tmp, "w") do io
        redirect_stdout(io) do
            @test_throws ErrorException plotattr(:WrongAttrType)
            @test_throws ErrorException plotattr("WrongAttribute")
            plotattr("seriestype")
            plotattr(:Plot)
            # plotattr()  # interactive (JLFzf)
        end
    end
    str = join(readlines(tmp), "")
    @test occursin("seriestype", str)
    @test occursin("Plot attributes", str)
    @test PlotsBase.attrtypes() == "Series, Subplot, Plot, Axis"
end

@testset "legend" begin
    @test isa(
        PlotsBase.legend_pos_from_angle(20, 0.0, 0.5, 1.0, 0.0, 0.5, 1.0),
        NTuple{2, <:AbstractFloat},
    )
    @test PlotsBase.legend_anchor_index(-1) == 1
    @test PlotsBase.legend_anchor_index(+0) == 2
    @test PlotsBase.legend_anchor_index(+1) == 3

    @test PlotsBase.legend_angle(:foo_bar) == (45, :inner)
    @test PlotsBase.legend_angle(20.0) ==
        PlotsBase.legend_angle((20.0, :inner)) ==
        (20.0, :inner)
    @test PlotsBase.legend_angle((20.0, 10.0)) == (20.0, 10.0)
    @test_throws ErrorException plot(1:3, legend = :horizontal)
end

@testset "Twins at the same legend position share one legend (#2417)" begin
    labels(sp) = [s[:label] for s in PlotsBase.legend_series_list(sp)]
    pl = plot(1:2; label = "a")
    plot!(twinx(pl), 2:3; label = "b")
    @test isempty(labels(pl[1])) && labels(pl[2]) == ["a", "b"]
    pl = plot(1:2; label = "a", legend = :topleft)
    plot!(twinx(pl), 2:3; label = "b", legend = :topright)
    @test labels(pl[1]) == ["a"] && labels(pl[2]) == ["b"]
end

@testset "axis letter" begin
    # a custom type for dispacthing the axis-letter-testing recipe
    struct MyType <: Number
        val::Float64
    end
    value(m::MyType) = m.val
    data = MyType.(sort(randn(20)))

    # a recipe that puts the axis letter in the title
    @recipe function f(::Type{T}, m::T) where {T <: AbstractArray{<:MyType}}
        title --> string(plotattributes[:letter])
        value.(m)
    end

    @testset "$f" for f in (hline, hspan)
        @test f(data).subplots[1].attr[:title] == "y"
    end

    @testset "$f" for f in (vline, vspan)
        @test f(data).subplots[1].attr[:title] == "x"
    end
end

@testset "tex_output_standalone" begin
    pl = plot(1:5)
    pl2 = plot(pl, tex_output_standalone = true)
    @test !pl[:tex_output_standalone]
    @test pl2[:tex_output_standalone]
    plot!(pl, tex_output_standalone = true)
    @test pl[:tex_output_standalone]
end

@testset "get_axis_limits" begin
    x = [0.1, 5]
    p1 = plot(x, [5, 0.1], yscale = :log10)
    p2 = plot!(identity)
    @test all(RecipesPipeline.get_axis_limits(p1, :x) .== x)
    @test all(RecipesPipeline.get_axis_limits(p2, :x) .== x)
end

@testset "Gradient color without clims" begin
    s = plot(rand(RGB{Float64}, 3, 3))[1][1]
    @test PlotsBase.get_linecolor(s) isa PlotsBase.PlotUtils.ColorGradient
end

@testset "Slicing & cycling" begin
    @test plot(1:5, fillrange = 0)[1][1][:fillrange] == 0
    data4 = rand(4, 4)
    mat = 0.1 .* reshape(1:8, 2, 4)
    # TODO: think about this case later
    # sp = plot(data4, ribbon = (mat, mat))[1]
    for i in axes(data4, 1)
        @test plot(data4)[1][i][:seriescolor] == RGBA(palette(:default)[i])
        get_fillrange(pl) = pl[1][i][:fillrange]
        @test plot(data4; fillrange = 0) |> get_fillrange == 0
        @test plot(data4; fillrange = [0.1, 0.2]) |> get_fillrange == [0.1, 0.2]
        @test_throws ArgumentError plot(data4; fillrange = [0.1 0.2])
        @test plot(data4; fillrange = RecipesBase.cycle([0.1 0.2])) |> get_fillrange == (iseven(i) ? 0.2 : 0.1)
        @test plot(data4; fillrange = mat) |> get_fillrange == [0.1(2(i - 1) + 1), 0.2i]
        get_ribbon(pl) = pl[1][i][:ribbon]
        @test plot(data4; ribbon = 0) |> get_ribbon == 0
        @test_throws BoundsError plot(data4; ribbon = [0.1, 0.2])
        @test plot(data4; ribbon = RecipesBase.cycle([0.1, 0.2])) |> get_ribbon == [0.1, 0.2]
        @test_throws ArgumentError plot(data4; ribbon = [0.1 0.2])
        @test plot(data4; ribbon = RecipesBase.cycle([0.1 0.2])) |> get_ribbon == (iseven(i) ? 0.2 : 0.1)
        @test plot(data4; ribbon = RecipesBase.cycle(mat)) |> get_ribbon == [0.1(2(i - 1) + 1), 0.2i]
        # @test sp[i][:ribbon] == ([0.1(2(i - 1) + 1), 0.2i], [0.1(2(i - 1) + 1), 0.2i])
    end
    # a cycled vector goes along the points of each series, a row across the series
    sc = scatter(1:4; markercolor = RecipesBase.cycle([:red, :blue]))[1][1]
    @test PlotsBase.get_markercolor.(Ref(sc), 1:4) == PlotsBase.plot_color.([:red, :blue, :red, :blue])
    mc(v) = [s[:markercolor] for s in scatter(data4; markercolor = v)[1].series_list]
    @test mc(RecipesBase.cycle([:red :blue])) == PlotsBase.plot_color.([:red, :blue, :red, :blue])
    @test plot(data4; fillrange = RecipesBase.cycle([0.1, 0.2]))[1][1][:fillrange] == RecipesBase.cycle([0.1, 0.2])
    rib = plot(data4; ribbon = (RecipesBase.cycle(mat), RecipesBase.cycle(mat)))[1][2][:ribbon]
    @test rib == (RecipesBase.cycle(mat[:, 2]), RecipesBase.cycle(mat[:, 2]))
    @test PlotsBase.cycle ≡ RecipesBase.cycle
end

struct WithHelpers end
@recipe function f(::WithHelpers)
    @series begin
        primary := false
        linewidth := [7 8]
        [1 2; 3 4]
    end
    [1 2 3; 4 5 6]
end

@testset "A row does not start over" begin
    y = [1 2 3; 2 3 4]
    values(pl, k) = [s[k] for s in pl.series_list]
    cycle = RecipesBase.cycle

    message = "`linewidth` has 2 columns for 3 series, give one column for each or `cycle(...)` to start over"
    @test_throws message plot(y; lw = [1 2])
    @test_throws ArgumentError scatter(y; ms = [4 6; 5 7])
    @test_throws ArgumentError plot(y; label = ["a" "b"])
    @test_throws ArgumentError plot(y; ribbon = ([0.1 0.2], [0.1 0.2]))
    @test_throws ArgumentError plot(y; fillrange = ([0 1], [2 3]))
    @test_throws ArgumentError plot(1:6; group = [1, 2, 3, 1, 2, 3], color = [:red :blue])
    @test_throws "for 3 groups" plot(1:6; facet = [1, 1, 1, 2, 2, 2], group = [1, 2, 3, 1, 2, 3], lw = [1 2])

    @test values(plot(y; lw = 4), :linewidth) == [4, 4, 4]
    @test values(plot(y; lw = [5;;]), :linewidth) == [5, 5, 5]
    @test values(plot(1:2, y; lw = reshape([5, 6], 2, 1)), :linewidth) == fill([5, 6], 3)
    @test values(plot(y; lw = [1 2 3 4]), :linewidth) == [1, 2, 3]

    @test values(plot(y; lw = cycle([1 2])), :linewidth) == [1, 2, 1]
    faceted = plot(1:6; facet = [1, 1, 1, 2, 2, 2], group = [1, 2, 3, 1, 2, 3], lw = cycle([1 2]))
    @test values(faceted, :linewidth) == [1, 2, 1, 1, 2, 1]
    @test values(scatter(y; shape = cycle([:circle :rect])), :markershape) == [:circle, :rect, :circle]
    @test values(plot(y; label = cycle(["a" "b"])), :label) == ["a", "b", "a"]
    @test values(scatter(y; ms = cycle([4 6; 5 7])), :markersize) == cycle.([[4, 5], [6, 7], [4, 5]])
    @test values(plot(y; fillrange = (cycle([0 1]), cycle([2 3]))), :fillrange) == [(0, 2), (1, 3), (0, 2)]

    try
        default(lw = [1 2])
        @test_throws ArgumentError plot(y)
        default(lw = cycle([1 2]))
        @test values(plot(y), :linewidth) == [1, 2, 1]
    finally
        PlotsBase.reset_defaults()
    end

    # the columns count the series of a call, not the ones made for them
    helpers = plot(1:5, rand(5, 2); yerror = 0.1, smooth = true, marker = :circle, markevery = 2, lw = [1 2])
    @test count(s -> s[:primary], helpers.series_list) == 2
    @test_throws ArgumentError plot(y; yerror = 0.1, lw = [1 2])
    @test values(plot(y; primary = false, lw = [1 2]), :linewidth) == [1, 2, 1]
    # nor does one with a row of its own
    @test values(plot(WithHelpers()), :linewidth)[1:2] == [7, 8]
    pl = plot(y)
    plot!(pl, [1, 2]; lw = [5 6 7])
    @test values(pl, :linewidth) == [1, 1, 1, 5]
    @test_throws ArgumentError plot!(pl, y; lw = [5 6])

    # series which are drawn already
    pl = plot(y)
    @test_throws ArgumentError plot!(pl; lw = [5 6])
    @test values(plot!(pl; lw = cycle([5 6])), :linewidth) == [5, 6, 5]
    @test_throws ArgumentError plot(plot(y), plot(y); color = [:red :blue])

    shapes = [Shape([0, 1, 0], [0, 0, 1]), Shape([2, 3, 2], [0, 0, 1]), Shape([4, 5, 4], [0, 0, 1])]
    @test_throws "for 3 shapes" plot(shapes; fillcolor = [:red :blue])
    @test plot(shapes; fillcolor = cycle([:red :blue]))[1][1][:fillcolor] == cycle(PlotsBase.plot_color.([:red, :blue]))
    @test plot(shapes; fillcolor = [:red;;])[1][1][:fillcolor] == PlotsBase.plot_color(:red)
end

@testset "A row of subplot attributes does not start over" begin
    cycle = RecipesBase.cycle
    titles(pl) = [sp[:title] for sp in pl.subplots]
    y = rand(3, 3)

    message = "`title` has 2 columns for 3 subplots, give one column for each or `cycle(...)` to start over"
    @test_throws message plot(y; layout = 3, title = ["a" "b"])
    @test_throws "`xguide`" plot(y; layout = 3, guide = ["a" "b"])
    @test_throws ArgumentError plot(plot(1:2), plot(1:2), plot(1:2); title = ["a" "b"])
    @test_throws ArgumentError plot!(plot(y; layout = 3); subplot = 3, title = ["a" "b"])

    pl = plot(y; layout = 3, title = cycle(["a" "b"]), xguide = cycle(["x" "y"]))
    @test titles(pl) == ["a", "b", "a"]
    @test [sp[:xaxis][:guide] for sp in pl.subplots] == ["x", "y", "x"]

    @test titles(plot(y; title = ["a" "b"])) == ["a"]
    @test titles(plot(y[:, 1:2]; layout = 2, title = ["a" "b"], plot_title = "t"))[1:2] == ["a", "b"]
    # an inset needs no column of its own
    @test plot(y[:, 1:2]; layout = 2, title = ["a" "b"], inset = bbox(0.1, 0.1, 0.3, 0.3)) isa Plot

    try
        default(title = ["a" "b"])
        @test_throws ArgumentError plot(y; layout = 3)
        pl = plot(y[:, 1:2]; layout = 2)
        @test plot!(twinx(), 1:3) isa Plot
        default(title = cycle(["a" "b"]), xguide = cycle(["x" "y"]))
        pl = plot(y; layout = 3)
        @test titles(pl) == ["a", "b", "a"]
        @test [sp[:xaxis][:guide] for sp in pl.subplots] == ["x", "y", "x"]
    finally
        PlotsBase.reset_defaults()
    end
end

@testset "Ribbon as a vector of two vectors" begin
    y, lo, hi = 1:3, [0.1, 0.2, 0.3], [0.4, 0.5, 0.6]
    fr = plot(y; ribbon = [lo, hi])[1][1][:fillrange]
    @test fr == plot(y; ribbon = (lo, hi))[1][1][:fillrange]
    @test fr == (y .- lo, y .+ hi)
end

@testset "A missing fill bound leaves a gap" begin
    fr(; kw...) = plot(1:3; kw...)[1][1][:fillrange]
    @test isequal(fr(fillrange = [0, missing, 0]), [0, NaN, 0])
    @test isequal(fr(fillrange = [Inf, missing, Inf]), [Inf, NaN, Inf])
    @test isequal(fr(ribbon = [1, missing, 1]), ([0, NaN, 2], [2, NaN, 4]))
end

@testset "Extract subplot" begin  # github.com/JuliaPlots/Plots.jl/issues/4045
    x1, y1 = -1:5, 4:10
    x2, y2 = rand(10), rand(10)
    p1, p2 = plot(x1, y1), plot(x2, y2)
    pl = plot(p1, p2)  # full plot, with 2 subplots

    pl1 = plot(pl.subplots[1])
    series = first(first(pl1.subplots).series_list)
    @test series[:x] == x1
    @test series[:y] == y1

    pl2 = plot(pl.subplots[2])
    series = first(first(pl2.subplots).series_list)
    @test series[:x] == x2
    @test series[:y] == y2

    # data given with a plot is added to a copy of it
    added = plot(p1, [4, 5, 6])
    @test added[1][end][:y] == [4, 5, 6]
    @test length(added.series_list) == 2
    @test length(p1.series_list) == 1
    @test plot(p1; title = "copy")[1][:title] == "copy"
end

@testset "Empty Plot / Subplots" begin
    pl = plot(map(_ -> plot(1:2, [1:2 2:3]), 1:2)...)
    empty!(pl)
    @test length(pl.subplots) == 2
    @test length(first(pl).series_list) == 0
    @test length(last(pl).series_list) == 0

    pl = plot(map(_ -> plot(1:2, [1:2 2:3]), 1:2)...)
    empty!(first(pl))  # clear out only the first subplot
    @test length(pl.subplots) == 2
    @test length(first(pl).series_list) == 0
    @test length(last(pl).series_list) == 2
end

@testset "Measures" begin
    @test 1PlotsBase.mm * 0.1PlotsBase.pct == 0.1PlotsBase.mm
    @test 0.1PlotsBase.pct * 1PlotsBase.mm == 0.1PlotsBase.mm
    @test 1PlotsBase.mm / 0.1PlotsBase.pct == 10PlotsBase.mm
    @test 0.1PlotsBase.pct / 1PlotsBase.mm == 10PlotsBase.mm
end

@testset "docstring" begin
    @test occursin(
        "label",
        PlotsBase._generate_doclist(PlotsBase.Commons._all_series_attrs),
    )
end

@testset "protect" begin
    # not sure what is intended here ...
    protected = protect([:red, :blue])
    @test !isempty(protected)
    @test scatter(1:2, color = protected) isa PlotsBase.Plot
end

@testset "group" begin
    # from github.com/JuliaPlots/Plots.jl/issues/3630#issuecomment-876001540
    a = repeat(1:3, inner = 4)
    b = repeat(["low", "high"], inner = 2, outer = 3)
    c = repeat(1:2, outer = 6)
    d = [1, 1, 1, 2, 2, 2, 2, 4, 3, 3, 3, 6]
    @test plot(b, d, group = (c, a), layout = (1, 3)) isa PlotsBase.Plot
end

@testset "facet" begin
    x, y = 1:8, collect(10.0:10:80)
    f = ["a", "a", "a", "a", "b", "b", "b", "c"]
    g = ["u", "v", "u", "v", "v", "v", "v", "u"]
    data(pl) = [(s[:subplot][:subplot_index], s[:label], s[:y]) for s in pl.series_list]

    pl = plot(x, y; facet = f)
    @test length(pl.subplots) == 3
    @test [sp[:title] for sp in pl.subplots] == ["a", "b", "c"]
    @test [s[:y] for s in pl.series_list] == [y[1:4], y[5:7], y[8:8]]
    @test allequal(sp[:yaxis][:lims] for sp in pl.subplots) && pl[:link] ≡ :all
    @test allequal(s[:seriescolor] for s in pl.series_list)

    pl = plot(x, y; facet = f, group = g, label = ["U" "V"], markershape = [:circle :square])
    @test data(pl) == [(1, "U", y[[1, 3]]), (1, "V", y[[2, 4]]), (2, "V", y[5:7]), (3, "U", y[8:8])]
    u1, v1, v2, u3 = pl.series_list
    @test u1[:seriescolor] == u3[:seriescolor] != v1[:seriescolor] == v2[:seriescolor]
    @test [s[:markershape] for s in pl.series_list] == [:circle, :rect, :rect, :circle]

    pl = scatter(x, y; facet = f, marker_z = y, layout = (1, 3), title = "all", link = :none)
    @test [s[:marker_z] for s in pl.series_list] == [y[1:4], y[5:7], y[8:8]]
    @test all(sp -> sp[:clims] == (10, 80) && sp[:title] == "all", pl.subplots)
    @test pl[:link] ≡ :none && size(pl.layout) == (1, 3)

    pl = plot(x, [y -y]; facet = f)
    @test [s[:subplot][:subplot_index] for s in pl.series_list] == [1, 1, 2, 2, 3, 3]

    pl = plot(x, y; facet = (; f, g))
    @test pl[2][:title] == "f = a, g = v" && length(pl.subplots) == 4

    @df (; x, y, f, g) plot!(pl, :x, :y; facet = (; f = :f, g = :g))
    @test length(pl.series_list) == 8

    # a value goes to the subplot it titles, or in order into subplots without titles
    pl = plot(x, y; facet = f)
    plot!(pl, x[5:8], y[5:8]; facet = f[5:8])
    @test [sp[:title] for sp in pl.subplots] == ["a", "b", "c"]
    @test [s[:subplot][:subplot_index] for s in pl.series_list] == [1, 2, 3, 2, 3]
    @test_throws ArgumentError plot!(pl, x, y; facet = fill("d", 8))
    @test length(plot!(plot(layout = 3), x, y; facet = f).series_list) == 3
    @test_throws ArgumentError plot!(plot(1:3), x, y; facet = f)

    @test length(plot(x, y; facet = nothing).series_list) == 1
    @test_throws ArgumentError heatmap(rand(8, 2); facet = f)
    @test_throws ArgumentError heatmap(x, y, +; facet = f)
    @test_throws ArgumentError plot(rand(4, 2); facet = f)

    @test_throws ArgumentError plot(x, y; facet = f[1:4])
    @test_throws ArgumentError plot(x, y; facet = f, group = g[1:4])
end

@testset "skipissing" begin
    @test plot(skipmissing(1:5)) isa PlotsBase.Plot
end

# one `x` for many `y` values, as `boxplot(["a" "b"], y)` has for each column
@recipe function f(::Type{Val{:one_x}}, x, y, z)
    x := fill(only(x), length(y))
    seriestype := :scatter
    ()
end

with(:gr) do
    @testset "text" begin
        io = PipeBuffer()
        x = y = range(-3, 3, length = 10)
        extra_kwargs = Dict(
            :series => Dict(:display_option => GR.OPTION_SHADED_MESH),
            :subplot => Dict(:legend_hfactor => 2),
            :plot => Dict(:foo => nothing),
        )
        show(io, surface(x, y, (x, y) -> exp(-x^2 - y^2); extra_kwargs))
        str = read(io, String)
        @test occursin("extra kwargs", str)
        @test occursin("Series{1}", str)
        @test occursin("SubplotPlot{1}", str)
        @test occursin("Plot:", str)
    end

    @testset "non-finite text does not poison subsequent plots" begin
        function badplot()
            plt1 = heatmap(rand(4, 4); title = "title")
            plt2 = plot(fill(NaN, 4), fill(NaN, 4))
            annotate!(plt2, [NaN, NaN], [NaN, NaN], PlotsBase.text.(["a", "b"], 12))
            plot(plt1, plt2)
        end

        @test_nowarn show(IOBuffer(), MIME("image/png"), badplot())
        @test_nowarn show(IOBuffer(), MIME("image/png"), badplot())

        @test_nowarn show(
            IOBuffer(),
            MIME("image/png"),
            plot(1:3, 10 .^ (0:2), yscale = :log10, xlabel = "test"),
        )
        @test_nowarn show(
            IOBuffer(),
            MIME("image/png"),
            plot(1:3, 10 .^ (0:2), yscale = :log10, xlabel = "test", ylabel = "test"),
        )
    end

    @testset "colors once GR has handed out its color indices" begin
        # github.com/JuliaPlots/Plots.jl/issues/5215
        many = [RGB(i % 10 / 9, i ÷ 10 % 10 / 9, i ÷ 100 / 9) for i in 0:999]
        show(IOBuffer(), MIME("image/png"), scatter(1:1000; mc = many, msw = 0))
        c = RGB(0.123, 0.456, 0.789)
        fn = tempname() * ".png"
        png(plot(Shape([0, 1, 1, 0], [0, 0, 1, 1]); fc = c, lw = 0, axis = false, grid = false), fn)
        px = load(fn)[end ÷ 2, end ÷ 2]
        @test all(f -> abs(f(px) - f(c)) ≤ 1 / 255, (red, green, blue))
    end

    @testset "recipes" begin
        @test PlotsBase.seriestype_supported(:path) ≡ :native

        @test plot([1, 2, 5], seriestype = :linearfit) isa PlotsBase.Plot
        @test plot([1, 2, 5], seriestype = :scatterpath) isa PlotsBase.Plot
        @test plot(1:2, 1:2, 1:2, seriestype = :scatter3d) isa PlotsBase.Plot

        let pl = plot([1, 1.5, 2], -1:1, limits_modifiers = :none)
            abline!([0, 3], [5, -5])
            @test xlims(pl) == (+1, +2)
            @test ylims(pl) == (-1, +1)
        end

        @test PlotsBase.find_nnz([0 1; 2 0]) == ([2, 1], [1, 2], [2, 1])
    end

    @testset "mesh3d" begin
        x = [0, 1, 2, 0]
        y = [0, 0, 1, 2]
        z = [0, 2, 0, 1]
        i = [0, 0, 0, 1]
        j = [1, 2, 3, 2]
        k = [2, 3, 1, 3]
        # github.com/JuliaPlots/Plots.jl/pull/3868#issuecomment-939446686
        mesh3d(
            x,
            y,
            z;
            connections = (i, j, k),
            fillcolor = [:blue, :red, :green, :yellow],
            fillalpha = 0.5,
        )
        haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
            # a path for each triangle, its three corners and the one closing it
            for connections in ((i, j, k), [[1, 2, 3], [1, 3, 4], [1, 4, 2], [2, 3, 4]])
                pl = mesh3d(x, y, z; connections)
                show(IOBuffer(), MIME("image/png"), pl)
                @test [length(p.vertices) for p in only(pl[1][1][:serieshandle]).get_paths()] == fill(4, 4)
            end
        end

        # github.com/JuliaPlots/Plots.jl/issues/4692: without them, the triangles of the points seen from above
        svg = sprint(show, MIME("image/svg+xml"), mesh3d(x, y, z; fillcolor = :blue))
        @test count("fill=\"#0000ff\"", svg) == 2
        svg = sprint(show, MIME("image/svg+xml"), mesh3d(x, y, z; c = cgrad([:red, :blue])))
        @test count("fill=\"#ff0000\"", svg) == 2
        @test_throws "equally sized" show(IOBuffer(), MIME("image/png"), mesh3d(x, y, z; connections = ([0], [1, 2], [2])))
        @test_throws "Unsupported `:connections` type" show(IOBuffer(), MIME("image/png"), mesh3d(x, y, z; connections = 1))
        haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
            pl = mesh3d(x, y, z)
            show(IOBuffer(), MIME("image/png"), pl)
            @test length(only(pl[1][1][:serieshandle]).get_paths()) == 2
            pl = mesh3d(x, y, z; c = cgrad([:red, :blue]))
            show(IOBuffer(), MIME("image/png"), pl)
            @test allequal(eachrow(PythonPlot.pyconvert(Matrix{Float64}, only(pl[1][1][:serieshandle]).get_facecolor())))
        end

        # github.com/JuliaPlots/Plots.jl/pull/3835#issue-1002117649
        p0 = [0.0, 0.0, 0.0]
        p1 = [1.0, 0.0, 0.0]
        p2 = [0.0, 1.0, 0.0]
        p3 = [1.0, 1.0, 0.0]
        p4 = [0.5, 0.5, 1.0]
        pts = [p0, p1, p2, p3, p4]
        x, y, z = broadcast(i -> getindex.(pts, i), (1, 2, 3))
        # [x[i],y[i],z[i]] is the i-th vertex of the mesh
        mesh3d(
            x,
            y,
            z;
            connections = [
                [1, 2, 4, 3], # Quadrangle
                [1, 2, 5], # Triangle
                [2, 4, 5], # Triangle
                [4, 3, 5], # Triangle
                [3, 1, 5],  # Triangle
            ],
            linecolor = :black,
            fillcolor = :blue,
            fillalpha = 0.2,
        )
        # Validate still works when we iuse different int types
        mesh3d(
            x,
            y,
            z;
            connections = [
                Int32[1, 2, 4, 3], # Quadrangle
                Int32[1, 2, 5], # Triangle
                Int32[2, 4, 5], # Triangle
                Int32[4, 3, 5], # Triangle
                Int32[3, 1, 5],  # Triangle
            ],
            linecolor = :black,
            fillcolor = :blue,
            fillalpha = 0.2,
        )
        @test true
    end

    @testset "fillstyle" begin
        @test histogram(rand(10); fillstyle = :/) isa PlotsBase.Plot
    end

    @testset "showable" begin
        @test showable(MIME("image/png"), plot(1:2))
    end

    @testset "inline" begin
        show(devnull, plot(1:2, display_type = :inline))
    end

    @testset "legends" begin
        @test plot([0:1 reverse(0:1)]; labels = ["a" "b"], leg = (0.5, 0.5)) isa
            PlotsBase.Plot
        @test plot([0:1 reverse(0:1)]; labels = ["a" "b"], leg = (0.5, :outer)) isa
            PlotsBase.Plot
        @test plot([0:1 reverse(0:1)]; labels = ["a" "b"], leg = (0.5, :inner)) isa
            PlotsBase.Plot
        @test_logs (:warn, r"n° of legend_column.*") png(
            plot(1:2, legend_columns = 10, label = :auto),
            tempname(),
        )

        # the same columns in every backend
        ncols(c) = PlotsBase.legend_ncols(plot(1:2; legend_column = c)[1], 5)
        @test ncols(1) == 1
        @test ncols(2) == 2
        @test ncols(-1) == 5
        @test (@test_logs (:warn, r"larger than") ncols(9)) == 5
        @test (@test_logs (:warn, r"undefined behaviour") ncols(0)) == 1
        @test (@test_logs (:warn, r"undefined behaviour") ncols(-3)) == 1
        @test_throws r"`-1` for one row" plot(1:2; legend_column = :horizontal)
        @test_logs (:warn, r"undefined behaviour") png(
            plot(rand(2, 3); legend_column = -3, label = :auto),
            tempname(),
        )

        function labels(order; label = ["a" "b" "c"])
            sp = plot(rand(2, 3); label, legend_order = order)[1]
            return [s[:label] for s in PlotsBase.legend_series_list(sp)]
        end
        @test labels(:normal) == ["a", "b", "c"]
        @test labels(:reversed) == ["c", "b", "a"]
        @test labels([2, 3, 1]) == ["b", "c", "a"]
        # the numbers count the entries, so a series without one is skipped
        @test labels([2, 1]; label = ["a" "" "c"]) == ["c", "a"]
        @test (@test_logs (:warn, r"not a permutation") labels([1, 1, 2])) == ["a", "b", "c"]

        haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
            texts(pl) = (
                PlotsBase.prepare_output(pl);
                [string(t.get_text()) for t in pl[1].o.get_legend().get_texts()]
            )
            # handed over a column at a time, so matplotlib's columns read row by row as in GR
            pl = plot(rand(2, 5); label = ["a" "b" "c" "d" "e"], legend_column = 2)
            @test texts(pl) == ["a", "c", "e", "b", "d"]
            pl = plot(rand(2, 3); label = ["a" "b" "c"], legend_order = :reversed)
            @test texts(pl) == ["c", "b", "a"]
            # a hatched fill is one entry, which used to push the entries after it out of step
            pl = plot([1, 2]; fillrange = 0, fillstyle = :/, label = "hatched")
            plot!(pl, [2, 1]; label = "plain")
            @test texts(pl) == ["hatched", "plain"]
            handles = collect(pl[1].o.get_legend().legend_handles)
            @test string(handles[2].__class__.__name__) == "Line2D"
        end
    end

    @testset "data of different lengths (#2980, #4561)" begin
        @test_throws "`x` has 11 values and `y` has 3" scatter(0:0.1:1, rand(3))
        @test_throws "`x` has 3 values and `y` has 11" plot(1:3, 0:0.1:1)
        @test_throws "`z` has 2 values and `y` has 3" scatter(1:3, 1:3, 1:2)
        @test bar(0:3, [1, 2, 3]) isa PlotsBase.Plot  # the edges of the bars
        @test heatmap(1:3, 1:2, rand(2, 3))[1][1][:x] == 1:3
        # the series type of a recipe gives its data its own meaning
        @test length(plot(["a" "b"], rand(5, 2); seriestype = :one_x)[1][2][:x]) == 5
    end
end

@testset "`@plot` takes labels and guides from the arguments (#1072)" begin
    guides(pl) = map(l -> pl[1][Symbol(l, :axis)][:guide], (:x, :y))
    labels(pl) = unique(s[:label] for s in pl[1].series_list)
    t = range(0, 1, 5)
    position, velocity = t .^ 2, 2t
    Y = [position velocity]

    pl = @plot plot(position)
    @test guides(pl) == ("", "") && labels(pl) == ["position"]
    pl = @plot plot(t, 2 .* position)
    @test guides(pl) == ("t", "2 .* position") && labels(pl) == ["2 .* position"]
    for pl in (@plot(plot(t, [position velocity])), @plot(scatter(t, [position, velocity])))
        @test guides(pl) == ("t", "") && labels(pl) == ["position", "velocity"]
    end
    @test labels(@plot plot(t, Y)) == ["Y[:, 1]", "Y[:, 2]"]

    # functions, whose ranges are not labelled
    @test labels(@plot plot(sin, 0, 1)) == ["sin"]
    @test labels(@plot plot([sin, cos], 0, 1)) == ["sin", "cos"]
    for pl in (@plot(plot(t, sin)), @plot(plot(sin, t)))
        @test guides(pl) == ("t", "sin") && labels(pl) == ["sin"]
    end
    @test labels(@plot plot(t, u -> u^2)) == ["u->u ^ 2"]

    # keywords take precedence
    kw = (; lab = "splatted")
    pl = @plot plot(t, position, xlabel = "time"; kw...)
    @test guides(pl) == ("time", "position") && labels(pl) == ["splatted"]
    @test guides(@plot plot(t, position; xaxis = ("time", :identity))) == ("time", "position")
    @test guides(@plot plot(t, position; xaxis = :identity)) == ("t", "position")
    @test labels(@plot plot(t, position; group = [1, 1, 2, 2, 2])) == ["1", "2"]

    # `plot!` only adds labels
    pl = @plot plot(t, position)
    @plot plot!(t, velocity)
    @plot scatter!(pl, t, 3 .* t)
    @test guides(pl) == ("t", "position") && labels(pl) == ["position", "velocity", "3 .* t"]

    pl = @plot plot3d(t, position, velocity)
    @test (guides(pl)..., pl[1][:zaxis][:guide]) == ("t", "position", "velocity")
    z = [i + j for i in 1:2, j in 1:3]
    @test labels(@plot heatmap(z)) == ["z"]
    pl = plot()
    @plot contour!(pl, z)
    @test labels(pl) == ["z"]

    # calls which are left as they are
    args = (t, position)
    @test guides(@plot plot(args...)) == ("", "")
    @test length((@plot plot(pl, pl)).subplots) == 2
    @test_throws ArgumentError macroexpand(PlotsBase, :(@plot t))
end

@testset "@df" begin
    t = (a = [1.0, 2, 3], b = [4.0, 5, 6], var"a b" = [7.0, 8, 9])
    labels(pl) = [s[:label] for s in pl.series_list]
    pl = PlotsBase.@df t plot(:a, :b)
    @test pl[1][1][:x] == t.a
    @test pl[1][1][:y] == t.b
    @test (PlotsBase.@df plot(:a, :b))(t)[1][1][:y] == t.b  # curried
    pl = PlotsBase.@df t begin
        plot(:a, :b)
        plot!(:a, Symbol("a b"))
    end
    @test pl[1][2][:y] == t.var"a b"
    # `^` keeps a symbol, and symbols that are no column stay symbols
    @test (PlotsBase.@df t plot(:a, :b; seriestype = ^(:scatter), color = :red))[1][1][:seriestype] ≡ :scatter
    @test (PlotsBase.@df t plot(:a, :b .* Base.pi))[1][1][:y] ≈ t.b .* π
    # `cols` by index, by name, by range and all of them
    @test (PlotsBase.@df t plot(:a, cols(2)))[1][1][:y] == t.b
    @test labels(PlotsBase.@df t plot(:a, cols([:b, 3]))) == ["b", "a b"]
    @test labels(PlotsBase.@df t plot(cols(1:3))) == ["a", "b", "a b"]
    @test length((PlotsBase.@df t plot(cols())).series_list) == 3
    # matrices of columns are labeled column by column
    @test labels(PlotsBase.@df t plot(:a, [:b Symbol("a b")])) == ["b", "a b"]
    @test labels(PlotsBase.@df t plot(:a, hcat(:b, :a))) == ["b", "a"]
    # as is a vector of columns, but not one of values
    @test labels(PlotsBase.@df t plot(:a, [:b, Symbol("a b")])) == ["b", "a b"]
    @test labels(PlotsBase.@df t plot(:a, [1, 2, 3])) == [""]
    # the groups name the series of a grouped call
    @test labels(PlotsBase.@df t plot(:a, [:b, Symbol("a b")]; g = [1, 1, 2])) == ["1", "1", "2", "2"]
    # curly braces build a named tuple of columns, expressions and variables
    c = 1
    @test (PlotsBase.@df t identity({:a, s = :b, c})) == (a = t.a, s = t.b, c = 1)
    @test only(PlotsBase.@df t identity({2 .* :a})) == 2 .* t.a
    # dotted operators and functions without keyword arguments
    @test (PlotsBase.@df t :a .+ :b) == t.a .+ t.b
    @test (PlotsBase.@df t sum(:a)) == 6
    f(x) = x
    @test (PlotsBase.@df t f(cols([1]))) == reshape(t.a, :, 1)  # the label is dropped for a function without keywords
    @test_throws MethodError PlotsBase.@df t f(:a; k = 1)
    g(x; kw...) = throw(ArgumentError("g"))
    @test_throws ArgumentError PlotsBase.@df t g(:a)
    @test_throws ErrorException("Only tables are supported") PlotsBase.@df 1 plot(:a)
    @test_throws ErrorException PlotsBase.DF.df_helper(:x, :y)
    @test PlotsBase.DF.column_names(Any[(a = 1,)]) == (:a,)
end

@testset "anynan skips arguments that have no NaN" begin
    @test !PlotsBase.Commons.anynan(1, (["a"],))
    @test PlotsBase.Commons.anynan(1, ([NaN], ["a"]))
end

@testset "examples are run with their imports qualified" begin
    @test PlotsBase.replace_module(:(using Foo, Bar)) == :(using PlotsBase.Foo, PlotsBase.Bar)
    @test PlotsBase.replace_module(:(import Foo)) == :(import PlotsBase.Foo)
    @test PlotsBase.replace_module(:(using PlotsBase)) == :(using PlotsBase)
    @test PlotsBase.replace_module(:(import Foo: bar)) == :(import Foo: bar)
    @test PlotsBase.replace_module(:(f(x))) == :(f(x))
    @test PlotsBase.replace_module(1) == 1
    with(:gr) do
        pl = PlotsBase.test_examples(1)
        @test pl isa PlotsBase.Plot && !isempty(pl.series_list)
    end
end

struct UnimplementedBackend <: PlotsBase.AbstractBackend end

@testset "a backend that does not implement its traits says so" begin
    @test_logs (:info, r"backend_name.*not implemented") PlotsBase.backend_name(UnimplementedBackend())
    @test_logs (:info, r"backend_package_name.*not implemented") PlotsBase.backend_package_name(UnimplementedBackend())
end

struct PredicatesOnlyBackend <: PlotsBase.AbstractBackend end
PlotsBase.is_style_supported(::PredicatesOnlyBackend, style::Symbol) = style ≡ :dash

@testset "a backend without supported_* methods or series types (#4440)" begin
    @test PlotsBase.supported_styles(PredicatesOnlyBackend()) == [:dash]
    for f in (:supported_attrs, :supported_seriestypes, :supported_markers, :supported_scales)
        @test isempty(getfield(PlotsBase, f)(UnimplementedBackend()))
    end
    # `markershape = :auto` with no marker to pick from
    @test PlotsBase.Commons.autopick_ignore_none_auto(Symbol[], 1) ≡ :auto
    @test_throws "is_seriestype_supported" RecipesBase.apply_recipe(Dict{Symbol, Any}(), Val{:path}, 1, 2, 3)
end

@testset "_check_installed" begin
    @test_logs (:warn, r"package `NoSuchPackage` is not installed") PlotsBase._check_installed("NoSuchPackage"; warn = false) ≡ nothing
    @test PlotsBase._check_installed(:plotly) isa VersionNumber  # no package to install
    @test PlotsBase._check_installed(:gr) ≡ pkgversion(PlotsBase.extension(:GRExt).GR)
    with(:gr) do
        io = IOBuffer()
        @test_logs (:info, r"selected `PlotsBase` backend: GR") PlotsBase.diagnostics(io)
        @test occursin("RecipesPipeline", String(take!(io)))
    end
    @test all(p -> p ≡ nothing || string(p) in keys(PlotsBase._compat), values(PlotsBase._backend_packages))
end

@testset "a deprecated attribute is warned about" begin
    PlotsBase.Commons._deprecated_attributes[:markersize] = :markersize_new
    try
        @test_logs (:warn, r"`markersize` is deprecated.*`markersize_new`"s) scatter(1:3; markersize = 7)
    finally
        delete!(PlotsBase.Commons._deprecated_attributes, :markersize)
        delete!(PlotsBase._already_warned[backend_name()], :markersize)
    end
end

@testset "plot! without data changes the series (#2054, #2851)" begin
    keys_ = (
        :label, :seriescolor, :linecolor, :fillcolor, :markercolor, :markerstrokecolor,
        :linealpha, :markeralpha, :fillalpha, :markerstrokealpha, :linewidth, :linestyle, :markershape, :markersize,
    )
    attrs(pl) = [s[k] for s in pl.series_list, k in keys_]
    data = [1 3; 2 1; 3 2]
    for kw in (
            (; label = "a"), (; label = ["a" "b"]), (; lab = ["a", "b"]), (; lc = :red), (; c = [:red :blue]),
            (; color = :auto), (; color = :red, m = 8), (; alpha = 0.3, m = :x), (; line = (:dot, 4, :green)),
            (; shape = :auto, msc = :red), (; lw = 3, ls = :auto), (; label = false),
        )
        @test isequal(attrs(plot!(plot(data); kw...)), attrs(plot(data; kw...)))
        @test isequal(attrs(plot!(scatter(data); kw...)), attrs(scatter(data; kw...)))
    end

    pl = plot(data, layout = 2)
    first_label = pl[1][1][:label]
    plot!(pl; label = "s", subplot = 2)
    @test [s[:label] for s in pl.series_list] == [first_label, "s"]

    # what was set apart from the series color stays so
    pl = plot(1:3; lc = :green)
    plot!(pl; color = :red)
    @test pl[1][1][:linecolor] == RGBA(colorant"green")
    @test pl[1][1][:fillcolor] == RGBA(colorant"red")

    # error bars follow the line color, and keep their caps
    pl = plot(1:3; yerror = 0.1)
    caps = pl[1][2][:markershape]
    plot!(pl; lc = :red, m = :square, label = "e")
    @test [s[:linecolor] for s in pl.series_list] == fill(RGBA(colorant"red"), 2)
    @test [s[:markershape] for s in pl.series_list] == [:rect, caps]
    @test [s[:label] for s in pl.series_list] == ["e", ""]

    pl = plot(1:3)
    @test_logs (:warn, r"`seriestype` of a series") plot!(pl; seriestype = :scatter)
    @test pl[1][1][:seriestype] ≡ :path
    @test_logs plot!(plot(); lw = 2)
end
