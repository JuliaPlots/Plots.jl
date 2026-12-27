# NOTE: a backend which calls these implements `html_body` and `html_head`

# CREDIT: parts of this implementation were inspired by @joshday's PlotlyLocal.jl

standalone_html(
    plt::AbstractPlot;
    title::AbstractString = get(plt.attr, :window_title, "Plots.jl"),
) = """
<!DOCTYPE html>
<html>
    <head>
        <title>$title</title>
        <meta http-equiv="content-type" content="text/html; charset=UTF-8">
        $(html_head(plt))
    </head>
    <body>
        $(html_body(plt))
    </body>
</html>
"""

embeddable_html(plt::AbstractPlot) = html_head(plt) * html_body(plt)

# COV_EXCL_START
function open_browser_window(filename::AbstractString)
    @static if Sys.isapple()
        return run(`open $filename`)
    elseif Sys.islinux() || Sys.isbsd()    # Sys.isbsd() addition is as yet untested, but based on suggestion in https://github.com/JuliaPlots/Plots.jl/issues/681
        return run(`xdg-open $filename`)
    elseif Sys.iswindows()
        return run(`$(ENV["COMSPEC"]) /c start "" "$filename"`)
    else
        @maxlog_warn "Unknown OS... cannot open browser window."
    end
end
# COV_EXCL_STOP

function write_temp_html(plt::AbstractPlot)
    html = standalone_html(plt; title = plt.attr[:window_title])
    filename = tempname(tmpdir_name()) * ".html"
    write(filename, html)
    return filename
end

# COV_EXCL_START
standalone_html_window(plt::AbstractPlot) = open_browser_window(write_temp_html(plt))
# COV_EXCL_STOP
