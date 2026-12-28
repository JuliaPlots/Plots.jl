import RecipesBase as RB
using REPL
using StableRNGs
using Test

println('='^20 * " RecipesBase " * '='^20)

const KW = Dict{Symbol, Any}

include("test_api.jl")

RB.is_key_supported(k::Symbol) = true

for t in map(i -> Symbol(:T, i), 1:10)
    @eval struct $t end
end

struct Dummy end

RB.@recipe function plot(t::Dummy, args...) end

@testset "error without a plotting package" begin
    for f in (RB.plot, RB.plot!)
        err = @test_throws MethodError f(Dummy())
        @test occursin("using Plots", sprint(showerror, err.value))
    end
end

@testset "coverage" begin
    @test !RB.group_as_matrix(nothing)
    @test RB.apply_recipe(KW(:foo => 1)) == ()

    @test RB.to_symbol(:x) ≡ :x
    @test RB.to_symbol(QuoteNode(:x)) ≡ :x

    @test RB._equals_symbol(:x, :x)
    @test RB._equals_symbol(QuoteNode(:x), :x)
    @test !RB._equals_symbol(nothing, :x)

    @test RB.gettypename(:x) ≡ :x
    @test RB.gettypename(:(Foo{T})) ≡ :Foo

    RB.recipetype(::Val{:Dummy}, args...) = nothing
    @test RB.recipetype(:Dummy, 1:10) isa Nothing
    @test_throws ErrorException RB.recipetype(:NotDefined)
end

@testset "layout" begin
    grid(x, y) = (x, y)  # fake `grid` function for `Plots`
    @test RB.@layout([a b; c]) isa Matrix
    @test RB.@layout([a{0.3w}; b{0.2h}]) isa Matrix
    @test first(RB.@layout([a{1w}; b])).width ≡ 1.0
    @test RB.@layout([a{0.3w} [grid(3, 3); b{0.2h}]]) isa Matrix
    @test RB.@layout([_ ° _; ° ° °; ° ° °]) isa Matrix
    l = RB.@layout([a b])
    @test RB.@layout($l) ≡ l
    @test RB.@layout([$l])[1] ≡ l
    @test RB.@layout([c; $l])[2] ≡ l
    @test RB.@layout([c d; $l])[2] ≡ l
    @test RB.@layout([c $l])[2] ≡ l
end

