@testset "Axes" begin
    pl = plot()
    axis = pl.subplots[1][:xaxis]
    @test typeof(axis) == PlotsBase.Axis
    @test PlotsBase.discrete_value!(axis, "HI") == (0.5, 1)
    @test PlotsBase.discrete_value!(axis, :yo) == (1.5, 2)
    @test PlotsBase.Axes.ignorenan_extrema(axis) == (0.5, 1.5)
    @test axis[:discrete_map] == Dict{Any, Any}(:yo => 2, "HI" => 1)

    PlotsBase.discrete_value!(axis, map(i -> "x$i", 1:5))
    PlotsBase.discrete_value!(axis, map(i -> "x$i", 0:2))
    @test PlotsBase.Axes.ignorenan_extrema(axis) == (0.5, 7.5)

    # github.com/JuliaPlots/Plots.jl/issues/4375
    for lab in ("foo", :foo)
        pl = plot(1:2, xlabel = lab, ylabel = lab, title = lab)
        show(devnull, pl)
    end

    @test PlotsBase.labelfunc_tex(:log10)(1) == "10^{1}"
    @test PlotsBase.labelfunc_tex(:log2)(1) == "2^{1}"
    @test PlotsBase.labelfunc_tex(:ln)(1) == "e^{1}"

    # GR is used during tests and it correctly overrides `labelfunc`, but PGFPlotsX did not
    with(:pgfplotsx) do
        @test PlotsBase.get_labels(:auto, 1:3, :log10) == ["\$10^{1}\$", "\$10^{2}\$", "\$10^{3}\$"]
        @test PlotsBase.get_labels(:auto, 1:3, :log2) == ["\$2^{1}\$", "\$2^{2}\$", "\$2^{3}\$"]
        @test PlotsBase.get_labels(:auto, 1:3, :ln) == ["\$e^{1}\$", "\$e^{2}\$", "\$e^{3}\$"]
        @test PlotsBase.get_labels(:latex, 1:3, :log10) ==
            ["\$10^{1}\$", "\$10^{2}\$", "\$10^{3}\$"]
        @test PlotsBase.get_labels(:latex, 1:3, :log2) ==
            ["\$2^{1}\$", "\$2^{2}\$", "\$2^{3}\$"]
        @test PlotsBase.get_labels(:latex, 1:3, :ln) ==
            ["\$e^{1}\$", "\$e^{2}\$", "\$e^{3}\$"]
    end

    @test PlotsBase.get_labels(x -> 1.0e3x, 1:3, :identity) == ["1000", "2000", "3000"]
    @test PlotsBase.get_labels(:auto, 1:3, :identity) == ["1", "2", "3"]
    with(:gr) do
        # NOTE: GR overrides `labelfunc`
        @test PlotsBase.get_labels(:scientific, float.(500:500:1500), :identity) ==
            ["5.00×10^{2}", "1.00×10^{3}", "1.50×10^{3}"]
        @test PlotsBase.get_labels(:engineering, float.(500:500:1500), :identity) ==
            ["500.×10^{0}", "1.00×10^{3}", "1.50×10^{3}"]
        @test PlotsBase.get_labels(:latex, 1:3, :identity) == ["\$1\$", "\$2\$", "\$3\$"]
        @test PlotsBase.get_labels(x -> 1.0e3x, 1:3, :log10) == ["10^{4}", "10^{5}", "10^{6}"]
        @test PlotsBase.get_labels(x -> 8x, 1:3, :log2) == ["2^{4}", "2^{5}", "2^{6}"]
        @test PlotsBase.get_labels(x -> ℯ * x, 1:3, :ln) == ["e^{2}", "e^{3}", "e^{4}"]
    end
    @test PlotsBase.get_labels(x -> string(x, " MB"), 1:3, :identity) ==
        ["1.0 MB", "2.0 MB", "3.0 MB"]
    @test PlotsBase.get_labels(x -> string(x, " MB"), 1:3, :log10) ==
        ["10.0 MB", "100.0 MB", "1000.0 MB"]
end

@testset "Showaxis" begin
    for value in PlotsBase.Commons._all_showaxis_attrs
        @test plot(1:5, showaxis = value)[1][:yaxis][:showaxis] isa Bool
    end
    @test plot(1:5, showaxis = :y)[1][:yaxis][:showaxis]
    @test !plot(1:5, showaxis = :y)[1][:xaxis][:showaxis]
    # `grid` and `showaxis` take the same values
    for (value, x, y) in ((:yes, true, true), (:show, true, true), ("y", false, true), (:hide, false, false))
        sp = plot(1:5; grid = value, showaxis = value)[1]
        @test sp[:xaxis][:grid] == sp[:xaxis][:showaxis] == x
        @test sp[:yaxis][:grid] == sp[:yaxis][:showaxis] == y
        @test sp[:xaxis][:guide] == ""
    end
    for (value, shown) in ((:yes, true), (:hide, false), ("no", false), (:x, true), (:y, false))
        @test plot(1:5, xshowaxis = value)[1][:xaxis][:showaxis] ≡ shown
    end
    pl = plot(rand(5, 2); layout = 2, xshowaxis = [:yes :hide])
    @test [sp[:xaxis][:showaxis] for sp in pl.subplots] == [true, false]
end

@testset "Magic axis" begin
    @test isempty(plot(1, axis = nothing)[1][:xaxis][:ticks])
    @test isempty(plot(1, axis = nothing)[1][:yaxis][:ticks])
end

@testset "an attribute given with the axis letter wins over the one without" begin
    for (both, key) in (
            ((grid = false, ygrid = true), :grid),
            ((minorgrid = true, yminorgrid = false), :minorgrid),
            ((grid = :dash, ygridstyle = :dot), :gridstyle),
            ((flip = true, yflip = false), :flip),
            ((limits_modifiers = :round, ylimits_modifiers = :none), :limits_modifiers),
            ((lims = (0, 10), ylims = (0, 5)), :lims),
            ((ticks = [1, 2], yticks = [2, 3]), :ticks),
            ((guide = "a", yguide = "b"), :guide),
            ((rotation = 10, yrotation = 20), :rotation),
            ((gridalpha = 0.5, ygridalpha = 0.9), :gridalpha),
            ((tickfontsize = 5, ytickfontsize = 20), :tick_font_size),
            ((tickfont = font(5), ytickfontsize = 20), :tick_font_size),
            ((guidefont = font(5), yguidefontsize = 20), :guide_font_size),
            ((axis = :flip, yflip = false), :flip),
            ((axis = "a", yguide = "b"), :guide),
            ((axis = ((0, 10),), ylims = (0, 5)), :lims),
            ((tickfont = font(5), yaxis = font(20)), :tick_font_size),
            ((showaxis = false, yshowaxis = true), :showaxis),
            ((flip = false, yaxis = :flip), :flip),
            ((axis = (flip = true,), yflip = false), :flip),
            ((flip = false, yaxis = (flip = true,)), :flip),
        )
        (k, v), (yk, yv) = pairs(both)
        common, lettered = NamedTuple{(k,)}((v,)), NamedTuple{(yk,)}((yv,))
        value(pl, letter, i = 1) = pl[i][Symbol(letter, :axis)][key]
        x, y = value(plot(1:3; common...), :x), value(plot(1:3; lettered...), :y)
        xy(pl, i = 1) = (value(pl, :x, i), value(pl, :y, i))

        @testset "$k, $yk" begin
            for kw in (merge(common, lettered), merge(lettered, common))
                @test xy(plot(1:3; kw...)) == (x, y)
                @test xy(plot!(plot(1:3); kw...)) == (x, y)
                @test xy(plot!(plot(1:3), 1:3; kw...)) == (x, y)

                pl = plot(1:3; layout = 2, subplot = 2, kw...)
                @test xy(pl, 2) == (x, y)

                default(; kw...)
                @test xy(plot(1:3)) == (x, y)
                default()

                PlotsBase.with(; kw...) do
                    @test xy(plot(1:3)) == (x, y)
                end
            end

            # between calls the last one wins
            pl = plot(1:3; lettered...)
            plot!(pl; common...)
            @test value(pl, :y) == value(plot(1:3; common...), :y)
        end
    end

    @testset "a row per subplot" begin
        pl = plot([1 2; 3 4]; layout = 2, grid = false, ygrid = [true false])
        @test [(sp[:xaxis][:grid], sp[:yaxis][:grid]) for sp in pl.subplots] == [(false, true), (false, false)]
        pl = plot([1 2; 3 4]; layout = 2, grid = [false true], ygrid = true)
        @test [(sp[:xaxis][:grid], sp[:yaxis][:grid]) for sp in pl.subplots] == [(false, true), (true, true)]
    end
end

struct Forced{K} end
struct ForcedSeries end
struct ForcedOuter end
struct ForcedInner end
struct ForcedType
    v::Int
end

# `:=` only forces a key written out
for k in (:ticks, :lims, :rotation, :scale, :mirror, :guide, :flip), key in (k, Symbol(:y, k))
    @eval RecipesBase.@recipe f(::Forced{$(QuoteNode(key))}, value) = ($key := value; 1:3)
    @eval RecipesBase.@recipe f(::Forced{$(QuoteNode(key))}, value, ::Val{:default}) = ($key --> value; 1:3)
end
RecipesBase.@recipe f(::Forced{:lim}, value) = (lim := value; 1:3)
RecipesBase.@recipe function f(::ForcedSeries)
    RecipesBase.@series begin
        ticks := [1, 2]
        1:3
    end
end
RecipesBase.@recipe f(::ForcedOuter) = (ticks := [1, 2]; (ForcedInner(),))
RecipesBase.@recipe f(::ForcedInner) = (yticks --> [3]; 1:3)
RecipesBase.@recipe function f(::Type{ForcedType}, t::ForcedType)
    guide := "r"
    [t.v]
