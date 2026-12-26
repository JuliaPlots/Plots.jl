const _attribute_defaults = Dict(
    :Series => _series_defaults,
    :Subplot => _subplot_defaults,
    :Plot => _plot_defaults,
    :Axis => _axis_defaults,
)

attrtypes() = join(keys(_attribute_defaults), ", ")
attributes(attrtype::Symbol) = sort(collect(keys(_attribute_defaults[attrtype])))

function lookup_aliases(attrtype::Symbol, attribute::Symbol)
    attribute = get(Commons._keyAliases, attribute, attribute)
    attribute ∈ keys(_attribute_defaults[attrtype]) && return attribute
    error("There is no attribute named $attribute in $attrtype")
end

# `xlims` is documented as `lims`, the letter only picks the axis
function _base_attribute(attribute::Symbol)
    attribute = get(Commons._keyAliases, attribute, attribute)
    attribute ∈ Commons._lettered_all_axis_attrs || return attribute
    return Symbol(chop(string(attribute), head = 1, tail = 0))
end

_is_literal(x) = x isa Union{Number, AbstractString, QuoteNode} ||
    (Meta.isexpr(x, (:tuple, :vect, :hcat)) && all(_is_literal, x.args))

_literal(x) = x
_literal(x::QuoteNode) = x.value
function _literal(x::Expr)
    values = map(_literal, x.args)
    x.head ≡ :tuple && return Tuple(values)
    return x.head ≡ :hcat ? permutedims(values) : values
end

# the attributes set by `key = value`, where a magic argument is expanded by the values written out
function _set_attributes(key::Symbol, value)
    attribute = _base_attribute(key)
    haskey(Commons._magic_components, attribute) || return [attribute]
    # `grid` and the legend fonts are attributes as well as magic arguments
    stored = any(d -> haskey(d, attribute), values(_attribute_defaults)) ? [attribute] : Symbol[]
    value = if Meta.isexpr(value, :tuple) && all(a -> Meta.isexpr(a, :(=)), value.args)
        (; (a.args[1] => nothing for a in value.args)...)
    elseif Meta.isexpr(value, :tuple)
        Tuple(map(_literal, filter(_is_literal, value.args)))
    elseif _is_literal(value)
        _literal(value)
    else
        return stored
    end
    attrs = KW(key => value)
    Commons.preprocess_attributes!(attrs)
    return [stored; [k ≡ :markershape_to_add ? :markershape : _base_attribute(k) for k in keys(attrs)]]
end

# other calls have keywords of the same names, as `range(0, 1, length = 3)`
function _is_plotting_call(f)
    f isa Symbol || return false
    f = Symbol(chopsuffix(string(f), "!"))
    return f in (:plot, :default, :with, :yaxis, :lens, :areaplot) ||
        haskey(Commons._typeAliases, f) || f in Commons._all_seriestypes || f in all_seriestypes()
end

function _used_attributes!(found::Set{Symbol}, ex)
    ex isa Expr || return found
    if Meta.isexpr(ex, :call) && _is_plotting_call(ex.args[1])
        for arg in ex.args[2:end], kw in (Meta.isexpr(arg, :parameters) ? arg.args : (arg,))
            Meta.isexpr(kw, :kw) && union!(found, _set_attributes(kw.args...))
        end
    end
    foreach(a -> _used_attributes!(found, a), ex.args)
    return found
end

# attribute => numbers of the GR gallery pages of the examples setting it
function _gallery_examples()
    used = Dict{Symbol, Vector{Int}}()
    page = 0
    for (i, example) in enumerate(_examples)
        # an example without a header continues the page before it
        isempty(example.header) || (page = i)
        i ∈ _backend_skips[:gr] && continue
        for attribute in _used_attributes!(Set{Symbol}(), example.exprs)
            pages = get!(used, attribute, Int[])
            page ∈ pages || push!(pages, page)
        end
    end
    return used
end

function _example_note(attribute::Symbol)
    haskey(_arg_examples, attribute) && return "\n\nExample: `$(_arg_examples[attribute])`"
    pages = get(_gallery_examples(), attribute, Int[])
    isempty(pages) && return ""
    titles = join(("\"$(_examples[i].header)\"" for i in first(pages, 3)), ", ")
    return "\n\nGallery examples: $titles."
end

_matches(pattern::Regex, str) = occursin(pattern, str)
_matches(pattern::AbstractString, str) = occursin(lowercase(pattern), lowercase(str))

