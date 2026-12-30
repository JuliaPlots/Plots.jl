# # Grouping

"A special type that will break up incoming data into groups, and allow for easier creation of grouped plots"
mutable struct GroupBy
    group_labels::Vector                # length == numGroups
    group_indices::Vector{Vector{Int}}  # list of indices for each group
end

# this is when given a vector-type of values to group by
function _extract_group_attributes(v::AVec, args...; legend_entry = string)
    res = Dict{eltype(v), Vector{Int}}()
    for (i, label) in enumerate(v)
        if haskey(res, label)
            push!(res[label], i)
        else
            res[label] = [i]
        end
    end
    group_labels = (sort ∘ collect ∘ keys)(res)
    group_indices = getindex.(Ref(res), group_labels)

    return GroupBy(map(legend_entry, group_labels), group_indices)
end
legend_entry_from_tuple(ns::Tuple) = join(ns, ' ')

# this is when given a tuple of vectors of values to group by
function _extract_group_attributes(vs::Tuple, args...)
    isempty(vs) && return GroupBy([""], [axes(args[1], 1)])
    v = map(tuple, vs...)
    return _extract_group_attributes(v, args...; legend_entry = legend_entry_from_tuple)
end

# allow passing NamedTuples for a named legend entry
legend_entry_from_tuple(ns::NamedTuple) = join(["$k = $v" for (k, v) in pairs(ns)], ", ")

function _extract_group_attributes(vs::NamedTuple, args...)
    isempty(vs) && return GroupBy([""], [axes(args[1], 1)])
    v = map(NamedTuple{keys(vs)} ∘ tuple, values(vs)...)
    return _extract_group_attributes(v, args...; legend_entry = legend_entry_from_tuple)
end

# expecting a mapping of "group label" to "group indices"
function _extract_group_attributes(idxmap::Dict{T, V}, args...) where {T, V <: AVec{Int}}
    group_labels = (sort ∘ collect ∘ keys)(idxmap)
    group_indices = Vector{Int}[collect(idxmap[k]) for k in group_labels]
    return GroupBy(group_labels, group_indices)
end

check_group_rows(v, idxfilter, name) = nothing
check_group_rows(v::AVec, idxfilter::AVec{Int}, name) = checkbounds(Bool, v, idxfilter) ||
    throw(ArgumentError("`group` has more values than `$name`, which has $(length(v))"))

filter_data(v::AVec, idxfilter::AVec{Int}) = v[idxfilter]
filter_data(v, idxfilter) = v

function filter_data!(plotattributes::AKW, idxfilter)
    for s in (:x, :y, :z, :xerror, :yerror, :zerror)
        v = get(plotattributes, s, nothing)
        check_group_rows(v, idxfilter, s)
        plotattributes[s] = filter_data(v, idxfilter)
    end
    return
end

function _filter_input_data!(plotattributes::AKW)
    idxfilter = pop!(plotattributes, :idxfilter, nothing)
    return idxfilter ≡ nothing || filter_data!(plotattributes, idxfilter)
end

function groupedvec2mat(x_ind, x, y::AbstractArray, groupby, def_val = y[1])
    y_mat = Array{promote_type(eltype(y), typeof(def_val))}(
        undef,
        length(keys(x_ind)),
        length(groupby.group_labels),
    )
    fill!(y_mat, def_val)
    for i in eachindex(groupby.group_labels)
        xi = x[groupby.group_indices[i]]
        yi = y[groupby.group_indices[i]]
        y_mat[getindex.(Ref(x_ind), xi), i] = yi
    end
    return y_mat
end

groupedvec2mat(x_ind, x, y::Tuple, groupby) =
    Tuple(groupedvec2mat(x_ind, x, v, groupby) for v in y)

# values shaped as a matrix `y`, as error bars, are in the same long order as `y`
as_long(val, y, len) = val
as_long(val::AbstractMatrix, y::AbstractMatrix, len) =
    size(val) == size(y) && length(val) == len ? vec(val) : val
as_long(val::Tuple, y, len) = map(v -> as_long(v, y, len), val)

# vectors of errors are filtered with the data, so they are not to be split before that
filtered_with_data(key, val) = key in (:xerror, :yerror, :zerror) && val isa AVec

"""
    group_as_matrix(x)

Whether `group` splits data of the type of `x` into the columns of a matrix, `false` by default.
"""
group_as_matrix(t) = false  # COV_EXCL_LINE, used in `StatsPlots`

