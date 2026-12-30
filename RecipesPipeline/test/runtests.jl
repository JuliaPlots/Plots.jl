using RecipesPipeline
using BenchmarkTools
using StableRNGs
using Test

import Dates
import RecipesPipeline: _prepare_series_data, _apply_type_recipe
import RecipesBase
import RecipesBase: @recipe

println('='^20 * " RecipesPipeline " * '='^20)

@testset "DefaultsDict" begin
    dd = DefaultsDict(Dict(:foo => 1, :bar => missing), Dict(:foo => nothing, :baz => 'x'))

    @test all(explicitkeys(dd) .== [:bar, :foo])
    @test all(defaultkeys(dd) .== [:baz, :foo])

    @test copy(dd) isa DefaultsDict
    @test RecipesBase.is_explicit(dd, :foo)
    @test RecipesBase.is_default(dd, :baz)
    @test dd[:foo] == 1
    @test dd[:bar] ≡ missing
    @test dd[:baz] == 'x'

    get!(dd, :qux, 100)
    @test dd[:qux] == 100

    delete!(dd, :qux)
    @test !haskey(dd, :qux)

    # github.com/JuliaPlots/Plots.jl/issues/4437
    dd = DefaultsDict(Dict{Symbol, Any}(:a => 1, :b => 2), Dict{Symbol, Any}(Symbol(:k, i) => i for i in 1:100))
    dd[:k3] = -3
    @test length(dd) == length(collect(dd)) == 102
    @test collect(keys(dd))[1:3] == collect(explicitkeys(dd))
    @test Dict(dd) == merge(dd.defaults, dd.explicit)
    function count_pairs(d)
        n = 0
        for _ in d
            n += 1
        end
        return n
    end
    count_pairs(dd)
    @test @allocated(count_pairs(dd)) == 0
    @test isempty(DefaultsDict(Dict{Symbol, Any}(), Dict{Symbol, Any}()))
end

@testset "coverage" begin
    @test RecipesPipeline.userrecipe_signature_string((missing, 1)) ==
        "(::Missing, ::Int64)"
    @test RecipesPipeline.typerecipe_signature_string(1) == "(::Type{Int64}, ::Int64)"
    @test RecipesPipeline.plotrecipe_signature_string(:wireframe) ==
        "(::Type{Val{:wireframe}}, ::AbstractPlot)"
    @test RecipesPipeline.seriesrecipe_signature_string(:wireframe) ==
        "(::Type{Val{:wireframe}}, x, y, z)"

    plt = nothing
    plotattributes = Dict(:x => 1, :y => "", :z => nothing, :seriestype => :path)
    kw_list = [:foo, :bar]
    kw = (; foo = 1, bar = nothing)
    @test RecipesPipeline.preprocess_attributes!(plt, plotattributes) isa Nothing
    @test !RecipesPipeline.is_subplot_attribute(plt, :foo)
    @test !is_axis_attribute(plt, :foo)

    @test process_userrecipe!(plt, [:foo], :bar) == [:foo, :bar]
    @test type_alias(plt, :wireframe) ≡ :wireframe

    @test plot_setup!(plt, plotattributes, kw_list) isa Nothing
    @test slice_series_attributes!(plt, kw_list, kw) isa Nothing
    @test process_sliced_series_attributes!(plt, kw_list) isa Nothing

    @test RecipesPipeline.series_defaults(plt) == Dict{Symbol, Any}()
    @test !RecipesPipeline.is_seriestype_supported(plt, :wireframe)
    @test RecipesPipeline.add_series!(plt, kw) isa Nothing

    surface = Surface(zeros(Float32, 1, 2))
    @test copy(surface) isa Surface
    @test eltype(surface) == Float32

    volume = Volume(zeros(Float32, 1, 2, 3))
    @test copy(volume) isa Volume
    @test Volume(ones(Int, 2, 2, 2), 1:3, 1:3, 0:0.5:1).z_extents === (0.0, 1.0)
    @test Array(volume) |> size == (1, 2, 3)
    @test Array(Volume(reshape(1:24, 2, 3, 4))) == reshape(1:24, 2, 3, 4)
    @test eltype(volume) == Float32

    @test RecipesPipeline._compute_x(nothing, nothing, zeros(2, 3, 4)) == 1:2
    @test RecipesPipeline._compute_x(x -> 2x, 1:3, missing) == [2, 4, 6]

    @test RecipesPipeline._compute_y(nothing, nothing, zeros(2, 3, 4)) == 1:3

    @test RecipesPipeline._compute_z(1:2, 3:4, [5 7; 8 0]) isa Surface

    @test RecipesPipeline._nobigs(zeros(BigFloat, 2)) |> eltype == Float64
    @test RecipesPipeline._nobigs(zeros(BigInt, 2)) |> eltype == Int64

    @test dateformatter(1) == "0001-01-01"
    @test dateformatter(1.0) == "0001-01-01"
    @test dateformatter(1.5) == "0001-01-01T12:00:00"
    @test datetimeformatter(1) == "0000-12-31T00:00:00.001"
    @test timeformatter(1) == "00:00:00.000000001"
    @test RecipesPipeline.epochdays2epochms(1) == 86_400_000

    @test RecipesBase.is_key_supported("key")
