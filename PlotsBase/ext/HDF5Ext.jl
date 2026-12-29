module HDF5Ext

import HDF5: HDF5, Group, Dataset

import RecipesPipeline: RecipesPipeline, Surface, DefaultsDict, dateformatter, datetimeformatter, timeformatter
import PlotUtils: PlotUtils, Colors
import PlotUtils.ColorSchemes: ColorScheme
import PlotUtils.Colors: Colorant

import PlotsBase: PlotsBase, PrecompileTools

using PlotsBase.Annotations
using PlotsBase.DataSeries
using PlotsBase.Subplots
using PlotsBase.Commons
using PlotsBase.Arrows
using PlotsBase.Shapes
using PlotsBase.Plots
using PlotsBase.Fonts
using PlotsBase.Axes

import Dates
using LaTeXStrings: LaTeXString

struct HDF5Backend <: PlotsBase.AbstractBackend end
PlotsBase.@extension_static HDF5Backend hdf5

const _hdf5_attrs = PlotsBase.merge_with_base_supported(
    [
        :annotations,
        :legend_background_color,
        :background_color_inside,
        :background_color_outside,
        :foreground_color_grid,
        :legend_foreground_color,
        :foreground_color_title,
        :foreground_color_axis,
        :foreground_color_border,
        :foreground_color_guide,
        :foreground_color_text,
        :label,
        :linecolor,
        :linestyle,
        :linewidth,
        :linealpha,
        :markershape,
        :markercolor,
        :markersize,
        :markeralpha,
        :markerstrokewidth,
        :markerstrokecolor,
        :markerstrokealpha,
        :fillrange,
        :fillcolor,
        :fillalpha,
        :bins,
        :bar_width,
        :bar_edges,
        :bar_position,
        :title,
        :titlelocation,
        :title_font,
        :window_title,
        :guide,
        :limits_modifiers,
        :lims,
        :ticks,
        :scale,
        :flip,
        :rotation,
        :tick_font,
        :guide_font,
        :legendfont,
        :grid,
        :legend,
        :colorbar,
        :marker_z,
        :line_z,
        :fill_z,
        :levels,
        :ribbon,
        :quiver,
        :arrow,
        :orientation,
        :overwrite_figure,
        :polar,
        :normalize,
        :weights,
        :contours,
        :aspect_ratio,
        :clims,
        :inset_subplots,
        :dpi,
        :colorbar_title,
    ]
)
const _hdf5_seriestypes = [
    :path,
    :shape,
    :straightline,
    :scatter,
    :heatmap,
    :image,
    :contour,
    :path3d,
    :scatter3d,
    :surface,
    :wireframe,
]
const _hdf5_styles = [:auto, :solid, :dash, :dot, :dashdot]
const _hdf5_markers = vcat(Commons._all_markers, :pixel)
const _hdf5_scales = [:identity, :ln, :log2, :log10]

# Additional constants
# Dict has problems using "Types" as keys.  Initialize in "_initialize_backend":
const HDF5PLOT_MAP_STR2TELEM = Dict{String, Type}()
const HDF5PLOT_MAP_TELEM2STR = Dict{Type, String}()

# Don't really like this global variable... Very hacky
mutable struct HDF5Plot_PlotRef
    ref::Union{Plot, Nothing}
end
const HDF5PLOT_PLOTREF = HDF5Plot_PlotRef(nothing)

# Types that already have built-in HDF5 support (just write out natively):
const HDF5_SupportedTypes = Union{Number, String}

# Dispatch types:
struct CplxTuple end  # Identifies a "complex" tuple structure (not merely numbers)

# HDF5 reader will auto-detect type correctly:
struct HDF5_AutoDetect end  # See HDF5_SupportedTypes

