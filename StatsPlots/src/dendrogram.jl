function treepositions(hc::Hclust, useheight::Bool)
    order = StatsBase.indexmap(hc.order)
    nodepos = Dict(-i => (float(order[i]), 0.0) for i in hc.order)

    xs = Array{Float64}(undef, 4, size(hc.merges, 1))
    ys = Array{Float64}(undef, 4, size(hc.merges, 1))

    for i in 1:size(hc.merges, 1)
        x1, y1 = nodepos[hc.merges[i, 1]]
        x2, y2 = nodepos[hc.merges[i, 2]]

        xpos = (x1 + x2) / 2
        ypos = useheight ? hc.heights[i] : (max(y1, y2) + 1)

        nodepos[i] = (xpos, ypos)
        xs[:, i] .= [x1, x1, x2, x2]
        ys[:, i] .= [y1, ypos, ypos, y2]
    end
    return xs, ys
end

# the cluster of `cutree` holding all the leaves of each merge, 0 for a merge above the cut
function mergeclusters(hc::Hclust, k, h)
    leaves = cutree(hc; k, h)
    clusters = zeros(Int, size(hc.merges, 1))
    cluster(i) = i < 0 ? leaves[-i] : clusters[i]
    for (i, (a, b)) in enumerate(eachrow(hc.merges))
        cluster(a) == cluster(b) && (clusters[i] = cluster(a))
    end
    return clusters
end

@recipe function f(hc::Hclust; useheight = true, k = nothing, h = nothing)
    typeof(useheight) <: Bool || error("'useheight' argument must be true or false")

    legend --> false
    linecolor --> :black
    if !(isnothing(k) && isnothing(h))
        rest = plotattributes[:linecolor]
        linecolor := permutedims([c == 0 ? rest : c for c in mergeclusters(hc, k, h)])
    end
    xforeground_color_axis --> :white
    xgrid --> false
    xlims --> (0.5, length(hc.order) + 0.5)
    xticks --> (1:nnodes(hc), string.(1:nnodes(hc))[hc.order])
    ylims --> (0, Inf)
    yshowaxis --> useheight

    treepositions(hc, useheight)
end