end

@testset "_apply_type_recipe" begin
    plt = nothing
    plotattributes = Dict{Symbol, Any}(:plot_object => plt)
    @test _apply_type_recipe(plotattributes, [1, 2, 3], :x) == [1, 2, 3]
    @test _apply_type_recipe(plotattributes, [[1, 2], [3, 4]], :x) == [[1, 2], [3, 4]]
    res = _apply_type_recipe(plotattributes, [Dates.Date(2001)], :x)
    @test typeof(res) <: Formatted
    @test res.data == [Dates.value(Dates.Date(2001))]
    @test res.formatter(Dates.value(Dates.Date(2001))) == "2001-01-01"
    @test res.inverse(Dates.value(Dates.Date(2001))) == Dates.Date(2001)
    @test res.inverse(Dates.value(Dates.Date(2001)) + 0.5) == Dates.DateTime(2001, 1, 1, 12)

    res = _apply_type_recipe(plotattributes, [[Dates.Date(2001)]], :x)
    @test typeof(res) <: Formatted
    @test res.data == [[Dates.value(Dates.Date(2001))]]
    @test res.formatter(Dates.value(Dates.Date(2001))) == "2001-01-01"

    struct Test1 <: Number
        val::Float64
    end

    @recipe f(::Type{T}, v::T) where {T <: AbstractVector{<:Test1}} = map(x -> x.val + 1, v)

    @test _apply_type_recipe(plotattributes, Test1.([1, 2, 3]), :x) == [2.0, 3.0, 4.0]
    @test _apply_type_recipe(plotattributes, [Test1.([1, 2, 3])], :x) == [[2.0, 3.0, 4.0]]
    # the element type need not say it is a vector of vectors
    @test _apply_type_recipe(plotattributes, Any[Test1.([1, 2, 3]), Test1.([4])], :x) ==
        [[2.0, 3.0, 4.0], [5.0]]
    res = _apply_type_recipe(plotattributes, Any[[Dates.Date(2001)], [Dates.Date(2002)]], :x)
    @test typeof(res) <: Formatted
    @test res.data == [[Dates.value(Dates.Date(2001))], [Dates.value(Dates.Date(2002))]]

    struct Test2 <: Number
        val::Float64
    end

    @recipe f(::Type{T}, v::T) where {T <: AbstractVector{<:AbstractVector{<:Test2}}} =
        map(x -> map(y -> y.val + 2, x), v)

    @test _apply_type_recipe(plotattributes, Test2.([1, 2, 3]), :x) == Test2.([1, 2, 3])
    @test _apply_type_recipe(plotattributes, [Test2.([1, 2, 3])], :x) == [[3.0, 4.0, 5.0]]

    # elements which are series of their own take their type recipe one by one (#4000)
    struct Test3
        v::Vector{Int}
    end
    @recipe f(::Type{Test3}, t::Test3) = t.v

    for v in ([Test3([1, 2]), Test3([3])], [[1, 2], Test3([3])], Any[Test3([1, 2]), [3]])
        @test _apply_type_recipe(plotattributes, v, :y) == [[1, 2], [3]]
    end
    v = Any[1, missing, [3]]
    @test _apply_type_recipe(plotattributes, v, :y) ≡ v
    v = [:a, :b]
    @test _apply_type_recipe(plotattributes, v, :y) ≡ v
end

@testset "callable objects are functions (#1087)" begin
    struct Callable end
    (::Callable)(x) = 2x
    struct Callable2 end
    (::Callable2)(x, y) = x + y
    struct NotCallable end
    plotattributes = Dict{Symbol, Any}(:plot_object => nothing)

    f = _apply_type_recipe(plotattributes, Callable(), :x)
    @test f isa Function && f(1.5) == 3.0
    f = _apply_type_recipe(plotattributes, Callable2(), :z)
    @test f isa Function && f(1, 2) == 3
    fs = _apply_type_recipe(plotattributes, [Callable(), sin], :x)
    @test all(f -> f isa Function, fs) && fs[1](1.5) == 3.0 && fs[2] ≡ sin
    for v in (NotCallable(), Float64, identity, 1, "a", :a, 1:3, [NotCallable()])
        @test _apply_type_recipe(plotattributes, v, :x) ≡ v
    end