if length(HDF5PLOT_MAP_TELEM2STR) < 1
    # Possible element types of high-level data types:
    # (Used to add type information as an HDF5 string attribute)
    # (Also used to dispatch appropriate read function through _read_typed())
    _telem2str = Dict{String, Type}(
        "NOTHING" => Nothing,
        "SYMBOL" => Symbol,
        "LATEXSTRING" => LaTeXString,
        "RGBA" => Colorant,  # Write out any Colorant to an #RRGGBBAA string
        "TUPLE" => Tuple,
        "CTUPLE" => CplxTuple,
        "NAMEDTUPLE" => NamedTuple,
        "EXTREMA" => Extrema,
        "LENGTH" => Length,
        "ARRAY" => Array,  # Array{Any} (because Array{T<:Union{Number, String}} natively supported by HDF5)

        # Sub-structure types:
        "T_DATEFORMATTER" => typeof(dateformatter),
        "T_DATETIMEFORMATTER" => typeof(datetimeformatter),
        "T_TIMEFORMATTER" => typeof(timeformatter),

        # Sub-structure types:
        "DEFAULTSDICT" => DefaultsDict,
        "FONT" => Font,
        "BOUNDINGBOX" => BoundingBox,
        "GRIDLAYOUT" => GridLayout,
        "ROOTLAYOUT" => RootLayout,
        "SERIESANNOTATIONS" => SeriesAnnotations,
        "PLOTTEXT" => PlotText,
        "SHAPE" => Shape,
        "ARROW" => Arrow,
        "COLORSCHEME" => ColorScheme,
        "COLORPALETTE" => PlotUtils.ColorPalette,
        "CONT_COLORGRADIENT" => PlotUtils.ContinuousColorGradient,
        "CAT_COLORGRADIENT" => PlotUtils.CategoricalColorGradient,
        "AXIS" => Axis,
        "SURFACE" => Surface,
        "SUBPLOT" => Subplot,
    )
    merge!(HDF5PLOT_MAP_STR2TELEM, _telem2str)  # Faster to create than push!()??
    merge!(
        HDF5PLOT_MAP_TELEM2STR,
        Dict{Type, String}(v => k for (k, v) in HDF5PLOT_MAP_STR2TELEM),
    )
end

# Helper functions

h5plotpath(name::String) = "plots/$name"

_hdf5_merge!(dest::AKW, src::AKW) =
    for (k, v) in src
    if isa(v, Axis)
        _hdf5_merge!(dest[k].plotattributes, v.plotattributes)
    else
        dest[k] = v
    end
end

# _type_for_map returns the type to use with HDF5PLOT_MAP_TELEM2STR[], in case it is not concrete:
_type_for_map(::Type{T}) where {T} = T # Catch-all
_type_for_map(::Type{T}) where {T <: BoundingBox} = BoundingBox
_type_for_map(::Type{T}) where {T <: ColorScheme} = ColorScheme
_type_for_map(::Type{T}) where {T <: Surface} = Surface
_type_for_map(::Type{T}) where {T <: Shape} = Shape

# Read/write things like type name in attributes
_write_datatype_attrs(ds::Union{Group, Dataset}, ::Type{T}) where {T} =
    HDF5.attributes(ds)["TYPE"] = HDF5PLOT_MAP_TELEM2STR[T]

function _read_datatype_attrs(ds::Union{Group, Dataset})
    Base.haskey(HDF5.attributes(ds), "TYPE") || return HDF5_AutoDetect
    return HDF5PLOT_MAP_STR2TELEM[HDF5.read(HDF5.attributes(ds)["TYPE"])]
end

# Type parameter attributes:
_write_typeparam_attrs(ds::Dataset, v::Length{T}) where {T} =
    HDF5.attributes(ds)["TYPEPARAM"] = string(T) # Need to add units for Length

_read_typeparam_attrs(ds::Dataset) = HDF5.read(HDF5.attributes(ds)["TYPEPARAM"])

_write_length_attrs(grp::Group, v::Vector) = HDF5.attributes(grp)["LENGTH"] = length(v)
_read_length_attrs(::Type{Vector}, grp::Group) = HDF5.read(HDF5.attributes(grp)["LENGTH"])

_write_size_attrs(grp::Group, v::Array) = HDF5.attributes(grp)["SIZE"] = [size(v)...]

_read_size_attrs(::Type{Array}, grp::Group) =
    tuple(HDF5.read(HDF5.attributes(grp)["SIZE"])...)

# _write_typed(): Simple (leaf) datatypes. (Labels with type name.)

set_value!(grp::Group, name::String, v) = (grp[name] = v; grp[name])