end

@testset "`:=` in a recipe forces an attribute given without the axis letter" begin
    for (key, value, given) in (
            (:ticks, [1, 2], [3]),
            (:lims, (0, 9), (0, 5)),
            (:rotation, 45, 10),
            (:scale, :log10, :identity),
            (:mirror, true, false),
            (:guide, "r", "u"),
            (:flip, true, false),
        )
        lk = Symbol(:y, key)
        ys(pl) = pl[1][:yaxis][key]
        for k in (key, lk)
            @test ys(plot(Forced{key}(), value; k => given)) == value
            @test ys(plot(Forced{key}(), value, Val(:default); k => given)) == given
        end
        # a lettered one forced by a recipe stays lettered
        pl = plot(Forced{lk}(), value; key => given)
        @test ys(pl) == value && pl[1][:xaxis][key] == given
    end

    @test plot(ForcedSeries(); yticks = [3])[1][:yaxis][:ticks] == [1, 2]
    @test plot(ForcedOuter(); yticks = [3])[1][:yaxis][:ticks] == [1, 2]
    @test plot(Forced{:lim}(), (0, 9); ylims = (0, 5))[1][:yaxis][:lims] == (0, 9)
    pl = plot(Forced{:ticks}(), (x = [1], y = [2]); yticks = [3])
    @test [pl[1][a][:ticks] for a in (:xaxis, :yaxis)] == [[1], [2]]
    pl = plot(Forced{:ticks}(), (x = [1],); yticks = [3])
    @test [pl[1][a][:ticks] for a in (:xaxis, :yaxis)] == [[1], [3]]
    # grouping splits what is given, it does not force it
    pl = plot(1:3, 1:3; group = [1, 1, 2], ticks = [1, 2, 3], yticks = [0, 1, 2])
    @test pl[1][:xaxis][:ticks] != pl[1][:yaxis][:ticks]
    # a type recipe forces its own axis only
    pl = plot(ForcedType.(1:3); xguide = "a", yguide = "b")
    @test [pl[1][a][:guide] for a in (:xaxis, :yaxis)] == ["a", "r"]
end

@testset "Categorical ticks" begin
    p1 = plot('A':'M', 1:13)
    p2 = plot('A':'Z', 1:26)
    p3 = plot('A':'Z', 1:26, ticks = :all)
    @test PlotsBase.get_ticks(p1[1], p1[1][:xaxis])[2] == string.('A':'M')
    @test PlotsBase.get_ticks(p2[1], p2[1][:xaxis])[2] == string.('C':3:'Z')
    @test PlotsBase.get_ticks(p3[1], p3[1][:xaxis])[2] == string.('A':'Z')
    # categories already on the axis are looked up without allocating for each value
    axis = plot(["a", "b"], [1, 2])[1][:xaxis]
    x = repeat(["b", "c", "a"], 10^4)
    @test PlotsBase.discrete_value!(axis, x) == (repeat([1.5, 2.5, 0.5], 10^4), repeat([2, 3, 1], 10^4))
    @test (@allocations PlotsBase.discrete_value!(axis, x)) < 100
end

@testset "Number of ticks as a named tuple" begin
    xticks_(x, ticks; kw...) = PlotsBase.get_ticks(plot(x, eachindex(x); xticks = ticks, kw...)[1], :x)
    line(a, b; kw...) = plot([a, b], [1, 2]; xlims = (a, b), kw...)
    positions(a, b, ticks; kw...) = first(PlotsBase.get_ticks(line(a, b; xticks = ticks, kw...)[1], :x))

    for n in 0:12
        ticks = positions(-0.3, 10.3, (exact = n,))
        @test length(ticks) == n && all(-0.3 .≤ ticks .≤ 10.3)
        n > 2 && @test all(≈(ticks[2] - ticks[1]), diff(ticks))
    end
    @test positions(0, 10, (exact = 3,)) == [0, 5, 10]
    @test positions(0, 10, (exact = 7,)) ≈ range(0, 10, 7)
    @test last(PlotsBase.get_ticks(line(0, 10; xticks = (exact = 7,))[1], :x))[2] == "1.67"

    @test 6 ≤ length(positions(0, 10, (min = 6, max = 12))) ≤ 12
    @test length(positions(0, 10, (min = 10,))) ≥ 10
    @test length(positions(0, 10, (max = 3,))) ≤ 3
    @test length(positions(0, 10, (min = 7, max = 7))) == 7
    @test length(positions(0, 10, (ideal = 11,))) == 11
    @test isempty(positions(0, 10, (max = 0,)))
    for ticks in ((max = 0,), (exact = 0,), (ideal = 0,))
        @test !PlotsBase.has_ticks(plot(1:10; xticks = ticks)[1][:xaxis])
    end

    # evenly spaced on the axis scale, with minor ticks
    pl = line(2.3, 777; xscale = :log10, xticks = (exact = 4,), minorticks = true)
    ticks = PlotsBase.get_ticks(pl[1], :x)
    @test first(ticks) ≈ exp10.(range(log10(2.3), log10(777), 4))
    @test all(2.3 .≤ first(ticks) .≤ 777)
    @test !isempty(PlotsBase.get_minor_ticks(pl[1], pl[1][:xaxis], ticks))

    # a log axis with a limit at 0
    for ticks in ((exact = 5,), (min = 7,), (max = 3,), (max = 0,))
        pl = plot(1:10; xscale = :log10, xlims = (0, 10), xticks = ticks)
        @test all(0 .≤ first(PlotsBase.get_ticks(pl[1], :x)) .≤ 10)
    end

    # dates get calendar ticks where enough of them fit
    days = Date(2020, 1, 1):Day(1):Date(2020, 12, 31)
    @test all(endswith("-01"), last(xticks_(days, (max = 4,))))
    for n in (3, 5, 12)
        @test length(first(xticks_(days, (exact = n,)))) == n
    end
    @test all(!contains('T'), last(xticks_(days, (exact = 12,))))

    @test last(xticks_('a':'z', (exact = 4,))) == ["a", "i", "r", "z"]
    @test length(first(xticks_('a':'z', (max = 5,)))) == 5

    pl = heatmap(rand(3, 3); clims = (0, 1), colorbar_ticks = (exact = 3,))
    @test first(PlotsBase.get_colorbar_ticks(pl[1])) == [0, 0.5, 1]
    pl = plot(1:10)
    PlotsBase.yticks!(pl, (exact = 4,))
    @test length(first(PlotsBase.get_ticks(pl[1], :y))) == 4

    for ticks in ((min = 5, max = 4), (min = 3, ideal = 2), (exact = 3, min = 2), (foo = 1,), (min = -1,), (min = 2.5,))
        err = try
            xticks_(1:10, ticks)
        catch e
            e
        end
        @test err isa ArgumentError && startswith(err.msg, "`ticks = ")
    end
end

@testset "Steady tick step" begin
    # github.com/JuliaPlots/Plots.jl/issues/4136
    positions(h, ticks; kw...) = first(PlotsBase.get_ticks(plot([0, h]; ylims = (0, h), yticks = ticks, kw...)[1], :y))
    step(h, ticks) = (t = positions(h, ticks); t[2] - t[1])
    drops(ticks) = count(<(-1.0e-9), diff(step.(10:0.5:100, Ref(ticks))))

    @test step.((34, 35, 36), :auto) == (10, 5, 10)
    @test step.((34, 35, 36), Ref((steady = true,))) == (10, 10, 10)
    @test drops((steady = true,)) < drops(:auto) ÷ 2
    @test 6 ≤ length(positions(35, (steady = true, min = 6, max = 12))) ≤ 12
    @test positions(35, (steady = false,)) == positions(35, :auto)
    @test positions(35, (steady = true,); yscale = :log10) == positions(35, :auto; yscale = :log10)

    letters(ticks) = PlotsBase.get_ticks(plot('a':'j', 1:10; xticks = ticks)[1], :x)
    @test letters((steady = true,)) == letters(:auto)
    @test PlotsBase.polar_angle_ticks((steady = true,), :auto) == PlotsBase.polar_angle_ticks(:auto, :auto)
    @test_throws ArgumentError positions(35, (steady = 1,))
end

