using PlotsBase, Dates, Test
using PlotsBase.Surfaces: Surface
import GR
gr()
struct Foo{T}
    x::Vector{T}
    y::Vector{T}
end

@recipe function f(foo::Foo)
    xlabel --> "x"
    ylabel --> "y"
    seriestype --> :path
    marker --> :auto
    return foo.x, foo.y
end

x = collect(0.0:10.0)
foo = Foo(x, sin.(x))

@testset "Magic attributes" begin
    @test plot(foo)[1][1][:markershape] ≡ :circle
    @test plot(foo, markershape = :diamond)[1][1][:markershape] ≡ :diamond
    @test plot(foo, marker = :diamond)[1][1][:markershape] ≡ :diamond
    @test (
        @test_logs (:warn, "Skipped marker arg diamond.") plot(
            foo,
            marker = :diamond,
            markershape = :diamond,
        )[1][1][:markershape]
    ) ≡ :diamond

    # a stroke or a brush sets each attribute it holds
    s = plot(1:3; line = PlotsBase.stroke(3, :red, 0.5, :dash), fill = brush(1, :blue, 0.3))[1][1]
    @test (s[:linewidth], s[:linecolor], s[:linealpha], s[:linestyle]) == (3, plot_color(:red), 0.5, :dash)
    @test (s[:fillrange], s[:fillcolor], s[:fillalpha]) == (1, plot_color(:blue), 0.3)
    @test plot(1:3; line = brush(2, :blue, 0.4))[1][1][:fillalpha] == 0.4
    s = plot(1:3; marker = (PlotsBase.stroke(2, :green, 0.4, :dot), brush(7, :red, 0.6)))[1][1]
    @test (s[:markerstrokewidth], s[:markerstrokealpha], s[:markerstrokestyle]) == (2, 0.4, :dot)
    @test (s[:markersize], s[:markercolor], s[:markeralpha]) == (7, plot_color(:red), 0.6)
    ax = plot(1:3; grid = PlotsBase.stroke(2, :red, 0.3, :dot), minorgrid = (:dash, 0.4, 3, :blue))[1][:xaxis]
    @test (ax[:gridlinewidth], ax[:foreground_color_grid], ax[:gridalpha], ax[:gridstyle]) == (2, plot_color(:red), 0.3, :dot)
    @test (ax[:minorgrid], ax[:minorgridstyle], ax[:minorgridalpha], ax[:minorgridlinewidth]) == (true, :dash, 0.4, 3)
    @test ax[:foreground_color_minor_grid] == plot_color(:blue)
    ax = plot(1:3; minorgrid = PlotsBase.stroke(2, :red, 0.3, :dot))[1][:xaxis]
    @test (ax[:minorgrid], ax[:minorgridlinewidth], ax[:minorgridalpha], ax[:minorgridstyle]) == (true, 2, 0.3, :dot)
    sp = plot(1:3; titlefont = (:left, :top, 12, 45.0, :red, "Helvetica"))[1]
    @test (sp[:title_font_halign], sp[:title_font_valign], sp[:title_font_size]) == (:left, :top, 12)
    @test (sp[:title_font_rotation], plot_color(sp[:title_font_color]), sp[:title_font_family]) == (45.0, plot_color(:red), "Helvetica")
    sp = plot(1:3; titlefont = (:center, RGB(0, 0, 1)))[1]
    @test (sp[:title_font_halign], sp[:title_font_valign], sp[:title_font_color]) == (:hcenter, :vcenter, RGB(0, 0, 1))
    @test_logs (:warn, r"Skipped font arg") plot(1:3; titlefont = [1])
    p = plot(1:3; title = text("T", 12, :left, :red), ylabel = text("Y", 20), guide = text("G"), plot_title = text("P", 18))
    sp = p[1]
    @test sp[:title] == "T" && p[:plot_title] == "P" && sp[:yaxis][:guide] == "Y" && sp[:xaxis][:guide] == "G"
    @test (sp[:title_font_size], sp[:title_font_halign], sp[:title_font_color]) == (12, :left, colorant"red")
    @test sp[:yaxis][:guide_font_size] == 20 && sp[:xaxis][:guide_font_size] == 11 && p[:plot_title_font_size] == 18
    @test plot(1:3; title = text("T", 12), title_font_size = 9)[1][:title_font_size] == 9
    @test occursin("#ff0000", sprint(show, MIME("image/svg+xml"), plot(1:3; title = text("T", 12, :red), xlabel = text("X", 10))))
    p = plot(rand(10, 3); layout = 3, title = ["x" text("b", 20, :blue) text("c", :left)], xlabel = [text("X", 15) "q" "r"])
    @test [sp[:title] for sp in p.subplots] == ["x", "b", "c"]
    @test [sp[:title_font_size] for sp in p.subplots] == [14, 20, 14]
    @test [sp[:title_font_color] for sp in p.subplots][2] == colorant"blue"
    @test [sp[:title_font_halign] for sp in p.subplots][3] == :left
    @test [sp[:xaxis][:guide] for sp in p.subplots] == ["X", "q", "r"]
    @test [sp[:xaxis][:guide_font_size] for sp in p.subplots] == [15, 11, 11]
    p = plot(rand(10, 2); layout = 2, title = permutedims([text("a", :red), text("b")]))
    @test [sp[:title] for sp in p.subplots] == ["a", "b"] && p[1][:title_font_color] == colorant"red"
    p = plot(rand(10, 2); layout = 2, title = ['a' 'b'], xlabel = 'x', plot_title = 'p')
    @test [sp[:title] for sp in p.subplots[1:2]] == ["a", "b"] && p[:plot_title] == "p"
    @test p[1][:xaxis][:guide] ≡ "x"
    p = plot(rand(10, 2); layout = 2, title = [:a :b], xlabel = :x, plot_title = :p)
    @test [sp[:title] for sp in p.subplots[1:2]] == ["a", "b"] && p[:plot_title] == "p"
    @test p[1][:xaxis][:guide] ≡ "x"
    # values that do not iterate, as a `CategoricalValue`
    lv = VersionNumber.(1:2)
    p = plot(rand(10, 2); layout = 2, title = reshape(lv, 1, :), xlabel = lv[1], plot_title = lv[2])
    @test [sp[:title] for sp in p.subplots[1:2]] == ["1.0.0", "2.0.0"] && p[:plot_title] == "2.0.0"
    @test p[1][:xaxis][:guide] ≡ "1.0.0"
    p = plot(1:3; title = nothing, plot_title = nothing, xlabel = nothing)
    @test p[1][:title] == "" && p[:plot_title] == "" && p[1][:xaxis][:guide] ≡ nothing
    @test plot(1:3; title = 7)[1][:title] ≡ 7
    p = plot(1:3; guide = (x = "a", y = "b"))
    @test (p[1][:xaxis][:guide], p[1][:yaxis][:guide]) == ("a", "b")
    @test_logs (:warn, "Skipped minorgrid arg foo.") plot(1:3; minorgrid = :foo)
