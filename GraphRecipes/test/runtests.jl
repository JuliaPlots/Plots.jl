using VisualRegressionTests
using AbstractTrees
using LinearAlgebra
using GraphRecipes
using GraphRecipes
using SparseArrays
using ImageMagick
using StableRNGs
using Logging
using Graphs
using Multigraphs
using SimpleWeightedGraphs
using Plots
import Plots: png  # called by `@plottest`
using Test
using Gtk  # for popup

println('='^20 * " GraphRecipes " * '='^20)

const PlotsBase = Plots.PlotsBase

isci() = get(ENV, "CI", "false") == "true"
itol(tol = nothing) = something(tol, isci() ? 1.0e-3 : 1.0e-5)

include("functions.jl")
include("parse_readme.jl")

default(show = false, reuse = true)

@testset "functions" begin
    rng = StableRNG(1)
    for method in keys(GraphRecipes._graph_funcs)
        method ≡ :spectral && continue  # FIXME
        dat = if (inp = GraphRecipes._graph_inputs[method]) ≡ :adjmat
            [
                0 1 1
                1 0 1
                1 1 0
            ]
        elseif inp ≡ :sourcedestiny
            Symmetric(sparse(rand(rng, 0:1, 8, 8)))
        elseif inp ≡ :adjlist
            dat = [
                0 1 1 0 0 0 0 0 0 0
                0 0 0 0 1 1 0 0 0 0
                0 0 0 1 0 0 1 0 1 0
                0 0 0 0 0 0 0 0 0 0
                0 0 0 0 0 0 0 1 0 1
                0 0 0 0 0 0 0 0 0 0
                0 0 0 0 0 0 0 0 0 0
                0 0 0 0 0 0 0 0 0 0
                0 0 0 0 0 0 0 0 0 0
                0 0 0 0 0 0 0 0 0 0
            ]
        else
            @error "wrong input $inp"
        end
        pl = graphplot(dat; method)
        @test pl isa PlotsBase.Plot
    end
end