@testset "Integer number of ticks" begin
    # github.com/JuliaPlots/Plots.jl/issues/5738: `ticks = n` requests `n` ticks, which
    # `optimize_ticks` honors with a span wider than the data - the limits must be expanded
    # accordingly, else the outermost ticks are clipped by the backend
    for n in 3:8
        pl = plot(sin, -π, π; xticks = n, yticks = n)
        for letter in (:x, :y)
            ticks, labels = PlotsBase.get_ticks(pl[1], letter)
            amin, amax = PlotsBase.axis_limits(pl[1], letter)
            @test length(ticks) == length(labels) == n
            @test all(amin .≤ ticks .≤ amax)  # all requested ticks are visible
        end
    end

    # ticks must be laid out over the unexpanded limits, else they disagree with the
    # expansion computed from them - which was only visible on log scales
    for scale in (:log10, :log2, :ln), n in 3:8
        pl = plot(exp, 1, 10; yscale = scale, yticks = n)
        ticks, = PlotsBase.get_ticks(pl[1], :y)
        amin, amax = PlotsBase.axis_limits(pl[1], :y)
        @test length(ticks) == n
        @test all(amin .≤ ticks .≤ amax)
    end

    # round ticks within the limits are preferred to wider limits (#4632)
    for n in 2:6
        pl = plot(sin, 0, 10; xticks = n)
        @test PlotsBase.xlims(pl) == PlotsBase.xlims(plot(sin, 0, 10))
        @test length(first(PlotsBase.get_ticks(pl[1], :x))) == n
    end
    # asking whether such ticks exist does not warn
    @test_logs foreach(n -> PlotsBase.Ticks.optimize_int_ticks(-3.33, 3.33, n), 2:10)

    # limits which are not expanded keep the ticks within them, fewer if `n` do not fit
    inside(t, (lo, hi)) = !isempty(t) && all(lo .≤ t .≤ hi)
    for n in 2:8, lims in ((-3, 3), (0.1, 0.9), (0, :auto))
        pl = plot(sin, -π, π; xticks = n, xlims = lims)
        ticks, labels = PlotsBase.get_ticks(pl[1], :x)
        @test inside(ticks, PlotsBase.xlims(pl)) && length(labels) == length(ticks) ≤ n
    end
    @test first(PlotsBase.get_ticks(plot(sin, 0, 10; xticks = 4, xlims = (0, 10))[1], :x)) == [0, 3, 6, 9]
    pl = heatmap(reshape(range(-3, 3, 9), 3, 3); colorbar_ticks = 5)
    @test inside(first(PlotsBase.get_colorbar_ticks(pl[1])), PlotsBase.get_clims(pl[1]))
    pl = plot(range(0, 2π, 50), range(-3, 3, 50); proj = :polar, yticks = 5)
    @test inside(first(PlotsBase.get_ticks(pl[1], :y)), PlotsBase.ylims(pl))

    # user limits win over the tick count, `limits_modifiers = :none` does not
    pl = plot(sin, -π, π; xticks = 5, xlims = (-3, 3))
    @test PlotsBase.xlims(pl) == (-3, 3)

    pl = plot(sin, -π, π; xticks = 5, limits_modifiers = :none)
    ticks, = PlotsBase.get_ticks(pl[1], :x)
    amin, amax = PlotsBase.xlims(pl)
    @test length(ticks) == 5 && all(amin .≤ ticks .≤ amax)

    # no data can be hidden by the expansion
    pl = plot(sin, -π, π; xticks = 5)
    amin, amax = PlotsBase.xlims(pl)
    @test amin ≤ -π && amax ≥ π

    for kw in ((;), (; xscale = :log10), (; xlims = (0, 1)))
        pl = plot(1:100; xticks = 1, kw...)
        ticks, labels = PlotsBase.get_ticks(pl[1], :x)
        amin, amax = PlotsBase.axis_limits(pl[1], :x)
        @test length(ticks) == length(labels) == 1 && amin ≤ only(ticks) ≤ amax
        @test (amin, amax) == PlotsBase.axis_limits(plot(1:100; kw...)[1], :x)
    end
    @test isempty(first(PlotsBase.get_ticks(plot(1:3; xticks = -1)[1], :x)))
    @test length(first(PlotsBase.get_colorbar_ticks(heatmap(rand(3, 3); colorbar_ticks = 1)[1]))) == 1

    # discrete axes index the categories instead (and must not swap ticks and labels)
    pl = plot('A':'M', 1:13; xticks = 3)
    ticks, labels = PlotsBase.get_ticks(pl[1], :x)
    @test ticks isa AbstractVector{<:Real}
    @test labels == ["A", "G", "M"]
    @test last(PlotsBase.get_ticks(plot('A':'M', 1:13; xticks = 1)[1], :x)) == ["G"]
    @test isempty(last(PlotsBase.get_ticks(bar(["a", "b"], 1:2; xticks = -1)[1], :x)))
end

@testset "Ticks getter functions" begin
    ticks1 = ([1, 2, 3], ("a", "b", "c"))
    ticks2 = ([4, 5], ("e", "f"))
    p1 = plot(1:5, 1:5, 1:5, xticks = ticks1, yticks = ticks1, zticks = ticks1)
    p2 = plot(1:5, 1:5, 1:5, xticks = ticks2, yticks = ticks2, zticks = ticks2)
    pl = plot(p1, p2)
    @test xticks(pl) == yticks(pl) == zticks(pl) == [ticks1, ticks2]
    @test xticks(pl[1]) == yticks(pl[1]) == zticks(pl[1]) == ticks1
end

@testset "Axis limits" begin
    default_widen(from, to) =
        PlotsBase.Axes.scale_lims(from, to, PlotsBase.Axes.default_widen_factor)

    pl = plot(1:5, limits_modifiers = (symmetric = true,))
    @test PlotsBase.xlims(pl) == (-5, 5)

    pl = plot(1:3)
    @test PlotsBase.xlims(pl) == default_widen(1, 3)

    pl = plot([1.05, 2.0, 2.95], ylimits_modifiers = (round = true,))
    @test PlotsBase.ylims(pl) == (1, 3)

    for x in (1:3, -10:10), xlims in ((1, 5), [1, 5])
        pl = plot(x; xlims)
        @test PlotsBase.xlims(pl) == (1, 5)
        pl = plot(x; xlims, limits_modifiers = :widen)
        @test PlotsBase.xlims(pl) == default_widen(1, 5)
    end

    pl = plot(1:5, limits_modifiers = (symmetric = true,))
    @test PlotsBase.xlims(pl) == PlotsBase.ylims(pl) == (-5, 5)

    for xlims in (0, 0.0, false, true, plot())
        pl = plot(1:5; xlims)
        plims =
            @test_logs (:warn, r"Invalid limits for x axis") match_mode = :any PlotsBase.xlims(
            pl,
        )
        @test plims == default_widen(1, 5)
    end

    @testset "limits modifiers" begin
        # github.com/JuliaPlots/Plots.jl/issues/3556
        xl(; kw...) = PlotsBase.xlims(plot(1:5; kw...))

        @test xl() == default_widen(1, 5)                              # `:auto`
        @test xl(xlimits_modifiers = :round) == (1, 5)
        @test xl(xlimits_modifiers = (:widen, :round)) == (0, 6)
        # out to the powers of the base on a log axis, github.com/JuliaPlots/Plots.jl/issues/2225
        logxl(x, scale) = PlotsBase.xlims(plot(x, [1, 2]; xscale = scale, xlimits_modifiers = :round))
        @test logxl([0.3, 70], :log10) == (0.1, 100)
        @test logxl([0.01, 100], :log10) == (0.01, 100)
        @test logxl([3, 70], :log2) == (2, 128)

        # applied left to right, so these two differ
        @test xl(xlimits_modifiers = (:symmetric, :widen)) == default_widen(-5, 5)
        @test xl(xlimits_modifiers = (:widen, :symmetric)) == (-5.12, 5.12)

        # `:widen` takes a factor
        @test xl(xlimits_modifiers = (widen = 1.2,)) ==
            PlotsBase.Axes.scale_lims(1, 5, 1.2)
        @test xl(xlimits_modifiers = (symmetric = true, widen = 1.2)) ==
            PlotsBase.Axes.scale_lims(-5, 5, 1.2)

        # a modifier can be switched off individually
        @test xl(xlimits_modifiers = (widen = false,)) == (1, 5)
        @test xl(xlimits_modifiers = (symmetric = true, widen = false)) == (-5, 5)

        # every spelling of "off"
        for off in (:none, nothing, (), NamedTuple())
            @test xl(xlimits_modifiers = off) == (1, 5)
        end

        # letterless fans out to every axis
        pl = plot(1:5, limits_modifiers = :symmetric)
        @test PlotsBase.xlims(pl) == PlotsBase.ylims(pl) == (-5, 5)

        # the letterless name is validated like the lettered ones
        for spec in ((widen = false,), :round, (:round, :symmetric), :none, (widen = 1.5,))
            shared = plot([0.3, 9.7]; limits_modifiers = spec)
            lettered = plot([0.3, 9.7]; xlimits_modifiers = spec, ylimits_modifiers = spec)
            for axis in (:xaxis, :yaxis)
                @test shared[1][axis][:limits_modifiers] == lettered[1][axis][:limits_modifiers]
            end
            @test PlotsBase.xlims(shared) == PlotsBase.xlims(lettered)
            @test PlotsBase.ylims(shared) == PlotsBase.ylims(lettered)
        end
        @test_logs (:warn, r"Invalid limits modifier") match_mode = :any xl(
            limits_modifiers = (typo = true,),
        )

        # a row gives each subplot its own
        for kw in ((; ylimits_modifiers = [:symmetric :none]), (; limits_modifiers = [:symmetric :none]))
            pl = plot([1 2; 3 1; 2 3]; layout = 2, kw...)
            @test PlotsBase.ylims(pl[1]) == (-3, 3)
            @test PlotsBase.ylims(pl[2]) == (1, 3)
        end

        # an explicit chain beats limits given by the user, `:auto` yields to them
        @test PlotsBase.xlims(plot(1:5; xlims = (1, 5))) == (1, 5)
        @test PlotsBase.xlims(
            plot(1:5; xlims = (1, 5), xlimits_modifiers = :widen),
        ) == default_widen(1, 5)

        # `lims` takes limits only now, rounding and symmetrizing are modifiers
        for gone in (:round, :symmetric)
            @test_logs (:warn, r"Invalid limits for x axis") match_mode = :any xl(
                xlims = gone,
            )
        end

        for bad in (:typo, (:widen, 1.2), (typo = true,), [:widen, :round])
            @test_logs (:warn, r"Invalid xlimits modifier") match_mode = :any xl(
                xlimits_modifiers = bad,
            )
        end
    end


    @testset "#4379" begin
        for ylims in ((-5, :auto), [-5, :auto])
            pl = plot([-2, 3], ylims = ylims, limits_modifiers = :none)
            @test PlotsBase.ylims(pl) == (-5.0, 3.0)
        end
        for ylims in ((:auto, 4), [:auto, 4])
            pl = plot([-2, 3], ylims = ylims, limits_modifiers = :none)
            @test PlotsBase.ylims(pl) == (-2.0, 4.0)
        end

        for xlims in ((-3, :auto), [-3, :auto])
            pl = plot([-2, 3], [-1, 1], xlims = xlims, limits_modifiers = :none)
            @test PlotsBase.xlims(pl) == (-3.0, 3.0)
        end
        for xlims in ((:auto, 4), [:auto, 4])
            pl = plot([-2, 3], [-1, 1], xlims = xlims, limits_modifiers = :none)
            @test PlotsBase.xlims(pl) == (-2.0, 4.0)
        end
    end

    @testset "a log axis without data" begin
        for y in (Float64[], [NaN, NaN])
            lims = PlotsBase.axis_limits(plot(eachindex(y), y; yscale = :log10)[1], :y)
            @test all(l -> isfinite(l) && l > 0, lims)
        end
    end