end

@testset "Subplot Attributes" begin
    let pl = plot(rand(4, 4), layout = 2)
        @test pl[1].primary_series_count == 2
    end
end

@testset "Series Attributes" begin
    pl = plot([[1, 2, 3], [2, 3, 4]], lw = 5, label = :auto)
    @test hline!(deepcopy(pl), [1.75], label = :auto)[1].series_list[3][:label] ==
        hline!(deepcopy(pl), [1.75], z_order = :front, label = :auto)[1].series_list[3][:label] ==
        "y3"
    @test hline!(deepcopy(pl), [1.75], z_order = :back, label = :auto)[1].series_list[1][:label] ==
        "y3"
    @test hline!(deepcopy(pl), [1.75], z_order = 2, label = :auto)[1].series_list[2][:label] ==
        "y3"
    sp = pl[1]
    @test isempty(sp[1][:extra_kwargs])
    @test sp[2][:series_index] == 2
    @test sp[1][:seriescolor] == cgrad(default(:palette))[1]
    @test sp[2][:seriescolor] == cgrad(default(:palette))[2]

    # github.com/JuliaPlots/Plots.jl/issues/5005
    pl = plot(rand(3, 5), markershape = :auto, linestyle = :auto)
    @test getindex.(pl.series_list, :markershape) == [:circle, :rect, :diamond, :hexagon, :cross]
    @test getindex.(pl.series_list, :linestyle) == [:solid, :dash, :dot, :dashdot, :dashdotdot]
end

@testset "Extra keyword arguments" begin
    # warns on a keyword that neither Plots nor GR uses
    @test_logs (:warn, r"unknown_kwarg is neither an attribute") plot(1:2, unknown_kwarg = 1)
    @test_logs plot(1:2, nx = 2)
    # not on the internal keys `lens!` copies along with a series
    @test_logs lens!(plot(1:3), [1, 2], [1, 2], inset = (1, bbox(0.5, 0.5, 0.3, 0.3)))
end

@testset "Axis Attributes" begin
    pl = @test_nowarn plot(; tick_font = font(10, "Times"))
    for axis in (:xaxis, :yaxis, :zaxis)
        @test pl[1][axis][:tick_font_size] == 10
        @test pl[1][axis][:tick_font_family] == "Times"
    end
end