@testset "issues" begin
    @testset "143" begin
        g = SimpleGraph(7)
        add_edge!(g, 2, 3)
        add_edge!(g, 3, 4)

        @test g.ne == 2
        al = GraphRecipes.get_adjacency_list(g)
        @test isempty(al[1])
        @test al[2] == [3]
        @test al[3] == [2, 4]
        @test al[4] == [3]
        @test isempty(al[5])
        @test isempty(al[6])
        @test isempty(al[7])
        s, d, w = GraphRecipes.get_source_destiny_weight(al)
        @test s == [2, 3, 3, 4]
        @test d == [3, 2, 4, 3]
        @test all(w .≈ 1)

        # `num_edges_nodes` is set for these tests only, so it goes without a warning
        with_logger(ConsoleLogger(stderr, Logging.Debug)) do
            pl = graphplot(g; warn_on_unsupported = false)
            @test first(pl.series_list)[:extra_kwargs][:num_edges_nodes] == (2, 7)

            add_edge!(g, 6, 7)
            @test g.ne == 3
            pl = graphplot(g; warn_on_unsupported = false)
            @test first(pl.series_list)[:extra_kwargs][:num_edges_nodes] == (3, 7)

            # old behavior (see issue), can be recovered using `trim=true`
            g = SimpleGraph(7)
            add_edge!(g, 2, 3)
            add_edge!(g, 3, 4)
            pl = graphplot(g; trim = true, warn_on_unsupported = false)
            @test first(pl.series_list)[:extra_kwargs][:num_edges_nodes] == (2, 4)
        end
    end

    # github.com/JuliaPlots/Plots.jl/issues/5250
    @testset "multigraph" begin
        for (g, loops) in ((Multigraph(3), 0), (DiMultigraph(3), 2))
            add_edge!(g, 1, 2, 2)
            add_edge!(g, 2, 3)
            loops > 0 && add_edge!(g, 3, 3, loops)
            s, d, w = GraphRecipes.get_source_destiny_weight(g)
            @test s == [1, 1, 2, 3, 3][1:(3 + loops)]
            @test d == [2, 2, 3, 3, 3][1:(3 + loops)]
            @test all(w .≈ 1)
            pl = graphplot(g; warn_on_unsupported = false)
            @test count(s -> s[:seriestype] ≡ :path, pl.series_list) == 3 + loops
        end
    end

    # github.com/JuliaPlots/Plots.jl/issues/5243
    @testset "weights of a graph" begin
        g = SimpleWeightedDiGraph([1, 2, 2], [2, 1, 3], [2.0, 5.0, 3.0])
        @test GraphRecipes.get_source_destiny_weight(g) == ([1, 2, 2], [2, 1, 3], [2.0, 5.0, 3.0])
        pl = graphplot(g; edgewidth = (s, d, w) -> w)
        @test [s[:linewidth] for s in pl.series_list if s[:seriestype] ≡ :path] == [2, 5, 3]
        @test GraphRecipes.get_source_destiny_weight(path_digraph(3))[3] == [1.0, 1.0]
    end

    # github.com/JuliaPlots/Plots.jl/issues/5196
    @testset "no edges" begin
        nodes(pl) = only(s for s in pl.series_list if s[:seriestype] ≡ :scatter)[:x]
        @test isempty(nodes(graphplot(SimpleGraph())))
        for n in (1, 2, 5)
            @test length(nodes(graphplot(SimpleGraph(n)))) == n
            @test all(isfinite, nodes(graphplot(SimpleGraph(n))))
        end
    end

    # github.com/JuliaPlots/Plots.jl/issues/5251
    @testset "edge attributes" begin
        A = [0 1 1; 1 0 1; 1 1 0]
        paths(key; kw...) = [s[key] for s in graphplot(A; kw...).series_list if s[:seriestype] ≡ :path]
        colors = PlotsBase.plot_color.([:red, :green, :blue])
        red = first(colors)
        @test paths(:linecolor; edgecolor = colors) == colors
        @test paths(:linecolor; edgecolor = permutedims(colors)) == colors
        @test paths(:linewidth; edgewidth = [1, 2, 3]) == [1, 2, 3]
        @test paths(:linestyle; edgestyle = [:dash, :dot, :solid]) == [:dash, :dot, :solid]
        @test paths(:line_z; edge_z = [1, 2, 3]) == [1, 2, 3]
        @test paths(:linecolor; edgecolor = colorant"red") == fill(red, 3)
        @test paths(:linewidth; edgewidth = 3) == [3, 3, 3]
        @test paths(:linecolor; edgecolor = [red]) == fill(red, 3)
        @test_throws "got 2 values for 3 edges" graphplot(A; edgecolor = colors[1:2])
    end

    @testset "node properties as ranges and views" begin
        A = [0 1 1; 1 0 1; 1 1 0]
        keys = (:fillcolor, :fill_z, :fillalpha, :linewidth, :linealpha, :linecolor, :linestyle, :x)
        state(k, v) = [[s[key] for key in keys] for s in graphplot(A; k => v, rng = StableRNG(1))[1].series_list]
        for (key, val) in (
                :nodecolor => 1:3, :node_z => 1:3, :nodealpha => 0.2:0.2:0.6, :nodestrokewidth => 1:3,
                :nodestrokealpha => 0.2:0.2:0.6, :nodestrokecolor => 1:3,
                :nodestrokestyle => view([:solid, :dash, :dot], 1:3), :nodeshape => view([:circle, :rect, :hexagon], 1:3),
            )
            @test isequal(state(key, val), state(key, collect(val)))
        end
    end

    @testset "stress" begin
        # summed over every pair of nodes, where it used to loop over the axes of `X`
        X = ([0.0, 1.0, 3.0], [0.0, 0.0, 0.0])
        @test GraphRecipes.stress(X, ones(3, 3), ones(3, 3)) == 0 + 4 + 1
        # which meant two nodes in 3D read out of bounds
        g = SimpleGraph(2)
        add_edge!(g, 1, 2)
        @test graphplot(g; dim = 3) isa PlotsBase.Plot
    end

    @testset "range as `node_z`" begin
        function fills(node_z)
            pl = graphplot(cycle_graph(5); node_z, rng = StableRNG(1))
            return map(s -> s[:fill_z], pl.series_list)
        end
        @test isequal(fills(1:5), fills([1, 2, 3, 4, 5]))
    end

    @testset "vectors in `layout_kw` are not changed" begin
        A = [0 1 0; 1 0 1; 0 1 0]
        for (method, kw) in (
                (:stress, (; x = [1.0, 3.0, 2.0], y = [2.0, 1.0, 4.0])),
                (:stress, (; x = [1, 3, 2], y = [2, 1, 4])),
                (:tree, (; positions = [1.0, 3.0, 2.0])),
                (:tree, (; layers = [0, 1, 2])),
            )
            layout_kw = Dict{Symbol, Any}(pairs(kw))
            before = deepcopy(layout_kw)
            graphplot(A; method, layout_kw, rng = StableRNG(1))
            @test layout_kw == before
        end
        x = [1.0]
        graphplot(zeros(1, 1); layout_kw = Dict(:x => x, :y => [2.0]))
        @test x == [1.0]
    end

    @testset "180" begin
        rng = StableRNG(1)
        mat = Symmetric(sparse(rand(rng, 0:1, 8, 8)))
        graphplot(mat; method = :arcdiagram, rng)
    end

    @testset "5335" begin
        g = SimpleGraph(1)
        add_edge!(g, 1, 1)
        @test graphplot(g; x = [1], y = [2]) isa PlotsBase.Plot
        @test graphplot([[1]]) isa PlotsBase.Plot
    end

    @testset "5241" begin
        g = SimpleDiGraph(Matrix{Int}(I, 2, 2))
        p = graphplot(g; method = :circular, nodeshape = :circle)
        nodes = last(p.series_list)
        for (i, s) in enumerate(filter(s -> s[:seriestype] ≡ :path, p.series_list))
            o = 3 - i
            d = hypot(nodes[:x][i] - nodes[:x][o], nodes[:y][i] - nodes[:y][o])
            @test all(hypot.(s[:x] .- nodes[:x][o], s[:y] .- nodes[:y][o]) .> d)
        end
    end

    @testset "5108" begin
        g = SimpleDiGraph(2)
        add_edge!(g, 1, 2)
        add_edge!(g, 1, 1)
        p = graphplot(g; curves = false, edgelabel = Dict((1, 2) => "a", (1, 1) => "b"))
        @test length(p[1][:annotations]) == 2
    end

    @testset "legend" begin
        A = [0 1 1; 1 0 1; 1 1 0]
        for method in (:stress, :chorddiagram)
            pl = graphplot(
                A; method, legend = true, label = ["a" "b" "c"], names = ["x", "y", "z"],
                edgelabel = Dict((1, 2) => "e"), edge_label_box = method ≡ :stress,
            )
            entries = filter(s -> s[:primary] && !isempty(s[:label]), pl.series_list)
            @test getindex.(entries, :label) == ["a", "b", "c"]
            @test all(s -> s[:markershape] ≡ :none, entries)
        end
    end

    @testset "chord diagram of three nodes is drawn whole" begin
        pl = graphplot([0 1 1; 1 0 1; 1 1 0]; method = :chorddiagram)
        for lims in (xlims(pl), ylims(pl))
            @test lims[1] < -1.05 && lims[2] > 1.05
        end
        # arcs of 96° with a gap in between
        arcs = filter(s -> s[:seriestype] ≡ :shape, pl.series_list)
        @test all(s -> hypot(s[:x][1] - s[:x][15], s[:y][1] - s[:y][15]) ≈ 2.1sind(48), arcs)
    end

    @testset "straight self edges are loops" begin
        for nodeshape in (:circle, :rect)
            pl = graphplot([1 1; 0 0]; curves = false, nodeshape, self_edge_size = 0.5)
            loop = first(s for s in pl[1].series_list if s[:x][1] != s[:x][end])
            x, y = loop[:x], loop[:y]
            reach = maximum(hypot.(x .- x[1], y .- y[1]))
            @test reach > 2hypot(x[end] - x[1], y[end] - y[1])
            @test all(PlotsBase.xlims(pl)[1] .< x .< PlotsBase.xlims(pl)[2])
            @test all(PlotsBase.ylims(pl)[1] .< y .< PlotsBase.ylims(pl)[2])
        end
    end

    @testset "5354" begin
        g = SimpleGraph(3)
        add_edge!(g, 1, 2)
        add_edge!(g, 2, 2)
        @test graphplot(g; dim = 3) isa PlotsBase.Plot
    end

    @testset "5247" begin
        @test graphplot(smallgraph(:karate); dim = 3, curves = false) isa PlotsBase.Plot
    end

    @testset "5238" begin
        x = [0.0, 0.0, 1.0]
        @test graphplot(SimpleDiGraph(path_graph(3)); x, y = x) isa PlotsBase.Plot
        @test graphplot(path_graph(3); x, y = x, z = x, dim = 3) isa PlotsBase.Plot
    end

    @testset "5248" begin
        A = zeros(Int, 7, 7)
        for (s, d) in ((1, 2), (1, 3), (2, 4), (2, 5), (3, 6), (3, 7))
            A[s, d] = 1
        end
        # the root of a `:tree` layout is on the side given by `root`, as for `:buchheim`
        for root in (:top, :bottom, :left, :right)
            nodes = graphplot(A; method = :tree, root, rng = StableRNG(1))[1].series_list[end]
            x, y = nodes[:x], nodes[:y]
            side = (top = y[1] > maximum(y[2:end]), bottom = y[1] < minimum(y[2:end]), left = x[1] < minimum(x[2:end]), right = x[1] > maximum(x[2:end]))
            @test side[root]
        end
    end

    @testset "5242" begin
        x = [0.0, 1.0, 2.0]
        @test PlotsBase.RecipesPipeline.is3d(graphplot(path_graph(3); x, y = x, z = x)[1])
        @test !PlotsBase.RecipesPipeline.is3d(graphplot(path_graph(3); x, y = x)[1])
    end

    @testset "5244 5245 5252 5279 5265 5239" begin
        g = [0 1 1; 1 0 1; 1 1 0]
        # nodes without a name keep their size
        @test graphplot(g; names = ["", "a", ""], nodeshape = :circle, curves = false) isa PlotsBase.Plot
        @test GraphRecipes.annotation_extent(Dict(), (0, 0, "", 1))[1][2] > 0
        # nothing and missing are not drawn as text
        p = graphplot(g; names = [nothing, missing, "c"], curves = false)
        @test [a[3].str for a in p[1][:annotations]] == ["", "", "c"]
        # the edgelabel given is not changed, and any AbstractDict is accepted
        el = Dict{Any, Any}((1, 2) => "+")
        graphplot(g; edgelabel = el)
        @test collect(keys(el)) == [(1, 2)]
        @test graphplot(g; edgelabel = Base.ImmutableDict((1, 2) => "+")) isa PlotsBase.Plot
        # edge labels with tree layouts
        tree = [0 1 1; 0 0 0; 0 0 0]
        for method in (:tree, :buchheim)
            @test graphplot(tree; method, edgelabel = Dict((1, 2) => "a", (1, 3) => "b")) isa PlotsBase.Plot
        end
        # a tree of a single node
        struct Leaf5239 end
        AbstractTrees.children(::Leaf5239) = ()
        @test plot(TreePlot(Leaf5239())) isa PlotsBase.Plot
    end

    @testset "names over several lines" begin
        extent(str) = GraphRecipes.annotation_extent(Dict(), (0, 0, str, 1))
        @test extent("abcdefghij\nab\nabc")[1] == extent("abcdefghij")[1]
        @test extent("abcdefghij\nab\nabc")[2] ≈ 3extent("abcdefghij")[2]
        # round nodes only take the width
        @test extent("a\nb\nc")[1][2] ≈ 1.3extent("a\nb\nc")[2][2]
    end

    @testset "`size = :auto`" begin
        g = [0 1 1; 1 0 1; 1 1 0]
        for size in (:auto, (800, :auto), (:auto, 400))
            p = graphplot(g; names = ["a", "b", "c"], edgelabel = Dict((1, 2) => "x"), size)
            @test p isa PlotsBase.Plot
        end
        @test GraphRecipes.annotation_extent(Dict(:size => (1200, :auto)), (0, 0, "a", 10)) ==
            GraphRecipes.annotation_extent(Dict(:size => (1200, 400)), (0, 0, "a", 10))
    end

    @testset "width of a label" begin
        width(str, p = Dict()) = GraphRecipes.annotation_extent(p, (0, 0, str, 1))[1][2]
        @test width("mmmmmm") > width("aaaaaa")
        @test width("AAAAAA") > width("aaaaaa")
        @test width("字字字字") > width("aaaa")
        @test width("iiiiii") == width("aaaaaa") == width("123456")
        wide = Dict(:size => (1200, 400), :aspect_ratio => 1)
        @test width("abc", wide) ≈ width("abc")
        @test width("abc", Dict(:size => (1200, 400), :aspect_ratio => :none)) ≈ width("abc") / 2
        height(p) = GraphRecipes.annotation_extent(p, (0, 0, "abc", 1))[2][2]
        @test height(Dict(:size => (400, 1200))) ≈ height(Dict())
    end

    @testset "limits take in the named nodes" begin
        name = "a name too long for the margin"
        kw = (names = [name, "b"], x = [0.0, 1.0], y = [0.0, 1.0], nodeshape = :rect, curves = false)
        p = graphplot(path_graph(2); kw...)
        left = minimum(minimum(filter(isfinite, s[:x])) for s in p[1].series_list if s[:seriestype] ≡ :shape)
        @test PlotsBase.xlims(p[1])[1] < left
        # limits given are kept, and those around nodes that fit are not changed
        @test PlotsBase.xlims(graphplot(path_graph(2); kw..., xlims = (-0.1, 1.1))[1]) == (-0.1, 1.1)
        @test all(PlotsBase.xlims(graphplot(path_graph(2); kw..., names = ["a", "b"])[1]) .≈ (-0.2, 1.2))
    end

    @testset "node boxes follow the limits" begin
        # widths of the boxes, and the span of the y axis which sets the scale of this plot
        function boxes(; kw...)
            p = graphplot(
                [0 1 1; 1 0 1; 1 1 0]; names = ["AAAAAAAAAAA", "iiiiiiiiiiiii", "c"],
                nodeshape = :rect, rng = StableRNG(1), kw...,
            )
            lo, hi = PlotsBase.ylims(p[1])
            return [-(reverse(extrema(filter(isfinite, s[:x])))...) for s in p[1].series_list if s[:seriestype] ≡ :shape], hi - lo
        end
        relative(; kw...) = ((w, span) = boxes(; kw...); w ./ span)
        @test length(relative()) == 3
        @test relative(axis_buffer = 1.0) ≈ relative()
        @test relative(ylims = (-1, 2)) ≈ relative()
        # they only grow, and `nodesize` stays relative to positions which were given
        @test boxes(axis_buffer = 0.0)[1] ≈ boxes()[1]
        given = (x = [0.0, 10.0, 5.0], y = [0.0, 0.0, 10.0])
        @test boxes(; given..., axis_buffer = 1.0)[1] ≈ boxes(; given...)[1]
        # limits left to the backend keep the size
        for lims in (:auto, (:auto, 2), (-2, Inf))
            @test GraphRecipes.annotation_extent(Dict(:xlims => lims), (0, 0, "a", 1)) ==
                GraphRecipes.annotation_extent(Dict(), (0, 0, "a", 1))
        end
    end

    @testset "5287" begin
        widths(; kw...) = [
            maximum(s[:x]) - minimum(s[:x]) for s in graphplot(
                    [0 1 1; 1 0 1; 1 1 0]; names = ["a", "bbbbbbbb", "cc"], nodeshape = :rect, curves = false, kw...,
                )[1].series_list if s[:seriestype] ≡ :shape
        ]
        @test !allequal(widths())
        w = widths(; fit_names = false)
        @test all(≈(first(w)), w)
        @test widths(; fit_names = false, nodesize = 0.2) ≈ 2w
        @test widths(; fit_names = false, nodesize = [0.1, 0.2, 0.3]) ≈ [1, 2, 3] .* w
        @test widths(; fit_names = false, nodesize = [0.1 0.2 0.3]) ≈ [1, 2, 3] .* w
    end

    @testset "size of 3d nodes" begin
        sizes(; kw...) = graphplot([0 1 1; 1 0 1; 1 1 0]; dim = 3, kw...)[1].series_list[end][:markersize]
        @test all(≈(5), sizes())
        @test all(≈(8), sizes(; nodesize = 8))
        @test vec(sizes(; nodesize = [2, 3, 4])) ≈ [2, 3, 4]
        @test vec(sizes(; node_weights = 1:3)) ≈ 5 .* [8, 13, 18] ./ 13
        z = [1, 2, 3]
        @test all(≈(5), graphplot([0 1 1; 1 0 1; 1 1 0]; x = z, y = z, z)[1].series_list[end][:markersize])
    end

    @testset "tree layout of a graph with a cycle" begin
        # the edges against the tree loop around, with more points than the others
        g = [0 1 1 0; 0 0 1 1; 0 0 0 1; 1 0 0 0]
        for seed in 1:4
            @test graphplot(g; method = :tree, root = :left, rng = StableRNG(seed)) isa PlotsBase.Plot
        end
    end

    @testset "spectral layout in 2d and 3d" begin
        for (n, dim) in ((3, 2), (4, 3))
            x, y, z = GraphRecipes.spectral_graph(Matrix(adjacency_matrix(cycle_graph(n))); dim)
            @test length(x) == n && (z ≡ nothing) == (dim == 2)
        end
        @test graphplot([0 1 1; 1 0 1; 1 1 0]; method = :spectral) isa PlotsBase.Plot
    end

    @testset "edge labels, self edges and 3d layouts" begin
        A = [0 1 1; 1 0 1; 1 1 0]
        labels = ["" "a" "b"; "a" "" "c"; "b" "c" ""]
        for edgelabel in (labels, vec(labels))  # a matrix, or its entries in a vector
            @test sort([ann[3].str for ann in graphplot(A; edgelabel)[1][:annotations]]) == ["a", "b", "c"]
        end
        @test length(plot(complete_graph(3))[1].series_list) == length(graphplot(complete_graph(3))[1].series_list)
        pl = graphplot([[1, 2], [1]]; names = ["a", "b"], nodeshape = :circle, self_edge_size = 0.25)
        @test show(devnull, MIME("image/png"), pl) isa Nothing
        for method in (:spring, :sfdp)
            @test graphplot(A; dim = 3, method)[1][1][:z] ≢ nothing
        end
    end
