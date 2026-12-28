# [References](@id api)

## Contents
```@contents
Pages = ["api.md"]
Depth = 4
```

## Index

```@index
Pages = ["api.md"]
```

## Public Interface

### Plot specification
```@docs
plot
plot!
bbox
grid
@layout
@plot
default
theme
with
```

```@autodocs
Modules = [PlotsBase, PlotsBase.Shapes, PlotsBase.Fonts, PlotsBase.Annotations, PlotsBase.Arrows, PlotsBase.Strokes]
Pages   = ["Shapes.jl", "Fonts.jl", "Annotations.jl", "Arrows.jl", "Strokes.jl"]
Order   = [:type, :function]
```

```@autodocs
Modules = [PlotsBase]
Pages   = ["shorthands.jl"]
```

### Animations
```@docs
animate
@animate
Plots.frame
Plots.gif
Plots.mov
Plots.mp4
Plots.webm
Plots.@gif
```

### Retriever

```@docs
current
Plots.xlims
Plots.ylims
Plots.zlims
Plots.backend_object
plotattr
```

### Output
```@docs
display
```

```@autodocs
Modules = [PlotsBase]
Pages   = ["output.jl"]
```
