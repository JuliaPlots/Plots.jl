using PlotsBase, Test
import DynamicQuantities as DQ

@testset "DynamicQuantities (#5067)" begin
    guide(pl, letter = :y) = PlotsBase.get_guide(pl[1][PlotsBase.get_attr_symbol(letter, :axis)])
    pl = plot([1, 2] .* DQ.u"m/s")
    @test guide(pl) == "m s⁻¹" && pl[1][1][:y] == [1, 2]
    plot!(pl, [1] .* DQ.us"km/h")
    @test pl[1][2][:y] ≈ [1 / 3.6]
    pl = plot([1500, 2000] .* DQ.u"m"; yunit = DQ.us"km", ylabel = "d")
    @test guide(pl) == "d (km)" && pl[1][1][:y] ≈ [1.5, 2]
    plot!(pl, [3, 4] .* DQ.us"km")
    plot!(pl, [500] .* DQ.u"m")
    @test pl[1][2][:y] ≈ [3, 4] && pl[1][3][:y] ≈ [0.5]
    @test_throws DQ.DimensionError plot!(pl, [1, 2] .* DQ.u"s")
    @test_throws ArgumentError plot([1, 2] .* DQ.u"m"; yunit = DQ.u"km")

    pl = plot([1, 2] .* DQ.u"m/m"; ylabel = "ratio")
    @test guide(pl) == "ratio"
    @test_throws DQ.DimensionError plot!(pl, [1, 2] .* DQ.u"m")

    pl = plot(
        [1, 2] .* DQ.us"km";
        yerror = [10, 20] .* DQ.u"m", ribbon = 1DQ.u"m", ylims = (0DQ.u"m", 3DQ.u"km"), yticks = [500, 1500] .* DQ.u"m",
    )
    @test pl[1][1][:yerror] ≈ [0.01, 0.02] && pl[1][1][:ribbon] ≈ 0.001
    @test PlotsBase.axis_limits(pl[1], :y) == (0, 3)
    @test first(PlotsBase.get_ticks(pl[1], pl[1][:yaxis])) ≈ [0.5, 1.5]

    pl = plot(x -> x^2, DQ.QuantityArray([1.0, 2.0], DQ.us"km"))
    @test guide(pl, :x) == "km" && guide(pl) == "km²" && pl[1][1][:y] ≈ [1, 4]
    pl = plot(plot([1, 2] .* DQ.us"km"), plot([3, 4] .* DQ.us"km"); link = :y)
    @test pl[2][:yaxis][:unit] == DQ.dimension(DQ.us"km")
    with(:pgfplotsx) do
        @test guide(plot([1, 2] .* DQ.u"m^(1/2)/s^2"; ylabel = "a")) == raw"a ($\mathrm{m^{1/2}\,s^{-2}}$)"
    end

    pl = plot([1, 2] .* DQ.us"m"; xunit = DQ.us"km")
    plot!(pl, [1] .* DQ.us"km")
    @test pl[1][2][:y] ≈ [1000]
    pl = plot(
        [1, 2] .* DQ.us"s", [1, 2] .* DQ.us"m";
        ribbon = (1DQ.us"m", 50DQ.us"cm"), ylims = (0DQ.us"m", :auto), xlims = [0DQ.us"s", 3DQ.us"s"],
    )
    annotate!(pl, 1DQ.us"s", 150DQ.us"cm", "a")
    @test pl[1][1][:fillrange][1] ≈ [0, 1] && pl[1][1][:fillrange][2] ≈ [1.5, 2.5]
    @test PlotsBase.axis_limits(pl[1], :x) == (0, 3) && PlotsBase.axis_limits(pl[1], :y)[1] == 0
    @test PlotsBase.locate_annotation(pl[1], pl[1][:annotations][1]...)[1:2] == (1, 1.5)

    q, r = [1, 2] .* DQ.u"m", [3, 4] .* DQ.u"s"
    pl = plot(q, r; permute = (:x, :y))
    plot!(pl, q, r; permute = (:x, :y))
    @test pl[1][2][:x] == [3, 4] && pl[1][2][:y] == [1, 2]
    pl = plot!(plot(r, q), [1000] .* DQ.u"m", [5] .* DQ.u"s"; permute = (:x, :y))
    @test pl[1][2][:x] ≈ [5] && pl[1][2][:y] ≈ [1000]
end
