using FFMPEG

"""
    Animation(dir = mktempdir()))

Represents an animation object

Frames can be added to the animation object manually by calling `PlotsBase.frame`.
See also [`@animate`](@ref) and [`animate`](@ref), which saves it to a file.
"""
struct Animation
    dir::String
    frames::Vector{String}
end

const ANIM_PATTERN = "plots-anim-%06d.png"

Animation(dir = convert(String, mktempdir(tmpdir_name()))) = Animation(dir, String[])

"""
    frame(animation[, plot])

Add a plot (the current plot if not specified) to an existing animation
"""
function frame(anim::Animation, plt::P = current()) where {P <: AbstractPlot}
    filename = Printf.format(Printf.Format(ANIM_PATTERN), length(anim.frames) + 1)
    png(plt, joinpath(anim.dir, filename))
    _frame_saved(plt)
    return push!(anim.frames, filename)
end

_frame_saved(::AbstractPlot) = nothing  # backends release what drawing a frame left open

anim_filename(ext, parent = tmpdir_name()) = if isijulia()
    "tmp"
else
    tempname(parent)
end * ext

giffn(parent = tmpdir_name()) = anim_filename(".gif", parent)
movfn(parent = tmpdir_name()) = anim_filename(".mov", parent)
mp4fn(parent = tmpdir_name()) = anim_filename(".mp4", parent)
webmfn(parent = tmpdir_name()) = anim_filename(".webm", parent)
apngfn(parent = tmpdir_name()) = anim_filename(".png", parent)

mutable struct FrameIterator
    itr
    every::Int
    kw
end
FrameIterator(itr; every = 1, kw...) = FrameIterator(itr, every, kw)

function animate(fitr::FrameIterator, fn = giffn(); kw...)
    anim = Animation()
    for (i, plotargs) in enumerate(fitr.itr)
        if mod1(i, fitr.every) == 1
            plot(wraptuple(plotargs)...; fitr.kw...)
            frame(anim)
        end
    end
    return animate(anim, fn; kw...)
end

# most things will implement this
animate(
    obj,
    fn = giffn();
    every = 1,
    fps = 20,
    loop = 0,
    variable_palette = false,
    verbose = false,
    show_msg = false,
    kw...,
) = animate(
    FrameIterator(obj, every, kw),
    fn;
    fps,
    loop,
    variable_palette,
    verbose,
    show_msg,
)

# -----------------------------------------------

"Wraps the location of an animation file, of any format, so that it can be displayed"
struct AnimationFile
    filename::String
end
Base.@deprecate_binding AnimatedGif AnimationFile false

file_extension(fn) = lowercase(Base.Filesystem.splitext(fn)[2][2:end])

const ANIM_EXTENSIONS = ("gif", "mp4", "mov", "webm", "png", "apng")

"""
    animate(animation[, filename]; fps=20, loop=0, variable_palette=false, verbose=false, show_msg=true)

Save an `Animation`, as made by [`@animate`](@ref), in the format given by the extension of `filename`:
`.gif` (default), `.mp4`, `.mov`, `.webm`, or `.png` and `.apng` for an animated png.

- `fps`: frames per second
- `loop`: how many times the animation repeats, `0` for ever and `-1` to play it once
- `variable_palette`: for a gif, a color palette for each frame rather than one for all, for sharper colors in a
  larger file
- `verbose`: print the messages of `ffmpeg`, or its log level as an `Int`
- `show_msg`: log where the file is saved

Example:

```julia
anim = @animate for x in 1:10
    plot(sin, 0, x)
end
animate(anim, "movie.mp4"; fps = 15)
```

`animate(itr[, filename]; every=1, kw...)` makes one frame by `plot(args...; kw...)` for every `every`th `args` of
the iterator `itr`, and saves them in the same way.
"""
function animate(anim::Animation, fn = giffn(anim.dir); kw...)
    ext = file_extension(fn)
    ext in ANIM_EXTENSIONS || throw(
        ArgumentError("`animate` cannot make a '.$ext' file, use one of .$(join(ANIM_EXTENSIONS, ", ."))"),
    )
    return build_animation(anim, fn, ext == "gif"; kw...)
end

"""
    gif(animation[, filename]; fps=20, loop=0, variable_palette=false, verbose=false, show_msg=true)
Creates an animated .gif-file from an `Animation` object, with the keywords of [`animate`](@ref), which also makes
other formats.
"""
function gif(anim::Animation, fn = giffn(anim.dir); kw...)
    if (ext = file_extension(fn)) != "gif"
        hint = ext in ANIM_EXTENSIONS ? "for .$ext" : "not .$ext,"
        throw(ArgumentError("`gif` makes a .gif file, $hint use `animate`"))
    end
    return build_animation(anim, fn; kw...)