@testset "Font sizes in lengths" begin
    # a length is taken in points (#4350)
    pt, mm = PlotsBase.pt, PlotsBase.mm
    pl = plot(1:3; title = "t", titlefontsize = 20pt, guidefontsize = 10pt, tickfontsize = 4mm, legendfontsize = 12pt, plot_title = "p", plot_titlefontsize = 14pt, colorbar_titlefontsize = 11pt)
    sp = pl[1]
    @test sp[:title_font_size] == 20
    @test sp[:xaxis][:guide_font_size] == sp[:yaxis][:guide_font_size] == 10
    @test sp[:xaxis][:tick_font_size] == 11
    @test sp[:legend_font_size] == 12
    @test pl[:plot_title_font_size] == 14
    @test sp[:colorbar_title_font_size] == 11
    @test plot(1:3; titlefontsize = [20pt 10pt])[1][:title_font_size] == 20
    @test font(10pt).pointsize == font(pointsize = 10pt).pointsize == 10
    @test PlotsBase.prepare_output(pl) ≡ nothing
end

@testset "Plotting Plots" begin
    pl = @test_nowarn plot(rand(3, 3))
    @test plot(pl, plot_title = "Test")[:plot_title] == "Test"
    @test plot(pl, title = "Test")[1][:title] == "Test"
    @test plot(pl, xtick_font_size = 1)[1][:xaxis][:tick_font_size] == 1
    @test plot(pl, label = "Test")[1][1][:label] == "Test"
    @test plot(pl, label = "Test")[1][2][:label] == "Test"
    @test plot(pl, label = "Test")[1][3][:label] == "Test"
end

@testset "Permute recipes" begin
    pl1 = bar(["a", "b", "c"], [1, 2, 3])
    pl2 = bar(["a", "b", "c"], [1, 2, 3], permute = (:x, :y))
    @test xticks(pl2) == yticks(pl1)
    @test yticks(pl2) == xticks(pl1)
    @test filter(isfinite, pl1[1][1][:x]) == filter(isfinite, pl2[1][1][:y])
    @test filter(isfinite, pl1[1][1][:y]) == filter(isfinite, pl2[1][1][:x])
    # and the same limits, github.com/JuliaPlots/Plots.jl/issues/5009
    function swapped(f)
        a, b = f(), f(permute = (:x, :y))
        return xlims(b) == ylims(a) && ylims(b) == xlims(a)
    end
    @test swapped((; kw...) -> bar(["a", "b", "c"], [1, 2, 3]; kw...))
    @test swapped((; kw...) -> histogram([1, 2, 2, 3, 3, 3]; kw...))
    @test swapped((; kw...) -> bar([1, 2, 3], [1, 10, 100]; yscale = :log10, kw...))
    @test swapped((; kw...) -> histogram(10 .^ range(0, 3, length = 100); xscale = :log10, kw...))
end

@testset "the formatter of a type recipe follows its data under permute" begin
    dates = [Date(2022, 1, 1), Date(2023, 1, 1), Date(2022, 3, 1)]
    labels(pl, letter) = PlotsBase.get_ticks(pl[1], pl[1][Symbol(letter, :axis)])[2]
    isdate(l) = occursin(r"^\d{4}-\d\d-\d\d", l) && !startswith(l, "0")
    for data in (dates, DateTime.(dates))
        pl = plot(1:3, data; permute = (:x, :y))
        @test all(isdate, labels(pl, :x)) && labels(pl, :y) == labels(plot(1:3, data), :x)
        pl = plot(data, 1:3; permute = (:x, :y))
        @test all(isdate, labels(pl, :y)) && labels(pl, :x) == labels(plot(data, 1:3), :y)
    end
    # a type on each axis
    times = [Time(1), Time(2), Time(3)]
    pl, ref = plot(dates, times; permute = (:x, :y)), plot(dates, times)
    @test labels(pl, :x) == labels(ref, :y) && labels(pl, :y) == labels(ref, :x)

    names = ["design", "build", "test"]
    pl = bar(1:3, dates; fillrange = dates .- Day(100), permute = (:x, :y), xticks = (1:3, names))
    @test all(isdate, labels(pl, :x)) && labels(pl, :y) == names
    pl = plot(1:3, dates; permute = (:x, :y))
    plot!(pl, 1:3, dates .- Day(100); permute = (:x, :y))
    @test all(isdate, labels(pl, :x)) && !any(isdate, labels(pl, :y))

    # a formatter of the user is permuted as before, and is called with the dates
    pl = plot(1:3, dates; yformatter = d -> "f $d", permute = (:x, :y))
    @test all(startswith("f 20"), labels(pl, :x)) && !any(startswith("f"), labels(pl, :y))
end