end

@testset "an auto axis fits the data inside the limits of the other (#4002)" begin
    lims(pl, letter) = PlotsBase.axis_limits(pl[1], letter)
    f(x) = x^2
    xs = 0:0.1:10
    @test lims(plot(xs, f; xlims = (0, 2)), :y)[2] < 5
    @test lims(plot(xs, f; xlims = (:auto, 2)), :y)[2] < 5
    @test 20 < lims(plot(xs, f; xlims = (5, :auto)), :y)[1]
    @test lims(plot(f.(xs), xs; ylims = (0, 2)), :x)[2] < 5
    pl = plot(xs, f)
    xlims!(pl, (0, 2))
    @test lims(pl, :y)[2] < 5
    @test lims(scatter(1:10, (1:10) .^ 2; xlims = (2, 4)), :y)[1] > 3
    # a segment crossing the window counts up to the window edges
    @test lims(plot([0, 10], [0, 100]; xlims = (2, 4)), :y)[2] < 45
    @test lims(plot(xs, f; xlims = (0, 2), ylims = (0, 1)), :y) == (0, 1)
    @test lims(plot(xs, f), :y)[2] > 100
end

@testset "steps fit the data inside the limits of the other axis as drawn" begin
    y = [3, 5, 2, 8, 6, 9, 4, 7, 1, 5]
    backends = filter(in((:gr, :pythonplot, :pgfplotsx)), values(TEST_BACKENDS))
    for backend in backends,
            (seriestype, lims) in ((:steppre, (2, 5)), (:stepmid, (2, 5)), (:steppost, (3, 5)))

        with(backend) do
            widened = PlotsBase.Axes.scale_lims(lims..., PlotsBase.Axes.default_widen_factor[])
            pl = plot(1:10, y; seriestype, xlims = (1.5, 2.5))
            @test all(PlotsBase.ylims(pl) .≈ widened)
        end
    end
    # fitting `x`, the steps still go along `x`
    for backend in backends
        with(backend) do
            pl = plot(y, 1:10; seriestype = :steppre, ylims = (1.5, 2.5))
            @test all(PlotsBase.xlims(pl) .≈ PlotsBase.Axes.scale_lims(3, 5, PlotsBase.Axes.default_widen_factor[]))
        end
    end
end

@testset "3D Axis" begin
    ql = quiver([1, 2], [2, 1], [3, 4], quiver = ([1, -1], [0, 0], [1, -0.5]), arrow = true)
    @test ql[1][:projection] == "3d"

    @testset "#3419 - `aspect_ratio` must not alter 3D limits" begin
        # `RecipesPipeline.is3d(:sp)` dispatched on a `Symbol` and so always returned
        # `false`, letting the *2D* aspect correction - which derives its factor from the
        # plot area's pixel width / height - leak into 3D subplots and silently widen the
        # `x` / `y` limits.
        x, y = range(0, 10, length = 10), range(0, 1, length = 10)
        z = [xi * yi for xi in x, yi in y]
        for ar in (:none, :equal, 1)
            pl = surface(x, y, z, aspect_ratio = ar)
            PlotsBase.prepare_output(pl)  # `plotarea` is degenerate until laid out
            @test PlotsBase.xlims(pl) == (0, 10)
            @test PlotsBase.ylims(pl) == (0, 1)
            @test PlotsBase.zlims(pl) == (0, 10)
        end
    end

    @testset "#1949 - `aspect_ratio = :equal` in 3D" begin
        x, y = range(0, 10, length = 10), range(0, 1, length = 10)
        pl = surface(x, y, [xi * yi for xi in x, yi in y], aspect_ratio = :equal)
        # the 2D correction does not shrink a 3D subplot on GR
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        vp = GRExt.GRViewport(0.1, 0.9, 0.1, 0.9)
        GRExt.gr_update_viewport_ratio!(vp, pl[1])
        @test (vp.xmin, vp.xmax, vp.ymin, vp.ymax) == (0.1, 0.9, 0.1, 0.9)
        # GR sizes the box by the axis spans through its scale factors (#5044), and keeps a cube without a ratio
        with(:gr) do
            spans = collect(PlotsBase.Axes.axis_spans(pl[1]))
            for (ar, box) in ((:none, [1, 1, 1]), (:equal, spans), (2, spans .* [1, 2, 1]))
                show(devnull, MIME("image/png"), surface(x, y, [xi * yi for xi in x, yi in y], aspect_ratio = ar))
                sx, sy, sz = Ref(0.0), Ref(0.0), Ref(0.0)
                inq = Libc.Libdl.dlsym(GRExt.GR.libGR_handle[], :gr_inqscalefactors3d)
                ccall(inq, Nothing, (Ref{Float64}, Ref{Float64}, Ref{Float64}), sx, sy, sz)
                drawn = [sx[], sy[], sz[]] .* spans
                @test drawn ./ maximum(drawn) ≈ box ./ maximum(box)
            end
        end
        # PythonPlot sizes the box by the axis spans, for equal units as in plotly
        haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
            pl = surface(x, y, [xi * yi for xi in x, yi in y], aspect_ratio = :equal)
            PlotsBase.prepare_output(pl)
            box = PythonPlot.pyconvert(Vector{Float64}, pl[1].o.get_box_aspect())
            spans = collect(PlotsBase.Axes.axis_spans(pl[1]))
            @test box ./ box[1] ≈ spans ./ spans[1]
        end
    end
end

@testset "Twinx" begin
    pl = plot(1:10, margin = 2PlotsBase.cm)
    twpl = twinx(pl)
    pl! = plot!(twpl, -(1:10))
    @test twpl[:right_margin] == 2PlotsBase.cm
    @test twpl[:left_margin] == 2PlotsBase.cm
    @test twpl[:top_margin] == 2PlotsBase.cm
    @test twpl[:bottom_margin] == 2PlotsBase.cm
end

@testset "Twin with a box (#4951)" begin
    nticks(sp, letter) = (PlotsBase.prepare_output(sp.plt); length(PlotsBase.axis_drawing_info(sp, letter).tick_segments.pts))
    single = plot(1:3; framestyle = :box)
    pl = plot(1:3; framestyle = :box)
    plot!(twinx(pl), 3:-1:1; framestyle = :box)
    @test pl[1][:framestyle] ≡ :box
    # neither y axis repeats its ticks on the side of the other, the x axis still does
    @test nticks(pl[1], :y) == nticks(pl[2], :y) < nticks(single[1], :y) / 2
    @test nticks(pl[1], :x) == nticks(single[1], :x)
end

@testset "Twins continue the color cycle of their subplot (#2417)" begin
    indices(sp) = map(s -> s[:series_index], sp.series_list)
    pl = plot(1:3; palette = :Set1_3)
    plot!(twinx(pl), 3:-1:1)
    plot!(pl[1], 1:3; primary = false)
    plot!(pl[1], 1:3)
    plot!(pl[2], 1:3; series_index = 1)
    @test indices(pl[1]) == [1, 1, 3] && indices(pl[2]) == [2, 1]
    @test pl[2][1][:seriescolor] == RGBA{Float64}(pl[1][:color_palette][2])
    pl = plot(plot(1:3), plot(1:3))
    plot!(pl[1], 1:3)
    plot!(twinx(pl[2]), 1:3)
    plot!(pl; inset = (1, bbox(0.1, 0.1, 0.3, 0.3)), subplot = 4)
    plot!(pl[4], 1:3)
    @test indices(pl[3]) == [2] && indices(pl[4]) == [1]
end

@testset "GR twins keep the plot area of their subplot (#5763)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        canvas = GRExt.GRViewport(0.0, 1.0, 0.0, 2 / 3)
        function vp(sp)
            v = first(GRExt.gr_plotarea_viewport(sp, 600PlotsBase.px, 400PlotsBase.px, canvas))
            return v.xmin, v.xmax, v.ymin, v.ymax
        end
        function twinned(twin, kw = (;), twin_kw = (;))
            pl = scatter(1:3; kw...)
            plot!(twin(pl), 1:3; twin_kw...)
            PlotsBase.prepare_output(pl)
            return pl
        end
        for kw in ((; zcolor = 1:3), (; legend = :outerright), (; aspect_ratio = :equal))
            pl = twinned(twiny, kw)
            @test vp(pl[2]) == vp(pl[1])
        end
        # the colorbar of a twin narrows both, and goes beyond the y axis of the twin
        pl = twinned(twinx, (;), (; line_z = 1:3))
        @test vp(pl[2]) == vp(pl[1])
        @test vp(pl[1])[2] < vp(twinned(twinx)[1])[2]
        @test GRExt.gr_right_axes_width(pl[1]) > 0
        @test GRExt.gr_right_axes_width(scatter(1:3; zcolor = 1:3)[1]) == 0
    end
end

