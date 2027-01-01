module Plots

import Reexport
Reexport.@reexport using PlotsBase

# not exported, but reachable as `Plots.mm`, `Plots.Plot` or `Plots.Colors`
import PlotsBase: Plot, Subplot, Series, Axis, Colors, KW, Font, PlotText, coords, backend_object, test_examples
import PlotsBase: AbstractBackend, AbstractLayout, Surface, Segments, cycle
import PlotsBase.Shapes: partialcircle, from_polar, center, rotate, rotate!, scale, scale!, translate, translate!
import PlotsBase: png, svg, svgz, pdf, ps, eps, tex, json, html, txt, apng, mov, webm
import PlotsBase: gif, mp4, frame, Animation, @gif, @apng

# importing the deprecated binding would warn on loading
const AnimatedGif = PlotsBase.AnimationFile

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
    # the extension of a default backend not imported above activates it when its package, if installed, loads
    pkg = PlotsBase.backend_package_name(PlotsBase.default_backend_name())
    id = if pkg ≡ :GR
        # not imported above if another default is stored, and possibly only a dependency of `Plots`
        PlotsBase.DEFAULT_BACKEND == "gr" ? nothing : Base.identify_package(@__MODULE__, "GR")
    elseif pkg ≢ nothing
        Base.identify_package(string(pkg))
    end
    id ≡ nothing ? PlotsBase.default_backend() : Base.require(id)
    return nothing
end

end