@testset "@recipe" begin
    """
    make sure the attribute dictionary was populated correctly,
    and the returned arguments are as expected
    """
    function check_apply_recipe(T::DataType, expect)
        # this is similar to how Plots would call the method
        plotattributes = KW(:customcolor => :red)

        data_list = RB.apply_recipe(plotattributes, T(), 2)
        @test data_list[1].args == (rand(StableRNG(1), 10, 2),)
        @test plotattributes == expect
    end

    @testset "simple parametric type" begin
        @test_throws MethodError RB.apply_recipe(KW(), T1())

        RB.@recipe function plot(t::T1, n::N = 1; customcolor = :green) where {N <: Integer}
            :markershape --> :auto, :require
            :markercolor --> customcolor, :force
            :xrotation --> 5
            :zrotation --> 6, :quiet
            rand(StableRNG(1), 10, n)
        end

        check_apply_recipe(
            T1,
            KW(
                :customcolor => :red,
                :markershape => :auto,
                :markercolor => :red,
                :xrotation => 5,
                :zrotation => 6,
            ),
        )
    end

    @testset "parametric type with where" begin
        @test_throws MethodError RB.apply_recipe(KW(), T2())

        RB.@recipe function plot(t::T2, n::N = 1; customcolor = :green) where {N <: Integer}
            :markershape --> :auto, :require
            :markercolor --> customcolor, :force
            :xrotation --> 5
            :zrotation --> 6, :quiet
            rand(StableRNG(1), 10, n)
        end

        check_apply_recipe(
            T2,
            KW(
                :customcolor => :red,
                :markershape => :auto,
                :markercolor => :red,
                :xrotation => 5,
                :zrotation => 6,
            ),
        )
    end

    @testset "parametric type with double where" begin
        @test_throws MethodError RB.apply_recipe(KW(), T3())

        RB.@recipe function plot(
                t::T3,
                n::N = 1,
                m::M = 0.0;
                customcolor = :green,
            ) where {N <: Integer} where {M <: Float64}
            :markershape --> :auto, :require
            :markercolor --> customcolor, :force
            :xrotation --> 5
            :zrotation --> 6, :quiet
            rand(StableRNG(1), 10, n)
        end

        check_apply_recipe(
            T3,
            KW(
                :customcolor => :red,
                :markershape => :auto,
                :markercolor => :red,
                :xrotation => 5,
                :zrotation => 6,
            ),
        )
    end

    @testset "manual access of plotattributes" begin
        @test_throws MethodError RB.apply_recipe(KW(), T4())

        RB.@recipe function plot(t::T4, n = 1; customcolor = :green)
            :markershape --> :auto, :require
            :markercolor --> customcolor, :force
            :xrotation --> 5
            :zrotation --> 6, :quiet
            plotattributes[:hello] = "hi"
            plotattributes[:world] = "world"
            rand(StableRNG(1), 10, n)
        end
        check_apply_recipe(
            T4,
            KW(
                :customcolor => :red,
                :markershape => :auto,
                :markercolor => :red,
                :xrotation => 5,
                :zrotation => 6,
                :hello => "hi",
                :world => "world",
            ),
        )
    end

    @testset "no force" begin
        @test_throws MethodError RB.apply_recipe(KW(), T5())

        RB.@recipe function plot(t::T5, n::Integer = 1)
            customcolor --> :notred
            rand(StableRNG(1), 10, n)
        end

        check_apply_recipe(T5, KW(:customcolor => :red))
    end

    # github.com/JuliaPlots/Plots.jl/issues/5114
    @testset "required keyword" begin
        RB.@recipe function plot(t::T8, n::Integer = 1; offset, scale = 2)
            customcolor --> :red
            scale .* rand(StableRNG(1), 10, n) .+ offset
        end

        plotattributes = KW(:offset => 1)
        data_list = RB.apply_recipe(plotattributes, T8(), 2)
        @test only(data_list).args == (2 .* rand(StableRNG(1), 10, 2) .+ 1,)
        @test plotattributes[:customcolor] ≡ :red

        # a keyword without a default is required, as it is for a function
        @test_throws UndefKeywordError(:offset) RB.apply_recipe(KW(), T8(), 2)

        # the keywords are in `plotattributes` already, so there is nothing to splat
        @test_throws "is not supported in a recipe signature" @eval RB.@recipe function plot(
                t::T8, n::Integer, m::Integer; kw...,
            )
            1
        end
    end

    @testset "typed keywords (#4434)" begin
        struct T9 end
        RB.@recipe function f(::T9, ::T = 1; n::Int = 2, v::Union{Nothing, T} = nothing, req::AbstractString) where {T}
            [n, v, req]
        end
        args(kw...) = only(RB.apply_recipe(KW(kw...), T9())).args
        @test args(:req => "a") == ([2, nothing, "a"],)
        @test args(:req => "a", :n => 3, :v => 4) == ([3, 4, "a"],)
        @test_throws TypeError args(:req => "a", :n => 3.0)
        @test_throws TypeError args(:req => "a", :v => 4.0)
        @test_throws TypeError args(:req => :a)
        @test_throws UndefKeywordError(:req) args()
    end

    @testset "a body that ends by setting an attribute returns no arguments (#4426)" begin
        RB.@recipe function plot(t::T9, n::Integer)
            RB.@series begin
                y := n
            end
            x := 1
            ribbon --> 2n
        end
        data_list = RB.apply_recipe(KW(), T9(), 3)
        @test [d.args for d in data_list] == [(), ()]
        @test data_list[2].plotattributes[:ribbon] == 6
    end
