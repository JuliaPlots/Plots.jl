using PlotsBase, Test
import DynamicQuantities as DQ

@testset "DynamicQuantities (#5067)" begin
    guide(pl, letter = :y) = PlotsBase.get_guide(pl[1][PlotsBase.get_attr_symbol(letter, :axis)])
    pl = plot([1, 2] .* DQ.u"m/s")
    @test guide(pl) == "m s⁻¹" && pl[1][1][:y] == [1, 2]
    pl = plot([1500, 2000] .* DQ.u"m"; yunit = DQ.us"km", ylabel = "d")
    @test guide(pl) == "d (km)" && pl[1][1][:y] ≈ [1.5, 2]
    plot!(pl, [3, 4] .* DQ.us"km")
    plot!(pl, [500] .* DQ.u"m")
    @test pl[1][2][:y] ≈ [3, 4] && pl[1][3][:y] ≈ [0.5]
    @test_throws DQ.DimensionError plot!(pl, [1, 2] .* DQ.u"s")
    @test_throws ArgumentError plot([1, 2] .* DQ.u"m"; yunit = DQ.u"km")
    pl = plot(x -> x^2, DQ.QuantityArray([1.0, 2.0], DQ.us"km"))
    @test guide(pl, :x) == "km" && guide(pl) == "km²" && pl[1][1][:y] ≈ [1, 4]
    pl = plot(plot([1, 2] .* DQ.us"km"), plot([3, 4] .* DQ.us"km"); link = :y)
    @test pl[2][:yaxis][:unit] == DQ.dimension(DQ.us"km")
    @test string(PlotsBase.Axes.latex_unit(DQ.dimension(DQ.u"m^(1/2)/s^2"))) == raw"$\mathrm{m^{1/2}\,s^{-2}}$"
end