end

@testset "utils.jl" begin
    rng = StableRNG(1)
    @test GraphRecipes.directed_curve(0.0, 1.0, 0.0, 1.0; rng) ==
        GraphRecipes.directed_curve(0, 1, 0, 1; rng)

    @test GraphRecipes.isnothing(nothing) == PlotsBase.isnothing(nothing)
    @test GraphRecipes.isnothing(missing) == PlotsBase.isnothing(missing)
    @test GraphRecipes.isnothing(NaN) == PlotsBase.isnothing(NaN)
    @test GraphRecipes.isnothing(0) == PlotsBase.isnothing(0)
    @test GraphRecipes.isnothing(1) == PlotsBase.isnothing(1)
    @test GraphRecipes.isnothing(0.0) == PlotsBase.isnothing(0.0)
    @test GraphRecipes.isnothing(1.0) == PlotsBase.isnothing(1.0)

    for (s, e) in [(rand(rng), rand(rng)) for i in 1:100]
        @test GraphRecipes.partialcircle(s, e) == PlotsBase.partialcircle(s, e)
    end

    @testset "nearest_intersection" begin
        @test GraphRecipes.nearest_intersection(0, 0, 3, 3, [(1, 0), (0, 1)]) ==
            (0, 0, 0.5, 0.5)
        @test GraphRecipes.nearest_intersection(1, 2, 1, 2, []) == (1, 2, 1, 2)
    end

    @testset "unoccupied_angle" begin
        @test GraphRecipes.unoccupied_angle(1, 1, [1, 1, 1, 1], [2, 0, 3, -1]) == 2pi
    end

    @testset "islabel" begin
        @test GraphRecipes.islabel("hi")
        @test GraphRecipes.islabel(1)
        @test !GraphRecipes.islabel(missing)
        @test !GraphRecipes.islabel(NaN)
        @test !GraphRecipes.islabel(false)
        @test !GraphRecipes.islabel("")
    end

    @testset "control_point" begin
        @test GraphRecipes.control_point(0, 0, 6, 0, 4) == (4, 3)
    end

    # TODO: Actually test that the aliases produce the same plots, rather than just
    # checking that they don't error. Also, test all of the different aliases.
    @testset "Aliases" begin
        A = [1 0 1 0; 0 0 1 1; 1 1 1 1; 0 0 1 1]
        graphplot(A; markercolor = :red, markershape = :rect, markersize = 0.5, rng)
        graphplot(A; nodeweights = 1:4, rng)
        graphplot(A; curvaturescalar = 0, rng)
        graphplot(A; el = Dict((1, 2) => ""), elb = true, rng)
        graphplot(A; ew = (s, d, w) -> 3, rng)
        graphplot(A; ses = 0.5, rng)
    end
