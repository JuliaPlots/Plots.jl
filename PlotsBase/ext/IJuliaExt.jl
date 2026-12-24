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

function _ijulia_display_dict(plt::Plot)
    output_type = PlotsBase.html_output_type(plt)
    out = Dict()
    if output_type ≡ :txt
        mime = "text/plain"
        out[mime] = sprint(show, MIME(mime), plt)
    elseif output_type ≡ :png
        mime = "image/png"
        out[mime] = Base64.base64encode(show, MIME(mime), plt)
    elseif output_type ≡ :svg
        mime = "image/svg+xml"
        out[mime] = sprint(show, MIME(mime), plt)
    elseif output_type ≡ :html
        mime = "text/html"
        out[mime] = sprint(show, MIME(mime), plt)
        PlotsBase._ijulia__extra_mime_info!(plt, out)
    elseif output_type ≡ :pdf
        mime = "application/pdf"
        out[mime] = Base64.base64encode(show, MIME(mime), plt)
    else
        error("Unsupported output type $output_type")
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
