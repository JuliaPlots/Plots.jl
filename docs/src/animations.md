```@setup animations
using Plots; gr()
PlotsBase.reset_defaults()
```

### [Animations](@id animations)
Animations are created in 2 steps:

- Save one frame per loop iteration with `anim = @animate for ... end`.
- Write them to a file with `animate(anim, filename; fps = 15)`, in the format given by its extension: `.gif` (default
  without a filename), `.mp4`, `.mov`, `.webm`, or `.png` and `.apng` for an animated png.

See the [home page](@ref simple-is-beautiful) for short examples, or the [gr example](@ref gr_demo_2) for a longer one.

!!! note
    All frames must have the same size. Give the plots a `size` in numbers, not [`size = :auto`](@ref auto_size).

---

### Frames
`@animate` returns an `Animation` object, which `animate` saves, and displays when returned to a notebook cell.
`Plots.@gif` does both at once. For full control over the frames, create a `Plots.Animation()` and add to it with
`Plots.frame(anim)`.

Examples:

```@example animations
using Plots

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

n = 150
t = range(0, 2π, length = n)
x = sin.(t)
y = cos.(t)

anim = @animate for i ∈ 1:n
    circleplot(x, y, i)
end
animate(anim, "anim_fps15.gif"; fps = 15)
```

```@example animations
animate(anim, "anim_fps30.gif"; fps = 30)
```

The `every` flag will only save a frame "every N iterations":

```@example animations
anim = @animate for i ∈ 1:n
    circleplot(x, y, i, line_z = 1:n, cbar = false, framestyle = :zerolines)
end every 5
animate(anim)
```

The `when` flag will only save a frame "when the expression is true"

```@example animations
n = 400
t = range(0, 2π, length = n)
x = 16sin.(t).^3
y = 13cos.(t) .- 5cos.(2t) .- 2cos.(3t) .- cos.(4t)

anim = @animate for i ∈ 1:n
    circleplot(x, y, i, line_z = 1:n, cbar = false, c = :reds, framestyle = :none)
end when i > 40 && mod1(i, 10) == 5
animate(anim)
```
