"""
    Plots.@plot call

Make a plotting call, such as `plot(x, y)` or `scatter!(x, y)`, with the series labels and axis guides taken from the
expressions of its arguments. Keywords of the call take precedence.

```julia
Plots.@plot plot(time, [position velocity])  # xguide "time", labels "position" and "velocity"
Plots.@plot scatter!(time, 2 .* position)    # label "2 .* position"
```

The columns of a matrix `y` are labelled `"y[:, 1]"`, `"y[:, 2]"`, and so on. A call with `!` only gets labels, and a
call with splatted positional arguments, or with arguments other than arrays, functions and numbers, is left as it is.
"""
macro plot(call)
    Meta.isexpr(call, :call) ||
        throw(ArgumentError("`Plots.@plot` takes a plotting call, such as `Plots.@plot plot(x, y)`"))
    f, args... = call.args
    keywords = filter(a -> Meta.isexpr(a, :parameters), args)
    args = filter(a -> !Meta.isexpr(a, (:parameters, :kw)), args)
    any(a -> Meta.isexpr(a, :...), args) && return esc(call)
    names = Tuple(map(_expr_names, args))
    inline_keywords = filter(a -> Meta.isexpr(a, :kw), call.args)
    return esc(Expr(:call, GlobalRef(@__MODULE__, :_autolabel), keywords..., names, f, args..., inline_keywords...))
end

# the name of an argument, and those of its elements when it is written as `[a b]` or `[a, b]`
_expr_names(x) = (_expr_name(x), Meta.isexpr(x, (:hcat, :vect)) ? map(_expr_name, x.args) : nothing)
_expr_name(x) = x isa Expr ? string(_unblock(Base.remove_linenums!(copy(x)))) : string(x)

# `u -> u^2` would otherwise read as `u->begin ... end`
_unblock(x) = x
_unblock(x::Expr) = Meta.isexpr(x, :block, 1) ? _unblock(x.args[1]) : Expr(x.head, map(_unblock, x.args)...)

_hastext(v) = v isa AbstractString || v isa Union{Tuple, AbstractArray} && any(a -> a isa AbstractString, v)

_isfunctions(v) = v isa Function || v isa AbstractVector && !isempty(v) && all(a -> a isa Function, v)

function _series_labels(f, value, (name, parts))
    n = if value isa AbstractVector && !isempty(value) && all(a -> a isa Union{AbstractArray, Function}, value)
        length(value)
    elseif value isa AbstractMatrix && Symbol(rstrip(string(nameof(f)), '!')) ∉ (:heatmap, :contour, :contourf, :surface, :wireframe, :spy)
        size(value, 2)
    else
        1
    end
    n == 1 && return name
    parts ≡ nothing || length(parts) != n || return permutedims(parts)
    return [value isa AbstractMatrix ? "$name[:, $i]" : "$name[$i]" for _ in 1:1, i in 1:n]
end

function _autolabel(names, f, args...; kw...)
    data = findall(a -> !(a isa Union{Plot, Subplot}), collect(Any, args))
    values = Any[args[i] for i in data]
    all(a -> a isa Union{AbstractArray, Function, Number}, values) || return f(args...; kw...)
    functions = count(_isfunctions, values)
    # numbers are the range over which functions are drawn
    coords = filter(i -> !(args[i] isa Number), data)
    functions == 0 && length(coords) != length(data) && return f(args...; kw...)
    # `plot(sin, x)` draws the same as `plot(x, sin)`
    functions == 1 && sort!(coords; by = i -> _isfunctions(args[i]))
    1 ≤ length(coords) ≤ 3 || return f(args...; kw...)

    given = Set(get(Commons._keyAliases, k, k) for k in keys(kw))
    attrs = Dict{Symbol, Any}()
    y = coords[min(end, 3)]
    if :label ∉ given && :group ∉ given
        attrs[:label] = length(coords) == 3 ? first(names[y]) : _series_labels(f, args[y], names[y])
    end
    # a single argument has no guide, as it is along `x` in a histogram and along `y` in a line plot
    if length(coords) > 1 && :guide ∉ given && !endswith(string(nameof(f)), '!')
        for (i, letter) in zip(coords, (:x, :y, :z))
            guide, axis = Symbol(letter, :guide), Symbol(letter, :axis)
            (guide ∈ given || _hastext(get(kw, axis, nothing))) && continue
            (length(coords) == 3 || _series_labels(f, args[i], names[i]) isa String) || continue
            attrs[guide] = first(names[i])
        end
    end
    return f(args...; attrs..., kw...)
end
