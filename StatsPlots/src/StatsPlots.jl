module StatsPlots

using Reexport
import RecipesBase: recipetype
using RecipesPipeline
@reexport using PlotsBase
import PlotsBase.Commons: _cycle, mm, KW

# packages reach `StatsPlots.Plots.mm` or `StatsPlots.Plots.Plot`
const Plots = PlotsBase

using LinearAlgebra: eigen, diagm
using Dates: DateTime, Period
using Distributions
using StatsBase

using MultivariateStats: MultivariateStats
using AbstractFFTs: fft, ifft
using Interpolations
using NaNMath

import Clustering: Hclust, cutree, nnodes
import KernelDensity

@recipe f(k::KernelDensity.UnivariateKDE) = k.x, k.density
@recipe f(k::KernelDensity.BivariateKDE) = k.x, k.y, permutedims(k.density)

"""
    cdensity(y; kw...)
    cdensity!(y; kw...)

Plot the cumulative distribution of `y`, computed by integrating a kernel density estimate.

# Keyword arguments
- `trim = false`: restrict the curve to the range of the data
- `bandwidth`: kernel bandwidth (default `KernelDensity.default_bandwidth(y)`)
- `kernel = Normal`: the kernel, a distribution type such as `Uniform` or `SymTriangularDist`
- `weights`: optional observation weights

# Example
```julia
using Plots, StatsPlots
cdensity(randn(1000))
```
"""
@shorthands cdensity

# these read their data from `y` but draw it against the x axis
for st in (:density, :cdensity, :ea_histogram, :ecdf)
    @eval RecipesPipeline.treats_y_as_x(::Type{Val{$(QuoteNode(st))}}) = true  # COV_EXCL_LINE
end

export dataviewer

include("corrplot.jl")
include("cornerplot.jl")
include("distributions.jl")
include("boxplot.jl")
include("dotplot.jl")
include("violin.jl")
include("raincloud.jl")
include("ecdf.jl")
include("hist.jl")
include("marginalhist.jl")
include("marginalscatter.jl")
include("marginalkde.jl")
include("bar.jl")
include("dendrogram.jl")
include("andrews.jl")
include("ordinations.jl")
include("covellipse.jl")
include("errorline.jl")
include("gantt.jl")

"""
    dataviewer(table; throttle = 0.1, nbins = 30, nbins_range = 1:100)

A widget to plot the columns of `table` interactively. It only has a method with Interact loaded.
"""
function dataviewer end  # InteractExt

end