# Default behaviour: Assumes value is supported by HDF5 format
_write_typed(grp::Group, name::String, v::HDF5_SupportedTypes) =
    (set_value!(grp, name, v); nothing)  # No need to _write_datatype_attr

_write_typed(grp::Group, name::String, v::Nothing) =
    _write_datatype_attrs(set_value!(grp, name, "nothing"), Nothing) # Redundancy check/easier to read HDF5 file

_write_typed(grp::Group, name::String, v::Symbol) =
    _write_datatype_attrs(set_value!(grp, name, string(v)), Symbol)

_write_typed(grp::Group, name::String, v::Colorant) =
    _write_datatype_attrs(set_value!(grp, name, "#" * Colors.hex(v, :RRGGBBAA)), Colorant)

_write_typed(grp::Group, name::String, v::Extrema) =
    _write_datatype_attrs(set_value!(grp, name, [v.emin, v.emax]), Extrema)  # More compact than writing struct

function _write_typed(grp::Group, name::String, v::Length)
    grp[name] = v.value
    _write_datatype_attrs(grp[name], Length)
    return _write_typeparam_attrs(grp[name], v)
end

for f in (dateformatter, datetimeformatter, timeformatter)
    @eval _write_typed(grp::Group, name::String, v::typeof($f)) =
        _write_datatype_attrs(set_value!(grp, name, string(v)), typeof($f))  # Just write something that helps reader
    @eval _read(::Type{typeof($f)}, ds::Dataset) = $f  # COV_EXCL_LINE
end

function _write_typed(grp::Group, name::String, v::Array{T}) where {T <: Number}
    # HDF5 has no type for `Real` or a `Union` of numbers
    set_value!(grp, name, isconcretetype(T) ? v : float.(v))  # No need to _write_datatype_attr
    return
end

_write_typed(grp::Group, name::String, v::BitVector) = _write_typed(grp, name, Vector{Bool}(v))

_write_typed(grp::Group, name::String, v::AbstractString) = _write_typed(grp, name, String(v))
_write_typed(grp::Group, name::String, v::LaTeXString) =
    _write_datatype_attrs(set_value!(grp, name, String(v)), LaTeXString)

_write_typed(grp::Group, name::String, v::AbstractRange) =
    _write_typed(grp, name, collect(v)) # For now

# Helper functions for writing complex data structures

# Write an array using HDF5 hierarchy (when not using simple numeric eltype):
function _write_harray(grp::Group, name::String, v::Array)
    sgrp = HDF5.create_group(grp, name)
    lidx = LinearIndices(size(v))

    for iter in eachindex(v)
        coord = lidx[iter]
        elem = v[iter]
        idxstr = join(coord, "_")
        _write_typed(sgrp, "v$idxstr", elem)
    end

    return _write_size_attrs(sgrp, v)
end

# Write Dict without tagging with type:
_write(grp::Group, name::String, d::AbstractDict) =
let sgrp = HDF5.create_group(grp, name)
    for (k, v) in d
        kstr = string(k)
        _write_typed(sgrp, kstr, v)
    end
end

# Write out arbitrary `struct`s:
_writestructgeneric(grp::Group, obj::T) where {T} =
    for fname in fieldnames(T)
    v = getfield(obj, fname)
    _write_typed(grp, String(fname), v)
end

# _write_typed(): More complex structures. (Labels with type name.)

# Catch-all (default behaviour for `struct`s):
function _write_typed(grp::Group, name::String, v::T) where {T}
    # NOTE: need "name" parameter so that call signature is same with built-ins
    MT = _type_for_map(T)
    try # Check to see if type is supported
        typestr = HDF5PLOT_MAP_TELEM2STR[MT]
    catch
        @maxlog_warn "HDF5Plots does not yet support structs of type `$MT`\n\n$grp"
        return
    end

    # If attribute is supported and no writer is defined, then this should work:
    objgrp = HDF5.create_group(grp, name)
    _write_datatype_attrs(objgrp, MT)
    return _writestructgeneric(objgrp, v)
end

function _write_typed(grp::Group, name::String, v::Array{T}) where {T}
    _write_harray(grp, name, v)
    return _write_datatype_attrs(grp[name], Array) # Any
end