@testset "xlims and ylims report the limits drawn with an aspect ratio (#3479)" begin
    for backend in (:gr, :pythonplot)
        backend ≡ :pythonplot && !haskey(TEST_BACKENDS, :PythonPlot) && continue
        with(backend) do
            pl = scatter([-1, -1, 1, 1], [-1, 1, -1, 1]; aspect_ratio = 1)
            xl, yl = xlims(pl), ylims(pl)
            @test xl[2] > 1.5 && yl == (-1.06, 1.06)
            show(devnull, MIME("image/png"), pl)
            backend ≡ :gr ? (@test xlims(pl) == xl) : (@test all(isapprox.(xlims(pl), xl; rtol = 0.01)))
            @test ylims(pl) == yl
            # a tall plot widens y
            pl = scatter([-1, -1, 1, 1], [-1, 1, -1, 1]; aspect_ratio = 1, size = (300, 600))
            @test xlims(pl) == (-1.06, 1.06) && ylims(pl)[2] > 1.5
            # explicit limits are kept
            pl = scatter([-1, -1, 1, 1], [-1, 1, -1, 1]; aspect_ratio = 1, xlims = (-2, 2))
            @test xlims(pl) == (-2, 2)
            # without an aspect ratio nothing is laid out
            @test xlims(scatter([-1, 1], [-1, 1]; aspect_ratio = :none)) == (-1.06, 1.06)
        end
    end
end

@testset "`:log` is `:log10` for every scale" begin
    with(:gr) do
        scales(pl) = [pl[1][a][:scale] for a in (:xaxis, :yaxis)]
        @test_nowarn PlotsBase.prepare_output(plot(1:3; xscale = :log, yscale = :none))
        @test scales(plot(1:3; xscale = :log)) == [:log10, :identity]
        @test scales(plot(1:3; scale = :log)) == [:log10, :log10]
        @test scales(plot(1:3; scale = (x = :log,))) == [:log10, :identity]
        @test scales(plot([1:3 1:3]; layout = 2, yscale = [:log :none])) == [:identity, :log10]
        @test heatmap([1 10; 100 1000]; colorbar_scale = :log)[1][:colorbar_scale] ≡ :log10
    end
end

@testset "an aspect ratio does not widen a log axis to zero or below" begin
    with(:gr) do
        x = [1, 10, 100]
        for scales in ((xscale = :log10,), (yscale = :log10,), (xscale = :log10, yscale = :log10)),
                ratio in (:equal, 2), size in ((600, 400), (400, 600))
            pl = plot(x, x; aspect_ratio = ratio, size, scales...)
            for _ in 1:2
                show(devnull, MIME("image/png"), pl)
                haskey(scales, :xscale) && @test xlims(pl)[1] > 0
                haskey(scales, :yscale) && @test ylims(pl)[1] > 0
            end
        end
        # a narrow range leaves room to widen
        pl = plot(10:20, 10:20; aspect_ratio = :equal, xscale = :log10)
        @test 0 < xlims(pl)[1] < 9
    end
    with(:plotly) do
        pl = plot([1, 10, 100], [1, 10, 100]; aspect_ratio = :equal, xscale = :log10)
        PlotsBase.prepare_output(pl)
        @test PlotsBase.plotly_layout(pl) isa AbstractDict
    end
end

@testset "many ticks are placed at round steps without `optimize_ticks`" begin
    f = PlotsBase.Ticks.optimize_int_ticks
    # the calls of `optimize_ticks` are the entries of the cache
    PlotsBase.with_output_cache() do
        f(0.0, 10.0, 200)
        @test isempty(PlotsBase.Commons.OUTPUT_CACHE[])
        f(0.0, 10.0, 6)
        @test length(PlotsBase.Commons.OUTPUT_CACHE[]) == 1
    end
    ticks, viewmin, viewmax = f(0.0, 10.0, 200)
    @test (viewmin, viewmax) == (0.0, 10.0)
    @test ticks == 0:0.1:10
    @test f(-1.0, 1.0, 10_000)[1] == -1:0.0005:1
    # the limits of a log axis are exponents, of which only whole ones are ticks
    @test f(0.0, 5.0, 100; scale = :log10)[1] == 0:5
    with(:gr) do
        @test 900 < length(first(xticks(plot(1:10; xticks = 1000))[1])) ≤ 1000
        @test length(first(xticks(plot(1:10; xticks = (exact = 1000,)))[1])) == 1000
    end
end

@testset "linked subplots compute their ticks once per output" begin
    with(:gr) do
        pl = plot([plot(1:10) for _ in 1:9]...; layout = (3, 3), link = :all)
        PlotsBase.with_output_cache() do
            PlotsBase.prepare_output(pl)
            # one set of limits for the x axes and one for the y axes
            @test 1 ≤ count(k -> k isa Tuple{Float64, Float64, NamedTuple}, keys(PlotsBase.Commons.OUTPUT_CACHE[])) ≤ 2
        end
    end
end

@testset "an aspect ratio keeps linked axes together (#1407)" begin
    # `spy` gives its limits and an aspect ratio, the line lies inside them
    spyline(; kw...) = plot(spy(rand(10, 10)), plot(2:6); kw...)
    with(:gr) do
        pl = spyline(; link = :x, layout = (2, 1))
        @test xlims(pl, 1) == xlims(pl, 2)
        pl = spyline(; link = :y, layout = (1, 2))
        @test ylims(pl, 1) == ylims(pl, 2)
    end
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        function boxes(pl)
            PlotsBase.prepare_output(pl)
            return [PythonPlot.pyconvert(Vector{Float64}, sp.o.get_position(original = false).bounds) for sp in pl.subplots]
        end
        a, b = boxes(spyline(; link = :x, layout = (2, 1)))
        @test a[[1, 3]] ≈ b[[1, 3]]
        a, b = boxes(plot(plot(2:6), spy(rand(10, 10)); link = :y, layout = (1, 2)))
        @test a[[2, 4]] ≈ b[[2, 4]]
    end
end

@testset "linked axes line up (#1912, #1990)" begin
    with(:gr) do
        GRExt = Base.get_extension(PlotsBase, :GRExt)
        canvas = GRExt.GRViewport(0.0, 1.0, 0.0, 2 / 3)
        vp(sp) = first(GRExt.gr_plotarea_viewport(sp, 600PlotsBase.px, 400PlotsBase.px, canvas))
        function pl2(layout, link; kw...)
            pl = plot(heatmap(rand(20, 100); kw...), plot(1:3); layout, link)
            PlotsBase.prepare_output(pl)
            return pl
        end
        # a colorbar narrows the x axis linked below it
        @test vp(pl2((2, 1), :x)[2]).xmax == vp(pl2((2, 1), :x)[1]).xmax
        @test vp(pl2((2, 1), :none)[2]).xmax > vp(pl2((2, 1), :none)[1]).xmax
        # not across columns
        sp = pl2((1, 2), :all)[2]
        @test vp(sp).xmax ≈ PlotsBase.right(PlotsBase.plotarea(sp)) / 600PlotsBase.px
        # an aspect ratio sets the limits and the height of the y axis linked beside it
        pl = pl2((1, 2), :y; aspect_ratio = 1)
        @test PlotsBase.axis_limits(pl[2], :y) == PlotsBase.axis_limits(pl[1], :y)
        @test (vp(pl[2]).ymin, vp(pl[2]).ymax) == (vp(pl[1]).ymin, vp(pl[1]).ymax)
    end
end

@testset "PythonPlot twins keep the plot area of their subplot" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        PythonPlotExt = Base.get_extension(PlotsBase, :PythonPlotExt)
        box(sp) = PythonPlot.pyconvert(Vector{Float64}, sp.o.get_position(original = false).bounds)
        function twinned(twin, kw = (;), twin_kw = (;))
            p = scatter(1:3; kw...)
            plot!(twin(p), 1:3; twin_kw...)
            PlotsBase.prepare_output(p)
            return p
        end
        for kw in ((; zcolor = 1:3), (; aspect_ratio = :equal))
            pl = twinned(twiny, kw)
            @test box(pl[2]) == box(pl[1])
        end
        # the colorbar of a twin narrows both, and goes beyond the y axis of the twin
        pl = twinned(twinx, (;), (; line_z = 1:3))
        @test box(pl[2]) == box(pl[1])
        cbar = PythonPlotExt._py_bbox(pl[2].attr[:cbar_ax])
        @test PlotsBase.left(cbar) > PlotsBase.right(PythonPlotExt._py_bbox_axis(pl[2].o, :y))
        @test box(pl[1])[3] < box(twinned(twinx)[1])[3]
    end
end

@testset "Axis-aliases" begin
    @test haskey(PlotsBase.Commons._keyAliases, :xguideposition)
    @test haskey(PlotsBase.Commons._keyAliases, :x_guide_position)
    @test !haskey(PlotsBase.Commons._keyAliases, :xguide_position)
    pl = plot(1:2, xl = "x label")
    @test PlotsBase.get_guide(pl[1][:xaxis]) ≡ "x label"
    pl = plot(1:2, xrange = (0, 3))
    @test xlims(pl) ≡ (0, 3)
    pl = plot(1:2, xtick = [1.25, 1.5, 1.75])
    @test pl[1][:xaxis][:ticks] == [1.25, 1.5, 1.75]
    pl = plot(1:2, xlabelfontsize = 4)
    @test pl[1][:xaxis][:guide_font_size] == 4
    pl = plot(1:2, xgα = 0.07)
    @test pl[1][:xaxis][:gridalpha] ≈ 0.07
    pl = plot(1:2, xgridls = :dashdot)
    @test pl[1][:xaxis][:gridstyle] ≡ :dashdot
    pl = plot(1:2, xgridcolor = :red)
    @test pl[1][:xaxis][:foreground_color_grid] ≡ RGBA{Float64}(1.0, 0.0, 0.0, 1.0)
    pl = plot(1:2, xminorgridcolor = :red)
    @test pl[1][:xaxis][:foreground_color_minor_grid] ≡ RGBA{Float64}(1.0, 0.0, 0.0, 1.0)
    pl = plot(1:2, xgrid_lw = 0.01)
    @test pl[1][:xaxis][:gridlinewidth] ≈ 0.01
    pl = plot(1:2, xminorgrid_lw = 0.01)
    @test pl[1][:xaxis][:minorgridlinewidth] ≈ 0.01
    pl = plot(1:2, xtickor = :out)
    @test pl[1][:xaxis][:tick_direction] ≡ :out
