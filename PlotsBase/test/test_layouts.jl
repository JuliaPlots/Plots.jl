@testset "Plotting plots" begin
    pl = @test_nowarn plot(plot(1:2), plot(1:2, size = (1_200, 400)))
    @test pl[:size] == (1_200, 400)
    pl = @test_nowarn plot(plot(1:2), plot(1:2), size = (1_200, 400))
    @test pl[:size] == (1_200, 400)
    # a size in lengths is taken in pixels (#3788)
    pl = plot(1:2; size = (7PlotsBase.cm, 4PlotsBase.cm))
    @test pl[:size] == (276, 157)
    @test PlotsBase.prepare_output(pl) ≡ nothing
end

@testset "Subplot slicing" begin
    pl = @test_nowarn plot(
        rand(4, 8),
        layout = 4,
        yscale = [:identity :identity :log10 :log10],
    )
    @test pl[1][:yaxis][:scale] ≡ :identity
    @test pl[2][:yaxis][:scale] ≡ :identity
    @test pl[3][:yaxis][:scale] ≡ :log10
    @test pl[4][:yaxis][:scale] ≡ :log10
end

@testset "a grid size with a `:` fits the series" begin
    for (layout, grid) in (((2, :), (2, 3)), ((:, 2), (3, 2)))
        pl = plot(rand(3, 5); layout)
        @test size(pl.layout.grid) == grid && length(pl.subplots) == 5
        @test all(sp -> length(sp.series_list) == 1, pl.subplots)
    end
end

@testset "layout order (#2047)" begin
    column(f) = with(f, PlotsBase.LAYOUT_ORDER => :column)
    # the number of the subplot in each cell, 0 for a cell without one
    function cells(l, pl)
        l = PlotsBase.unwrap_cell(l)
        l isa PlotsBase.GridLayout && return map(c -> cells(c, pl), l.grid)
        return something(findfirst(sp -> sp ≡ l, pl.subplots), 0)
    end
    cells(pl) = cells(pl.layout, pl)

    for (layout, n, row, col) in (
            (4, 4, [1 2; 3 4], [1 3; 2 4]),
            ((2, 2), 4, [1 2; 3 4], [1 3; 2 4]),
            (5, 5, [1 2 3; 4 5 0], [1 3 5; 2 4 0]),
            ((2, :), 6, [1 2 3; 4 5 6], [1 3 5; 2 4 6]),
            (grid(2, 2), 4, [1 2; 3 4], [1 3; 2 4]),
            ((@layout [a _; b c]), 3, [1 0; 2 3], [1 0; 2 3]),
            ((@layout [_ a; b c]), 3, [0 1; 2 3], [0 2; 1 3]),
        )
        @test cells(plot(rand(3, n); layout)) == row
        pl = column(() -> plot(rand(3, n); layout))
        @test cells(pl) == col
        @test all(i -> pl[i][1][:series_plotindex] == i, 1:n)
    end

    # nested grids are numbered column by column at every level
    pl = column(() -> plot(rand(3, 8); layout = @layout [grid(2, 2) a; b c d]))
    @test cells(pl) == reshape(Any[permutedims(Any[[1 3; 2 4], 5]), [6 7 8]], 2, 1)

    # a row and a column mean the same cell in both orders
    pl = column(() -> plot(rand(3, 4); layout = (2, 2)))
    @test pl[1, 2] ≡ pl[3]
    plot!(pl, 1:3; subplot = (1, 2))
    @test length(pl[1, 2].series_list) == 2

    ps = [plot(1:2; size = (w, h)) for (w, h) in ((100, 200), (300, 400), (500, 600), (700, 800))]
    @test plot(ps...; layout = (2, 2))[:size] == (500 + 700, 400 + 800)
    pl = column(() -> plot(ps...; layout = (2, 2)))
    @test pl[:size] == (300 + 700, 600 + 800) && cells(pl) == [1 3; 2 4]
    pl = column(() -> plot(ps[1:3]...; layout = (2, 2)))
    @test pl[:size] == (300 + 500, 600 + 400) && cells(pl) == [1 3; 2 0]

    # the order of a grid preempts that of `LAYOUT_ORDER`
    @test cells(column(() -> plot(rand(3, 4); layout = grid(2, 2; order = :row)))) == [1 2; 3 4]
    @test cells(column(() -> showtheme(:dark)))[1, 2] == 2

    @test_throws "`row` or `column`" with(() -> plot(1:2; layout = 2), PlotsBase.LAYOUT_ORDER => :col)

    haskey(TEST_BACKENDS, :UnicodePlots) && with(:unicodeplots) do
        pl = column(() -> plot(rand(3, 3); layout = (2, 2), title = ["one" "two" "three"]))
        lines = split(sprint(show, MIME("text/plain"), pl), '\n')
        top, bottom = findfirst(contains("one"), lines), findfirst(contains("two"), lines)
        @test contains(lines[top], "three") && bottom > top
    end
end

@testset "Plot title" begin
    pl = plot(
        rand(4, 8),
        layout = 4,
        plot_title = "My title",
        background_color = :darkgray,
        background_color_inside = :lightgray,
    )
    @test pl.layout.heights == [0.05PlotsBase.pct, 0.95PlotsBase.pct]
    @test pl[:plot_title] == "My title"
    @test pl[:plot_titleindex] == 5

    @test pl[5][:background_color_inside] == RGBA(colorant"darkgray")

    plot!(pl)
    @test pl[:plot_title] == "My title"
    @test pl[:plot_titleindex] == 5

    plot!(pl, plot_title = "My new title")
    @test pl[:plot_title] == "My new title"
    @test pl[:plot_titleindex] == 5

    # the strip of the title is part of the outside of the plot
    pl = plot(1:3; plot_title = "T", plot_xlabel = "x", background_color_outside = :yellow)
    @test all(sp -> sp[:background_color_inside] == RGBA(colorant"yellow"), pl.subplots[2:3])
end