function _write_typed(grp::Group, name::String, v::Tuple, ::Type{ELT}) where {ELT <: Number} # Basic Tuple
    _write_typed(grp, name, [v...])
    return _write_datatype_attrs(grp[name], Tuple)
end
function _write_typed(grp::Group, name::String, v::Tuple, ::Type) # CplxTuple
    _write_harray(grp, name, [v...])
    return _write_datatype_attrs(grp[name], CplxTuple)
end
_write_typed(grp::Group, name::String, v::Tuple) = _write_typed(grp, name, v, eltype(v))
function _write_typed(grp::Group, name::String, v::NamedTuple)
    _write(grp, name, pairs(v))
    return _write_datatype_attrs(grp[name], NamedTuple)
end

_write_typed(grp::Group, name::String, v::Dict) = nothing
_write_typed(grp::Group, name::String, v::RecipesPipeline.Formatted) = nothing  # COV_EXCL_LINE

function _write_typed(grp::Group, name::String, d::DefaultsDict) # Typically for plot attributes
    _write(grp, name, d)
    return _write_datatype_attrs(grp[name], DefaultsDict)
end

function _write_typed(grp::Group, name::String, v::Axis)
    sgrp = HDF5.create_group(grp, name)
    # Ignore: sps::Vector{Subplot}
    attr = v.plotattributes
    if get(attr, :unit, nothing) ≢ nothing
        # a unit cannot be written, so the guide is written with it
        attr = merge(Dict(attr), Dict(:guide => PlotsBase.get_guide(v), :unit => nothing))
    end
    _write(sgrp, "plotattributes", attr)
    return _write_datatype_attrs(sgrp, Axis)
end

function _write_typed(grp::Group, name::String, v::Subplot)
    # Not for use in main "Plot.subplots[]" hierarchy.  Just establishes reference with subplot_index.
    sgrp = HDF5.create_group(grp, name)
    _write_typed(sgrp, "index", v[:subplot_index])
    _write_datatype_attrs(sgrp, Subplot)
    return
end

_write_typed(grp::Group, name::String, v::Plot) = nothing  # Don't write plot references

# _write(): Write out more complex structures
# NOTE: No need to write out type information (inferred from hierarchy)

function _write(grp::Group, sp::Subplot{HDF5Backend})
    _write_typed(grp, "attr", sp.attr)

    listgrp = HDF5.create_group(grp, "series_list")
    _write_length_attrs(listgrp, sp.series_list)
    for (i, series) in enumerate(sp.series_list)
        # Just write .plotattributes part:
        _write(listgrp, "$i", series.plotattributes)
    end
    return
end

function _write(grp::Group, plt::Plot{HDF5Backend})
    _write_typed(grp, "attr", plt.attr)

    listgrp = HDF5.create_group(grp, "subplots")
    _write_length_attrs(listgrp, plt.subplots)
    for (i, sp) in enumerate(plt.subplots)
        sgrp = HDF5.create_group(listgrp, "$i")
        _write(sgrp, sp)
    end
    return
end

# _read(): Read data, but not type information.

# Types with built-in HDF5 support:
_read(::Type{HDF5_AutoDetect}, ds::Dataset) = HDF5.read(ds)

function _read(::Type{Nothing}, ds::Dataset)
    nstr = "nothing"
    v = HDF5.read(ds)
    nstr == v || throw(
        Meta.ParseError("_read(::Nothing, ::Group): Read $v != $nstr:\n$(HDF5.name(ds))"),
    )
    return
end
_read(::Type{Symbol}, ds::Dataset) = Symbol(HDF5.read(ds))
_read(::Type{LaTeXString}, ds::Dataset) = LaTeXString(HDF5.read(ds))
_read(::Type{Colorant}, ds::Dataset) = parse(Colorant, HDF5.read(ds))
_read(::Type{Tuple}, ds::Dataset) = tuple(HDF5.read(ds)...)
_read(::Type{Extrema}, ds::Dataset) =
let v = HDF5.read(ds)
    Extrema(v[1], v[2])
end
function _read(::Type{Length}, ds::Dataset)
    TUNIT = Symbol(_read_typeparam_attrs(ds))
    v = HDF5.read(ds)
    return Length{TUNIT, typeof(v)}(v)