end

@testset "Aliases" begin
    compare(pl::Plot, s::Symbol, val, op) =
        op(pl[1][:xaxis][s], val) && op(pl[1][:yaxis][s], val) && op(pl[1][:zaxis][s], val)
    pl = plot(1:2, guide = "all labels")
    @test compare(pl, :guide, "all labels", ===)
    pl = plot(1:2, label = "test")
    @test compare(pl, :guide, "", ===)
    pl = plot(1:2, lim = (0, 3))
    @test xlims(pl) ≡ ylims(pl) ≡ zlims(pl) ≡ (0, 3)
    pl = plot(1:2, tick = [1.25, 1.5, 1.75])
    @test compare(pl, :ticks, [1.25, 1.5, 1.75], ==)
    pl = plot(1:2, labelfontsize = 4)
    @test compare(pl, :guide_font_size, 4, ==)
    pl = plot(1:2, gα = 0.07)
    @test compare(pl, :gridalpha, 0.07, ≈)
    pl = plot(1:2, gridls = :dashdot)
    @test compare(pl, :gridstyle, :dashdot, ===)
    pl = plot(1:2, gridcolor = :red)
    @test compare(pl, :foreground_color_grid, RGBA{Float64}(1.0, 0.0, 0.0, 1.0), ===)
    pl = plot(1:2, minorgridcolor = :red)
    @test compare(pl, :foreground_color_minor_grid, RGBA{Float64}(1.0, 0.0, 0.0, 1.0), ===)
    pl = plot(1:2, grid_lw = 0.01)
    @test compare(pl, :gridlinewidth, 0.01, ≈)
    pl = plot(1:2, minorgrid_lw = 0.01)
    @test compare(pl, :minorgridlinewidth, 0.01, ≈)
    pl = plot(1:2, tickor = :out)
    @test compare(pl, :tick_direction, :out, ===)
end

@testset "Grid per subplot" begin
    grids(pl, g = :grid, l = :x) = [pl[i][Symbol(l, :axis)][g] for i in 1:2]
    y = [1 2; 3 1; 2 3]
    @test grids(plot(y; layout = 2, xgrid = [true false])) == [true, false]
    @test grids(plot(y; layout = 2, xgrid = [true false]), :gridlinewidth) ==
        fill(default(:gridlinewidth), 2)
    @test grids(plot(y; layout = 2, grid = [false true]), :grid, :y) == [false, true]
    @test grids(plot(y; layout = 2, grid = [:x :y])) == [true, false]
    @test grids(plot(y; layout = 2, grid = [:x :y]), :grid, :y) == [false, true]
    @test grids(plot(y; layout = 2, xminorgrid = [true false]), :minorgrid) == [true, false]
    @test grids(plot(y; layout = 2, xgrid = [2 3]), :gridlinewidth) == [2, 3]
end

@testset "scale_lims!" begin
    let pl = plot(1:2)
        xl, yl = xlims(pl), ylims(pl)
        PlotsBase.Axes.scale_lims!(:x, 1.1)
        @test first(xlims(pl)) < first(xl)
        @test last(xlims(pl)) > last(xl)
        @test ylims(pl) == yl
    end

    let pl = plot(1:2)
        xl, yl = xlims(pl), ylims(pl)
        PlotsBase.scale_lims!(pl, 1.1)
        @test first(xlims(pl)) < first(xl)
        @test last(xlims(pl)) > last(xl)
        @test first(ylims(pl)) < first(yl)
        @test last(ylims(pl)) > last(yl)
    end
end

@testset "reset_extrema!" begin
    pl = plot(1:2)
    PlotsBase.Axes.reset_extrema!(pl[1])
    ax = pl[1][:xaxis]
    @test PlotsBase.expand_extrema!(ax, nothing) == ax[:extrema]
    @test PlotsBase.expand_extrema!(ax, true) == ax[:extrema]
end

@testset "no labels" begin
    # github.com/JuliaPlots/Plots.jl/issues/4475
    pl = plot(100:100:300, hcat([1, 2, 4], [-1, -2, -4]); yformatter = :none)
    @test pl[1][:yaxis][:formatter] ≡ :none
    # each tick keeps its place with an empty label, and no room is left for the labels
    pl = plot(["a", "b"], 1:2; formatter = :none)
    for letter in (:x, :y)
        ticks, labels = PlotsBase.get_ticks(pl[1], letter)
        @test !isempty(ticks) && labels == fill("", length(ticks))
        axis = pl[1][PlotsBase.Commons.get_attr_symbol(letter, :axis)]
        @test PlotsBase.tick_padding(pl[1], axis) == 0PlotsBase.mm
    end
    ticks, labels = PlotsBase.get_colorbar_ticks(heatmap([1 2; 3 4]; colorbar_formatter = :none)[1])
    @test !isempty(ticks) && labels == fill("", length(ticks))
end

@testset "formatters" begin
    # github.com/JuliaPlots/Plots.jl/issues/5762
    fmt(v) = "$v!"
    axis(pl, letter) = pl[1][PlotsBase.Commons.get_attr_symbol(letter, :axis)][:formatter]

    # `vline` and the histograms read their data from `y` but draw it against the x axis,
    # which used to send a `yformatter` there too
    for st in (:vline, :vspan, :histogram, :barhist, :stephist, :scatterhist, :path, :hline)
        pl = plot(randn(20); seriestype = st, yformatter = fmt)
        @test axis(pl, :y) ≡ fmt
        @test axis(pl, :x) ≡ :auto

        pl = plot(randn(20); seriestype = st, xformatter = fmt)
        @test axis(pl, :x) ≡ fmt
        @test axis(pl, :y) ≡ :auto
    end

    # a formatter the data carries follows the data, wherever it is drawn
    dates = Date(2020, 1, 1) .+ Day.(0:40)
    for (st, letter) in
        ((:vline, :x), (:vspan, :x), (:histogram, :x), (:stephist, :x), (:hline, :y))
        pl = plot(dates; seriestype = st)
        @test axis(pl, letter) ≡ RecipesPipeline.dateformatter
        @test axis(pl, letter ≡ :x ? :y : :x) ≡ :auto
    end
    @test axis(plot(dates, 1:41), :x) ≡ RecipesPipeline.dateformatter
    @test axis(plot(1:41, dates), :y) ≡ RecipesPipeline.dateformatter

    # the two are independent
    pl = histogram(dates; yformatter = fmt)
    @test axis(pl, :x) ≡ RecipesPipeline.dateformatter
    @test axis(pl, :y) ≡ fmt

    # a user provided function is called with the dates, on the ticks of the dates
    xtks(pl) = PlotsBase.get_ticks(pl[1], pl[1][:xaxis])
    ticks = first(xtks(plot(dates, 1:41)))
    md(d) = Dates.format(d, "u d")
    for pl in (
            plot(dates, 1:41; xformatter = md),
            plot!(plot(dates, 1:41); xformatter = md),
            vline!(plot(dates, 1:41; xformatter = md), [dates[10]]),
        )
        @test xtks(pl) == (ticks, ["Dec 31", "Jan 11", "Jan 22", "Feb 2"])
    end

    pl = histogram(randn(100); yformatter = v -> "$v \$")
    sp = pl[1]
    @test PlotsBase.get_ticks(sp, sp[:yaxis])[2] |> first |> endswith(" \$")
end

@testset "scientific tick labels of a log axis (formatter)" begin
    labels(formatter) = last(PlotsBase.get_ticks(plot([1, 1.0e5]; yscale = :log10, formatter)[1], :y))
    @test labels(:scientific) == labels(:engineering) == labels(:auto)
end

@testset "minor ticks" begin
    # `minorticks = n` asks for `n` minor ticks between two major ticks
    for minorticks in (:auto, :none, nothing, false, true, 0, 1, 2, 3, 4, 5)
        # the automatic minor ticks cut the major step of 1 in halves
        n_minor_ticks_per_major = if minorticks isa Bool
            Int(minorticks)
        elseif minorticks ≡ :auto
            1
        elseif minorticks ≡ :none || minorticks isa Nothing
            0
        else
            minorticks
        end
        pl = plot(1:4; minorgrid = true, minorticks)
        sp = first(pl)
        for axis in (:xaxis, :yaxis)
            ticks = PlotsBase.get_ticks(sp, sp[axis], update = false)
            n_expected_minor_ticks = (length(first(ticks)) - 1) * n_minor_ticks_per_major
            minor_ticks = PlotsBase.get_minor_ticks(sp, sp[axis], ticks)
            n_minor_ticks = if minorticks ≡ false ||
                    minorticks ≡ :none ||
                    minorticks isa Nothing
                @test minor_ticks isa Nothing
                0
            else
                length(minor_ticks)
            end
            show(devnull, pl)
            @test n_minor_ticks == n_expected_minor_ticks
        end
    end
end

@testset "minor steps of 1 or 5 times a power of 10 (#5874)" begin
    function minor_step(major; kw...)
        pl = plot([0, 4major]; minorgrid = true, yticks = 0:major:4major, ylims = (0, 4major), kw...)
        sp = first(pl)
        minor = PlotsBase.get_minor_ticks(sp, sp[:yaxis], PlotsBase.get_ticks(sp, sp[:yaxis], update = false))
        return major / (count(<(major), minor) + 1)
    end
    for (major, minor) in ((1, 0.5), (2, 0.5), (2.5, 0.5), (3, 0.5), (5, 1), (10, 5), (0.1, 0.05), (0.2, 0.05))
        @test minor_step(major) ≈ minor
    end
    @test minor_step(7.5) ≈ 1.5  # no such step, default count
    @test minor_step(2; yminorticks = 4) ≈ 0.4