@testset "a later permuted series keeps the axis attributes of the other letter" begin
    pl = bar(1:3; permute = (:x, :y), yflip = true, xlabel = "a")
    @test (pl[1][:xaxis][:guide], pl[1][:yaxis][:guide]) == ("", "a")
    bar!(pl, 1:3; permute = (:x, :y), xflip = true, ylabel = "b")
    xa, ya = pl[1][:xaxis], pl[1][:yaxis]
    @test xa[:flip] && ya[:flip]
    @test (xa[:guide], ya[:guide]) == ("b", "a")
end

@testset "Permuted fill" begin
    # the fill of a permuted path is a shape between the line and its fillrange, #2702
    x, y = 1:4, [1.0, 3.0, 2.0, 4.0]
    fill, line = plot(x, y; ribbon = (0.5, 1), permute = (:x, :y))[1].series_list
    @test fill[:seriestype] ≡ :shape && !fill[:primary] && fill[:linewidth] == 0 && fill[:fillrange] ≡ nothing
    @test fill[:x] == [y .- 0.5; reverse(y .+ 1)] && fill[:y] == [x; reverse(x)]
    @test line[:seriestype] ≡ :path && line[:fillrange] ≡ nothing && line[:x] == y && line[:y] == x
    @test fill[:fillcolor] == line[:linecolor] && fill[:fillalpha] == 0.5

    fill, line = plot(x, y; fillrange = 0, permute = (:y, :x))[1].series_list
    @test fill[:x] == [y; zeros(4)] && fill[:y] == [x; reverse(x)]
    @test line[:fillrange] ≡ nothing

    fill, line = plot(1:5, [1.0, 2, NaN, 4, 5]; ribbon = 1, permute = (:x, :y))[1].series_list
    @test count(isnan, fill[:x]) == 1 && count(isnan, fill[:y]) == 1

    # other permutations and series without a fill are left alone
    @test length(plot(x, y; ribbon = 1, permute = (:x, :z))[1].series_list) == 1
    @test length(plot(x, y; permute = (:x, :y))[1].series_list) == 1
end

@testset "@add_attributes" begin
    Font = PlotsBase.Font
    PlotsBase.@add_attributes subplot struct Legend
        background_color = :match
        foreground_color = :match
        position = :best
        title = nothing
        font::Font = font(8)
        title_font::Font = font(11)
        column = 1
    end :match = (
        :legend_font_family,
        :legend_font_color,
        :legend_font_weight,
        :legend_title_font_family,
        :legend_title_font_color,
        :legend_title_font_weight,
    )
    @test true
end