@testset "the strip of the plot title fits its lines, font and margin" begin
    strip(; kw...) = (pl = plot(1:3; plot_title = "T", kw...); PlotsBase.prepare_output(pl); pl)
    top_of(pl) = PlotsBase.top(PlotsBase.bbox(pl[1]))
    one = strip()
    @test one.layout.heights == [0.05PlotsBase.pct, 0.95PlotsBase.pct]
    @test PlotsBase.top(one.layout.bbox) == 0PlotsBase.mm
    two = strip(plot_title = "T\nsecond line")
    @test two.layout.heights[1] > 0.1PlotsBase.pct && top_of(two) > top_of(one)
    @test top_of(strip(plot_title_font_size = 30)) > top_of(one)
    plot!(two; plot_title = "T")
    PlotsBase.prepare_output(two)
    @test two.layout.heights == one.layout.heights
    wide = strip(margin = 10PlotsBase.mm)
    @test PlotsBase.top(wide.layout.bbox) == 7PlotsBase.mm
    @test PlotsBase.bottom(wide.layout.bbox) == PlotsBase.bottom(one.layout.bbox)
end

@testset "Plot x and y labels" begin
    pl = plot(rand(10, 4); layout = 4, plot_title = "T", plot_xlabel = "time", plot_ylabel = "value")
    @test length(pl) == 4 && length(pl.subplots) == 7 && lastindex(pl) == 4
    @test pl[:plot_title] == "T" && pl[:plot_xlabel] == "time" && pl[:plot_ylabel] == "value"
    @test sort([pl[:plot_titleindex], pl[:plot_xlabelindex], pl[:plot_ylabelindex]]) == [5, 6, 7]
    @test pl.subplots[pl[:plot_xlabelindex]][:title] == "time"
    @test pl.subplots[pl[:plot_ylabelindex]][:title] == "value"
    @test pl.subplots[pl[:plot_ylabelindex]][:title_font_rotation] == 90
    @test pl[:plot_xlabelvspan] == 0.05 && pl[:plot_ylabelhspan] == 0.05
    @test all(sp -> length(sp.series_list) == 1, pl.subplots[1:4])
    @test PlotsBase.get_subplot(pl, (2, 1)) ≡ pl[3]
    @test_throws ErrorException plot!(pl, rand(10); subplot = 6)
    plot!(pl, rand(10, 4))
    @test all(sp -> length(sp.series_list) == 2, pl.subplots[1:4])
    @test all(sp -> isempty(sp.series_list), pl.subplots[5:7])

    pl = plot(rand(10, 4); layout = 4, title = "A", titlelocation = :left, plot_xlabel = "time", plot_ylabel = "value")
    @test [sp[:title] for sp in pl.subplots[5:6]] == ["time", "value"]
    @test all(sp -> sp[:titlelocation] == (0.5, 0.5), pl.subplots[5:6])

    # linking passes by the labels of a combined plot
    pl = plot(plot(1:3; plot_xlabel = "x"), plot(1:9); layout = (2, 1), link = :x)
    @test xlims(pl[1]) == xlims(pl[end])
    pl = plot(1:3; plot_xlabel = "x", plot_xlabel_font_size = 20, plot_ylabelfontsize = 9, plot_ylabel = "y")
    @test length(pl) == 1 && length(pl.subplots) == 3
    @test pl[:plot_xlabel_font_size] == 20 && pl[:plot_ylabel_font_size] == 9
    @test pl.subplots[pl[:plot_xlabelindex]][:title_font_size] == 20
    @test pl[:plot_titleindex] == 0

    pl = plot(1:3)
    @test pl[:plot_xlabel] == "" && pl[:plot_xlabelindex] == 0 && length(pl.subplots) == 1
    plot!(pl, plot_xlabel = "later")
    @test pl[:plot_xlabelindex] == 2 && length(pl) == 1
end

@testset "Twins and insets next to the plot title and labels" begin
    kw = (plot_title = "t", plot_xlabel = "x", plot_ylabel = "y")
    pl = plot(1:2; kw...)
    plot!(twinx(pl), 1:3)
    plot!(pl, 1:4; inset = (1, bbox(0, 0, 0.5, 0.5)), subplot = 6)
    @test [length(sp.series_list) for sp in pl.subplots] == [1, 0, 0, 0, 1, 1]
    @test length(pl) == 3 && collect(pl) == pl.subplots[[1, 5, 6]] && pl[end] ≡ pl.subplots[6]
    for i in 2:4
        @test_throws "displays the plot title or a plot label" plot!(pl, 1:2; subplot = i)
    end

    pl = plot(1:3; kw...)
    @test PlotsBase.get_subplot(pl, (1, 1)) ≡ pl[1]

    pl = plot(1:10; link = :all, kw...)
    @test PlotsBase.xlims(pl[1]) == PlotsBase.xlims(plot(1:10)[1])
end

@testset "Combined plots keep their own title and labels" begin
    child(a, b) = plot(rand(5, 2); layout = 2, plot_title = "t$a", plot_xlabel = a, plot_ylabel = b)
    texts(pl) = sort([sp[:title] for sp in pl.subplots if PlotsBase.is_plot_text(sp)])

    pl = plot(child("a", "b"), child("c", "d"); layout = (2, 1), plot_ylabel = "all")
    @test length(pl.subplots) == 11 && length(pl) == 4 && length(collect(pl)) == 4
    @test texts(pl) == ["a", "all", "b", "c", "d", "ta", "tc"]
    plot!(pl, rand(5, 4))
    @test [length(sp.series_list) for sp in PlotsBase.Plots.data_subplots(pl)] == fill(2, 4)
    plot!(pl; title = "s", plot_title = "outer")
    @test texts(pl) == ["a", "all", "b", "c", "d", "outer", "ta", "tc"]
    PlotsBase.prepare_output(pl)

    # nothing of its own: each text of a child is shown once
    pl = plot(child("a", "b"), plot(1:3))
    @test texts(pl) == ["a", "b", "ta"] && length(pl) == 3
    @test pl[:plot_title] == "" && pl[:plot_xlabel] == ""

    nested = plot(pl, plot(1:3); plot_title = "n")
    @test texts(nested) == ["a", "b", "n", "ta"] && length(nested) == 4
    @test PlotsBase.get_subplot(nested, (1, 2)) ≡ nested.subplots[end - 1]
end

