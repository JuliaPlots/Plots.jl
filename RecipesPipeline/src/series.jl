# # Series handling

const FuncOrFuncs{F} = Union{F, Vector{F}, Matrix{F}}
const MaybeNumber = Union{Number, Missing}
const MaybeString = Union{AbstractString, Missing}
const DataPoint = Union{MaybeNumber, MaybeString}

_prepare_series_data(x) = error("Cannot convert $(typeof(x)) to series data for plotting")
_prepare_series_data(::Nothing) = nothing
_prepare_series_data(t::Tuple{T, T}) where {T <: Number} = t
_prepare_series_data(f::Function) = f
_prepare_series_data(ar::AbstractRange{<:Number}) = ar
_prepare_series_data(nt::NamedTuple) = nt
function _prepare_series_data(a::AbstractArray{T}) where {T <: MaybeNumber}
    # Get a non-missing AbstractFloat type for the array
    # There may be a better way to do this?
    F = typeof(float(zero(nonmissingtype(T))))
    # Replace missing and inf values with NaN
    return map(a) do x
        ismissing(x) || isinf(x) ? F(NaN) : F(x)
    end
end
_prepare_series_data(a::Base.SkipMissing) = collect(a)
_prepare_series_data(a::AbstractArray{<:Missing}) = fill(NaN, axes(a))
# a `missing` string is a gap, as a `missing` number is, rather than a category of its own
_prepare_series_data(a::AbstractArray{<:MaybeString}) = map(x -> ismissing(x) ? NaN : x, a)
_prepare_series_data(s::Surface{<:AMat{<:MaybeNumber}}) =
    Surface(_prepare_series_data(s.surf))
_prepare_series_data(s::Surface) = s  # non-numeric Surface, such as an image
_prepare_series_data(v::Volume) =
    Volume(_prepare_series_data(v.v), v.x_extents, v.y_extents, v.z_extents)

_prepare_series_data(x, plotattributes) = _prepare_series_data(x)
_prepare_series_data(a::AbstractArray{<:MaybeNumber}, plotattributes) =
    keeps_infinite(plotattributes) ? map(x -> ismissing(x) ? NaN : float(x), a) : _prepare_series_data(a)

_nan_missing(v) = v
_nan_missing(::Missing) = NaN
_nan_missing(v::AbstractArray{<:Union{Missing, Number}}) = Missing <: eltype(v) ? _prepare_series_data(v) : v

# default: assume x represents a single series
_series_data_vector(x, plotattributes) = [_prepare_series_data(x)]

# a lone position, e.g. `vline(0.73)` or a recipe setting `seriestype := :vline`
_series_data_vector(x::Real, plotattributes) =
if takes_positions(plotattributes)
    [_prepare_series_data([x])]
else
    [_prepare_series_data(x)]
end

# fixed number of blank series
_series_data_vector(n::Integer, plotattributes) =
if takes_positions(plotattributes)
    [_prepare_series_data([n])]
else
    [zeros(0) for i in 1:n]
end

# vector of data points is a single series
_series_data_vector(v::AVec{<:DataPoint}, plotattributes) = [_prepare_series_data(v, plotattributes)]

# list of things (maybe other vectors, functions, or something else)
function _series_data_vector(v::AVec, plotattributes)
    return if all(x -> x isa MaybeNumber, v)
        _series_data_vector(Vector{MaybeNumber}(v), plotattributes)
    elseif all(x -> x isa MaybeString, v)
        _series_data_vector(Vector{MaybeString}(v), plotattributes)
    else
        vcat((_series_data_vector(vi, plotattributes) for vi in v)...)
    end
end

# Matrix is split into columns
function _series_data_vector(v::AMat{<:DataPoint}, plotattributes)
    return if is3d(plotattributes)
        [_prepare_series_data(Surface(v))]
    else
        _one_based([_prepare_series_data(view(v, :, i), plotattributes) for i in axes(v, 2)])
    end
end

# --------------------------------------------------------------------

_compute_x(x::Nothing, y::Nothing, z) = axes(z, 1)
_compute_x(x::Nothing, y, z) = axes(y, 1)
_compute_x(x::Function, y, z) = _nan_missing(map(x, y))
_compute_x(x, y, z) = x
_compute_x(x::Nothing, y::NamedTuple, z) = length(y)

_compute_y(x::Nothing, y::Nothing, z) = axes(z, 2)
_compute_y(x, y::Function, z) = _nan_missing(map(y, x))
_compute_y(x, y, z) = y