@testset "aspect_ratio" begin
    fn = tempname()
    for aspect_ratio in (1, 1.0, 1 // 10, :auto, :none, true)
        @test_nowarn png(plot(1:2; aspect_ratio), fn)
    end
    @test_throws ArgumentError png(plot(1:2; aspect_ratio = :invalid_ar), fn)
end

@testset "aliases" begin
    @test :legend in PlotsBase.Commons.aliases(:legend_position)
    PlotsBase.Commons.add_non_underscore_aliases!(PlotsBase.Commons._typeAliases)
    PlotsBase.Commons.add_axes_aliases(:ticks, :tick)
end

@userplot MatrixHeatmap

@recipe function f(A::MatrixHeatmap)
    mat = A.args[1]
    margin --> (0, :mm)
    seriestype := :heatmap
    x := axes(mat, 2)
    y := axes(mat, 1)
    z := Surface(mat)
    ()
end

@testset "warn_on_unsupported" begin
    # given to a plot, it holds for its series too
    delete!(get!(Set{Symbol}, PlotsBase._already_warned, :gr), :hover)
    @test_logs plot(1:2, hover = ["a", "b"], warn_on_unsupported = false)
    @test_logs (:warn, r"hover not supported") plot(1:2, hover = ["a", "b"])
end

@testset "unknown keyword starting with an axis letter" begin
    @test ismissing(PlotsBase.default(:xribbon))
    @test_logs (:warn, r"xribbon is neither an attribute") plot(1:2, xribbon = 1)
end

@testset "margin" begin
    # github.com/JuliaPlots/Plots.jl/issues/4522
    @test show(devnull, matrixheatmap(reshape(1:12, 3, 4))) isa Nothing
end

@testset "palette as a string" begin
    @test plot(1:3; palette = "seaborn_colorblind")[1][:color_palette] ==
        plot(1:3; palette = :seaborn_colorblind)[1][:color_palette]
end

@testset "Formatters" begin
    ts = range(DateTime(today()), step = Hour(1), length = 24)
    p1 = plot(ts, 100randn(24))
    vline!(p1, [now()])
    @test p1[1][:yaxis][:formatter] ≡ :auto
    @test p1[1][:xaxis][:formatter] == PlotsBase.datetimeformatter
    p2 = plot(rand(4) .* 10^6, rand(4) .* 10^6, xformatter = :plain, yformatter = :plain)
    vline!(p2, [10^6])
    @test p2[1][:yaxis][:formatter] ≡ :plain
    @test p2[1][:xaxis][:formatter] ≡ :plain
    p3 = plot(rand(4) .* 10^6, rand(4) .* 10^6, yformatter = :plain)
    vline!(p3, [10^6], xformatter = :plain)
    @test p3[1][:yaxis][:formatter] ≡ :plain
    @test p3[1][:xaxis][:formatter] ≡ :plain
    # a function labels the categories of a discrete axis too, github.com/JuliaPlots/Plots.jl/issues/4817
    labels(pl) = last(PlotsBase.get_ticks(pl[1], pl[1][:xaxis]))
    @test labels(plot(["a", "b"], 1:2, xformatter = uppercase)) == ["A", "B"]
    @test labels(plot(["a", "b"], 1:2)) == ["a", "b"]
end

@testset "plotattr" begin
    printed(attr) = mktemp() do path, io
        redirect_stdout(() -> plotattr(attr), io)
        close(io)
        read(path, String)
    end

    # a lettered axis attribute is documented under its unlettered name
    for (attr, canonical) in (
            "xlims" => "lims",
            "ylabel" => "guide",
            "xticks" => "ticks",
            "x_ticks" => "ticks",
            "zscale" => "scale",
            "xtickfontsize" => "tick_font_size",
        )
        out = printed(attr)
        @test startswith(out, ":$canonical\n")
        @test occursin("`Axis` attribute", out)
    end
    @test printed("lims") == printed("xlims")
    @test startswith(printed("linewidth"), ":linewidth\n")
    @test_throws ErrorException printed("nothere")

    # every attribute has a description (#5648)
    defaults = (:_series_defaults, :_plot_defaults, :_subplot_defaults, :_axis_defaults)
    attrs = union((keys(getproperty(PlotsBase.Commons, d)) for d in defaults)...)
    @test isempty(setdiff(attrs, keys(PlotsBase._arg_desc)))
    @test startswith(printed("plot_title_font_size"), ":plot_title_font_size\n")

    # magic arguments list what they set (#676)
    for (attr, canonical) in (
            "marker" => "marker",
            "m" => "marker",
            "l" => "line",
            "xaxis" => "axis",
            "ytickfont" => "tick_font",
        )
        @test startswith(printed(attr), ":$canonical\n\nMagic argument")
    end
    @test occursin("`markershape::", printed("marker"))
    @test occursin("`Series` attribute.", printed("marker"))
    @test occursin("`Subplot` attribute.", printed("titlefont"))
    @test occursin("`Plot` attribute.", printed("plot_titlefont"))
    @test occursin("single axis", printed("xaxis"))

    # series types print the docstring of their shorthand
    @test occursin("Make a scatter plot", printed("scatter"))
    @test startswith(printed("hist"), ":histogram series type")
    @test startswith(printed("path"), ":path series type")

    searched(pattern) = mktemp() do path, io
        redirect_stdout(() -> plotattr(search = pattern), io)
        close(io)
        read(path, String)
    end
    # by name, description and regular expression
    @test occursin("`linewidth::", searched("linewidth"))
    @test occursin("`lims::", searched("force AXIS limits"))
    @test occursin("`lims::", searched(r"^Force .* limits"))
    @test !occursin("`lims::", searched(r"force axis limits"))
    @test occursin("plotattr(\"marker\")", searched("marker"))
    @test searched("nothere") == "No attribute matches \"nothere\".\n"
end

@testset "userplot! on a subplot" begin
    # github.com/JuliaPlots/Plots.jl/issues/4898
    pl = plot(layout = (2, 1))
    matrixheatmap!(pl[1], reshape(1:12, 3, 4))
    @test length(pl[1].series_list) == 1
    @test isempty(pl[2].series_list)
end

@testset "`line_z` colors with the `seriescolor` gradient when `linecolor` is not one" begin
    pl = plot(0:10; line_z = 0:10, c = :blues, lc = :blue)
    @test pl[1][1][:linecolor] == cgrad(:blues)
    pl = plot(0:10; marker_z = 0:10, c = :blues, mc = :blue, seriestype = :scatter)
    @test pl[1][1][:markercolor] == cgrad(:blues)
end

@testset "`marker_z` gives one value per point (#4077)" begin
    @test_throws "`marker_z` has 4 values for 3 points" scatter(1:3, 4:6; marker_z = 1:4)
    @test_throws "`marker_z` has 2 values for 3 points" scatter(1:3, 4:6; marker_z = 1:2)
    @test scatter(1:3, 4:6; marker_z = 1:3)[1][1][:marker_z] == 1:3
    # as a recipe sets it for a line next to its markers
    @test plot(1:3; marker_z = 1:2, markershape = :none)[1][1][:markershape] ≡ :none
    pl = scatter(1:3, [4, 6, 5]; marker_z = 1:3, smooth = true)
    @test pl[1][2][:marker_z] ≡ nothing
    @test pl[1][2][:markershape] ≡ :none
end

@testset "`line_z` and `fill_z` give at most one value per point (#4596)" begin
    @test_throws "`line_z` has 4 values for 3 points" plot(1:3; line_z = 1:4)
    @test_throws "`fill_z` has 4 values for 3 points" bar(1:3; fill_z = 1:4)
    @test plot(Shape(Float64[], Float64[]); fill_z = [1]) isa Plot
    # per point, or per segment or shape
    @test plot(1:3; line_z = 1:3)[1][1][:line_z] == 1:3
    @test plot(1:3; line_z = 1:2)[1][1][:line_z] == 1:2
    # series types whose values are not counted by the points
    @test histogram([1, 2]; bins = 0:4, fill_z = 1:4) isa PlotsBase.Plot
end

struct CountingVector <: AbstractVector{Float64}
    values::Vector{Float64}
    reads::Base.RefValue{Int}
end
Base.size(v::CountingVector) = size(v.values)
Base.getindex(v::CountingVector, i::Int) = (v.reads[] += 1; v.values[i])

@testset "`fill_z` per corner reads the shapes a few times, not once per shape" begin
    n = 200
    shapes() = plot([Shape([i, i + 1, i + 1, i], [0, 0, 1, 1]) for i in 1:n]; fill_z = permutedims(collect(1:4n)), legend = false)
    svg(pl) = replace(sprint(show, MIME("image/svg+xml"), pl), r"clip\d+" => "clip")
    pl = shapes()
    reads = Ref(0)
    pl[1][1][:x] = CountingVector(pl[1][1][:x], reads)
    before = svg(pl)
    @test reads[] < 50length(pl[1][1][:x])
    # the colors follow data changed in place for the next output
    reverse!(pl[1][1][:fill_z])
    fresh = shapes()
    reverse!(fresh[1][1][:fill_z])
    @test svg(pl) == svg(fresh) != before
end

@testset "line, fill and legend shorthands" begin
    @test plot(1:3; line = arrow())[1][1][:arrow] isa PlotsBase.Arrow
    @test plot(1:3; line = :arrow)[1][1][:arrow] isa PlotsBase.Arrow
    @test plot(1:3; line = (:auto, 2))[1][1][:linewidth] == 2
    @test plot(1:3; fill = sin)[1][1][:fillrange] ≈ sin.(1:3)
    @test plot(1:3; fill = (0, 0.3))[1][1][:fillalpha] == 0.3
    @test plot(1:3; legend = :yes)[1][:legend_position] ≡ :best
    @test plot(1:3; legend = (:yes, :no))[1][:legend_position] == (:best, :none)
    @test plot(1:3; legend = (at = (0.5, 0.5), anchor = "north"))[1][:legend_position] ==
        (at = (0.5, 0.5), anchor = "north")
    @test scatter(1:3; marker_z = 1:3, markercolor = palette(:tab10), markeralpha = 0.5)[1][1][:markercolor] isa
        PlotsBase.PlotUtils.CategoricalColorGradient
    @test_throws "unsupported symbol foo" plot(1:3; label = :foo)
    @test_throws "Unknown key" default(:foo_unknown_key, 1)
end

@testset "a vector of labels gives each series its own (#996)" begin
    labels(pl) = [s[:label] for s in pl.series_list]
    @test labels(plot([x -> sin(x + i) for i in 1:3]; label = ["a", "b", "c"])) == ["a", "b", "c"]
    @test labels(plot(rand(3, 2); label = ["a", "b"])) == labels(plot(rand(3, 2); label = ["a" "b"])) == ["a", "b"]
end

@testset "markers at every n-th point of a path (#2523)" begin
    x = range(0, 1, 21)
    line, marks = plot(x, x .^ 2; marker = :circle, markevery = 5).series_list
    @test line[:markershape] ≡ :none && line[:legend_markershape] ≡ :circle && line[:primary]
    @test marks[:seriestype] ≡ :scatter && marks[:x] == x[1:5:21] && !marks[:primary]
    @test plot(x, x; marker = :circle, markevery = [1, 21]).series_list[2][:y] == [0, 1]
    @test length(plot(x, x; markevery = 5).series_list) == 1  # nothing to mark
end

@testset "markershape = :auto cycles through marker_palette (#1509)" begin
    shapes(pl) = [s[:markershape] for s in pl.series_list]
    @test shapes(plot(rand(3, 3); markershape = :auto, marker_palette = [:rect, :utriangle])) == [:rect, :utriangle, :rect]
    @test shapes(plot(rand(3, 2); markershape = :auto)) == [:circle, :rect]
end

@testset "a scatter without markers (#994)" begin
    @test scatter(1:3; markershape = :none)[1][1][:markershape] ≡ :none
    @test scatter(1:3; marker = :none)[1][1][:markershape] ≡ :none
    @test scatter(1:3)[1][1][:markershape] ≡ :circle
    @test scatter(1:3; m = 10)[1][1][:markershape] ≡ :circle
end

@recipe function f(::Type{Val{:testscatter}}, x, y, z)
    seriestype := :scatter
    return ()
end

@testset "a series recipe giving a scatter draws markers" begin
    with(:gr) do
        @test plot(1:3; seriestype = :testscatter)[1][1][:markershape] ≡ :circle
        @test plot(1:3; seriestype = :testscatter, markershape = :none)[1][1][:markershape] ≡ :none
    end
end

@testset "arguments that are not understood are skipped with a warning" begin
    @test_logs (:warn, "Skipped line arg bogus.") plot(1:3; line = :bogus)
    @test_logs (:warn, "Skipped grid arg foo.") plot(1:3; grid = :foo)
    @test_logs (:warn, r"Skipped .*axis arg notacolor") plot(1:3; xaxis = :notacolor)
    @test_logs (:warn, r"lims should be a Tuple") plot(1:3; xlims = 0:3)
    @test_logs (:error, r"Wrong type Symbol for attribute z_order") plot(1:3; z_order = :foo)
    pl = plot(1:3)
    @test_logs (:warn, "unused key foo in subplot attr") PlotsBase.attr!(pl[1]; foo = 1)
    @test PlotsBase.Commons.handle_colors!(PlotsBase.KW(), :auto, :linecolor)
end

@testset "an axis takes a font for its ticks and guide" begin
    pl = plot(1:3; xaxis = font(13))
    @test pl[1][:xaxis][:tick_font_size] == pl[1][:xaxis][:guide_font_size] == 13
    @test pl[1][:yaxis][:tick_font_size] != 13
end

@testset "a function of the points as `line_z`, and keywords for a vector of subplots" begin
    @test plot(1:3, 4:6; line_z = (x, y) -> x + y)[1][1][:line_z] == [5, 7, 9]
    @test plot(1:3, 4:6, 7:9; line_z = (x, y, z) -> x + y + z)[1][1][:line_z] == [12, 15, 18]
    pl = plot([1:3, 1:3]; layout = 2, subplot = [1, 2], legend = [:left, :right], xlims = [(0, 1), (0, 2)], xscale = [:log10, :identity])
    @test [sp[:legend_position] for sp in pl.subplots] == [:left, :right]
    @test [sp[:xaxis][:lims] for sp in pl.subplots] == [(0, 1), (0, 2)]
    @test [sp[:xaxis][:scale] for sp in pl.subplots] == [:log10, :identity]
    pl = plot([1:3, 1:3]; layout = 2, subplot = [1, 2], flip = [true, false])
    @test [sp[:xaxis][:flip] for sp in pl.subplots] == [true, false]
end

@testset "an inset in a subplot given by its label" begin
    pl = plot(1:3; layout = @layout([a b]), inset_subplots = [(:a, bbox(0.5, 0.5, 0.4, 0.4))])
    @test length(pl.subplots) == 3 && pl.subplots[3].parent ≡ pl.spmap[:a]
end

@testset "markers of hline and vline turn with the axes of a permuted plot" begin
    @test plot(1:3; marker = :hline, permute = (:x, :y))[1][1][:markershape] ≡ :vline
    @test plot(1:3; marker = :vline, permute = (:y, :x))[1][1][:markershape] ≡ :hline
    @test plot(1:3; marker = :vline, permute = (:x, :z))[1][1][:markershape] ≡ :vline
end

@testset "a matrix z is transposed when x and y are permuted" begin
    P = (:x, :y)
    # square, where the cells were silently left in place
    q, a = [1 2; 3 4], [0.2 0.4; 0.6 0.8]
    s = heatmap(q; alpha = a, permute = P)[1][1]
    @test s[:z].surf == q' && s[:fillalpha] == a'
    x, y, z = 1:3, 1:2, [1 2 3; 4 5 6]
    for f in (heatmap, contour, contourf, surface, wireframe), data in (z, Surface(z))
        s = f(x, y, data; permute = P)[1][1]
        @test s[:x] == y && s[:y] == x && s[:z].surf == z'
    end
    @test z == [1 2 3; 4 5 6]
    @test heatmap(z; permute = (:y, :x))[1][1][:z].surf == z'
    s = heatmap([0, 1, 3, 7], [0, 2, 3], z; permute = P)[1][1]
    @test s[:x] == [0, 2, 3] && s[:y] == [0, 1, 3, 7] && s[:z].surf == z'
    s = heatmap(["a", "b", "c"], ["p", "q"], z; permute = P)[1][1]
    @test s[:z].surf == z'
    a = [0.2 0.5 1.0; 1.0 0.5 0.2]
    @test heatmap(x, y, z; alpha = a, permute = P)[1][1][:fillalpha] == a'
    @test surface(x, y, z; fill_z = 10z, permute = P)[1][1][:fill_z].surf == 10z'
    # counts in 3 bins of x and 2 of y
    h(; kw...) = histogram2d([1, 1, 2, 5], [1, 2, 2, 1]; bins = (0:2:6, 0:2:4), kw...)[1][1][:z].surf
    @test isequal(h(permute = P), permutedims(h()))
    img = [RGB(1, 0, 0) RGB(0, 1, 0) RGB(0, 0, 1); RGB(0, 0, 0) RGB(1, 1, 1) RGB(1, 1, 0)]
    @test plot(img; permute = P)[1][1][:z].surf == permutedims(img)
    # matrices of a grid and a point per value of z keep their order
    X, Y = [1.0 2 3; 1 2 3], [1.0 1 1; 2 2 2]
    s = surface(X, Y, X .+ 10Y; permute = P)[1][1]
    @test s[:x].surf == Y && s[:y].surf == X && s[:z].surf == X .+ 10Y
    s = surface(vec(X), vec(Y), Surface(z); permute = P)[1][1]
    @test s[:z].surf == z
end

@testset "a surface of numbers typed as Any is converted to floats" begin
    z = surface(1:2, 1:2, RecipesPipeline.Surface(Any[1 2; 3 4]))[1][1][:z]
    @test z.surf isa Matrix{Float64}
end

@testset "bars reach the backend with their width and extent on a backend that draws them" begin
    with(:none) do
        pl = bar([1, 2, 4])
        @test pl[1][1][:seriestype] ≡ :bar && pl[1][1][:bar_width] ≈ 0.8
        @test PlotsBase.xlims(pl)[1] < 1 - 0.4 + 0.1 && PlotsBase.xlims(pl)[2] > 3
        @test PlotsBase.ylims(pl)[1] ≤ 0
        pl = bar([1, 2, 4]; permute = (:x, :y))
        @test PlotsBase.xlims(pl)[2] ≥ 4 && PlotsBase.ylims(pl)[2] ≥ 3
    end
end

@testset "`scaling` takes a positive factor per category (#2811)" begin
    for s in ((font = 2,), (fonts = 0,), (lines = -1,), (markers = "2",), (fonts = true,), (lines = Inf,), 2)
        @test_throws "`scaling` takes positive numbers" plot(1:3; scaling = s)
    end
    pl = plot(1:3; scaling = (lines = 2,))
    plot!(pl; scaling = (fonts = 2,))
    @test pl[:scaling] == (fonts = 2,)
    # combined plots take the value of the first one, as for `thickness_scaling`
    @test plot(pl, plot(1:3; scaling = (lines = 3,)))[:scaling] == (fonts = 2,)

    sp = plot(1:3; title = "t", xguide = "x", scaling = (fonts = 2, lines = 3, markers = 4))[1]
    plain = plot(1:3; title = "t", xguide = "x")[1]
    @test PlotsBase.title_padding(sp) > PlotsBase.title_padding(plain)
    @test PlotsBase.guide_padding(sp[:xaxis]) == 2PlotsBase.guide_padding(plain[:xaxis])
    @test PlotsBase.tick_padding(sp, sp[:xaxis]).value ≈ 2PlotsBase.tick_padding(plain, plain[:xaxis]).value

    # saving a plot twice gives the same picture
    pl = scatter(1:3; title = "t", scaling = (fonts = 1.5, lines = 2, markers = 1.5))
    a, b = tempname() * ".png", tempname() * ".png"
    png(pl, a)
    png(pl, b)
    @test read(a) == read(b)
end

@testset "`extra_kwargs` takes named tuples" begin
    extra_kwargs = Dict(:plot => (; a = 1), :subplot => (; b = 2), :series => (; c = 3))
    pl = plot(1:3; extra_kwargs)
    @test pl[:extra_plot_kwargs] == Dict(:a => 1)
    @test pl[1][:extra_kwargs] == Dict(:b => 2)
    @test pl[1][1][:extra_kwargs][:c] == 3
    plot!(pl, 1:3; extra_kwargs = Dict(:subplot => (; d = 4)))
    @test pl[1][:extra_kwargs] == Dict(:b => 2, :d => 4)
end