@testset "The plot title is not a data subplot (#4612)" begin
    pl = plot(rand(10, 2); layout = 2, plot_title = "t")
    @test length(pl) == 2 && lastindex(pl) == 2 && length(pl.subplots) == 3
    @test_throws ErrorException plot!(pl, rand(10); subplot = 3)
    plot!(pl, rand(10, 3))
    @test [length(sp.series_list) for sp in pl.subplots] == [3, 2, 0]
    @test length(plot(plot(1:2), plot(1:3); layout = (2, 1))) == 2
    # a twin comes after the title
    pl = plot(1:2; plot_title = "t")
    plot!(twinx(pl), 1:3)
    @test [length(sp.series_list) for sp in pl.subplots] == [1, 0, 1]
    @test collect(pl) == pl.subplots[[1, 3]] && pl[end] ≡ pl.subplots[3]
    @test_throws "displays the plot title" plot!(pl, 1:2; subplot = 2)
end

@testset "Plots.jl/issues/4083" begin
    pl = plot(plot(1:2), plot(1:2); border = :grid, plot_title = "abc")
    @test pl[1][:framestyle] ≡ :grid
    @test pl[2][:framestyle] ≡ :grid
    @test pl[3][:framestyle] ≡ :none
end

@testset "Allowed subplot counts" begin
    pl = plot(plot(1:2); layout = grid(2, 2))
    @test length(pl) == 1

    pl = plot(map(_ -> plot(1:2), 1:2)...; layout = grid(2, 2))
    @test length(pl) == 2

    pl = plot(map(_ -> plot(1:2), 1:3)...; layout = grid(2, 2))
    @test length(pl) == 3
    @test length(plot!(pl, plot(1:2))) == 4

    pl = plot(map(_ -> plot(1:2), 1:4)...; layout = grid(2, 2))
    @test length(pl) == 4

    @test_throws ErrorException plot(map(_ -> plot(1:2), 1:5)...; layout = grid(2, 2))
end

@testset "Reusing a layout (#4579)" begin
    l, wl = grid(1, 2), @layout [a{0.3w} b]
    a, b = plot(1:3), plot(3:-1:1)
    for _ in 1:2
        @test length(plot(a, b; layout = l).subplots) == 2
        @test length(plot(rand(3, 2); layout = l).subplots) == 2
        @test plot(rand(3, 2); layout = wl).layout.widths[1] == 0.3PlotsBase.pct
    end
    @test all(c -> c isa PlotsBase.EmptyLayout, l.grid)
end

@testset "a whole length in curly brackets" begin
    pl = plot(plot(1:2), plot(1:2); layout = @layout([a{1w}; b]))
    @test pl.layout.widths == [1.0PlotsBase.pct]
end

@testset "Allowed grid widths/heights" begin
    @test_nowarn grid(2, 1, heights = [0.5, 0.5])
    @test_nowarn grid(4, 1, heights = [0.3, 0.3, 0.3, 0.1])
    @test_nowarn grid(1, 2, widths = [0.5, 0.5])
    @test_nowarn grid(1, 4, widths = [0.3, 0.3, 0.3, 0.1])
    @test_throws ErrorException grid(2, 1, heights = [0.5, 0.4])
    @test_throws ErrorException grid(4, 1, heights = [1.5, -0.5])
    @test_throws ErrorException grid(1, 2, widths = [0.5, 0.4])
    @test_throws ErrorException grid(1, 4, widths = [1.5, -0.5])
end

@testset "Invalid viewport" begin
    # github.com/JuliaPlots/Plots.jl/issues/2804
    pl = plot(1, layout = (10, 2))
    show(devnull, pl)
end

@testset "Text room in wide and tall plots" begin
    # github.com/JuliaPlots/Plots.jl/issues/4064, GR scales text with the larger side only
    function minpad(size)
        pl = plot(1:3; title = "t", xlabel = "x", ylabel = "y", size)
        PlotsBase.prepare_output(pl)
        return pl[1].minpad
    end
    @test minpad((600, 600)) == minpad((600, 200)) == minpad((200, 600))
end

@testset "Subplots stay on the canvas when their padding takes up all of it" begin
    # github.com/JuliaPlots/Plots.jl/issues/4246
    pl = plot(map(_ -> plot(1:3), 1:10)..., layout = (10, 1))
    PlotsBase.prepare_output(pl)
    @test PlotsBase.Commons.bottom(PlotsBase.bbox(pl[end])).value ≈ (pl[:size][2] * PlotsBase.px).value
end

@testset "Margins" begin
    # the margin is the whole border, github.com/JuliaPlots/Plots.jl/pull/3942
    function minpad(margin)
        pl = plot(1:3; widen = false, axis = false, ticks = false, legend = false, margin)
        PlotsBase.prepare_output(pl)
        return pl[1].minpad
    end
    mm = PlotsBase.mm
    @test minpad(0mm) == (0mm, 0mm, 0mm, 0mm)
    @test minpad(5mm) == (5mm, 5mm, 5mm, 5mm)
end

@testset "a margin without a unit" begin
    for margin in (:margin, :left_margin)
        @test_throws "`$margin` takes lengths" plot(1:3; margin => 10)
    end
end

@testset "Negative margins" begin
    # github.com/JuliaPlots/Plots.jl/issues/2817
    mm = PlotsBase.mm
    pl = plot(
        map(_ -> heatmap(randn(2, 2)), 1:4)...;
        axis = false, colorbar = false, margin = -4mm,
    )
    PlotsBase.prepare_output(pl)
    # no room for tick labels which are not drawn, and nothing falls outside of the canvas
    @test pl[1].minpad == ntuple(_ -> -4mm, 4)
    @test all(sp -> PlotsBase.left(PlotsBase.plotarea(sp)) ≥ 0mm, pl.subplots)
    @test all(sp -> PlotsBase.top(PlotsBase.plotarea(sp)) ≥ 0mm, pl.subplots)
end