_compute_z(x, y, z::Function) = _nan_missing(map(z, x, y))
# matrices of grid points, as of a surface
_compute_z(x::Surface, y::Surface, z::Function) = _prepare_series_data(Surface(map(z, x.surf, y.surf)))
_compute_z(x, y, z::AbstractMatrix) = Surface(z)
_compute_z(x, y, z::Nothing) = nothing
_compute_z(x, y, z) = z

_nobigs(v::AVec{BigFloat}) = map(Float64, v)
_nobigs(v::AVec{BigInt}) = map(Int64, v)
_nobigs(v) = v

# an Array of data indexed otherwise, such as an OffsetArray, whose indices are already in x and y
_one_based(a::AbstractArray) = Base.has_offset_axes(a) ? copyto!(Array{eltype(a)}(undef, size(a)), a) : a
_one_based(s::Surface) = Surface(_one_based(s.surf))
_one_based(x) = x

@noinline function _compute_xyz(x, y, z, nice_error = false)
    x = _compute_x(x, y, z)
    y = _compute_y(x, y, z)
    z = _compute_z(x, y, z)
    if nice_error && isnothing(z) # don't touch 3D plots
        n = size(x, 1)
        !isnothing(y) &&
            size(y, 1) != n &&
            error("Expects $n elements in each col of y, found $(size(y, 1)).")
    end
    return _one_based(_nobigs(x)), _one_based(_nobigs(y)), _one_based(_nobigs(z))
end

# --------------------------------------------------------------------

# we are going to build recipes to do the processing and splitting of the args

# --------------------------------------------------------------------
# The catch-all SliceIt recipe
# --------------------------------------------------------------------

# ensure we dispatch to the slicer
"Returned by a recipe in place of the data, to have `x`, `y` and `z` sliced into series."
struct SliceIt end

# the axis keeps the formatter of the type, its default, and the inverse to call a
# user provided formatter with the values as they were given
function _unformat!(plotattributes, letter, f::Formatted)
    plotattributes[Symbol(letter, :_formatted)] = Formatted(nothing, f.formatter, f.inverse)
    return f.data
end

# a vector which converts value by value
_is_data_column(::Nothing) = true
_is_data_column(v::Union{AVec{<:MaybeNumber}, AVec{<:AbstractString}}) = !Base.has_offset_axes(v)
_is_data_column(v) = false

# the rows `idx` of `_prepare_series_data(v)`
_prepare_rows(::Nothing, idx) = nothing
_prepare_rows(v::AbstractRange, idx) = v[idx]
_prepare_rows(v, idx) = _prepare_series_data(v[idx])

# The `SliceIt` recipe finishes user and type recipe processing.
# It splits processed data into individual series data, stores in copied `plotattributes`
# for each series and returns no arguments.
@recipe function f(::Type{SliceIt}, x, y, z)  # COV_EXCL_LINE
    @nospecialize
    nice_error = (x isa AbstractVector) && (y isa AbstractMatrix) # only check in the trivial case
    # handle data with formatting attached
    typeof(x) <: Formatted && (x = _unformat!(plotattributes, :x, x))
    # a formatter attached to the data follows the data, which `vline` and the
    # histograms draw against the x axis
    typeof(y) <: Formatted &&
        (y = _unformat!(plotattributes, treats_y_as_x(plotattributes) ? :x : :y, y))
    typeof(z) <: Formatted && (z = _unformat!(plotattributes, :z, z))

    idx = get(plotattributes, :idxfilter, nothing)
    xs, ys, zs = if idx ≢ nothing && y ≢ nothing && all(_is_data_column, (x, y, z))
        foreach((v, s) -> check_group_rows(v, idx, s), (x, y, z), (:x, :y, :z))
        # take the rows of the group first, else every group converts all the rows
        columns = (x ≡ nothing ? axes(y, 1) : x, y, z)
        _filter_input_data!(plotattributes)
        map(v -> [_prepare_rows(v, idx)], columns)
    else
        map(v -> _series_data_vector(v, plotattributes), (x, y, z))
    end

    mx = length(xs)
    my = length(ys)
    mz = length(zs)
    if mx > 0 && my > 0 && mz > 0
        for i in 1:max(mx, my, mz)
            # add a new series
            di = copy(plotattributes)
            xi, yi, zi = xs[mod1(i, mx)], ys[mod1(i, my)], zs[mod1(i, mz)]
            x, y, z = _compute_xyz(xi, yi, zi, nice_error)

            if yi isa Function && isnothing(z) && eltype(y) <: Complex
                # the recipes ran before `y` was known, so run those for complex values now
                push!(series_list, RecipeData(di, (x, y)))
            else
                di[:x], di[:y], di[:z] = x, y, z
                push!(series_list, RecipeData(di, ()))
            end
        end
    end
    nothing  # don't add a series for the main block
end