end

# Helper functions for reading in complex data structures

# When type is unknown, _read_typed() figures it out:
function _read_typed(grp::Group, name::String)
    ds = grp[name]
    return _read(_read_datatype_attrs(ds), ds)
end

# _readstructgeneric: Needs object values to be written out with _write_typed():
function _readstructgeneric(::Type{T}, grp::Group) where {T}
    vlist = Array{Any}(nothing, fieldcount(T))
    for (i, fname) in enumerate(fieldnames(T))
        vlist[i] = _read_typed(grp, String(fname))
    end
    return T(vlist...)
end

# Read KW from group:
function _read(::Type{KW}, grp::Group)
    d = KW()
    gkeys = keys(grp)
    for k in gkeys
        try
            v = _read_typed(grp, k)
            d[Symbol(k)] = v
        catch e
            @maxlog_warn "Could not read field $k" e grp
        end
    end
    return d
end

# _read(): More complex structures.

# Catch-all (default behaviour for `struct`s):
_read(T::Type, grp::Group) = _readstructgeneric(T, grp)

# a file written before fonts had a weight holds none
_read(::Type{Font}, grp::Group) =
    Font((_read_typed(grp, String(f)) for f in fieldnames(Font) if haskey(grp, String(f)))...)

function _read(::Type{Array}, grp::Group) # Array{Any}
    sz = _read_size_attrs(Array, grp)
    tuple(0) == sz && return []
    result = Array{Any}(undef, sz)
    lidx = LinearIndices(sz)

    for iter in eachindex(result)
        coord = lidx[iter]
        idxstr = join(coord, "_")
        result[iter] = _read_typed(grp, "v$idxstr")
    end

    # Hack: Implicitly make Julia detect element type.
    #       (Should probably write it explicitly to file)
    result = [elem for elem in result]  # Potentially make more specific
    return reshape(result, sz)
end

_read(::Type{CplxTuple}, grp::Group) = tuple(_read(Array, grp)...)
_read(::Type{NamedTuple}, grp::Group) = NamedTuple(_read(KW, grp))

function _read(::Type{GridLayout}, grp::Group)
    # parent = _read_typed(grp, "parent")  # Can't use generic reader
    parent = RootLayout()  # TODO: support parent???
    minpad = _read_typed(grp, "minpad")
    bbox = _read_typed(grp, "bbox")
    grid = _read_typed(grp, "grid")
    widths = _read_typed(grp, "widths")
    heights = _read_typed(grp, "heights")
    attr = KW() # TODO support attr: _read_typed(grp, "attr")

    return GridLayout(parent, minpad, bbox, grid, widths, heights, attr)
end

# 1st arg appears to be ref to subplots. Seems to work without it.
_read(::Type{Axis}, grp::Group) =
    Axis([], DefaultsDict(_read(KW, grp["plotattributes"]), PlotsBase._axis_defaults))

# Not for use in main "Plot.subplots[]" hierarchy.  Just establishes reference with subplot_index.
_read(::Type{Subplot}, grp::Group) =
    HDF5PLOT_PLOTREF.ref.subplots[_read_typed(grp, "index")]

# _read(): Main plot structures

function _read(grp::Group, sp::Subplot)
    listgrp = HDF5.open_group(grp, "series_list")
    nseries = _read_length_attrs(Vector, listgrp)

    for i in 1:nseries
        sgrp = HDF5.open_group(listgrp, "$i")
        seriesinfo = _read(KW, sgrp)

        PlotsBase.plot!(sp, Float64[], Float64[])  # an empty series, to take the attributes of the written one
        _hdf5_merge!(sp.series_list[end].plotattributes, seriesinfo)
    end

    # Perform after adding series... otherwise values get overwritten:
    agrp = HDF5.open_group(grp, "attr")
    _hdf5_merge!(sp.attr, _read(KW, agrp))

    return sp
end

