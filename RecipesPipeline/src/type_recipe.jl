# # Type Recipes

@nospecialize

# this is the default "type recipe"... just pass the object through
@recipe f(::Type{T}, v::T) where {T} = v

# this should catch unhandled "series recipes" and error with a nice message
@recipe f(::Type{V}, x, y, z) where {V <: Val} = error(
    "The series type $V is not natively supported by the backend (`is_seriestype_supported` is false for it), and no series recipe is defined for it.",
)

"""
    _apply_type_recipe(plotattributes, v::T, letter)

Apply the type recipe with signature `(::Type{T}, ::T)`.
"""
function _apply_type_recipe(plotattributes, v, letter)
    plt = plotattributes[:plot_object]
    preprocess_axis_attrs!(plt, plotattributes, letter)
    rdvec = RecipesBase.apply_recipe(plotattributes, typeof(v), v)
    warn_on_recipe_aliases!(plotattributes[:plot_object], plotattributes, :type, v)
    postprocess_axis_attrs!(plt, plotattributes, letter)
    w = rdvec[1].args[1]
    return w ≡ v ? _as_function(v) : w
end

# an object that no recipe converted and that can be called is plotted as a function
_as_function(v) = isempty(methods(v)) ? v : (args...) -> v(args...)
_as_function(v::Union{Function, Type, Number, AbstractString, Symbol, AbstractArray}) = v

# `missing` or a `NaN` marking a break between segments is no element of the type, so it is a gap
_isgap(x) = ismissing(x) || x isa AbstractFloat && isnan(x)
function _numeric(numfunc, v)
    any(_isgap, v) || return map(numfunc, v)
    return map(v) do x
        _isgap(x) && return NaN
        n = numfunc(x)
        return n isa Real ? float(n) : n
    end
end

# Handle type recipes when the recipe is defined on the elements.
# This sort of recipe should return a pair of functions... one to convert to number,
# and one to format tick values, and optionally a third to convert the numbers back.
function _apply_type_recipe(plotattributes, v::AbstractArray, letter)
    # `Any[y1, y2]` does not say it holds vectors, narrowing its element type lets dispatch tell
    eltype(v) ≡ Any && (w = identity.(v)) isa AVec{<:AVec} &&
        return _apply_type_recipe(plotattributes, w, letter)
    plt = plotattributes[:plot_object]
    preprocess_axis_attrs!(plt, plotattributes, letter)
    # First we try to apply an array type recipe.
    w = RecipesBase.apply_recipe(plotattributes, typeof(v), v)[1].args[1]
    warn_on_recipe_aliases!(plt, plotattributes, :type, v)
    # If the type did not change try it element-wise
    if typeof(v) == typeof(w)
        if (smv = skipmissing(v)) |> isempty
            postprocess_axis_attrs!(plt, plotattributes, letter)
            return Float64[]
        end
        x = first(smv)
        given = copy(plotattributes)
        args = RecipesBase.apply_recipe(plotattributes, typeof(x), x)[1].args
        warn_on_recipe_aliases!(plt, plotattributes, :type, x)
        u = if length(args) in (2, 3) && all(arg -> arg isa Function, args)
            numfunc, fmt... = args
            Formatted(_numeric(numfunc, v), fmt...)
        else
            _apply_to_elements(plotattributes, given, v)
        end
        postprocess_axis_attrs!(plt, plotattributes, letter)
        return u
    end
    postprocess_axis_attrs!(plt, plotattributes, letter)
    return w
end

# the elements which a type recipe turns into something else, as `[MyType(a), [1, 2]]`, take it one by one
_apply_to_elements(plotattributes, given, v) = v
function _apply_to_elements(plotattributes, given, v::AVec)
    did_replace, taken = false, Set{Symbol}()
    w = map(v) do u
        u isa DataPoint && return u
        # as in `_apply_type_recipes`, each element gets the keywords which the one before took
        for k in keys(given)
            haskey(plotattributes, k) || (push!(taken, k); plotattributes[k] = given[k])
        end
        args = RecipesBase.apply_recipe(plotattributes, typeof(u), u)[1].args
        new = length(args) == 1 && typeof(args[1]) !== typeof(u) ? args[1] : _as_function(u)
        new ≡ u && return u
        warn_on_recipe_aliases!(plotattributes[:plot_object], plotattributes, :type, u)
        did_replace = true
        return new
    end
    foreach(k -> delete!(plotattributes, k), taken)
    return did_replace ? w : v
end

# Specialisation to apply type recipes on a vector of vectors. The type recipe can either
# apply to the vector of elements or the elements themselves
function _apply_type_recipe(plotattributes, v::AVec{<:AVec}, letter)
    plt = plotattributes[:plot_object]
    preprocess_axis_attrs!(plt, plotattributes, letter)
    # First we attempt on the vector of vector type recipe across everything.
    w = RecipesBase.apply_recipe(plotattributes, typeof(v), v)[1].args[1]
    warn_on_recipe_aliases!(plt, plotattributes, :type, v)
    if typeof(v) != typeof(w)
        postprocess_axis_attrs!(plt, plotattributes, letter)
        return w
    end
    # Next we attempt the array type recipe and if any of the vector elements applies,
    # we will stop there. Note we use the same type equivalency test as for a general array
    # to check if changes applied
    did_replace = false
    w = map(v) do u
        newu = RecipesBase.apply_recipe(plotattributes, typeof(u), u)[1].args[1]
        warn_on_recipe_aliases!(plt, plotattributes, :type, u)
        did_replace |= typeof(u) !== typeof(newu)
        newu
    end

    # if nothing changed, then we attempt it at a piecewise level
    if !did_replace
        if (smv = skipmissing(Base.Iterators.flatten(v))) |> isempty
            postprocess_axis_attrs!(plt, plotattributes, letter)
            # We'll just leave it untampered with if there are no elements
            return v
        end
        x = first(smv)
        args = RecipesBase.apply_recipe(plotattributes, typeof(x), x)[1].args
        warn_on_recipe_aliases!(plt, plotattributes, :type, x)
        postprocess_axis_attrs!(plt, plotattributes, letter)
        return if length(args) in (2, 3) && all(arg -> arg isa Function, args)
            numfunc, fmt... = args
            Formatted(map(u -> _numeric(numfunc, u), v), fmt...)
        else
            v
        end
    end

    postprocess_axis_attrs!(plt, plotattributes, letter)
    return w
end

# special handling for Surface... need to properly unwrap and re-wrap
_apply_type_recipe(
    plotattributes,
    v::Surface{<:AMat{<:Union{AbstractFloat, Integer, AbstractString, Missing}}},
    letter,
) = v
function _apply_type_recipe(plotattributes, v::Surface, letter)
    ret = _apply_type_recipe(plotattributes, v.surf, letter)
    return if typeof(ret) <: Formatted
        Formatted(Surface(ret.data), ret.formatter, ret.inverse)
    else
        Surface(ret)
    end
end

# don't do anything for datapoints or nothing
_apply_type_recipe(
    plotattributes,
    v::AbstractArray{<:Union{AbstractFloat, Integer, AbstractString, Missing}},
    letter,
) = v
_apply_type_recipe(plotattributes, v::Nothing, letter) = v

@specialize
