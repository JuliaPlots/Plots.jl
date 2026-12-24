module IJuliaExt

# COV_EXCL_START
import PlotsBase: PlotsBase, Plot
import Base64

# NOTE: cannot use import IJulia
const IJulia =
    Base.require(Base.PkgId(Base.UUID("7073ff75-c697-5162-941a-fcdaad2a7d2a"), "IJulia"))

function _init_ijulia_plotting()
    # IJulia is more stable with local file
    PlotsBase._use_local_plotlyjs[] =
        PlotsBase._plotly_local_file_path[] ≡ nothing ? false :
        isfile(PlotsBase._plotly_local_file_path[])

    return ENV["MPLBACKEND"] = "Agg"
end

const _ijulia_mimes = (
    txt = "text/plain",
    png = "image/png",
    svg = "image/svg+xml",
    html = "text/html",
    pdf = "application/pdf",
)

function _ijulia_display_dict(plt::Plot)
    out = Dict()
    for output_type in PlotsBase.html_output_types(plt)
        mime = get(() -> error("Unsupported output type $output_type"), _ijulia_mimes, output_type)
        out[mime] = istextmime(mime) ? sprint(show, MIME(mime), plt) :
            Base64.base64encode(show, MIME(mime), plt)
    end
    # JupyterLab does not run the script of the html output, it draws plotly plots from their json
    json = MIME("application/vnd.plotly.v1+json")
    if haskey(out, "text/html") && showable(json, plt)
        out[string(json)] = last(IJulia.display_mimejson(json, plt))
    end
    return out
end

# only the formats of `html_output_format`, where `IJulia` sends every format the plot can be shown in
IJulia.display_dict(plt::Plot) = _ijulia_display_dict(plt)

# `inited` is `false` during precompilation
__init__() = IJulia.inited && _init_ijulia_plotting()

# IJulia only... inline display
function PlotsBase.inline(plt::Plot = PlotsBase.current())
    IJulia.clear_output(true)
    return display(IJulia.InlineDisplay(), plt)
end
# COV_EXCL_STOP

end