end
"""
    mov(animation[, filename]; fps=20, loop=0, verbose=false, show_msg=true)
Creates an .mov-file from an `Animation` object.
"""
mov(anim::Animation, fn = movfn(anim.dir); kw...) = build_animation(anim, fn, false; kw...)
"""
    mp4(animation[, filename]; fps=20, loop=0, verbose=false, show_msg=true)
Creates an .mp4-file from an `Animation` object.
"""
mp4(anim::Animation, fn = mp4fn(anim.dir); kw...) = build_animation(anim, fn, false; kw...)
"""
    webm(animation[, filename]; fps=20, loop=0, verbose=false, show_msg=true)
Creates an .webm-file from an `Animation` object.
"""
webm(anim::Animation, fn = webmfn(anim.dir); kw...) =
    build_animation(anim, fn, false; kw...)
"""
    apng(animation[, filename]; fps=20, loop=0, verbose=false, show_msg=true)
Creates an animated .apng-file from an `Animation` object.
"""
apng(anim::Animation, fn = apngfn(anim.dir); kw...) =
    build_animation(anim, fn, false; kw...)

ffmpeg_framerate(fps) = "$fps"
ffmpeg_framerate(fps::Rational) = "$(fps.num)/$(fps.den)"

function build_animation(
        anim::Animation,
        fn::AbstractString,
        is_animated_gif::Bool = true;
        fps::Real = 20,
        loop::Integer = 0,
        variable_palette::Bool = false,
        verbose = false,
        show_msg::Bool = true,
    )
    length(anim.frames) == 0 && throw(ArgumentError("Cannot build empty animations"))

    fn = abspath(expanduser(fn))
    framerate = ffmpeg_framerate(fps)
    verbose_level = (verbose isa Int ? verbose : verbose ? 32 : 16)  # "error"
    pattern = joinpath(anim.dir, ANIM_PATTERN)
    palette = joinpath(anim.dir, "palette.bmp")
    if is_animated_gif
        if variable_palette
            # generate a colorpalette for each frame for highest quality, but larger filesize
            palette = "palettegen=stats_mode=single[pal],[0:v][pal]paletteuse=new=1"
            `-v $verbose_level -framerate $framerate -i $pattern -lavfi "$palette" -loop $loop -y $fn` |>
                ffmpeg_exe
        else
            # generate a colorpalette first so ffmpeg does not have to guess it
            `-v $verbose_level -i $pattern -vf "palettegen=stats_mode=full" -y "$palette"` |>
                ffmpeg_exe
            # then apply the palette to get better results
            `-v $verbose_level -framerate $framerate -i $pattern -i "$palette" -lavfi "paletteuse=dither=sierra2_4a" -loop $loop -y $fn` |>
                ffmpeg_exe
        end
    elseif file_extension(fn) in ("png", "apng")
        # FFMPEG specific command for APNG (Animated PNG) animations
        # apng counts how often it plays, not how often it repeats
        plays = loop == 0 ? 0 : max(loop, 0) + 1
        `-v $verbose_level -framerate $framerate -i $pattern -plays $plays -f apng  -y $fn` |>
            ffmpeg_exe
    else
        # yuv420p needs an even width and height, so an odd one loses its last pixel
        `-v $verbose_level -framerate $framerate -i $pattern -vf "crop=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p" -loop $loop -y $fn` |>
            ffmpeg_exe
    end

    show_msg && @info "Saved animation to $fn"
    return AnimationFile(fn)
end

# write out html to view the gif
function Base.show(io::IO, ::MIME"text/html", agif::AnimationFile)
    html = if (ext = file_extension(agif.filename)) == "gif"
        "<img src=\"data:image/gif;base64,$(Base64.base64encode(read(agif.filename)))\" />"
    elseif ext in ("apng", "png")
        "<img src=\"data:image/png;base64,$(Base64.base64encode(read(agif.filename)))\" />"
    elseif ext in ("mov", "mp4", "webm")
        mimetype = ext == "mov" ? "video/quicktime" : "video/$ext"
        "<video autoplay controls><source src=\"data:$mimetype;base64,$(Base64.base64encode(read(agif.filename)))\" type = \"$mimetype\"></video>"
    else
        error("Cannot show animation with extension $ext: $agif")
    end
    write(io, html)
    return nothing
end

# Only gifs can be shown via image/gif
Base.showable(::MIME"image/gif", agif::AnimationFile) = file_extension(agif.filename) == "gif"
Base.showable(::MIME"image/png", agif::AnimationFile) =
let ext = file_extension(agif.filename)
    ext == "apng" || ext == "png"
