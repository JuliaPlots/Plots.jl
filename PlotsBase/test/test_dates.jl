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
    for x in (Date(2019, 11, 1):Day(1):Date(2019, 11, 5), DateTime(2019, 11, 1) .+ Hour.(0:4))
        pl = ohlc(x, o)
        @test filter(!isnan, pl[1][1][:x])[1] < Dates.value(first(x))
        @test PlotsBase.xlims(pl)[2] > Dates.value(last(x))
    end
end