@testset "Coverage" begin
    pl = plot(map(plot, 1:4)..., layout = (2, 2))

    sp = pl[end]
    @test sp isa PlotsBase.Subplot
    @test size(sp) == (1, 1)
    @test length(sp) == 1
    @test sp[1, 1] == sp
    @test PlotsBase.get_subplot(pl, UInt32(4)) == sp
    @test PlotsBase.series_list(sp) |> first |> PlotsBase.get_subplot isa PlotsBase.Subplot
    @test PlotsBase.get_subplot(pl, keys(pl.spmap) |> first) isa PlotsBase.Subplot

    gl = pl[2, 2]
    @test gl isa PlotsBase.GridLayout
    @test length(gl) == 1
    @test size(gl) == (1, 1)
    cgl, n = PlotsBase.layout_attrs(gl)
    @test n == 1 && cgl.grid == gl.grid

    @test size(pl, 1) == 2
    @test size(pl, 2) == 2
    @test size(pl) == (2, 2)
    @test ndims(pl) == 2

    @test pl[1][end] isa PlotsBase.Series
    io = devnull
    show(io, pl[1])

    @test PlotsBase.getplot(pl) == pl
    @test PlotsBase.backend_object(pl) == pl.o
    @test occursin("Plot", string(pl))
    print(io, pl)

    @test PlotsBase.to_pixels(1PlotsBase.mm) isa AbstractFloat
    @test PlotsBase.ispos(1PlotsBase.mm)
    @test size(PlotsBase.DEFAULT_BBOX[]) == (0PlotsBase.mm, 0PlotsBase.mm)
    show(io, PlotsBase.DEFAULT_BBOX[])
    show(io, pl.layout)

    @test PlotsBase.Commons.make_measure_hor(1PlotsBase.mm) == 1PlotsBase.mm
    @test PlotsBase.Commons.make_measure_vert(1PlotsBase.mm) == 1PlotsBase.mm

    @test PlotsBase.parent(pl.layout) isa PlotsBase.RootLayout
    show(io, PlotsBase.Commons.parent_bbox(pl.layout))

    rl = PlotsBase.RootLayout()
    show(io, rl)
    @test parent(rl) ≡ nothing
    @test PlotsBase.Commons.parent_bbox(rl) == PlotsBase.DEFAULT_BBOX[]
    @test PlotsBase.bbox(rl) == PlotsBase.DEFAULT_BBOX[]
    @test PlotsBase.origin(PlotsBase.DEFAULT_BBOX[]) == (0PlotsBase.mm, 0PlotsBase.mm)
    for h_anchor in (:left, :right, :hcenter), v_anchor in (:top, :bottom, :vcenter)
        @test PlotsBase.bbox(0, 0, 1, 1, h_anchor, v_anchor) isa PlotsBase.BoundingBox
    end

    el = PlotsBase.EmptyLayout()
    @test PlotsBase.update_position!(el) ≡ nothing
    @test size(el) == (0, 0)
    @test length(el) == 0
    @test el[1, 1] ≡ nothing

    @test PlotsBase.left(el) == 0PlotsBase.mm
    @test PlotsBase.top(el) == 0PlotsBase.mm
    @test PlotsBase.right(el) == 0PlotsBase.mm
    @test PlotsBase.bottom(el) == 0PlotsBase.mm

    plot(map(plot, 1:4)..., layout = (2, :))
    plot(map(plot, 1:4)..., layout = (:, 2))
end

# github.com/JuliaPlots/Plots.jl/issues/5092
struct LinkedDates end
@recipe function f(::LinkedDates)
    link --> :x
    layout --> (2, 1)
    days = Date(2020, 1, 1) .+ Day.(0:4)
    @series begin
        subplot := 1
        days, 1:5
    end
    @series begin
        subplot := 2
        days[1:3], 1:3
    end
end

@testset "Link" begin
    plot(map(plot, 1:4)..., link = :all)
    plot(map(plot, 1:4)..., link = :square)

    # set by a recipe, with data that goes through a type recipe
    pl = plot(LinkedDates())
    @test PlotsBase.xlims(pl[1]) == PlotsBase.xlims(pl[2])
    @test PlotsBase.ylims(pl[1]) != PlotsBase.ylims(pl[2])
end

@testset "Series in a missing subplot" begin
    # github.com/JuliaPlots/Plots.jl/issues/5384
    pl = plot(1:2)
    @test_throws "has only 1 subplot" plot!(pl, 1:2; subplot = 2)
    @test_throws "has only 1 subplot" plot!(pl, 1:2; subplot = 3)
end

@testset "Link nested plots" begin
    pl = plot(map(i -> plot(plot(i .* (1:3)); title = "$i"), 1:2)..., link = :all)
    @test PlotsBase.xlims(pl[1]) == PlotsBase.xlims(pl[2])
    @test PlotsBase.ylims(pl[1]) == PlotsBase.ylims(pl[2])

    # plots with layouts of the same shape side by side link across their rows (#4934)
    nested(link) = plot(plot(plot([1, 2]), plot([3, 4]); layout = (2, 1)), plot(plot([-1, -2]), plot([3, 9]); layout = (2, 1)); link)
    lims(pl) = map(PlotsBase.ylims, pl.subplots)
    l = lims(nested(:y))
    @test l[1] == l[3] && l[2] == l[4] && l[1] != l[2]
    @test allequal(lims(nested(:all)))
end

@testset "grid sizes from a count of plots, explicit widths and heights" begin
    ps = [plot(1:2) for _ in 1:5]
    @test size(plot(ps...; layout = (:, 2)).layout.grid) == (3, 2)
    @test size(plot(ps...; layout = (2, :)).layout.grid) == (2, 3)
    pl = plot(rand(3, 5); layout = (5, 2, 3))
    @test length(pl.subplots) == 5 && size(pl.layout.grid) == (2, 3)
    pl = plot(rand(3, 2); layout = @layout([a{0.3w} b]))
    PlotsBase.prepare_output(pl)
    @test [w.value for w in pl.layout.widths] ≈ [0.3, 0.7]
    pl = plot(rand(3, 2); layout = @layout([a{0.3h}; b]))
    PlotsBase.prepare_output(pl)
    @test [h.value for h in pl.layout.heights] ≈ [0.3, 0.7]
    @test_throws "Cannot reuse existing layout" plot(rand(3, 2); layout = pl.layout)
end

@testset "a plot with a twin or an inset keeps them once in a layout" begin
    pl = plot(1:3; label = "a")
    plot!(twinx(pl), 3:-1:1; label = "b")
    plot!(pl, 1:3; inset = bbox(0.1, 0.1, 0.3, 0.3), subplot = 3)
    c = plot(plot(1:3), pl)
    @test length(c.inset_subplots) == 2
    @test length(PlotsBase.twins(c[2])) == 2
    @test string.(getindex.(PlotsBase.legend_series_list(c[3]), :label)) == ["a", "b"]