end

@testset "log minor ticks" begin
    # github.com/JuliaPlots/Plots.jl/issues/5789
    function minors(ylims, yticks; kw...)
        pl = plot([1, 1]; yscale = :log10, minorgrid = true, ylims, yticks, kw...)
        sp = first(pl)
        t = PlotsBase.get_ticks(sp, sp[:yaxis], update = false)
        first(t), PlotsBase.get_minor_ticks(sp, sp[:yaxis], t)
    end

    for (lims, ticks) in (
            ((1, 1000), [1, 10, 100, 1000]),          # majors one decade apart
            ((1, 10_000), [1, 100, 10_000]),          # two
            ((1, 1_000_000), [1, 1000, 1_000_000]),   # three
        )
        majors, mt = minors(lims, ticks)
        @test allunique(mt)
        @test !any(x -> any(m -> isapprox(x, m; rtol = 1.0e-9), majors), mt)
    end

    # a decade boundary between two majors is a minor tick, and `:auto` still puts the
    # usual eight in a decade
    majors, mt = minors((1, 10_000), [1, 100, 10_000])
    @test 10 ∈ mt
    @test 1000 ∈ mt
    _, mt = minors((1, 1000), [1, 10, 100, 1000])
    @test count(x -> 1 < x < 10, mt) == 8
    for n in (1, 3)
        _, mt = minors((1, 1000), [1, 10, 100, 1000]; yminorticks = n)
        @test count(x -> 1 < x < 10, mt) == n
    end
    # they reach the limits beyond the outer majors, however many decades apart, #4652
    _, mt = minors((1.0e4, 2.0e10), [1.0e6, 1.0e9])
    @test all(t -> any(m -> m ≈ t, mt), (2.0e4, 1.0e5, 1.0e10, 2.0e10))
end

@testset "log minor ticks inside a decade" begin
    # github.com/JuliaPlots/Plots.jl/issues/4443
    for xlims in ((1, 1.2), (1, 2), (1, 5))
        pl = plot(1:3; xscale = :log10, xlims, xminorgrid = true)
        sp = first(pl)
        t = PlotsBase.get_ticks(sp, sp[:xaxis], update = false)
        mt = PlotsBase.get_minor_ticks(sp, sp[:xaxis], t)
        @test !isempty(mt)
        @test all(x -> xlims[1] ≤ x ≤ xlims[2], mt)
        @test !any(x -> any(m -> m ≈ x, first(t)), mt)
    end
end

@testset "axis guides (labels)" begin
    yguide(pl, idx = length(pl.subplots)) = PlotsBase.get_guide(pl.subplots[idx].attr[:yaxis])

    @test yguide(plot(1:3, ylabel = "hello")) == "hello"
    @test yguide(plot(1:3, ylabel = L"hello")) == L"hello"
    @test yguide(plot(1:3, ylabel = :hello)) == "hello"

    @test yguide(plot(1:3, yunit = 1)) == "1"
    @test yguide(plot(1:3, yunit = 1, ylabel = :hello)) == "hello (1)"
    @test yguide(plot(1:3, yunit = 1, ylabel = :hello, unitformat = :square)) == "hello [1]"
    @test yguide(plot(1:3, yunit = 1, ylabel = nothing, unitformat = :square)) == ""
    @test yguide(plot(1:3, yunit = 1, ylabel = L"hello")) == L"hello" * " (1)"

    uf = (l, u) -> Symbol(l, "_symb_", u)
    @test yguide(plot(1:3, yunit = 1, ylabel = :hello, unitformat = uf)) == :hello_symb_1
end

@testset "Ticks of dates set after the plot" begin
    # github.com/JuliaPlots/Plots.jl/issues/4829
    dates = Date(2023, 1, 1):Day(1):Date(2023, 1, 5)
    labels = Dates.format.(dates, "dd-u")
    for p in (plot(dates, 1:5), plot(dates, 1:5)[1])
        xticks!(p, (dates, labels))
        @test PlotsBase.get_ticks(p isa Plot ? p[1] : p, :x)[2] == labels
    end
    p = plot(dates, 1:5)
    xticks!(p, dates, labels)
    @test PlotsBase.get_ticks(p[1], :x)[2] == labels
end

@testset "origin framestyle with the origin outside the limits (#1848)" begin
    pl = plot(201:210, 1:10; framestyle = :origin, xlims = (190, 220))
    info = PlotsBase.axis_drawing_info(pl[1], :y)
    @test all(p -> first(p) == 190, filter(p -> !isnan(first(p)), info.segments.pts))
    lo, hi = extrema(first.(filter(p -> !isnan(first(p)), info.tick_segments.pts)))
    @test lo < 190 < hi
end

@testset "ticks for data around 1e-16 (#3830)" begin
    pl = plot([0, 1.9e-16])
    ticks = first(only(yticks(pl)))
    @test length(ticks) ≥ 3
    @test all(≤(3.0e-16) ∘ abs, ticks)
end

@testset "tick labels follow the backend of their plot (#6119)" begin
    labels(pl) = PlotsBase.get_ticks(pl[1], :y)[2]
    pl = with(() -> plot(1.0e-5 .* [1, -2, 3]; ylims = (-3.0e-5, 3.0e-5)), :gr)
    gr_labels = with(() -> labels(pl), :gr)
    @test any(contains("^{"), gr_labels)
    @test with(() -> labels(pl), :plotly) == gr_labels
    latex(be) = with(() -> labels(plot([1, 1.0e-4]; yscale = :log10, formatter = :latex)), be)
    @test latex(:plotly) == latex(:gr) == ["\$10^{$e}\$" for e in -4:0]
    ply = with(() -> plot(1.0e-5 .* [1, -2, 3]; ylims = (-3.0e-5, 3.0e-5)), :plotly)
    @test with(() -> labels(ply), :gr) == with(() -> labels(ply), :plotly)
    hm = with(() -> heatmap(1.0e-5 .* [1 2; 3 4]), :gr)
    cbar_labels(pl) = PlotsBase.get_colorbar_ticks(pl[1])[2]
    @test with(() -> cbar_labels(hm), :plotly) == with(() -> cbar_labels(hm), :gr)
    if haskey(TEST_BACKENDS, :PGFPlotsX)
        guide(pl) = PlotsBase.get_guide(pl[1][:yaxis])
        pl = with(() -> plot([1, 2]u"m/s"; ylabel = "v"), :pgfplotsx)
        @test with(() -> guide(pl), :gr) == with(() -> guide(pl), :pgfplotsx)
    end
end

@testset "SI prefixes as tick labels (#2717)" begin
    @test PlotsBase.si_label.([0, 5.0e-4, 1.5e-3, 0.1 + 0.2, 2.5e6, -4.0e-9]) == ["0", "500µ", "1.5m", "300m", "2.5M", "-4n"]
    @test PlotsBase.si_label.([999.99999999, -999.99999999, 999999.999999, 999.9999, 1000.0, 0.99999999999, 9.9999999999e-4]) ==
        ["1k", "-1k", "1M", "999.9999", "1k", "1", "1m"]
    pl = plot(1:3, [1.0e-6, 1.0e-3, 1]; yscale = :log10, yformatter = :si)
    @test PlotsBase.get_ticks(pl[1], :y)[2] == ["1µ", "10µ", "100µ", "1m", "10m", "100m", "1"]
    @test all(endswith("µ"), PlotsBase.get_colorbar_ticks(heatmap(1.0e-6 .* [1 2; 3 4]; colorbar_formatter = :si)[1])[2])
    @test_throws "Unknown formatter" PlotsBase.get_ticks(plot(1:3; formatter = :bogus)[1], :y)
end

@testset "offset and factor taken out of tick labels (#2341, #5201)" begin
    pl = plot(10 .+ 1.0e-13 .* (1:10); yformatter = :offset, ylabel = "v")
    @test PlotsBase.get_ticks(pl[1], :y)[2] == ["0.2", "0.4", "0.6", "0.8", "1.0"]
    @test PlotsBase.get_guide(pl[1][:yaxis]) == "v (×1e-12 +10)"
    pl = plot(1.0e-8 .* (1:10); yformatter = :offset)
    @test all(l -> length(l) ≤ 3, PlotsBase.get_ticks(pl[1], :y)[2])
    @test PlotsBase.get_guide(pl[1][:yaxis]) == "×1e-7"
    pl = plot(1:10; yformatter = :offset, ylabel = "v")
    @test PlotsBase.get_ticks(pl[1], :y) == PlotsBase.get_ticks(plot(1:10)[1], :y)
    @test PlotsBase.get_guide(pl[1][:yaxis]) == "v"
    pl = plot(1:3, [1.0e-6, 1.0e-3, 1]; yscale = :log10, yformatter = :offset)
    @test PlotsBase.get_guide(pl[1][:yaxis]) == ""
    pl = plot(300 .+ (0:9) .% 3 .* Base.eps(300.0); yformatter = :offset)  # rounding noise (#3100)
    @test allunique(PlotsBase.get_ticks(pl[1], :y)[2])
    hm = heatmap(1.0e-8 .* [1 2; 3 4]; colorbar_formatter = :offset)
    @test PlotsBase.get_colorbar_ticks(hm[1]) == PlotsBase.get_colorbar_ticks(heatmap(1.0e-8 .* [1 2; 3 4])[1])
end

@testset "PythonPlot tick labels follow xrotation and yrotation (#2992, #3185)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        pl = plot(1:3; xrotation = 90, yrotation = 45)
        PlotsBase.prepare_output(pl)
        angles(labels) = PythonPlot.pyconvert(Vector{Float64}, [lab.get_rotation() for lab in labels])
        @test all(==(90), angles(pl[1].o.get_xticklabels()))
        @test all(==(45), angles(pl[1].o.get_yticklabels()))
    end
