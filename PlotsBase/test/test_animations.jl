@testset "Animation constructors" begin
    @test Animation() isa Animation
    @test Animation("dir") isa Animation
    @test Animation("dir", String[]) isa Animation
end

@testset "Missing animation directory" begin
    anim = Animation("nonexisting_dir")
    @test_throws SystemError frame(anim, plot([1, 2, 3]))
end

@testset "Empty anim" begin
    anim = @animate for i in []
    end
    @test_throws ArgumentError gif(anim, show_msg = false)
end

@userplot CirclePlot
@recipe function f(cp::CirclePlot)
    x, y, i = cp.args
    n = length(x)
    inds = circshift(1:n, 1 - i)
    linewidth --> range(0, 10, length = n)
    seriesalpha --> range(0, 1, length = n)
    aspect_ratio --> 1
    label --> false
    x[inds], y[inds]
end

@testset "Circle plot" begin
    n = 10
    t = range(0, 2π, length = n)
    x = sin.(t)
    y = cos.(t)

    anim = @animate for i in 1:n
        circleplot(x, y, i)
    end
    @test filesize(gif(anim, show_msg = false).filename) > 10_000
    @test filesize(mov(anim, show_msg = false).filename) > 10_000
    @test filesize(mp4(anim, show_msg = false).filename) > 10_000
    @test filesize(webm(anim, show_msg = false).filename) > 10_000
    @test filesize(PlotsBase.apng(anim, show_msg = false).filename) > 10_000
    # github.com/JuliaPlots/Plots.jl/issues/3764, github.com/JuliaPlots/Plots.jl/issues/3982
    @test_throws "for .mp4 use `animate`" gif(anim, tempname() * ".mp4")
    @test_throws "for .png use `animate`" gif(anim, tempname() * ".png")
    @test_throws "not .avi, use `animate`" gif(anim, tempname() * ".avi")

    @gif for i in 1:n
        circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
    end every 5

    @gif for i in 1:n
        circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
    end when i % 5 == 0

    @gif for i in 1:n
        circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
    end when i % 5 == 0 fps = 10

    @test_throws ErrorException macroexpand(
        @__MODULE__,
        quote
            @gif for i in 1:n
                circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
            end when i % 5 == 0 every 10 # cannot use every and when together
        end,
    )

    @test_nowarn macroexpand(
        @__MODULE__,
        quote
            @gif for i in 1:n
                circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
            end asdf = bla #asdf is allowed
        end,
    )

    anim = PlotsBase.@apng for i in 1:n
        circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
    end every 5
    @test showable(MIME("image/png"), anim)
end

@testset "video of frames of an odd size" begin
    anim = Animation()
    for i in 1:2
        push!(anim.frames, "plots-anim-00000$i.png")
        FileIO.save(joinpath(anim.dir, last(anim.frames)), fill(RGB(1, 0, 0), 201, 301))
    end
    for f in (mp4, mov, webm)
        @test filesize(f(anim; show_msg = false).filename) > 0
    end
end

@testset "`loop` counts the repeats of an animated png" begin
    anim = @animate for i in 1:3
        plot(1:i)
    end
    # the second number of the `acTL` chunk is how often the file plays, `0` for ever
    function plays(loop)
        bytes = read(animate(anim, tempname() * ".apng"; loop, show_msg = false).filename)
        i = last(findfirst(b"acTL", bytes))
        return Int(ntoh(only(reinterpret(UInt32, bytes[(i + 5):(i + 8)]))))
    end
    @test plays.([-1, 0, 2]) == [1, 0, 3]
end

@testset "animate picks the format from the file name (#3626)" begin
    anim = @animate for i in 1:3
        plot(1:i)
    end
    mktempdir() do dir
        for ext in ("gif", "mp4", "mov", "webm", "png", "apng", "MP4")
            fn = joinpath(dir, "a_$ext.$ext")
            agif = animate(anim, fn; fps = 5, loop = 0, show_msg = false)
            @test agif.filename == fn && filesize(fn) > 0
            @test sprint(show, MIME("text/html"), agif) isa String

            fn = joinpath(dir, "itr_$ext.$ext")
            @test animate(1:3, fn; show_msg = false).filename == fn && filesize(fn) > 0
        end
        @test endswith(animate(anim; show_msg = false).filename, ".gif")
        @test_throws "cannot make a '.avi' file" animate(anim, joinpath(dir, "a.avi"))
        @test_throws ArgumentError animate(anim, joinpath(dir, "a"))
    end
    # the macros need only their own module, however it is called
    m = Module()
    Core.eval(m, :(import PlotsBase as PB))
    expr = quote
        PB.@animate for i in 1:2
            PB.plot(1:i)
        end
    end
    @test Core.eval(m, expr) isa Animation
    old = (:png, :gif, :mov, :mp4, :webm, :frame, :Animation, Symbol("@gif"))
    @test isempty(old ∩ Base.names(PlotsBase))
    @test all(∈(Base.names(PlotsBase)), (:animate, Symbol("@animate"), :savefig))
end

@testset "html" begin
    pl = plot([sin, cos], zeros(0), leg = false, xlims = (0, 2π), ylims = (-1, 1))
    anim = Animation()
    for x in range(0, stop = 2π, length = 10)
        push!(pl, x, Float64[sin(x), cos(x)])
        frame(anim)
    end

    agif = gif(anim, show_msg = false)
    html = tempname() * ".html"
    open(html, "w") do io
        show(io, MIME("text/html"), agif)
    end
    @test filesize(html) > 10_000
    @test showable(MIME("image/gif"), agif)

    agif = mp4(anim, show_msg = false)
    html = tempname() * ".html"
    open(html, "w") do io
        show(io, MIME("text/html"), agif)
    end
    @test filesize(html) > 10_000
end

@testset "animate" begin
    anim = animate([1:2, 2:3]; show_msg = false, fps = 1 // 10)
    @test anim isa PlotsBase.AnimationFile
    @test showable(MIME("image/gif"), anim)

    fn = tempname() * ".apng"
    open(fn, "w") do io
        show(io, MIME("image/png"), anim)
    end
    @test filesize(fn) > 1_000

    fn = tempname() * ".gif"
    open(fn, "w") do io
        show(io, MIME("image/gif"), anim)
    end
    @test filesize(fn) > 1_000
end

@testset "a frame leaves no figure for IJulia to show (#1786)" begin
    haskey(TEST_BACKENDS, :PythonPlot) && with(:pythonplot) do
        # as in IJulia, where `display` draws the figures
        shown = PythonPlot.isjulia_display[]
        PythonPlot.isjulia_display[] = true
        try
            PlotsBase.closeall()
            pl = plot(1:3)
            anim = Animation()
            frame(anim, pl)
            frame(anim, plot(3:-1:1))
            @test length(PythonPlot.pyplot.get_fignums()) == 0
            # a closed figure can still be drawn
            @test show(IOBuffer(), MIME("image/png"), pl) === nothing
        finally
            PythonPlot.isjulia_display[] = shown
        end
    end
end

@testset "coverage" begin
    @test animate([1:2, 2:3]; variable_palette = true, show_msg = false) isa
        PlotsBase.AnimationFile
    @test PlotsBase.AnimatedGif ≡ PlotsBase.AnimationFile
    @test PlotsBase.FrameIterator([1:2, 2:3]).every == 1
end
