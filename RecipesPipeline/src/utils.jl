# # Utilities

const AVec = AbstractVector
const AMat = AbstractMatrix
const KW = Dict{Symbol, Any}
const AKW = AbstractDict{Symbol, Any}

# --------------------------------
# ## DefaultsDict
# --------------------------------

"""
    DefaultsDict(explicit, defaults)

A dictionary of attributes which reads from `explicit` first and then from `defaults`. Writing sets `explicit`.
"""
struct DefaultsDict <: AbstractDict{Symbol, Any}
    explicit::KW
    defaults::KW
end

Base.merge(d1::DefaultsDict, d2::DefaultsDict) =
    DefaultsDict(merge(d1.explicit, d2.explicit), merge(d1.defaults, d2.defaults))
Base.getindex(dd::DefaultsDict, k) =
if haskey(dd.explicit, k)
    dd.explicit[k]
else
    dd.defaults[k]
end
Base.haskey(dd::DefaultsDict, k) = haskey(dd.explicit, k) || haskey(dd.defaults, k)
Base.get(dd::DefaultsDict, k, default) = haskey(dd, k) ? dd[k] : default
Base.get!(dd::DefaultsDict, k, default) =
if haskey(dd, k)
    dd[k]
else
    dd.defaults[k] = default
end
function Base.delete!(dd::DefaultsDict, k)
    haskey(dd.explicit, k) && delete!(dd.explicit, k)
    haskey(dd.defaults, k) && delete!(dd.defaults, k)
    return dd
end
Base.length(dd::DefaultsDict) = length(dd.explicit) + count(k -> !haskey(dd.explicit, k), keys(dd.defaults))
@inline Base.iterate(dd::DefaultsDict) = _iterate(dd, true, iterate(dd.explicit))
@inline Base.iterate(dd::DefaultsDict, (explicit, i)) =
    _iterate(dd, explicit, iterate(explicit ? dd.explicit : dd.defaults, i))
@inline function _iterate(dd::DefaultsDict, explicit::Bool, it)
    if explicit
        it ≡ nothing || return (it[1], (true, it[2]))
        it = iterate(dd.defaults)
    end
    while it ≢ nothing && haskey(dd.explicit, it[1].first)
        it = iterate(dd.defaults, it[2])
    end
    return it ≡ nothing ? nothing : (it[1], (false, it[2]))
end

Base.copy(dd::DefaultsDict) = DefaultsDict(copy(dd.explicit), dd.defaults)

RecipesBase.is_explicit(dd::DefaultsDict, k) = haskey(dd.explicit, k)
RecipesBase.is_default(dd::DefaultsDict, k) = !is_explicit(dd, k) && haskey(dd.defaults, k)

Base.setindex!(dd::DefaultsDict, v, k) = dd.explicit[k] = v

# Reset to default value and return dict
"""
    reset_kw!(d, k)

Remove the value set for `k`, so that a [`DefaultsDict`](@ref) gives its default again.
"""
function reset_kw!(dd::DefaultsDict, k)
    is_explicit(dd, k) && delete!(dd.explicit, k)
    return dd
end
# Reset to default value and return old value
"""
    pop_kw!(d, k, [default])

Remove `k` from `d` and return its value, or the default of a [`DefaultsDict`](@ref) if none was set.
"""
pop_kw!(dd::DefaultsDict, k) = is_explicit(dd, k) ? pop!(dd.explicit, k) : dd.defaults[k]
pop_kw!(dd::DefaultsDict, k, default) =
    is_explicit(dd, k) ? pop!(dd.explicit, k) : get(dd.defaults, k, default)
# Fallbacks for dicts without defaults
reset_kw!(d::AKW, k) = delete!(d, k)
pop_kw!(d::AKW, k) = pop!(d, k)
pop_kw!(d::AKW, k, default) = pop!(d, k, default)

"The keys of a [`DefaultsDict`](@ref) which have been set."
explicitkeys(dd::DefaultsDict) = keys(dd.explicit)
"The keys of the defaults of a [`DefaultsDict`](@ref)."
defaultkeys(dd::DefaultsDict) = keys(dd.defaults)

# --------------------------------
# ## 3D types
# --------------------------------

"Supertype of [`Surface`](@ref)."
abstract type AbstractSurface end

"represents a contour or surface mesh"
struct Surface{M <: AMat} <: AbstractSurface
    surf::M
end

function Surface(f::Function, x, y)
    z = [f(xi, yi) for yi in y, xi in x]
    return Surface(eltype(z) <: Number ? convert.(Float64, z) : z)
end

Base.Array(surf::Surface) = surf.surf

for f in (:length, :size, :axes, :iterate)
    @eval Base.$f(surf::Surface, args...) = $f(surf.surf, args...)
end
Base.copy(surf::Surface) = Surface(copy(surf.surf))
Base.eltype(surf::Surface{T}) where {T} = eltype(T)

"""
    Volume(v, x_extents, y_extents, z_extents)

A 3D array of values with the range of each dimension.
"""
struct Volume{T}
    v::Array{T, 3}
    x_extents::Tuple{T, T}
    y_extents::Tuple{T, T}
    z_extents::Tuple{T, T}
end

default_extents(::Type{T}) where {T} = (zero(T), one(T))

function Volume(
        v::AbstractArray{T, 3},
        x_extents = default_extents(T),
        y_extents = default_extents(T),
        z_extents = default_extents(T),
    ) where {T}
    S = promote_type(T, eltype(x_extents), eltype(y_extents), eltype(z_extents))
    return Volume{S}(v, S.(extrema(x_extents)), S.(extrema(y_extents)), S.(extrema(z_extents)))
end

