module BezierCurves

import ..PlotsBase

"create a BezierCurve for plotting"
mutable struct BezierCurve{T <: Tuple}
    control_points::Vector{T}
end

(bc::BezierCurve)(t::Real) =
    PlotsBase.bezier_value(first.(bc.control_points), t), PlotsBase.bezier_value(last.(bc.control_points), t)

PlotsBase.coords(curve::BezierCurve, n::Integer = 30; range = [0, 1]) =
    map(curve, Base.range(first(range), stop = last(range), length = n))

end