end

@testset "a subplot given by its row and column in the grid (#2231)" begin
    pl = plot(layout = (2, 3))
    plot!(pl, 1:3; subplot = (2, 1), title = "a")
    @test length(pl[4].series_list) == 1 && pl[4][:title] == "a"
    @test [length(sp.series_list) for sp in plot(rand(3, 2); layout = (2, 3), subplot = (1, 2)).subplots] == [0, 2, 0, 0, 0, 0]
    # below a plot title, and in a plot made of plots
    pl = plot(plot(1:2), plot(1:3), plot(1:4), plot(1:5); layout = (2, 2), plot_title = "t")
    plot!(pl, 1:3; subplot = (2, 1))
    @test length(pl[3].series_list) == 2
    @test_throws "the layout is 2×2, it has no cell in row 3 and column 1" plot!(pl, 1:3; subplot = (3, 1))
    pl = plot(layout = @layout [a; b c])
    @test_throws "the layout is 2×1, it has no cell in row 2 and column 2" plot!(pl, 1:3; subplot = (2, 2))
    @test_throws "no single subplot in row 2 and column 1" plot!(pl, 1:3; subplot = (2, 1))
end

@testset "Subplots keep 5% of the width of the plot when their padding takes up all of it" begin
    mm = PlotsBase.mm
    pl = plot(1:3; left_margin = 40mm, right_margin = 40mm, size = (100, 100))
    PlotsBase.prepare_output(pl)
    width(bb) = PlotsBase.Commons.width(bb).value
    @test width(PlotsBase.plotarea(pl[1])) ≈ 0.05width(PlotsBase.bbox(pl[1]))
end

@testset "blank lengths need room in the layout" begin
    pct = PlotsBase.pct
    @test PlotsBase.recompute_lengths([0pct, 0.5pct, 0pct]) == [0.25pct, 0.5pct, 0.25pct]
    @test_throws "Not enough length left" PlotsBase.recompute_lengths([0pct, 0pct, 1pct])
end

@testset "a nested grid of plots takes the width and height it was given" begin
    pct = PlotsBase.pct
    pl = plot(plot(1), plot(2), plot(3); layout = @layout([a grid(1, 2){0.3w}]))
    @test pl.layout.widths[2] == 0.3pct
    pl = plot(plot(1), plot(2), plot(3); layout = @layout([a; grid(1, 2){0.3h}]))
    @test pl.layout.heights[2] == 0.3pct
end

@testset "iterating a plot yields its subplots" begin
    pl = plot(plot(1), plot(2), plot(3))
    @test [sp for sp in pl] == [pl[i] for i in 1:length(pl)]
    @test length(collect(pl)) == length(pl)
    @test first(pl) ≡ pl[1]
end

@testset "combined plots of plots with a size take the size of their grid" begin
    p(w, h) = plot(1:3; size = (w, h))
    @test plot(p(300, 400), p(200, 100), p(100, 500), p(150, 300))[:size] == (300 + 200, 400 + 500)
    @test plot(p(300, 400), p(200, 100), p(100, 500); layout = (1, 3))[:size] == (600, 500)
    @test plot(p(300, 400), p(200, 100); size = (50, 60))[:size] == (50, 60)
    @test plot(plot(p(300, 400), p(200, 100)), p(100, 100))[:size] == (600, 400)
    @test plot(p(300, 400), plot(1:3))[:size] == (600, 400)
    @test plot(p(300, 400), p(200, 100), p(100, 500); layout = @layout([a; b{0.3h}; c]))[:size] == (300, 400)
end

@testset "a size which was not given does not size a grid" begin
    pl = plot(1:3)
    plot!(pl, 1:3)
    @test !pl.attr[:size_given]
    @test plot(plot!(twinx(plot(1:3)), 1:3), plot(1:3))[:size] == (600, 400)
end

@testset "an inset placed by data coordinates of its parent (#2359)" begin
    # the edges of the inset in fractions of the plot area of its parent, from the left and from the top
    function edges(pl)
        PlotsBase.prepare_output(pl)
        p, q = PlotsBase.plotarea(pl[1]), PlotsBase.plotarea(pl[2])
        l(v) = (v - PlotsBase.left(p)) / PlotsBase.width(p)
        t(v) = (v - PlotsBase.top(p)) / PlotsBase.height(p)
        return [l(PlotsBase.left(q)), l(PlotsBase.right(q)), t(PlotsBase.top(q)), t(PlotsBase.bottom(q))]
    end
    function inset(; data = (x = (2, 4), y = (20, 50)), kw...)
        pl = plot(1:10; xlims = (0, 10), ylims = (0, 100), kw...)
        return plot!(pl, 1:3; inset = (1, data), subplot = 2)
    end
    @test edges(inset()) ≈ [0.2, 0.4, 0.5, 0.8]
    @test edges(inset(; data = (y = (50, 20), x = (4, 2)))) ≈ [0.2, 0.4, 0.5, 0.8]
    @test edges(inset(; xflip = true)) ≈ [0.6, 0.8, 0.5, 0.8]
    @test edges(inset(; yflip = true)) ≈ [0.2, 0.4, 0.2, 0.5]
    @test edges(inset(; data = (x = (10, 100), y = (1, 10)), xscale = :log10, yscale = :log10, xlims = (1, 1000), ylims = (0.1, 100))) ≈
        [1 / 3, 2 / 3, 1 / 3, 2 / 3]
    # it moves with the limits
    pl = inset()
    xlims!(pl, 0, 5; subplot = 1)
    @test edges(pl) ≈ [0.4, 0.8, 0.5, 0.8]

    @test_throws ArgumentError plot(1:3; inset = (x = (1, 2), y = (1, 2)))
    @test_throws ArgumentError plot(1:3; inset = (1, (x = (1, 2), z = (1, 2))))
    @test_throws ArgumentError PlotsBase.prepare_output(plot!(plot(1:3; proj = :polar), 1:3; inset = (1, (x = (1, 2), y = (1, 2))), subplot = 2))

    # a lens takes its inset in data coordinates too
    pl = plot(1:10; xlims = (0, 10), ylims = (0, 10))
    lens!(pl, [1, 3], [1, 3]; inset = (1, (x = (5, 9), y = (1, 5))), subplot = 2)
    @test edges(pl) ≈ [0.5, 0.9, 0.5, 0.9]
    leader = pl[1].series_list[2]
    @test 3 ≤ leader[:x][end] ≤ 5 && 1 ≤ leader[:y][end] ≤ 5
