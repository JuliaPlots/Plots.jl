module Plots

import Reexport
Reexport.@reexport using PlotsBase

# not exported, but reachable as `Plots.mm`, `Plots.Plot` or `Plots.Colors`
import PlotsBase: Plot, Subplot, Series, Axis, Colors, KW, Font, PlotText, coords, backend_object, test_examples
import PlotsBase: AbstractBackend, AbstractLayout

module PlotMeasures
    import PlotsBase: mm, cm, inch, pt, px, pct, w, h, BBox, BoundingBox
    export mm, cm, inch, pt, px, pct, w, h, BBox, BoundingBox
end
using .PlotMeasures

if PlotsBase.DEFAULT_BACKEND == "gr"
    @debug "loading default GR"
    import GR
end

function __init__()
    ccall(:jl_generating_output, Cint, ()) == 1 && return
    # the extension of a non-GR default backend activates it when its package, if installed, loads
    pkg = PlotsBase.backend_package_name(PlotsBase.default_backend_name())
    id = pkg ∈ (nothing, :GR) ? nothing : Base.identify_package(string(pkg))
    id ≡ nothing ? PlotsBase.default_backend() : Base.require(id)
    return nothing
end

end