end

cd(joinpath(@__DIR__, "..", "..", "assets", "GraphRecipes")) do
    @testset "FIGURES" begin
        @plottest random_labelled_graph() "random_labelled_graph.png" popup = !isci() tol =
            itol()

        @plottest random_3d_graph() "random_3d_graph.png" popup = !isci() tol = itol()

        @plottest light_graphs() "light_graphs.png" popup = !isci() tol = itol()

        @plottest directed() "directed.png" popup = !isci() tol = itol()

        @plottest marker_properties() "marker_properties.png" popup = !isci() tol = itol()

        @plottest edgelabel() "edgelabel.png" popup = !isci() tol = itol()

        @plottest selfedges() "selfedges.png" popup = !isci() tol = itol()

        @plottest multigraphs() "multigraphs.png" popup = !isci() tol = itol()

        @plottest arc_chord_diagrams() "arc_chord_diagrams.png" popup = !isci() tol = itol()

        @plottest ast_example() "ast_example.png" popup = !isci() tol = itol()

        @plottest julia_type_tree() "julia_type_tree.png" popup = !isci() tol = itol(2.0e-2)
        @plottest julia_dict_tree() "julia_dict_tree.png" popup = !isci() tol = itol()

        @plottest funky_edge_and_marker_args() "funky_edge_and_marker_args.png" popup =
            !isci() tol = itol()

        @plottest custom_nodeshapes_single() "custom_nodeshapes_single.png" popup = !isci() tol =
            itol()

        @plottest custom_nodeshapes_various() "custom_nodeshapes_various.png" popup =
            !isci() tol = itol()
    end

    @testset "README" begin
        @plottest julia_logo_pun() "readme_julia_logo_pun.png" popup = !isci() tol = itol()
    end