end  # @testset "@recipe"

struct T11 end

@testset "a forced attribute goes through `force_attribute!`" begin
    RB.force_attribute!(d::KW, k::Symbol, v) = (k ≡ :forced11 && (d[:other11] = v); d[k] = v)

    RB.@recipe function f(::T11)
        forced11 := 1
        plain11 --> 2
        flagged11 --> 3, :force
        key = :forced11
        :($key) := 4  # a computed key is only assigned
        []
    end

    d = RB.apply_recipe(KW(), T11())[1].plotattributes
    @test d == KW(:forced11 => 4, :other11 => 1, :plain11 => 2, :flagged11 => 3)
end

struct T10 end

@testset "a stored default of a recipe keyword" begin
    RB.set_recipe_default!(d::KW, k::Symbol) = (k ≡ :stored10 && get!(d, k, 3); nothing)

    RB.@recipe f(::T10; stored10::Int = 1, other10 = 2) = [stored10, other10]
    RB.@recipe f(::T10, ::Int; stored10) = [stored10]

    @test RB.apply_recipe(KW(), T10())[1].args == ([3, 2],)
    @test RB.apply_recipe(KW(:stored10 => 4), T10())[1].args == ([4, 2],)
    @test RB.apply_recipe(KW(), T10(), 1)[1].args == ([3],)
end

@testset "attribute reads" begin
    # `plotattributes` is only bound inside a recipe, so exercise the rewriter directly
    walk(str) = (ex = Meta.parse("begin\n$str\nend"); RB.process_recipe_body!(ex); ex)
    unchanged(str) = walk(str) == Meta.parse("begin\n$str\nend")

    @testset "`\$` and `<--` read an attribute" begin
        RB.canonical_key(k::Symbol) = k ≡ :mycolor ? :markercolor : k

        RB.@recipe function plot(t::T6, n::Integer = 1)
            :xrotation --> $markercolor          # read on the right of an arrow
            lw = $mycolor                        # read through an alias
            war <-- :markershape                 # the binary form
            :zrotation --> something($xrotation, 0)  # read as a call argument
            :yrotation --> lw
            :markershape --> war
            rand(StableRNG(1), 10, n)
        end

        plotattributes = KW(:markercolor => :red, :xrotation => 5, :markershape => :auto)
        RB.apply_recipe(plotattributes, T6(), 2)
        @test plotattributes[:xrotation] == 5      # `--> ` does not override an explicit value
        @test plotattributes[:zrotation] == 5      # `$xrotation` was read, then written through
        @test plotattributes[:yrotation] ≡ :red    # `$mycolor` resolved to `markercolor`
        @test plotattributes[:markershape] ≡ :auto # `war <-- :markershape`

        # a keyword named like an alias reads its attribute (#4427)
        RB.@recipe function plot(t::T10; mycolor = :blue)
            :yrotation --> mycolor
            rand(StableRNG(1), 3)
        end
        for (kw, c) in (
                (KW(:markercolor => :red), :red),
                (KW(:mycolor => :green, :markercolor => :red), :green),
                (KW(), :blue),
            )
            RB.apply_recipe(kw, T10())
            @test kw[:yrotation] ≡ c
        end
    end

    @testset "`\$` inside quoted code is left alone" begin
        # `$` already means interpolation inside a quote, so none of these are ours.
        # the arrow itself is still rewritten, but the quoted key survives verbatim:
        # this is the `RecipesPipeline` grouping idiom for a key computed at run time
        @test walk(":(\$key) := split_attribute(plt, key, val, idx)") ==
            Meta.parse("begin\nplotattributes[:(\$key)] = split_attribute(plt, key, val, idx)\nend")
        @test unchanged("ex = :(y = \$val)")
        @test unchanged("ex = quote z = \$val end")
        @test unchanged("ex = :(f(\$(g(u))))")
        @test unchanged("ex = :(:(\$(\$x)))")
        # macros quote implicitly, so `$` under one is theirs, not ours
        @test unchanged("@eval myfun(::\$T) = 1")
        @test unchanged("@btime f(\$x)")
        # ordinary string interpolation never produces an `Expr(:\$)` in the first place
        @test unchanged("plotattributes[:hello] = \"\$var\"")
        @test unchanged("run(`convert \$infile \$outfile`)")
        # ... but `@series` is ours, so reads inside it still work
        @test !unchanged("@series begin lc = \$linecolor end")
    end

    @testset "`return` is not mangled" begin
        # the walk must tolerate a non-`Expr` replacing the `return` it strips
        for payload in ("z", "", ":auto", "(a, b)", "\$markercolor")
            @test walk("return $payload") isa Expr
        end

        RB.@recipe function plot(t::T7, n::Integer = 1)
            :markercolor --> :red, :force
            return rand(StableRNG(1), 10, n)
        end
        plotattributes = KW()
        data_list = RB.apply_recipe(plotattributes, T7(), 2)
        @test data_list[1].args == (rand(StableRNG(1), 10, 2),)
        @test plotattributes[:markercolor] ≡ :red
    end

    @testset "a computed key errors at expansion time" begin
        @test_throws ErrorException walk("c = \$(:markershape)")
        @test_throws ErrorException walk("c = \$(get_key(u))")
    end
