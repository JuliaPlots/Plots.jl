import HDF5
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