end

@testset "categories of a later series are evenly spaced" begin
    pl = bar(["a", "b"], [1, 2])
    bar!(pl, ["c"], [3])
    bar!(pl, ["d", "a"], [1, 2])
    @test pl[1][:xaxis][:continuous_values] == [0.5, 1.5, 2.5, 3.5]
end

@testset "discrete_values" begin
    pl = plot(["a", "b"], 1:2; xdiscrete_values = ["b", "a"])
    @test pl[1][:xaxis][:discrete_values] == ["b", "a"]
end

@testset "Twin axis limits follow the aspect ratio of the parent" begin
    # github.com/JuliaPlots/Plots.jl/issues/4987
    x = 0:4
    pl = plot(x ./ 4, 4x; aspect_ratio = :equal, size = (900, 300))
    plot!(twinx(pl), x ./ 4, 10 .+ 4x)
    show(devnull, MIME("image/png"), pl)  # lays out the plot areas
    lims = PlotsBase.axis_limits.(pl.subplots, :x)
    @test lims[1][1] < 0 && lims[1][2] > 1  # widened by the aspect ratio
    @test lims[1] == lims[2]
end

@testset "3D axes sit on the front edges for any camera azimuth" begin
    function axis_side(az, letter, coord)
        sp = plot(1:3, 1:3, 1:3, camera = (az, 30))[1]
        c = PlotsBase.coords(PlotsBase.axis_drawing_info_3d(sp, letter).segments)
        return unique(c[coord]), PlotsBase.axis_limits(sp, coord ≡ 1 ? :x : :y)
    end
    for (az, ymin_side, xmax_side) in ((30, true, true), (-45, true, false), (-135, false, false), (135, false, true))
        ys, (ylo, yhi) = axis_side(az, :x, 2)
        @test only(ys) == (ymin_side ? ylo : yhi)
        xs, (xlo, xhi) = axis_side(az, :y, 1)
        @test only(xs) == (xmax_side ? xhi : xlo)
    end
end

@testset "a log axis leaves out values ≤ 0 (#5071)" begin
    lims(pl) = PlotsBase.axis_limits(pl[1], :y)
    @test all(l -> isfinite(l) && l > 0, lims(plot([0.0; 1:10]; yscale = :log10)))
    pl = plot([0, 1.0e-3, 1, 10])
    @test lims(pl)[1] < 0
    plot!(pl; yscale = :log10)
    @test all(l -> isfinite(l) && l > 0, lims(pl))
end

@testset "axis shorthands for a rotation, a formatter and a guide, and scale_lims! of the current plot" begin
    pl = plot(1:3; xaxis = (30, x -> "v$x", "the guide"))
    @test pl[1][:xaxis][:rotation] == 30
    @test pl[1][:xaxis][:formatter](1) == "v1"
    @test pl[1][:xaxis][:guide] == "the guide"
    plot(1:3)
    PlotsBase.scale_lims!(1.1)
    @test all(xlims(PlotsBase.current()) .≈ (0.834, 3.166))
    @test_throws "Unsupported type for extra keyword arguments" plot(1:3; extra_kwargs = 1)
    # a heatmap of categories places them on the z axis
    sp = heatmap(["a" "b"; "b" "c"])[1]
    @test sp[1][:z].surf == [0.5 1.5; 1.5 2.5] && sp[:zaxis][:discrete_values] == ["a", "b", "c"]
end

@testset "a range given to an axis argument sets the ticks and the limits (#2687)" begin
    pl = plot(rand(10) .* 30 .+ 30; xaxis = 30:5:60, yaxis = ((20, 70), 30:5:60))
    @test xlims(pl) == (30, 60) && pl[1][:xaxis][:ticks] == 30:5:60
    @test ylims(pl) == (20, 70) && pl[1][:yaxis][:ticks] == 30:5:60
    pl = plot(rand(10) .* 30 .+ 30; xticks = 30:5:60, xlims = (20, 70), axis = 30:5:60)
    @test xlims(pl) == (20, 70) && ylims(pl) == (30, 60)
    @test PlotsBase.get_ticks(pl[1], pl[1][:xaxis])[1] == collect(30:5:60)
    @test PlotsBase.axis_limits(plot(1:10; xticks = 2:2:8)[1], :x)[1] < 2
end

@testset "ticks given as categories go at their positions (#3548)" begin
    s = string.(2000:2010)
    ticks(t) = (pl = plot(s, 1:11; xticks = t); PlotsBase.prepare_output(pl); PlotsBase.get_ticks(pl[1], pl[1][:xaxis]))
    @test ticks(s[1:5:11]) == ([0.5, 5.5, 10.5], s[1:5:11])
    @test ticks((s[1:5:11], ["a", "b", "c"])) == ([0.5, 5.5, 10.5], ["a", "b", "c"])
    @test_throws ArgumentError ticks(["1999"])
end

@testset "reversed limits flip the axis (#3160)" begin
    lf(pl, l) = (PlotsBase.axis_limits(pl[1], l), pl[1][Symbol(l, :axis)][:flip])
    ref = plot(1:10; xlims = (1, 10), xflip = true)
    for pl in (plot(1:10; xlims = (10, 1)), plot(1:10; xlims = [10, 1]), plot(1:10; xlims = (10, 1), xflip = true))
        @test lf(pl, :x) == lf(ref, :x)
    end
    @test lf(plot(1:10, 1:10, 1:10; zlims = (10, 1)), :z) == ((1, 10), true)
    pl = plot(1:10)
    ylims!(pl, 8, 2)
    @test lf(pl, :y) == ((2, 8), true)
    pl = plot(rand(10, 2); layout = 2, xlims = [(10, 1) (1, 10)])
    @test [sp[:xaxis][:flip] for sp in pl.subplots] == [true, false]
    @test [PlotsBase.axis_limits(sp, :x) for sp in pl.subplots] == [(1, 10), (1, 10)]
    @test !lf(plot(1:10; xlims = (5, -Inf)), :x)[2]
    @test !lf(plot(1:10; xlims = (:auto, 5)), :x)[2]
end

@testset "date and time limits" begin
    days = Date(2020, 1, 1):Day(1):Date(2020, 2, 1)
    d1, d2 = Date(2020, 1, 10), Date(2020, 1, 20)
    v1, v2 = Dates.value.((d1, d2))
    lims(pl) = PlotsBase.axis_limits(pl[1], :x)
    data = Dates.value.(extrema(days))
    for (xlims, expected) in (
            ((d1, :auto), (v1, data[2])), ((:auto, d2), (data[1], v2)), ((d1, Inf), (v1, data[2])),
            ([d1, d2], (v1, v2)),
        )
        @test lims(plot(days, 1:32; xlims)) == expected
    end
    pl = plot(days, 1:32; xlims = (d2, d1))
    @test lims(pl) == (v1, v2)
    @test pl[1][:xaxis][:flip]
    times = Time(1):Hour(1):Time(10)
    @test lims(plot(times, 1:10; xlims = (Time(2), :auto))) ==
        Dates.value.((Time(2), Time(10)))
end

@testset "a polar log radius starts at the data" begin
    pl = plot(range(0, 2π, 50), exp10.(range(0, 2, 50)); proj = :polar, yscale = :log10)
    lo, hi = PlotsBase.axis_limits(pl[1], :y)
    @test lo ≈ 1
    @test hi ≈ 109.9
    for lims in ((-1, 100), (0, 100))
        pl = plot(range(0, 2π, 50), exp10.(range(0, 2, 50)); proj = :polar, yscale = :log10, ylims = lims)
        @test all(PlotsBase.axis_limits(pl[1], :y) .≈ (1, 100))
    end
end

@testset "limits at or below 0 on a log axis start at the data" begin
    for lims in ((0, 1000), (-1, 1000)), scale in (:ln, :log2, :log10)
        pl = plot([2, 20, 200]; yscale = scale, ylims = lims)
        @test all(PlotsBase.axis_limits(pl[1], :y) .≈ (2, 1000))
        @test all(isfinite, first(PlotsBase.get_ticks(pl[1], :y)))
    end
    # limits below all of the data
    pl = plot([200, 300]; yscale = :log10, ylims = (0, 100))
    @test all(PlotsBase.axis_limits(pl[1], :y) .≈ (10, 100))
end

@testset "polar plots of categories put the angles on the ticks" begin
    pl = plot(["a", "b", "c"], [1, 2, 3]; proj = :polar)
    ticks = PlotsBase.get_ticks(pl[1], :x)
    @test ticks[1] ≈ collect(0:(π / 4):(7π / 4)) && ticks[2] == string.(0:45:315, "°")
end

@testset "the angle ticks of a polar plot are in degrees, once around the turn" begin
    function angles(; kw...)
        θ, labels = PlotsBase.get_ticks(plot(1:3; proj = :polar, kw...)[1], :x)
        return round.(Int, rad2deg.(θ)), labels
    end
    degrees(v) = (collect(v), string.(v, "°"))
    @test angles() == degrees(0:45:315)
    @test angles(xticks = 6) == angles(xticks = (exact = 6,)) == angles(xticks = (ideal = 6,)) == degrees(0:60:300)
    @test angles(xticks = (exact = 12,)) == degrees(0:30:330)
    @test last(angles(xticks = (exact = 7,)))[2] == "51.43°"
    @test angles(xticks = range(0, 2π, 7)) == degrees(0:60:300)
    @test angles(xticks = ([0, π, 2π], ["a", "b", "c"])) == ([0, 180], ["a", "b"])
    @test angles(xticks = [0, π], xformatter = x -> "$(round(x; digits = 1)) rad") == ([0, 180], ["0.0 rad", "3.1 rad"])
    @test angles(xformatter = :none) == (collect(0:45:315), fill("", 8))
    @test angles(xticks = :none) == ([], [])
end