end

@testset "curved edges between the same nodes" begin
    with(:gr) do
        paths(pl) = filter(s -> s[:seriestype] ≡ :path, pl.series_list)

        pl = graphplot([1, 2], [2, 1]; x = [0.0, 0.0], y = [0.0, 1.0])
        left, right = sort(paths(pl); by = s -> sum(s[:x]))
        @test maximum(left[:x]) < 0.01 && minimum(left[:x]) < -0.04
        @test minimum(right[:x]) > -0.01 && maximum(right[:x]) > 0.04

        kw = (x = [0.0, 1.0], y = [0.0, 0.0], curvature_scalar = 0.08)
        pl = graphplot(fill(1, 5), fill(2, 5); kw...)
        lowest = minimum(s -> minimum(s[:y]), paths(pl))
        @test PlotsBase.ylims(pl[1])[1] < lowest

        pl = graphplot(fill(1, 5), fill(2, 5); ylims = (-0.1, 0.1), kw...)
        @test PlotsBase.ylims(pl[1]) == (-0.1, 0.1)
    end
end

@testset "names with a font" begin
    widths(names) = map(
        s -> -(-(extrema(filter(!isnan, s[:x]))...)),
        filter(
            s -> s[:seriestype] ≡ :shape,
            graphplot([0 1; 1 0]; x = [0, 1], y = [0, 0], nodeshape = :rect, names).series_list,
        ),
    )
    plain = widths(["ab", "b"])
    @test widths([text("ab", :red), text("b")]) == plain
    @test widths([("ab", :red), ("b", 8)]) == plain
end

@testset "graph inputs and self edges on circles" begin
    @test GraphRecipes.get_source_destiny_weight([0 1; 2 0]) == ([1, 2], [2, 1], [1, 2])
    @test GraphRecipes.get_adjacency_list([0 1; 1 0]) == [[2], Int[]]  # one edge, undirected
    @test_throws "same length" GraphRecipes.get_source_destiny_weight([1, 2], [1])
    @test_throws "same length" GraphRecipes.get_source_destiny_weight([1, 2], [1, 2], [1])
    @test length(graphplot([1 1; 1 0]; nodeshape = :circle, self_edge_size = 0.2).series_list) == 6
end
