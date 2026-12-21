module Surfaces

export SurfaceFunction, Surface

import PlotsBase: PlotsBase, expand_extrema!
using ..RecipesPipeline: AbstractSurface, Surface

using ..Commons
using ..Axes

function PlotsBase.expand_extrema!(a::Axis, surf::Surface)
    return expand_extrema!(a, surf.surf)
end

"For the case of representing a surface as a function of x/y... can possibly avoid allocations."
struct SurfaceFunction <: AbstractSurface
    f::Function
end

Commons.handle_surface(z::Surface) = permutedims(z.surf)

end