function _search_attributes(pattern)
    hits = String[]
    for attr in sort!(collect(union(keys(_arg_desc), keys(Commons._magic_components))))
        if haskey(_arg_desc, attr)
            (_matches(pattern, string(attr)) || _matches(pattern, _arg_desc[attr][2])) &&
                push!(hits, _argument_description(attr))
        elseif _matches(pattern, string(attr))
            push!(hits, "`$attr`: magic argument, see `plotattr(\"$attr\")`.")
        end
    end
    isempty(hits) && return println("No attribute matches $(repr(pattern)).")
    return println(join(hits, "\n\n"))
end

function _print_magic(attr::Symbol)
    components = Commons._magic_components[attr]
    # the fonts of the plot labels set plot attributes, though they are listed as subplot ones
    attrtype = findfirst(defaults -> haskey(defaults, first(components)), _attribute_defaults)
    al = Commons.aliases(attr)
    return println(
        ":$attr\n\n",
        "Magic argument, takes one value or a tuple of values, each assigned by its type and value, ",
        "or a named tuple of the attributes it sets:\n\n",
        join(("- " * _argument_description(c) for c in components), '\n'),
        "\n\n",
        isempty(al) ? "" : "Aliases: $(Tuple(al)).\n\n",
        "`$attrtype` attribute.",
        attrtype ≡ :Axis ? " Prefix it with `x`, `y` or `z` to set a single axis." : "",
    )
end

function _print_seriestype(st::Symbol)
    println(":$st series type, set with `seriestype = :$st`.")
    al = Commons.aliases(Commons._typeAliases, st)
    isempty(al) || println("\nAliases: $(Tuple(al)).")
    # the docstring of the shorthand, as in `?scatter`
    binding = Base.Docs.Binding(PlotsBase, st)
    haskey(Base.Docs.meta(PlotsBase), binding) || return
    println()
    show(stdout, MIME"text/plain"(), Base.Docs.doc(binding))
    return println()
end

# NOTE: the following cannot be tested in CI (interactive)
# COV_EXCL_START
"""
    plotattr([attr])
    plotattr(; search)

Look up the properties of a Plots attribute, or specify an attribute type.
Options are $(attrtypes()).
Call `plotattr()` to search for an attribute via fuzzy finding, or `plotattr(search = pattern)`
to list those whose name or description matches a string (ignoring case) or a `Regex`.
`attr` can also be a magic argument, as `"marker"`, or a series type, as `"scatter"`.
The information is the same as that given on https://docs.juliaplots.org/stable/attributes/.
"""
function plotattr(; search = nothing)
    search ≡ nothing || return _search_attributes(search)
    if isijulia()
        @maxlog_warn "Fuzzy finding of attributes is disabled in notebooks."
        return
    end
    attr = Symbol(JLFzf.inter_fzf(collect(Commons._all_attrs), "--read0", "--height=80%"))
    letter = ""
    attrtype = if attr ∈ Commons._all_series_attrs
        "Series"
    elseif attr ∈ Commons._all_subplot_attrs
        "Subplot"
    elseif attr ∈ Commons._lettered_all_axis_attrs
        if attr ∉ Commons._all_axis_attrs
            letters = collect(String(attr))
            letter = first(letters)
            attr = Symbol(join(letters[2:end]))
        end
        "Axis"
    elseif attr ∈ Commons._all_plot_attrs
        "Plot"
    elseif attr ∈ Commons._all_magic_attr
        "Magic"
    else
        "Unknown"
    end

    d = default(attr)
    return """
    # $letter$attr

    - $attrtype attribute
    - Default: `$(d isa Symbol ? string(':', d) : d)`.
    - $(_argument_description(attr))$(_example_note(attr))
    """ |> print
end
# COV_EXCL_STOP

function plotattr(attrtype::Symbol)
    attrtype ∈ keys(_attribute_defaults) || error("Viable options are $(attrtypes())")
    return println("Defined $attrtype attributes are:\n$(join(attributes(attrtype), ", "))")
end

function plotattr(attribute::AbstractString)
    attribute = Symbol(attribute)
    attribute = _base_attribute(attribute)
    for (k, v) in _attribute_defaults
        attribute ∈ keys(v) && return plotattr(k, attribute)
    end
    haskey(Commons._magic_components, attribute) && return _print_magic(attribute)
    st = get(Commons._typeAliases, attribute, attribute)
    (st in Commons._all_seriestypes || st in all_seriestypes()) && return _print_seriestype(st)
    error("There is no attribute named $attribute")
end