# split the group into 1 series per group, and set the label and idxfilter for each
@recipe function f(groupby::GroupBy, args...)  # COV_EXCL_LINE
    plt = plotattributes[:plot_object]
    group_length = maximum(v -> maximum(v; init = 0), groupby.group_indices; init = 0)
    if !group_as_matrix(args[1])
        for (i, glab) in enumerate(groupby.group_labels)
            @series begin
                label --> string(glab)
                idxfilter --> groupby.group_indices[i]
                for (key, val) in plotattributes
                    if !filtered_with_data(key, val) && splittable_attribute(plt, key, val, group_length)
                        :($key) := split_attribute(plt, key, val, groupby.group_indices[i])
                    end
                end
                args
            end
        end
    else
        g = args[1]
        if length(g.args) == 1
            x = zeros(Int, group_length)
            for indexes in groupby.group_indices
                x[indexes] = eachindex(indexes)
            end
            last_attrs = g.args
        else
            x, last_attrs... = g.args
        end
        x_u = unique(sort(x))
        x_ind = Dict(zip(x_u, eachindex(x_u)))
        for (key, val) in plotattributes
            val = as_long(val, last(last_attrs), group_length)
            if splittable_attribute(plt, key, val, group_length)
                :($key) := groupedvec2mat(x_ind, x, val, groupby)
            end
        end
        label --> reshape(groupby.group_labels, 1, :)
        typeof(g)(
            (
                x_u,
                (groupedvec2mat(x_ind, x, arg, groupby, NaN) for arg in last_attrs)...,
            )
        )
    end
end

"One subplot per group of `panels`, each split further by `group`"
struct FacetBy
    panels::GroupBy
    group::Union{Nothing, GroupBy}
end

@recipe function f(facet::FacetBy, args...)  # COV_EXCL_LINE
    plt = plotattributes[:plot_object]
    panels, group = facet.panels, facet.group
    len = sum(length, panels.group_indices)
    group ≡ nothing || sum(length, group.group_indices) == len ||
        throw(ArgumentError("`facet` and `group` differ in length"))
    gridded = get(plotattributes, :seriestype, :path) in (:heatmap, :contour, :contourf, :surface, :wireframe, :image)
    gridded && any(a -> a isa Union{AbstractMatrix, AbstractSurface, Function}, args) &&
        throw(ArgumentError("`facet` splits `x`, `y` and `z` given point by point, not a grid of values"))
    all(a -> !(a isa Union{AVec, AbstractMatrix}) || size(a, 1) == len, args) ||
        throw(ArgumentError("`facet` has $len values, the data do not"))
    group_as_matrix(args[1]) && throw(ArgumentError("`facet` does not work with this series type"))

    labels = string.(panels.group_labels)
    subplots, retitle = facet_subplots(plt, labels)
    layout --> length(labels)
    link --> :all
    retitle && (title --> reshape(labels, 1, :))
    # one color scale, so that the panels compare
    mz = get(plotattributes, :marker_z, nothing)
    if mz isa AVec && !isempty(v for v in skipmissing(mz) if isfinite(v))
        clims --> extrema(v for v in skipmissing(mz) if isfinite(v))
    end

    groups = group ≡ nothing ? [1:len] : group.group_indices
    # the columns of a matrix keep their own colors
    by_group = group ≢ nothing && !any(a -> a isa AbstractMatrix, args)
    for (i, panel) in enumerate(panels.group_indices)
        in_panel = Set(panel)
        for (j, members) in enumerate(groups)
            indices = filter(in(in_panel), members)
            isempty(indices) && continue
            @series begin
                subplot := subplots[i]
                if group ≢ nothing
                    label --> string(group.group_labels[j])
                end
                idxfilter := indices
                for (key, val) in plotattributes
                    if filtered_with_data(key, val)
                        continue
                    elseif splittable_attribute(plt, key, val, len)
                        :($key) := split_attribute(plt, key, val, indices)
                    elseif by_group && val isa AbstractMatrix && size(val, 1) == 1 &&
                            !is_subplot_attribute(plt, key) && !is_axis_attribute(plt, key)
                        # a row holds a value per group, whichever groups this panel has
                        :($key) := val[mod1(j, end)]
                    end
                end
                # a group looks the same in every panel, also where others are missing
                by_group && (seriescolor --> j)
                args
            end
        end
    end
end