end

@testset "an inset in data coordinates takes dates and categories" begin
    # the rectangle of the inset in the plot area of its parent
    function rect(data, args...; kw...)
        pl = plot(args...; kw...)
        plot!(pl, 1:3; inset = (1, data), subplot = 2)
        return PlotsBase.inset_rect(pl[2])
    end
    same(a, b) = all(f -> isapprox(f(a).value, f(b).value; atol = 1.0e-8), (PlotsBase.left, PlotsBase.top, PlotsBase.width, PlotsBase.height))
    y = (6, 9)
    for d in (Date(2020, 1, 1):Day(1):Date(2020, 1, 10), DateTime(2020, 1, 1):Hour(1):DateTime(2020, 1, 1, 9), Time(1):Hour(1):Time(10))
        @test same(rect((x = (d[2], d[5]), y = y), d, 1:10), rect((x = Dates.value.((d[2], d[5])), y = y), d, 1:10))
    end
    cats = ["a", "b", "c", "d"]
    @test same(rect((x = ("b", "d"), y = y), cats, 7:10), rect((x = (1.5, 3.5), y = y), cats, 7:10))

    # a category the axis does not have is not added to it
    pl = plot(cats, 7:10)
    plot!(pl, 1:3; inset = (1, (x = ("a", "z"), y = y)), subplot = 2)
    @test_throws "\"z\" is not a category of the x axis" PlotsBase.inset_rect(pl[2])
    @test pl[1][:xaxis][:discrete_values] == cats

    # a lens takes them too
    d = Date(2020, 1, 1):Day(1):Date(2020, 1, 10)
    pl = plot(d, 1:10)
    lens!(pl, [d[2], d[4]], [2, 4]; inset = (1, (x = (d[5], d[9]), y = (2, 6))), subplot = 2)
    @test same(PlotsBase.inset_rect(pl[2]), rect((x = (d[5], d[9]), y = (2, 6)), d, 1:10))
    pl = plot(cats, 1:4)
    lens!(pl, [1, 2], [1, 2]; inset = (1, (x = ("c", "d"), y = (1, 2))), subplot = 2)
    @test same(PlotsBase.inset_rect(pl[2]), rect((x = (2.5, 3.5), y = (1, 2)), cats, 1:4))
end

@testset "a palette given to combined plots recolors the automatic colors (#3429)" begin
    keys = (:seriescolor, :linecolor, :fillcolor, :markercolor, :markerstrokecolor)
    colors(pl) = [s[k] for s in pl.series_list for k in keys]
    pal(i) = PlotsBase.plot_color(palette(:Dark2)[i])
    make(; kw...) = (
        plot(1:3, [1 2; 2 3; 3 4]; fillrange = 0, kw...),
        bar(1:3; yerror = 0.1, kw...),
        scatter(1:3; markerstrokecolor = :auto, kw...),
        pie(1:3; kw...),
        plot!(twinx(plot(1:3; kw...)), 3:-1:1),
        plot!(plot(1:3; kw...), 3:-1:1; inset = bbox(0.1, 0.1, 0.3, 0.3), subplot = 2, kw...),
    )
    plts = make()
    before = colors.(plts)
    pl = plot(plts...; palette = :Dark2)
    @test colors(pl) == colors(plot(make(; palette = :Dark2)...))
    @test colors.(plts) == before

    p1, p2 = plot(1:3), plot(1:3)
    @test plot(p1, p2)[2][1][:linecolor] == p2[1][1][:linecolor]
    nested = plot(plot(p1, p2), p1; palette = :Dark2)
    @test all(sp -> sp[1][:linecolor] == pal(1), nested.subplots)
    kept = plot(plot(p1, p2; palette = :Dark2), p1)
    @test kept[1][1][:linecolor] == pal(1) != kept[3][1][:linecolor]
    rows = plot(p1, p2; palette = [:Dark2 :Set1])
    @test rows[2][1][:linecolor] == PlotsBase.plot_color(palette(:Set1)[1])

    # colors which were given stay
    red = PlotsBase.plot_color(:red)
    given = plot(1:3; c = :red)
    indexed = plot(1:3; c = 2)
    line = plot(1:3; linecolor = 3, marker = :circle)
    changed = plot(1:3)
    changed[1][1][:linecolor] = red
    pl = plot(given, indexed, line, changed, plot(1:3; line_z = 1:3); palette = :Dark2)
    @test pl[1][1][:linecolor] == red
    @test pl[2][1][:linecolor] == indexed[1][1][:linecolor]
    @test pl[3][1][:linecolor] == line[1][1][:linecolor]
    @test pl[3][1][:markercolor] == pal(1)
    @test pl[4][1][:linecolor] == red
    @test pl[4][1][:fillcolor] == pal(1)
    @test pl[5][1][:linecolor] isa PlotsBase.ColorGradient
    @test plot(p1, p2; palette = :Dark2, linecolor = :red)[1][1][:linecolor] == :red

    pl = plot!(p1, p2; palette = :Dark2)
    plot!(pl, 3:-1:1; subplot = 2)
    @test [s[:linecolor] for s in pl[2].series_list] == [pal(1), pal(2)]
end

@testset "combined plots take no seriestype which needs a recipe (#2171)" begin
    with(:gr) do
        h = histogram([1, 2, 2])
        @test_throws "cannot be made :histogram" histogram(h, h)
        @test_throws "cannot be made :bar" plot(h, h; seriestype = [:path :bar])
        z = heatmap([1 2; 3 4])
        @test all(s -> s[:seriestype] ≡ :contour, plot(z, z; seriestype = :contour).series_list)
        @test length(plot(h, h; seriestype = :auto).subplots) == 2
    end
end

