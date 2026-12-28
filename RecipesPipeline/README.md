# RecipesPipeline

[![Docs stable](https://img.shields.io/badge/docs-stable-blue.svg)](
  https://docs.juliaplots.org/stable/RecipesPipeline/
)
[![Docs dev](https://img.shields.io/badge/docs-dev-blue.svg)](
  https://docs.juliaplots.org/dev/RecipesPipeline/
)
[![CI](https://github.com/JuliaPlots/Plots.jl/actions/workflows/ci.yml/badge.svg?branch=v2)](
  https://github.com/JuliaPlots/Plots.jl/actions?query=workflow%3Aci
)
[![Project chat](https://img.shields.io/badge/zulip-join_chat-brightgreen.svg)](
  https://julialang.zulipchat.com/#narrow/stream/236493-plots
)

#### An implementation of the recipe pipeline from Plots
This package was factored out of Plots.jl to allow any other plotting package to use the recipe pipeline. In short, the extremely lightweight RecipesBase.jl package can be depended on by any package to define "recipes": plot specifications of user-defined types, as well as custom plot types. RecipesPipeline.jl contains the machinery to translate these recipes to full specifications for a plot.

The package is intended to be used by consumer plotting packages, and is currently used by [Plots.jl](https://github.com/JuliaPlots/Plots.jl) (v1.1.0 and above).

Current functionality:
```julia
using RecipesBase

# Our user-defined data type
struct T end

RecipesBase.@recipe function plot(::T, n = 1; customcolor = :green)
    seriestype --> :scatter
    markershape --> :auto        # if markershape is unset, make it :auto
    markercolor :=  customcolor  # force markercolor to be customcolor
    xrotation   --> 45           # if xrotation is unset, make it 45
    zrotation   --> 90           # if zrotation is unset, make it 90
    rand(10,n)                   # return the arguments (input data) for the next recipe
end

using Plots
plot(T(), 3; markersize = 3)
```
