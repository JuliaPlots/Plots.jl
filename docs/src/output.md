# [Output](@id output)

**A `Plot` is only displayed when returned** (a semicolon will suppress the return), or if explicitly displayed with `display(plt)`, `gui()`, or by adding `show = true` to your plot command.


!!! tip
    You can have MATLAB-like interactive behavior by setting the default value: `default(show = true)`.

### Standalone window
Calling `gui(plt)` will open a standalone window.  `gui()`, like `plot!(...)`, applies to the "current" `Plot`.  Returning a `Plot` object to the `REPL` is like calling `gui(plt)`.

A script ends without waiting for its windows. With `pythonplot()` or `plotlyjs()`, `gui(plt; wait = true)` returns only
once the window is closed. The other backends cannot tell when that is and warn, call `readline()` after `gui` there.


### Jupyter / IJulia
`Plot`s are shown inline when returned to a cell.  The default output format is `png` for GR, PythonPlot, PGFPlotsX,
Gaston and UnicodePlots, `html` for the plotly backends and `svg` for the others.
This can be changed by the `html_output_format` attribute, with alias `fmt`:

```julia
plot(rand(10); fmt = :png)
```

Several formats put all of them in the notebook and the frontend picks one, as `default(fmt = (:svg, :pdf))` to show
the svg and use the pdf when the notebook is converted to pdf.

### savefig / format
`Plots` support 2 different versions per save-command.
Command `savefig` chooses file type automatically based on the file extension.

```julia
savefig(filename_string)  # save the most recent fig as filename_string (such as "output.png")
savefig(plot_ref, filename_string)  # save the fig referenced by plot_ref as filename_string (such as "output.png")
```

`savefig` replaces a file that exists. With `overwrite = false` it throws instead, and
`with(PlotsBase.SAVEFIG_OVERWRITE => false) do ... end` makes that the default within the block.
`Preferences.set_preferences!(PlotsBase, "savefig_overwrite" => false)` makes it the default everywhere, after a restart.

In addition, there are convenience functions such as `Plots.png`, `Plots.pdf` and `Plots.svg`.
They are not exported, since they might conflict with exports from other packages.
In this case the string fn containing the filename does not need a file extension.

```julia
Plots.png(filename_string)  # save the current fig as png with filename filename_string (such as "output.png")
Plots.png(plot_ref, filename_string)  # save the fig referenced by plot_ref as png with filename filename_string (such as "output.png")
```

#### Size and resolution
`size` is in pixels at the default `dpi = 100`, so `plot(...; size = (450, 300))` saves a 450x300 png.
`dpi` scales raster output with lines and text alike: `dpi = 300` gives a png three times as wide and as high, with the same layout.

!!! tip
    With GR on a machine without a display, or in a `Documenter` build, set `ENV["GKSwstype"] = "nul"` before plotting so that no window opens.

#### File formats supported by most graphical backends
- `png` (default output format for `savefig`, if no file extension is given)
- `svg`
- `pdf`

When not using `savefig`, the default output format depends on the environment (e.g., when using `IJulia`/`Jupyter`).

#### Supported output file formats
Note: not all backends support every output file format !
A simple table showing which format is supported by which backend

| format   | backends                                                                              |
| :------- | :------------------------------------------------------------------------------------ |
| `eps`    | `gr`, `pythonplot`, `plotlyjs`, `plotly` (1), `gaston`                                |
| `html`   | all but `hdf5`                                                                        |
| `json`   | `plotly`, `plotlyjs`                                                                  |
| `pdf`    | `gr`, `pythonplot`, `plotlyjs`, `plotly` (1), `pgfplotsx`, `gaston`, `typst`          |
| `png`    | `gr`, `pythonplot`, `plotlyjs`, `plotly` (1), `pgfplotsx`, `gaston`, `typst`, `unicodeplots` |
| `ps`     | `gr`, `pythonplot`, `gaston`                                                          |
| `svg`    | `gr`, `pythonplot`, `plotlyjs`, `plotly` (1), `pgfplotsx`, `gaston`, `typst`          |
| `tex`    | `pythonplot`, `pgfplotsx`                                                             |
| `txt`    | `unicodeplots`                                                                        |
| `typ`    | `typst`                                                                               |

(1) after `import PlotlyKaleido`.

Supported file formats can be written to an `IO` stream via, for example, `Plots.png(myplot, pipebuffer::IO)`, so the image file can be passed via a PipeBuffer to other functions, eg. `Cairo.read_from_png(pipebuffer::IO)`.