@testset "a plot is placed as an inset of another (#4066)" begin
    p1 = plot(1:10)
    p2 = plot(3:-1:1; title = "in", lc = :red, xlims = (0, 5))
    plot!(twinx(p2), [1, 5, 2])
    pl = plot(p1, p2; inset = (1, bbox(0.5, 0.1, 0.4, 0.3)))
    @test length(pl.subplots) == 3 && length(pl.inset_subplots) == 2
    sp = pl.subplots[2]
    @test sp.parent ≡ pl.subplots[1] && sp in pl.inset_subplots
    @test sp[:title] == "in" && sp[:xaxis][:lims] == (0, 5)
    @test [s[:subplot].attr[:subplot_index] for s in pl.series_list] == [1, 2, 3]
    @test sp[1][:linecolor] == RGBA(colorant"red")
    @test [s[:series_plotindex] for s in pl.series_list] == 1:3
    PlotsBase.prepare_output(pl)
    area = PlotsBase.plotarea(pl[1])
    @test PlotsBase.width(PlotsBase.plotarea(sp)).value ≈ 0.4PlotsBase.width(area).value
    @test PlotsBase.plotarea(pl.subplots[3]) == PlotsBase.plotarea(sp)
    # neither plot is changed, unless added to with `plot!`
    @test length(p1.subplots) == 1 && length(p2.subplots) == 2 && p2.subplots[1].plt ≡ p2
    @test plot!(p1, p2; inset = bbox(0.1, 0.1, 0.3, 0.3), title = "other") ≡ p1
    @test p1.subplots[2][:title] == "other" && p2[1][:title] == "in"
    png(p1, tempname())
    ib = bbox(0.5, 0.1, 0.4, 0.3)
    pl = plot(plot(1:3), p2; inset = (1, ib), size = (800, 300), plot_title = "t")
    @test pl[:size] == (800, 300) && count(PlotsBase.is_plot_text, pl.subplots) == 1
    @test_throws "takes one inset" plot(plot(1:3), plot(1:2); inset = [(1, ib)])
    # `subplot` does not choose where a plot goes
    empty = plot(plot(1:3); inset = (1, ib))
    @test_throws "cannot be given with plots as arguments" plot!(empty, plot(1:2); subplot = 2)
    @test_throws "cannot be given with plots as arguments" plot(plot(1:3); sp = 1)
    @test length(empty.series_list) == 1
    # as an inset drawn there to begin with
    z = [1 2; 3 4]
    a = plot(plot(1:3), heatmap(z); inset = (1, ib))
    b = heatmap!(plot(1:3), z; inset = (1, ib), subplot = 2)
    foreach(PlotsBase.prepare_output, (a, b))
    @test PlotsBase.plotarea(a[2]) == PlotsBase.plotarea(b[2])
    for k in (:seriescolor, :linecolor, :fillcolor, :label)
        @test a[2][1][k] == b[2][1][k]
    end
    @test a[2][:legend_position] == b[2][:legend_position] && a[2][:framestyle] == b[2][:framestyle]
    @test_throws "one subplot" plot!(p1, plot(p2, p2); inset = bbox(0, 0, 0.5, 0.5))
end

@testset "layouts interpolated into @layout (#3280)" begin
    tree(l) = l isa PlotsBase.GridLayout ? (size(l), l.widths, l.heights, map(tree, l.grid)) : nothing
    layoutof(l) = plot(rand(2, PlotsBase.layout_attrs(l)[2]); layout = l).layout

    l1 = @layout [grid(2, 3) a{0.25h}]
    l2 = @layout [b{0.25w}; $l1]
    @test length(plot(rand(2, 8); layout = l2).subplots) == 8
    @test tree(layoutof(l2)) == tree(layoutof(@layout [b{0.25w}; [grid(2, 3) a{0.25h}]]))
    @test tree(layoutof(@layout [grid(1, 2) $l1])) == tree(layoutof(@layout [grid(1, 2) [grid(2, 3) a{0.25h}]]))
    @test tree(layoutof(@layout [b c; $l1])) == tree(layoutof(@layout [b c; identity(l1)]))
end