function _read_plot(grp::Group)
    listgrp = HDF5.open_group(grp, "subplots")
    n = _read_length_attrs(Vector, listgrp)

    # the pipeline adds the subplots of `plot_title`, `plot_xlabel` and `plot_ylabel` again
    sgrps = [HDF5.open_group(listgrp, "$i") for i in 1:n]
    filter!(sgrps) do sgrp
        attr = HDF5.open_group(sgrp, "attr")
        return !haskey(attr, "plot_text") || _read_typed(attr, "plot_text") ≡ nothing
    end

    # Construct new plot, +allocate subplots:
    attr = _read(KW, HDF5.open_group(grp, "attr"))
    # only a layout given as rows and columns is written
    layout = get(attr, :layout, nothing)
    if !(layout isa Tuple && prod(layout) == length(sgrps))
        layout = length(sgrps)
    end
    plt = PlotsBase.plot(; layout, link = get(attr, :link, :none))
    HDF5PLOT_PLOTREF.ref = plt  # Used when reading "layout"
    _hdf5_merge!(plt.attr, attr)

    for k in (:plot_titleindex, :plot_xlabelindex, :plot_ylabelindex)
        plt.attr[k] = 0
    end

    foreach(_read, sgrps, plt.subplots)

    return plt
end

# Implement PlotsBase.jl backend interface for HDF5Backend

PlotsBase.is_marker_supported(::HDF5Backend, shape::Shape) = true  # COV_EXCL_LINE
# kept in the file, for the backend that reads it back
PlotsBase.should_warn_on_unsupported(::HDF5Backend) = false  # COV_EXCL_LINE
PlotsBase.is_extra_kwarg_supported(::HDF5Backend, k) = true  # COV_EXCL_LINE

# Create the window/figure for this backend.
function PlotsBase._create_backend_figure(plt::Plot{HDF5Backend}) end  # COV_EXCL_LINE

# Set up the subplot within the backend object.
function PlotsBase._initialize_subplot(plt::Plot{HDF5Backend}, sp::Subplot{HDF5Backend}) end  # COV_EXCL_LINE

# Add one series to the underlying backend object.
# Called once per series
# NOTE: Seems to be called when user calls plot()... even if backend
#       plot, sp.o has not yet been constructed...
function PlotsBase._series_added(plt::Plot{HDF5Backend}, series::Series) end  # COV_EXCL_LINE

# When series data is added/changed, this callback can do dynamic updates to the backend object.
# note: if the backend rebuilds the plot from scratch on display, then you might not do anything here.
function PlotsBase._series_updated(plt::Plot{HDF5Backend}, series::Series) end  # COV_EXCL_LINE

# called just before updating layout bounding boxes... in case you need to prep
# for the calcs
function PlotsBase._before_layout_calcs(plt::Plot{HDF5Backend}) end  # COV_EXCL_LINE

# Set the (left, top, right, bottom) minimum padding around the plot area
# to fit ticks, tick labels, guides, colorbars, etc.
function PlotsBase._update_min_padding!(sp::Subplot{HDF5Backend}) end  # COV_EXCL_LINE

# Override this to update plot items (title, xlabel, etc), and add annotations (plotattributes[:annotations])
function PlotsBase._update_plot_object(plt::Plot{HDF5Backend}) end  # COV_EXCL_LINE

# ----------------------------------------------------------------

# Display/show the plot (open a GUI window, or browser page, for example).
function PlotsBase._display(plt::Plot{HDF5Backend})
    msg = "HDF5 interface does not support `display()` function."
    msg *= "\nUse `PlotsBase.hdf5plot_write(::String)` method to write to .HDF5 \"plot\" file instead."
    @maxlog_warn msg
    return
end

# Interface actually required to use HDF5Backend
PlotsBase.hdf5plot_write(path::AbstractString; kw...) =
    PlotsBase.hdf5plot_write(PlotsBase.current(), path; kw...)

PlotsBase.hdf5plot_write(
    plt::Plot{HDF5Backend},
    path::AbstractString;
    name::String = "_unnamed",
) =
    HDF5.h5open(path, "w") do file
    HDF5.write_dataset(file, "VERSION_INFO", string(PlotsBase._version))
    _write(HDF5.create_group(file, h5plotpath(name)), plt)
end

PlotsBase.hdf5plot_read(path::AbstractString; name::String = "_unnamed") =
    HDF5.h5open(path, "r") do file
    return _read_plot(HDF5.open_group(file, h5plotpath(name)))
end

PlotsBase.@precompile_backend HDF5

end