Base.Array(vol::Volume) = vol.v
for f in (:length, :size, :axes, :iterate)
    @eval Base.$f(vol::Volume, args...) = $f(vol.v, args...)
end
Base.copy(vol::Volume{T}) where {T} =
    Volume{T}(copy(vol.v), vol.x_extents, vol.y_extents, vol.z_extents)
Base.eltype(vol::Volume{T}) where {T} = T

# --------------------------------
# ## Formatting
# --------------------------------

"Represents data values with formatting that should apply to the tick labels."
struct Formatted{T}
    data::T
    formatter::Function
    inverse::Function  # from the numbers back to the values as they were given
end
Formatted(data, formatter) = Formatted(data, formatter, identity)

# -------------------------------
# ## 3D seriestypes
# -------------------------------

# TODO: Move to RecipesBase?
"""
    is3d(::Type{Val{:myseriestype}})

Returns `true` if `myseriestype` represents a 3D series, `false` otherwise.
"""
is3d(st) = false  # COV_EXCL_LINE
for st in (
        :contour,
        :contourf,
        :contour3d,
        :heatmap,
        :image,
        :path3d,
        :scatter3d,
        :surface,
        :volume,
        :wireframe,
        :mesh3d,
    )
    @eval is3d(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end
is3d(st::Symbol) = is3d(Val{st})
is3d(plotattributes::AbstractDict) = is3d(get(plotattributes, :seriestype, :path))

"""
    takes_positions(::Type{Val{:myseriestype}})

Returns `true` if `myseriestype` reads its data as positions to draw at, so that a lone
number is a one element series rather than a request for that many empty series.
"""
takes_positions(st) = false  # COV_EXCL_LINE
takes_positions(st::Symbol) = takes_positions(Val{st})
takes_positions(plotattributes::AbstractDict) =
    takes_positions(get(plotattributes, :seriestype, :path))

"""
    keeps_infinite(::Type{Val{:myseriestype}})

Returns `true` if an infinite value of `myseriestype` reaches to the edge of the plot area
rather than being a gap in its data.
"""
keeps_infinite(st) = false  # COV_EXCL_LINE
keeps_infinite(st::Symbol) = keeps_infinite(Val{st})
keeps_infinite(plotattributes::AbstractDict) =
    keeps_infinite(get(plotattributes, :seriestype, :path))

"""
    treats_y_as_x(::Type{Val{:myseriestype}})

Returns `true` if `myseriestype` reads its data from the `y` argument but draws it against
the x axis, as `vline` and the histograms do.
"""
treats_y_as_x(st) = false  # COV_EXCL_LINE
treats_y_as_x(st::Symbol) = treats_y_as_x(Val{st})
treats_y_as_x(plotattributes::AbstractDict) =
    treats_y_as_x(get(plotattributes, :seriestype, :path))

"""
    is_surface(::Type{Val{:myseriestype}})

Returns `true` if `myseriestype` represents a surface series, `false` otherwise.
"""
is_surface(st) = false  # COV_EXCL_LINE
for st in (:contour, :contourf, :contour3d, :image, :heatmap, :surface, :wireframe)
    @eval is_surface(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end
is_surface(st::Symbol) = is_surface(Val{st})
is_surface(plotattributes::AbstractDict) =
    is_surface(get(plotattributes, :seriestype, :path))

"""
    needs_3d_axes(::Type{Val{:myseriestype}})

Returns `true` if `myseriestype` needs 3d axes, `false` otherwise.
"""
needs_3d_axes(st) = false  # COV_EXCL_LINE
for st in (:contour3d, :path3d, :scatter3d, :surface, :volume, :wireframe, :mesh3d)
    @eval needs_3d_axes(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end
needs_3d_axes(st::Symbol) = needs_3d_axes(Val{st})
needs_3d_axes(plotattributes::AbstractDict) =
    needs_3d_axes(get(plotattributes, :seriestype, :path))

# --------------------------------
# ## Scales
# --------------------------------

const SCALE_FUNCTIONS = Dict{Symbol, Function}(
    :log10 => NaNMath.log10,
    :log2 => NaNMath.log2,
    :ln => NaNMath.log,
)
const INVERSE_SCALE_FUNCTIONS =
    Dict{Symbol, Function}(:log10 => exp10, :log2 => exp2, :ln => exp)

"""
    scale_func(scale)

The function which maps values to the axis scale `scale`, such as `log10` for `:log10`.
"""
scale_func(scale::Symbol) = x -> get(SCALE_FUNCTIONS, scale, identity)(Float64(x))
"""
    inverse_scale_func(scale)

The inverse of [`scale_func`](@ref).
"""
inverse_scale_func(scale::Symbol) =
    x -> get(INVERSE_SCALE_FUNCTIONS, scale, identity)(Float64(x))

# --------------------------------
# ## Unzip
# --------------------------------

"""
    unzip(v)

Turn a vector of tuples or points into one vector per component.
"""
unzip(v::AVec{<:Tuple}) = map(x -> getfield.(v, x), fieldnames(eltype(v)))

# --------------------------------
# ## Map functions on vectors
# --------------------------------

_map_funcs(f::Function, u::AVec) = map(f, u)
_map_funcs(fs::AVec{F}, u::AVec) where {F <: Function} = [map(f, u) for f in fs]

# --------------------------------
# ## Signature strings
# --------------------------------

@nospecialize

userrecipe_signature_string(args) = string("(::", join(string.(typeof.(args)), ", ::"), ")")
typerecipe_signature_string(::T) where {T} = "(::Type{$T}, ::$T)"
plotrecipe_signature_string(st) = "(::Type{Val{:$st}}, ::AbstractPlot)"
seriesrecipe_signature_string(st) = "(::Type{Val{:$st}}, x, y, z)"

@specialize