@testset "`size = :auto` (#4046, #1238)" begin
    with(:gr) do
        fit(pl) = (PlotsBase.prepare_output(pl); pl[:size])
        subplots(pl) = filter(!PlotsBase.is_plot_text, pl.subplots)
        areas(pl) = [PlotsBase.plotarea(sp) for sp in subplots(pl)]
        roomy(pl) = all(a -> PlotsBase.width(a).value > 39.9 && PlotsBase.height(a).value > 29.9, areas(pl))
        ratios(pl) = [PlotsBase.width(a).value / PlotsBase.height(a).value for a in areas(pl)]
        panels(n) = [plot(1:3; xlabel = "x", legend = false) for _ in 1:n]
        grid24(; kw...) = plot(panels(24)...; layout = (8, 3), size = :auto, kw...)
        png_bytes(pl) = sprint(show, MIME("image/png"), pl)

        @test png_bytes(plot(1:3; size = :auto)) == png_bytes(plot(1:3))
        for kw in (
                (;), (; plot_title = "title"), (; plot_title = "a\nb\nc\nd\ne"),
                (; plot_xlabel = "x\ny\nz", plot_ylabel = "v"),
            )
            pl = grid24(; kw...)
            sz = fit(pl)
            @test sz[2] > 400 && roomy(pl)
            @test fit(pl) == sz
        end

        pl = grid24()
        sz = fit(pl)
        plot!(pl[1]; title = "a\nb\nc\nd")
        @test fit(pl)[2] > sz[2]
        plot!(pl; size = (500, 300))
        @test fit(pl) == (500, 300)
        plot!(pl; size = (700, :auto))
        @test fit(pl)[1] == 700 && pl[:size][2] > 400

        @test fit(plot(1:3; size = (7PlotsBase.cm, :auto))) == (276, 400)
        pl = plot(1:3; aspect_ratio = 1, xlims = (0, 1), ylims = (0, 2), size = (800, :auto))
        @test fit(pl)[1] == 800
        @test only(ratios(pl)) ≈ 0.5 atol = 0.01
        pl = plot(1:3; aspect_ratio = 1, xlims = (0, 4), ylims = (0, 1), size = (:auto, 400))
        @test fit(pl)[2] == 400
        @test only(ratios(pl)) ≈ 4 atol = 0.02
        pl = plot(1:3; aspect_ratio = 1, xlims = (0, 2), ylims = (0, 1), size = :auto)
        @test all(fit(pl) .≤ (600, 400))
        @test only(ratios(pl)) ≈ 2 atol = 0.02
        @test fit(plot(1:(10^6), rand(10^6); aspect_ratio = 1, size = (:auto, 400))) == (10_000, 400)
        @test fit(plot(1:3; yscale = :log10, ylims = (-1, 1), aspect_ratio = 1, size = (800, :auto)))[1] == 800

        # a twin doesn't stop the figure from shrinking to the box, and a polar plot has no box
        pl = plot(1:3; aspect_ratio = 1, xlims = (0, 1), ylims = (0, 2), size = (:auto, 400))
        plot!(twinx(pl), 3:-1:1)
        @test fit(pl)[1] < 600
        @test fit(plot(1:3; proj = :polar, aspect_ratio = 1, size = (800, :auto))) == (800, 400)

        # GR takes the room of an outer legend from the plot area
        legends(position) = plot(
            [plot(1:3; label = "a very long legend label here", legend = position) for _ in 1:4]...; size = :auto,
        )
        @test fit(legends(:outerright))[1] > 800
        @test fit(legends(:outerbottom))[2] > 400

        # GR reserves a tenth of the longer side of the figure for each colorbar, which grows with the figure
        for (layout, side) in (((3, 4), :right), ((1, 4), :right), ((3, 4), :top))
            pl = plot([heatmap(rand(4, 4); colorbar = side) for _ in 1:prod(layout)]...; layout, size = :auto)
            reserved = 0.1 * maximum(fit(pl)) * PlotsBase.px
            w, h = minimum(sp -> PlotsBase.width(PlotsBase.plotarea(sp)), pl.subplots),
                minimum(sp -> PlotsBase.height(PlotsBase.plotarea(sp)), pl.subplots)
            side ≡ :right ? (w -= reserved) : (h -= reserved)
            @test w > 39.9PlotsBase.mm && h > 29.9PlotsBase.mm
        end
        # no size fits ten of them in a row
        @test fit(plot([heatmap(rand(4, 4)) for _ in 1:10]...; layout = (1, 10), size = :auto))[1] < 4000

        # a copy of one plot stays auto, unless given a size
        for size in (:auto, (800, :auto))
            pl = grid24(; size)
            sz = fit(pl)
            @test fit(plot(pl)) == sz
            @test fit(plot(pl; title = "t"))[2] > 400
            @test fit(plot(pl; size = (700, 300))) == (700, 300)
        end

        # a combined plot does not depend on whether its parts were drawn
        column() = plot(panels(4)...; layout = (4, 1), size = :auto)
        p1, p2 = column(), column()
        sz = fit(plot(p1, p2))
        foreach(fit, (p1, p2))
        @test fit(plot(p1, p2)) == sz == (600, 400)
        @test fit(plot(p1, p2; size = :auto))[2] > 400
        @test fit(plot(p1, p2; size = (700, 300))) == (700, 300)

        try
            default(size = :auto)
            p1, p2 = column(), column()
            sz = fit(plot(p1, p2))
            foreach(fit, (p1, p2))
            pl = plot(p1, p2)
            @test fit(pl) == sz && sz[2] > 400
            plot!(pl; title = "t")
            @test fit(pl)[2] > 400 && roomy(pl)
            @test fit(plot(p1, p2; size = (700, 300))) == (700, 300)
            fixed = plot(1:3; size = (300, 200))
            @test fit(fixed) == (300, 200)
            @test fit(plot(fixed, fixed)) == (600, 200)
            default(size = (900, :auto))
            @test fit(plot(1:3)) == (900, 400)
        finally
            default(size = (600, 400))
        end
    end
end

@testset "`padding` fixes the axis positions (#4804)" begin
    mm = PlotsBase.mm
    big(x) = 10_000sin(x)
    function areas(pl)
        PlotsBase.prepare_output(pl)
        return map(pl.subplots) do sp
            bb = PlotsBase.plotarea(sp)
            [v.value for v in (PlotsBase.left(bb), PlotsBase.top(bb), PlotsBase.width(bb), PlotsBase.height(bb))]
        end
    end
    supported = [:plotly]
    haskey(TEST_BACKENDS, :GR) && push!(supported, :gr)
    haskey(TEST_BACKENDS, :PythonPlot) && push!(supported, :pythonplot)
    haskey(TEST_BACKENDS, :PlotlyJS) && push!(supported, :plotlyjs)

    @testset "$name" for name in supported
        with(name) do
            small_area = only(areas(plot(sin; padding = (left = 30mm,))))
            @test small_area[1] ≈ 30
            @test only(areas(plot(big; padding = (left = 30mm,)))) ≈ small_area

            # all sides and `size` fix the plot area, 600px by 400px being 152.4mm by 101.6mm
            all_sides = (left = 30mm, top = 10mm, right = 10mm, bottom = 15mm)
            for f in (sin, big)
                pl = plot(f; size = (600, 400), padding = all_sides, title = "t", xguide = "x", yguide = "y")
                @test only(areas(pl)) ≈ [30, 10, 112.4, 76.6]
            end

            row(f) = areas(plot(plot(f), plot(f); layout = (1, 2), padding = (left = 30mm, right = 5mm)))
            @test row(sin) ≈ row(big)

            pl = plot(sin; padding = (left = 30mm, right = 25mm))
            plot!(twinx(pl), big)
            for area in areas(pl)
                @test area[1] ≈ 30
                @test area[3] ≈ 152.4 - 30 - 25
            end
        end
    end

    pl = plot(1:2; padding = (left = (3, :cm), top = 1PlotsBase.inch))
    @test pl[1][:padding] == (left = 30mm, top = 25.4mm)
    @test_throws ArgumentError plot(1:2; padding = (lef = 30mm,))
    @test_throws ArgumentError plot(1:2; padding = 30mm)
    for value in (3, "30mm", 0.5PlotsBase.Measures.w)
        @test_throws ArgumentError plot(1:2; padding = (left = value,))
    end

    haskey(TEST_BACKENDS, :PGFPlotsX) && with(:pgfplotsx) do
        padded = @test_logs (:warn, r"padding not supported") match_mode = :any plot(
            big; padding = (left = 30mm,), warn_on_unsupported = true
        )
        unpadded = plot(big)
        @test areas(padded) == areas(unpadded)
        @test padded[1].minpad == unpadded[1].minpad
    end
end
