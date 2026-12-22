module MultigraphsExt

import GraphRecipes
import Graphs
using Multigraphs: AbstractMultigraph, mul

function GraphRecipes.get_source_destiny_weight(g::AbstractMultigraph)
    source = Int[]
    destiny = Int[]
    for e in Graphs.edges(g), _ in 1:mul(e)
        push!(source, Graphs.src(e))
        push!(destiny, Graphs.dst(e))
    end
    return GraphRecipes.get_source_destiny_weight(source, destiny)
end

end
