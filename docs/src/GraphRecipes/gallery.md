```@setup graphgallery
using Plots, GraphRecipes, Graphs; gr()
PlotsBase.reset_defaults()
```
# [Gallery](@id graph_gallery)
Larger graphs than in the [examples](@ref graph_examples), styled to show what GraphRecipes can draw.

### Small-world network
A Watts-Strogatz graph of 500 nodes, each joined to its 10 nearest neighbors with a few links rewired at random, laid out by a spring model.
```@example graphgallery
g = watts_strogatz(500, 10, 0.01; seed = 1)
graphplot(g; method = :spring, curves = false, linecolor = :black, nodecolor = :red, nodesize = 0.05, size = (800, 800))
```

### Communities
Zachary's karate club, colored by the communities that label propagation finds, with nodes sized by their degree.
```@example graphgallery
g = smallgraph(:karate)
communities, _ = label_propagation(g; seed = 1)
graphplot(
    g;
    names = 1:nv(g),
    nodecolor = communities,
    node_weights = degree(g),
    nodeshape = :circle,
    curves = false,
    fontsize = 8,
    linecolor = :gray,
    method = :stress,
    size = (700, 700),
)
```

### Package dependencies
The direct dependencies of GraphRecipes, leaving out the standard library, and how they depend on each other, read from the active environment.
```@example graphgallery
using Pkg
deps = Pkg.dependencies()
root = only(k for (k, v) in deps if v.name == "GraphRecipes")
pkgs = [root; filter(dep -> !startswith(deps[dep].source, Sys.STDLIB), collect(values(deps[root].dependencies)))]
g = SimpleDiGraph(length(pkgs))
for (i, pkg) in enumerate(pkgs), dep in values(deps[pkg].dependencies)
    dep in pkgs && add_edge!(g, i, findfirst(==(dep), pkgs))
end
graphplot(
    g;
    names = [deps[pkg].name for pkg in pkgs],
    method = :stress,
    nodeshape = :ellipse,
    nodesize = 0.15,
    nodecolor = :lightblue,
    fontsize = 9,
    linecolor = :gray,
    curves = false,
    arrow = true,
    size = (800, 800),
)
```
