import HDF5
using LaTeXStrings
const HDF5Ext = PlotsBase.get_backend_module(:HDF5)[1]
const HDF5 = HDF5Ext.HDF5

@testset "HDF5_Plots" begin
    fname = tempname() * ".hdf5"
    hdf5()

    x = 1:10
    pl = plot(x, x .^ 2)  # create some plot
    PlotsBase.hdf5plot_write(fname)

    # read back file
    gr()  # choose some fast backend likely to work in test environment
    pread = PlotsBase.hdf5plot_read(fname)

    # make sure data made it through
    @test pl.subplots[1].series_list[1][:x] == pread.subplots[1].series_list[1][:x]
    @test pl.subplots[1].series_list[1][:y] == pread.subplots[1].series_list[1][:y]

    ex = pl.subplots[1][:xaxis][:extrema]
    @test (ex.emin, ex.emax) == (1, 10)

    ex = pl.subplots[1][:yaxis][:extrema]
    @test (ex.emin, ex.emax) == (1, 100)

    # display(pread)  # don't display. Regression env might not support
end

@testset "HDF5 round trips" begin
    function round_trip(f)
        fname = tempname() * ".hdf5"
        hdf5()
        pl = f()
        PlotsBase.hdf5plot_write(pl, fname)
        gr()
        return pl, PlotsBase.hdf5plot_read(fname)
    end
    pl, pread = round_trip(() -> plot(plot(1:3), plot(3:-1:1); layout = (1, 2)))
    @test size(pread.layout) == (1, 2) && pread[2][1][:y] == 3:-1:1
    for (x, f) in ((Date(2020):Day(1):Date(2020, 1, 3), dateformatter), (DateTime(2020):Hour(1):DateTime(2020, 1, 1, 2), datetimeformatter), (Time(1):Hour(1):Time(3), timeformatter))
        @test round_trip(() -> plot(x, 1:3))[2][1][:xaxis][:formatter] ≡ f
    end
    pl, pread = round_trip(() -> scatter(1:3; markershape = Shape([(0, 0), (1, 0), (0, 1)])))
    @test pread[1][1][:markershape] isa Shape && coords(pread[1][1][:markershape]) == coords(pl[1][1][:markershape])
    pl, pread = round_trip(() -> surface(reshape(1.0:9, 3, 3)))
    @test pread[1][1][:z].surf == pl[1][1][:z].surf
    pl, pread = round_trip(() -> plot(1:3; ribbon = (fill(0.1, 3), fill(0.2, 3))))
    @test pread[1][1][:fillrange] == pl[1][1][:fillrange]
    for (size, auto) in ((:auto, (:auto, :auto)), ((800, :auto), (800, :auto)))
        pread = round_trip(() -> plot(rand(3, 24); layout = 24, size))[2]
        @test pread.attr[:auto_size] == auto
        PlotsBase.prepare_output(pread)
        @test pread[:size][2] > 400
    end
    @test round_trip(() -> plot(1:3))[2][:scaling] == (;)
    @test round_trip(() -> plot(1:3; scaling = (fonts = 1.2, lines = 2)))[2][:scaling] == (fonts = 1.2, lines = 2)
    Z = reshape(1.0:6, 2, 3)
    for f in (heatmap, contour, surface, wireframe)
        @test round_trip(() -> f(Z))[2][1][1][:z].surf == Z
    end
    pl, pread = round_trip(() -> plot(1:3; title = L"a^2"))
    @test pread[1][:title] isa LaTeXString && pread[1][:title] == L"a^2"
    pread = round_trip(() -> scatter(1:3; yerror = 0.5, xerror = 1))[2]
    @test length(pread.series_list) == 3
    pl, pread = round_trip(() -> scatter(1:3; markershape = Shape([(0, 0), (1, 0), (0.5, 1.0)])))
    @test coords(pread[1][1][:markershape]) == coords(pl[1][1][:markershape])
    pread = round_trip(() -> plot((1:3)u"s", (1:3)u"m"; xlabel = "t"))[2]
    @test PlotsBase.get_guide(pread[1][:xaxis]) == "t (s)" && PlotsBase.get_guide(pread[1][:yaxis]) == "m"
    pread = round_trip(() -> heatmap(Z * u"K"))[2]
    @test pread[1][:colorbar_title] == "K"
    pread = round_trip(() -> plot(1:3; seriestype = :steppre))[2]
    @test pread[1][1][:seriestype] ≡ :path && length(pread[1][1][:x]) == 5
    for f in (() -> hexbin([1, 1, 2], [1, 1, 2]), () -> contour3d(1:3, 1:2, Z))
        pl, pread = round_trip(f)
        @test length(pread.series_list) == length(pl.series_list)
        @test all(s -> s[:seriestype] in (:shape, :path3d), pread.series_list)
    end
    pread = round_trip(() -> plot(plot(1:3), plot(1:3); plot_title = "both"))[2]
    PlotsBase.prepare_output(pread)
    @test length(pread.subplots) == 3 && pread[3][:title] == "both"
    pread = round_trip(() -> plot(plot(1:3), plot(4:6); layout = (1, 2), link = :y))[2]
    @test size(pread.layout) == (1, 2) && PlotsBase.axis_limits(pread[1], :y) == PlotsBase.axis_limits(pread[2], :y)
    @test_logs round_trip(() -> heatmap(Z; colorbar_extend = :both))
    fname = tempname() * ".hdf5"
    hdf5()
    PlotsBase.hdf5plot_write(plot(3:-1:1), fname; name = "other")
    gr()
    @test PlotsBase.hdf5plot_read(fname; name = "other")[1][1][:y] == 3:-1:1
    hdf5()
    @test_logs (:warn, r"does not support `display\(\)`") PlotsBase._display(plot(1:3))
    gr()
end

@testset "HDF5 does not write or read a grid layout" begin
    hdf5()
    fname = tempname() * ".hdf5"
    pl = plot(rand(3, 2); layout = grid(1, 2))
    @test_logs (:warn, r"does not yet support structs of type `.*EmptyLayout`") match_mode = :any PlotsBase.hdf5plot_write(pl, fname)
    gr()
    pread = @test_logs (:warn, r"Could not read field layout") match_mode = :any PlotsBase.hdf5plot_read(fname)
    @test pread isa PlotsBase.Plot && length(pread.series_list) == 2
    @test HDF5Ext._type_for_map(typeof(bbox(0, 0, 1, 1))) ≡ PlotsBase.BoundingBox
end