function plotattr(attrtype::Symbol, attribute::Symbol)
    attrtype ∈ keys(_attribute_defaults) ||
        ArgumentError("`attrtype` must match one of $(attrtypes())")

    attribute = lookup_aliases(attrtype, attribute)
    type, desc = _arg_desc[attribute]
    def = string(_attribute_defaults[attrtype][attribute])
    aliases = if (al = PlotsBase.Commons.aliases(attribute)) |> length > 0
        "Aliases: " * string(Tuple(al)) * ".\n\n"
    else
        ""
    end

    # Looks up the different elements and plots them
    return println(
        ":$attribute\n\n",
        "$desc\n\n",
        aliases,
        "Type: $type.\n\n",
        "`$attrtype` attribute",
        isempty(def) ? "" : ", defaults to `$def`.",
        _example_note(attribute),
    )
end

"""
    getattr(obj, attr::Symbol)

Return the value of attribute `attr` of a `Plot`, `Subplot`, `Axis` or `Series`, resolving aliases, so
`getattr(pl, :c)` and `getattr(pl, :seriescolor)` are equivalent.

`obj` sets the scope: a `Plot` returns attributes for all of its subplots and series, a `Subplot` for
itself and its own series, an `Axis` for its subplot with its letter implied, and a `Series`
for itself. One value comes back as itself, several as a row matrix.
A magic attribute such as `line` comes back as a named tuple of the attributes it
sets. Whatever comes back is valid input for the same attribute.

```julia
julia> pl = plot(rand(5, 2); layout = 2, title = ["A" "B"], linestyle = :dash);

julia> getattr(pl, :title)
1×2 Matrix{String}:
 "A"  "B"

julia> getattr(pl[1], :title)
"A"

julia> getattr(pl[1][:yaxis], :lims)
:auto
```
"""
getattr(plt::Plot, attr::Symbol) = _getattr(plt, plt.subplots, plt.series_list, attr)
getattr(sp::Subplot, attr::Symbol) = _getattr(sp.plt, [sp], sp.series_list, attr)
getattr(series::Series, attr::Symbol) =
    _getattr(series[:subplot].plt, [series[:subplot]], [series], attr)
function getattr(axis::Axis, attr::Symbol)
    sps = axis.sps
    series = mapreduce(sp -> sp.series_list, vcat, sps; init = Series[])
    return _getattr(first(sps).plt, sps, series, attr; letter = axis[:letter])
end

_one_or_row(f, xs) = length(xs) == 1 ? f(only(xs)) : permutedims(map(f, xs))

function _getattr(plt::Plot, subplots, series_list, attr::Symbol; letter = nothing)
    attr = get(Commons._keyAliases, attr, attr)
    # a magic attribute is read back as the attributes it sets
    haskey(Commons._magic_components, attr) && return NamedTuple(
        c => _getattr(plt, subplots, series_list, c; letter) for
            c in Commons._magic_components[attr]
    )

    # with a letter to go on this is the axis, which matters for `link`, also a plot attribute
    letter ≡ nothing ||
        attr ∉ Commons._axis_attrs ||
        return _one_or_row(sp -> sp[get_attr_symbol(letter, :axis)][attr], subplots)

    attr ∈ Commons._plot_attrs && return plt[attr]
    attr ∈ Commons._subplot_attrs && return _one_or_row(sp -> sp[attr], subplots)

    if attr ∈ Commons._lettered_all_axis_attrs
        l, base = Symbol(first(string(attr))), Symbol(chop(string(attr), head = 1, tail = 0))
        letter ≡ nothing ||
            letter ≡ l ||
            throw(
            ArgumentError(
                "`$attr` asks the $l axis, this is the $letter axis. Use `$base` or `$(Symbol(letter, base))`.",
            ),
        )
        return _getattr(plt, subplots, series_list, base; letter = l)
    elseif attr ∈ Commons._axis_attrs
        # no letter to go on, so answer for every axis at once
        return _one_or_row(subplots) do sp
            NamedTuple(l => sp[get_attr_symbol(l, :axis)][attr] for l in (:x, :y, :z))
        end
    end

    attr ∈ Commons._series_attrs && return _one_or_row(series -> series[attr], series_list)

    # a name Plots does not know is kept in `extra_kwargs`, at whichever level took it
    for (objects, key) in (
            ([plt], :extra_plot_kwargs),
            (subplots, :extra_kwargs),
            (series_list, :extra_kwargs),
        )
        hits = filter(obj -> haskey(obj[key], attr), objects)
        isempty(hits) || return _one_or_row(obj -> obj[key][attr], hits)
    end
    throw(ArgumentError("There is no attribute named `$attr`"))
end
