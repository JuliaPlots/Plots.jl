module GraphRecipes

import PlotsBase  # first: loaded after the packages below, its `__init__` compiles again
using Graphs
using PlotUtils         # ColorGradient
using RecipesBase
using PlotsBase: PlotsBase, partialcircle

using InteractiveUtils  # subtypes
using LinearAlgebra
using SparseArrays
using Statistics
using NaNMath
using GeometryTypes
using Interpolations

import NetworkLayout
import Graphs: rng_from_rng_or_seed

include("utils.jl")
include("graph_layouts.jl")
include("graphs.jl")
include("misc.jl")
include("trees.jl")

end
