# GraphRecipes
The repository formerly known as PlotRecipes

[![CI](https://github.com/JuliaPlots/Plots.jl/actions/workflows/ci.yml/badge.svg?branch=v2)](
  https://github.com/JuliaPlots/Plots.jl/actions?query=workflow%3Aci
)
[![Documentation](https://img.shields.io/badge/docs-stable-blue.svg)](
  https://docs.juliaplots.org/stable/GraphRecipes/introduction
)
[![Project chat](https://img.shields.io/badge/zulip-join_chat-brightgreen.svg)](
  https://julialang.zulipchat.com/#narrow/stream/236493-plots
)

## Summary
In this repository, a graph is a network of connected nodes (although sometimes people use the same word to refer to a plot). If you want to do plotting, then use [Plots.jl](https://github.com/JuliaPlots/Plots.jl).

For a given graph, there are many legitimate ways to display and visualize the graph. However, some graph layouts will convey the structure of the underlying graph much more clearly than other layouts. GraphRecipes provides many options for producing graph layouts including  (un)directed graphs, tree graphs and arc/chord diagrams. For each layout type the `graphplot` function will try to create a default layout that optimizes visual clarity. However, the user can tweak the default layout through a large number of powerful keyword arguments, see the [documentation](https://docs.juliaplots.org/stable/GraphRecipes/introduction) for more details and some examples.

## Installation
```julia
] add Plots GraphRecipes
```

## An example
```julia
using GraphRecipes
using Plots

# or, for an alternate backend:
# julia> import PythonPlot
# julia> using GraphRecipes, PlotsBase
# julia> pythonplot()

g = [0 1 1;
     1 0 1;
     1 1 0]

graphplot(g,
          x=[0,-1/tan(π/3),1/tan(π/3)], y=[1,0,0],
          nodeshape=:circle, nodesize=1.1,
          axis_buffer=0.6,
          curves=false,
          color=:black,
          nodecolor=[colorant"#389826",colorant"#CB3C33",colorant"#9558B2"],
          linewidth=10)
```
![](https://raw.githubusercontent.com/JuliaPlots/Plots.jl/v2/assets/GraphRecipes/readme_julia_logo_pun.png)


This repo maintains a collection of recipes for graph analysis, and is a reduced and refactored version of the previous PlotRecipes. It uses the powerful machinery of [Plots](https://github.com/JuliaPlots/Plots.jl) and [RecipesBase](https://github.com/JuliaPlots/Plots.jl/tree/master/RecipesBase) to turn simple transformations into flexible visualizations.

Original author: Thomas Breloff (@tbreloff)
