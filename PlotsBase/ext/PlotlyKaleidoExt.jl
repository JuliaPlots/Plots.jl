module PlotlyKaleidoExt

import PlotsBase: PlotsBase, Plot, PlotlyBackend
import PlotlyKaleido

function __init__()
    ccall(:jl_generating_output, Cint, ()) == 1 && return
    PlotlyKaleido.start()
    return atexit() do
        PlotlyKaleido.kill_kaleido()
    end
end

for (mime, fmt) in (
        "application/pdf" => "pdf",
        "image/svg+xml" => "svg",
        "image/png" => "png",
        "image/eps" => "eps",
    )
    @eval PlotsBase._show(io::IO, ::MIME{Symbol($mime)}, plt::Plot{PlotlyBackend}) =
        PlotlyKaleido.savefig(
        io,
        Dict(:data => PlotsBase.plotly_series(plt), :layout => PlotsBase.plotly_layout(plt)),
        height = plt[:size][2],
        width = plt[:size][1],
        scale = $fmt == "png" ? plt[:dpi] / PlotsBase.DPI : 1,
        format = $fmt,
    )
end

end
