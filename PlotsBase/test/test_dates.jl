@testset "Limits" begin
    y = [1.0 * i * i for i in 1:10]
    x = [Date(2019, 11, i) for i in 1:10]

    rx = [x[3], x[5]]

    pl = plot(x, y, limits_modifiers = :none)
    vspan!(pl, rx, label = "", alpha = 0.2)

    ref_ylims = (y[1], y[end])
    ref_xlims = (x[1].instant.periods.value, x[end].instant.periods.value)
    @test PlotsBase.ylims(pl) == ref_ylims
    @test PlotsBase.xlims(pl) == ref_xlims
end

@testset "Date xlims" begin
    y = [1.0 * i * i for i in 1:10]
    x = [Date(2019, 11, i) for i in 1:10]
    span = (Date(2019, 10, 31), Date(2019, 11, 11))

    ref_xlims = map(date -> date.instant.periods.value, span)

    pl = plot(x, y, xlims = span, limits_modifiers = :none)
end

@testset "DateTime xlims" begin
    y = [1.0 * i * i for i in 1:10]
    x = [DateTime(2019, 11, i, 11) for i in 1:10]
    span = (DateTime(2019, 10, 31, 11, 59, 59), DateTime(2019, 11, 11, 12, 01, 15))

    ref_xlims = map(date -> date.instant.periods.value, span)

    pl = plot(x, y, xlims = span, limits_modifiers = :none)
    @test PlotsBase.xlims(pl) == ref_xlims
end

@testset "ohlc on dates" begin
    o = PlotsBase.OHLC[(2i, 4i, i, 3i) for i in 1:5]
    # a vector of a concrete OHLC type, as broadcasting makes
    @test isequal(ohlc(PlotsBase.OHLC.(2:2:10, 4:4:20, 1:5, 3:3:15))[1][1][:y], ohlc(o)[1][1][:y])
    for x in (Date(2019, 11, 1):Day(1):Date(2019, 11, 5), DateTime(2019, 11, 1) .+ Hour.(0:4))
        pl = ohlc(x, o)
        @test filter(!isnan, pl[1][1][:x])[1] < Dates.value(first(x))
        @test PlotsBase.xlims(pl)[2] > Dates.value(last(x))
    end
end

@testset "Date ticks are labeled by their date" begin
    x = Date(2021, 1, 1):Day(1):Date(2021, 12, 31)
    pl = plot(x, 1:length(x); xticks = x[10]:Day(60):x[end - 10])
    _, labels = PlotsBase.Commons.get_ticks(pl[1], pl[1][:xaxis])
    @test first(labels) == "2021-01-10"
end

@testset "NaN breaks between date segments" begin
    x = Any[DateTime(2017, 1, 1), DateTime(2017, 1, 5), NaN, DateTime(2017, 1, 10), DateTime(2017, 1, 15)]
    pl = plot(x, Any[Date(2017, 1, 1), Date(2017, 1, 5), NaN, Date(2017, 1, 10), Date(2017, 1, 15)])
    xs = pl[1][1][:x]
    @test isnan(xs[3])
    @test xs[[1, 2, 4, 5]] == Dates.value.(x[[1, 2, 4, 5]])
    @test PlotsBase.xlims(pl)[2] ≥ Dates.value(DateTime(2017, 1, 15))
end

@testset "missing dates are gaps" begin
    x = [Date(2017, 1, 1), missing, Date(2017, 1, 10)]
    xs = plot(x, 1:3)[1][1][:x]
    @test isnan(xs[2]) && xs[[1, 3]] == Dates.value.(x[[1, 3]])
end

weeks(x) = "week $(round(Int, x))"
PlotsBase.formatter_ticks(::typeof(weeks), amin, amax) = (t = ceil(amin):2:amax; (collect(t), weeks.(t)))
@testset "a formatter can give the ticks of its type (#3475)" begin
    pl = plot(1:10; xformatter = weeks)
    PlotsBase.prepare_output(pl)
    @test PlotsBase.get_ticks(pl[1], pl[1][:xaxis]) == (1:2:9, ["week 1", "week 3", "week 5", "week 7", "week 9"])
end
Base.delete_method(which(PlotsBase.formatter_ticks, (typeof(weeks), Any, Any)))