end

# Can't do this inside a test-set, because it creates a struct.
RB.@userplot MyPlot

@testset "@userplot" begin
    @test typeof(myplot) <: Function
    @test length(methods(myplot)) == 1
    @test typeof(myplot!) <: Function
    @test length(methods(myplot!)) == 2
    m = MyPlot(:my_arg)
    @test m.args ≡ :my_arg
    @test_throws "uppercase letter" RB._userplot(:myplot)
end

module Completed
    import RecipesBase as RB
    import RecipesBase: plot, plot!
    struct Orbit end
    const orbit = Orbit()
    RB.@recipe f(::Orbit, n::Int = 1) = [n]
    RB.@recipe f(::Type{Orbit}, ::Orbit) = [1]
    RB.@recipe f(::Type{Val{:orbit}}, x, y, z) = ()
end

@testset "REPL completion of recipes" begin
    function completions(str)
        ret = REPL.REPLCompletions.completions(str, ncodeunits(str), Completed)[1]
        return map(REPL.REPLCompletions.completion_text, ret)
    end
    orbits(str) = filter(contains("Orbit"), completions(str))

    for str in ("plot(", "plot(orbit, ", "plot(Orbit(), "), name in ("plot", "plot!")
        sigs = orbits(replace(str, "plot" => name))
        # one method for each number of arguments, and neither the type nor the series recipe
        @test length(sigs) == 2
        @test all(startswith("$name(::"), sigs)
    end
    @test only(orbits("plot(orbit, 2, ")) |> contains("n::Int")
    @test isempty(orbits("plot(1.5, "))
    @test isempty(orbits("sin("))
    @test !any(contains("apply_recipe"), completions("plot("))
    @test !any(contains("__RecipesBasePrecompileType"), completions("plot("))
end

struct Located end

@testset "location of a recipe's method" begin
    line = @__LINE__() + 1
    RB.@recipe f(::Located) = error("here")
    here = (basename(@__FILE__), line)

    m = which(RB.apply_recipe, Tuple{KW, Located})
    @test (basename(String(m.file)), m.line) == here

    trace = try
        RB.apply_recipe(KW(), Located())
    catch
        stacktrace(catch_backtrace())
    end
    frame = trace[findfirst(f -> f.func ≡ :apply_recipe, trace)]
    @test (basename(String(frame.file)), frame.line) == here
end