end

Base.show(io::IO, ::MIME"image/gif", agif::AnimationFile) =
    open(fio -> write(io, fio), agif.filename)

Base.show(io::IO, ::MIME"image/png", agif::AnimationFile) =
    open(fio -> write(io, fio), agif.filename)

# -----------------------------------------------

function _animate(forloop::Expr, args...; type::Symbol = :none)
    forloop.head ∈ (:for, :while) ||
        error("@animate macro expects a for- or while-block: $(forloop.head)")

    # add the call to frame to the end of each iteration
    animsym = gensym("anim")
    countersym = gensym("counter")
    freqassert = :()
    block = forloop.args[2]

    kw = Any[]
    filterexpr = true

    n = length(args)
    i = 1
    # create filter and read parameters
    while i ≤ n
        arg = args[i]
        if arg in (:when, :every)
            # specification of frame filter
            @assert i < n
            filterexpr == true ||
                error("Can only specify one filterexpression (one of 'when' or 'every')")

            filterexpr =  #    when          every
                arg ≡ :when ? args[i + 1] : :(mod1($countersym, $(args[i + 1])) == 1)

            i += 1
        elseif arg isa Expr && arg.head == Symbol("=")
            # specification of type <kwarg> = <spec>
            lhs, rhs = arg.args
            push!(kw, :($lhs = $rhs))
        else
            error("Parameter specification not understood: $(arg)")
        end
        i += 1
    end

    push!(
        block.args, :(
            if $filterexpr
                $PlotsBase.frame($animsym)
            end
        )
    )
    push!(block.args, :($countersym += 1))

    # add a final call to `gif(anim)`?
    retval = if type ≡ :gif
        :($PlotsBase.gif($animsym; $(kw...)))
    elseif type ≡ :apng
        :($PlotsBase.apng($animsym; $(kw...)))
    else
        animsym
    end

    # full expression:
    return quote
        $freqassert                       # if filtering, check frequency is an Integer > 0
        $animsym = $PlotsBase.Animation()  # init animation object
        let $countersym = 1               # init iteration counter
            $forloop                      # for loop, saving a frame after each iteration
        end
        $retval                           # return the animation object, or the gif
    end |> esc
end

"""
Builds an `Animation` using one frame per loop iteration, then create an animated GIF, as `animate` of the result of
[`@animate`](@ref) does. It is not exported.

Example:

```
p = plot(1)
Plots.@gif for x=0:0.1:5
    push!(p, 1, sin(x))
end
```
This macro supports additional parameters, that may be added after the main loop body.
- Add `fps=n` with positive Integer n, to specify the desired frames per second.
- Add `every n` with positive Integer n, to take only one frame every nth iteration.
- Add `when <cond>` where `<cond>` is an Expression resulting in a Boolean, to take a
    frame only when `<cond>` returns `true`. Is incompatible with `every`.
"""
macro gif(forloop::Expr, args...)
    return _animate(forloop, args...; type = :gif)
end

"""
Builds an `Animation` using one frame per loop iteration, then create an animated PNG (APNG).

Example:

```
  p = plot(1)
  @apng for x=0:0.1:5
    push!(p, 1, sin(x))
  end
```
This macro supports additional parameters, that may be added after the main loop body.
- Add `fps=n` with positive Integer n, to specify the desired frames per second.
- Add `every n` with positive Integer n, to take only one frame every nth iteration.
- Add `when <cond>` where `<cond>` is an Expression resulting in a Boolean, to take a
    frame only when `<cond>` returns `true`. Is incompatible with `every`.
"""
macro apng(forloop::Expr, args...)
    return _animate(forloop, args...; type = :apng)
end

"""
Collect one frame per for-block iteration and return an `Animation` object.

Example:

```
p = plot(1)
anim = @animate for x=0:0.1:5
    push!(p, 1, sin(x))
end
animate(anim, "movie.mp4"; fps = 15)
```
Each frame can also be a new plot, which is simpler but slower than updating one:
```
anim = @animate for xmax in 1:5
    plot(sin, 0, xmax)
end
animate(anim; fps = 2)
```
This macro supports additional parameters, that may be added after the main loop body.
- Add `every n` with positive Integer n, to take only one frame every nth iteration.
- Add `when <cond>` where `<cond>` is an Expression resulting in a Boolean, to take a
    frame only when `<cond>` returns `true`. Is incompatible with `every`.
"""
macro animate(forloop::Expr, args...)
    return _animate(forloop, args...)
end
