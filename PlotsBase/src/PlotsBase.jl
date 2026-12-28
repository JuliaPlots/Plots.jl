module PlotsBase

if isdefined(Base, :Experimental) && isdefined(Base.Experimental, Symbol("@optlevel"))
    @eval Base.Experimental.@optlevel 1
end
if isdefined(Base, :Experimental) && isdefined(Base.Experimental, Symbol("@max_methods"))
    @eval Base.Experimental.@max_methods 1
end

using Base.Meta
using Base.ScopedValues: ScopedValue

import PrecompileTools
import TableOperations
import LinearAlgebra
import SparseArrays
import Preferences
import UnicodeFun
import Statistics
import StatsBase
import Downloads
import Reexport
import Measures
import NaNMath
import Showoff
import Random
import Base64
import Printf
import Dates
import Unzip
import Contour
import JLFzf
import JSON
import TOML
import Zlib_jll

using RecipesBase
Reexport.@reexport using PlotThemes
using PlotUtils

import RecipesBase: plot, plot!, animate, is_explicit, grid
import RecipesPipeline:
    RecipesPipeline,
    inverse_scale_func,
    datetimeformatter,
    AbstractSurface,
    group_as_matrix, # for StatsPlots
    dateformatter,
    timeformatter,
    needs_3d_axes,
    treats_y_as_x,
    DefaultsDict,
    explicitkeys,
    scale_func,
    is_surface,
    Formatted,
    reset_kw!,
    SliceIt,
    pop_kw!,
    Volume,
    is3d

export
    RecipesBase,
    AbstractPlot,
    @recipe,
    @series,
    @userplot,
    @shorthands,
    @layout,
    grid,
    bbox,

    theme,
    protect,
    plot,
    plot!,
    @plot,
    attr!,
    @df,

    current,
    default,
    with,
    twinx,
    twiny,

    pie,
    pie!,
    plot3d,
    plot3d!,

    title!,
    annotate!,
    abline!,

    xlims,
    ylims,
    zlims,

    savefig,
    gui,
    inline,
    closeall,

    backend,
    backends,
    backend_name,

    text,
    font,
    stroke,
    brush,
    OHLC,
    arrow,
    Shape,

    RGB,
    RGBA,
    @colorant_str,
    cgrad,
    palette,
    plot_color,

    animate,
    @animate,

    plotattr,
    getattr,
    scalefontsizes,
    resetfontsizes

const _project = TOML.parsefile(normpath(@__DIR__, "..", "Project.toml"))
const _version = VersionNumber(_project["version"])
const _compat = _project["compat"]

include("Commons/Commons.jl")
using .Commons
Commons.@generic_functions attr attr! annotate!

@doc """
    attr!(obj; kw...)

Change attributes of a series, a subplot, a text or a font in place.
""" attr!

@doc """
    plot!([plt,] args...; kw...)

The mutating version of [`plot`](@ref): add to `plt`, or to the current plot.
""" plot!
include("DF.jl")
using .DF
include("Fonts.jl")
using .Fonts
include("Ticks.jl")
using .Ticks
include("DataSeries.jl")
using .DataSeries
include("Subplots.jl")
using .Subplots
import .Subplots: is_plot_text
include("Axes.jl")
using .Axes
import .Axes: _shown
include("Surfaces.jl")
using .Surfaces
include("Colorbars.jl")
using .Colorbars
include("Plots.jl")
using .Plots
include("layouts.jl")
include("utils.jl")
include("axes_utils.jl")
include("legend.jl")
include("Shapes.jl")
using .Shapes
include("Annotations.jl")
using .Annotations
include("Arrows.jl")
using .Arrows
include("Strokes.jl")
using .Strokes
include("BezierCurves.jl")
using .BezierCurves
include("themes.jl")
include("plot.jl")
include("pipeline.jl")
include("arg_desc.jl")
include("recipes.jl")
include("animation.jl")
include("examples.jl")
include("plotattr.jl")
include("output.jl")
include("shorthands.jl")
include("autolabel.jl")
include("backends.jl")
include("web.jl")
include("plotly.jl")
using .Plotly
include("init.jl")
include("users.jl")

PlotsBase.@precompile_backend None

end