end

@testset "_prepare_series_data" begin
    @test_throws ErrorException _prepare_series_data(:test)
    @test _prepare_series_data(nothing) ≡ nothing
    @test _prepare_series_data((1.0, 2.0)) ≡ (1.0, 2.0)
    @test _prepare_series_data(identity) ≡ identity
    @test _prepare_series_data(1:5:10) ≡ 1:5:10
    a = ones(Union{Missing, Float64}, 100, 100)
    sd = _prepare_series_data(a)
    @test sd == a
    @test eltype(sd) == Float64
    a .= missing
    sd = _prepare_series_data(a)
    @test eltype(sd) == Float64
    @test all(isnan, sd)
    a = fill(missing, 100, 100)
    sd = _prepare_series_data(a)
    @test eltype(sd) == Float64
    @test all(isnan, sd)
    sd = _prepare_series_data(skipmissing(1:5))
    @test length(sd) == 5
    # TODO String, Volume etc
end

@testset "functions returning missing (#1706)" begin
    f(x) = x < 0 ? missing : x
    @test isequal(RecipesPipeline._compute_y(-2:2, f, nothing), [NaN, NaN, 0, 1, 2])
    xs, ys = RecipesPipeline._scaled_adapted_grid(f, :identity, :identity, -2, 2)
    @test any(isnan, ys) && all(y -> isnan(y) || y ≥ 0, ys)
end

@testset "keeps_infinite" begin
    RecipesPipeline.keeps_infinite(::Type{Val{:unbounded}}) = true
    data(v, st) = only(RecipesPipeline._series_data_vector(v, Dict{Symbol, Any}(:seriestype => st)))
    @test isequal(data([1, missing, Inf], :unbounded), [1, NaN, Inf])
    @test isequal(data([1, missing, Inf], :path), [1, NaN, NaN])
end

@testset "takes_positions" begin
    import RecipesPipeline: _series_data_vector

    # nothing opts in here, the series types that do live in `PlotsBase`
    for st in (:path, :scatter, :bar, :heatmap)
        @test !takes_positions(st)
    end
    @test !takes_positions(Dict{Symbol, Any}())  # defaults to `:path`

    RecipesPipeline.takes_positions(::Type{Val{:at_positions}}) = true
    @test takes_positions(:at_positions)
    @test takes_positions(Dict{Symbol, Any}(:seriestype => :at_positions))

    # a lone position becomes a one element series once a series type opts in
    pa = Dict{Symbol, Any}(:seriestype => :at_positions)
    for v in (0.73, 3, -2, 1 // 2)
        @test _series_data_vector(v, pa) == [_prepare_series_data([v])]
    end

    # everything else is unchanged: an integer asks for that many empty series, and any
    # other lone number is still an error
    pa = Dict{Symbol, Any}(:seriestype => :path)
    @test _series_data_vector(3, pa) == [zeros(0) for _ in 1:3]
    @test_throws ErrorException _series_data_vector(0.73, pa)
end

@testset "treats_y_as_x" begin
    import RecipesPipeline: SliceIt, Formatted

    # nothing opts in here, the series types that do live in `PlotsBase`
    for st in (:path, :scatter, :bar, :heatmap)
        @test !treats_y_as_x(st)
    end
    @test !treats_y_as_x(Dict{Symbol, Any}())  # defaults to `:path`

    RecipesPipeline.treats_y_as_x(::Type{Val{:along_x}}) = true
    @test treats_y_as_x(:along_x)
    @test treats_y_as_x(Dict{Symbol, Any}(:seriestype => :along_x))

    # a formatter the `y` data carries follows it to the axis it is drawn against
    fmt(v) = string(v)
    for (st, key) in ((:path, :y_formatted), (:along_x, :x_formatted))
        pa = Dict{Symbol, Any}(:seriestype => st)
        RecipesBase.apply_recipe(pa, SliceIt, nothing, Formatted([1.0, 2.0], fmt), nothing)
        @test pa[key].formatter ≡ fmt
        @test !haskey(pa, key ≡ :x_formatted ? :y_formatted : :x_formatted)
    end
end

@testset "unzip" begin
    x, y, z = unzip([(1.0, 2.0, 3.0), (1.0, 2.0, 3.0)])
    @test all(x .== 1.0) && all(y .== 2.0) && all(z .== 3.0)
    x, y, z = unzip(Tuple{Float64, Float64, Float64}[])
    @test isempty(x) && isempty(y) && isempty(z)
end

@testset "group" begin
    include("test_group.jl")
end
