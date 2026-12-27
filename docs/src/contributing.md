```@setup contributing
using Plots; gr()
PlotsBase.reset_defaults()
```

This is a guide to contributing to Plots and the surrounding ecosystem. Plots is a complex and far-reaching suite of software components, and as such will be most effective when the community contributes their own expertise, knowledge, perspective, and effort. The document is roughly broken up into the following categories, and after reading this introduction you should feel comfortable skipping to the section(s) that interest you the most:

- [The JuliaPlots Organization](#The-JuliaPlots-Organization): Packages and dependencies
- [Choosing a Project](#Choosing-a-Project): Fix bugs, add features, create recipes
- [Key Design Principles](#Key-Design-Principles): Design goals and considerations
- [Code Organization](#Code-Organization): Where to look when implementing new features
- [Git-fu (or... the mechanics of contributing)](#Git-fu-(or...-the-mechanics-of-contributing)): Git (how to commit/push), Github (how to submit a PR), Testing (VisualRegressionTests, GitHub Actions)

When in doubt, use this handy dandy logic designed by a [legendary open source guru](https://github.com/tbreloff)...

![](https://cloud.githubusercontent.com/assets/933338/23193321/4cd1d578-f876-11e6-92dc-222b52598054.png)

---

## The JuliaPlots Organization
[JuliaPlots](https://github.com/JuliaPlots) is the home for all things Plots. It was founded by [Tom Breloff](https://www.breloff.com), and extended through many contributions from [members](https://github.com/orgs/JuliaPlots/people) and others.  The first step in contributing will be to understand which package(s) are appropriate destinations for your code.


Plots, PlotsBase, RecipesBase, RecipesPipeline, PlotThemes, StatsPlots and GraphRecipes are all directories of the [Plots.jl](https://github.com/JuliaPlots/Plots.jl) repository, while PlotUtils has its own.

### Plots
`Plots` loads `PlotsBase` and `GR`. `PlotsBase` is the core package for:

- Definitions of `plot`/`plot!`
- The [core processing pipeline](@ref pipeline)
- Base [recipes](@ref recipes) for `path`, `scatter`, `bar`, and many others
- Generic [output](@ref output) methods
- Generic [layout](@ref layouts) methods
- Generic [animation](@ref animations) methods
- Generic types: Plot, Subplot, Axis, Series, ...
- Conveniences: `getindex`/`setindex`, `push!`/`append!`, `unzip`, `cycle`, ...

`PlotsBase` depends on RecipesBase, RecipesPipeline, PlotUtils, and PlotThemes.  When contributing new functionality/features, you should make best efforts to find a more appropriate home (StatsPlots, PlotUtils, etc) than contributing to core Plots. In general, the push has been to reduce the size and scope of Plots, when possible, and move features to other packages.

### Backends
Backend code (such as code linking Plots with GR) lives in the `PlotsBase/ext` directory, as package extensions which are loaded with the backend package. GR is installed with `Plots`, and the `plotly` backend is part of `PlotsBase`.

### PlotDocs
The sources of this documentation are in the `docs` directory. It is built using [Documenter.jl](https://github.com/JuliaDocs/Documenter.jl) and deployed to [PlotDocs.jl](https://github.com/JuliaPlots/PlotDocs.jl).

### RecipesBase
Seldom updated, but essential. This is the package that you would depend on to create third-party recipes. It contains the bare minimum to define new recipes.

### PlotUtils
Components that could be used for other (non-Plots) packages. Anything that is sufficiently generic and useful could be contributed here.

- Color (conversions, construction, conveniences)
- Color gradients/maps
- Tick computation

### PlotThemes
Visual themes (i.e. attribute defaults) such as "dark", "orange", etc.

### StatsPlots
An extension of Plots: Statistical plotting and tabular data.  Complex histograms and densities, correlation plots, and support for DataFrames.  Anything related to stats or special handling for table-like data should live here.

### GraphRecipes
An extension of Plots: Graphs, maps, and more.

---

## Choosing a Project
For people new to Plots, the first step should be to read (and reread) the documentation.  Code up some examples, play with the attributes, and try out multiple backends. It's really hard to contribute to a project that you don't know how to use.

### Beginner Project Ideas
- **Create a new recipe**: Preferably something you care about.  Maybe you want custom overlays of heatmaps and scatters?  Maybe you have an input format that isn't currently supported?  Make a recipe for it so you can just `plot(thing)`.
- **Fix bugs**: There are many "bugs" which are specific to one backend, or incorrectly implement features that are infrequently used.  Some ideas can be found in the [good first issues](https://github.com/JuliaPlots/Plots.jl/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22).
- **Add recipes to external packages**: By depending on RecipesBase, a package can define a recipe for their custom types.  Submit a PR to a package you care about that adds a recipe for that package.  For example, see [this PR to add OHLC plots for TimeSeries.jl](https://github.com/JuliaStats/TimeSeries.jl/pull/303).

### Intermediate Project Ideas

- **Improve your favorite backend**: There are many missing features and other improvements that can be made to individual backends.  Most issues specific to a backend have a [special tag](https://github.com/JuliaPlots/Plots.jl/issues?q=is%3Aissue+is%3Aopen+label%3APlotly).
- **Help with documentation**: This could come in the form of improved descriptions, additional examples, or full tutorials.  Please contribute improvements to the [`docs` directory](https://github.com/JuliaPlots/Plots.jl/tree/v2/docs).
- **Expand StatsPlots functionality**:  qqplot, DataStreams, or anything else you can think of.

### Advanced Project Ideas
- **ColorBar redesign**: Colorbars [need serious love](https://github.com/JuliaPlots/Plots.jl/issues?utf8=%E2%9C%93&q=is%3Aissue%20is%3Aopen%20colorbar)... this would likely require a new Colorbar type that links with the appropriate Series object(s) and is independent during subplot layout.  We want to allow many series (possibly from multiple subplots) to use the same clims and to share a colorbar, or have multiple colorbars that can be flexibly positioned.
- **PlotSpec redesign**: This [long standing redesign proposal](https://github.com/JuliaPlots/Plots.jl/issues/390) could allow generic serialization/deserialization of Plot data and attributes, as well as some improvements/optimizations when mutating plots.  For example, we could lazily compute attribute values, and intelligently flag them as "dirty" when they change, allowing backends to skip much of the wasted processing and unnecessary rebuilding that currently occurs.
- **Improve graph recipes**: Lots to do here: clean up visuals, improve edge drawing, implement [layout algorithms](https://github.com/JuliaGraphs/NetworkLayout.jl), and much more.

---

## Key Design Principles
Flexible and generic... these are the core principles underlying Plots development, and also tend to cause confusion when users laser-focus on their specific use case.

I (Tom) have painstakingly designed the core logic to support nearly any use case that exists or may exist.  I don't pretend to know how you want to use Plots, or what type of data you might pass in, or what sort of recipe you may want to apply.  As such, I try to avoid unnecessary restriction of types, or forced conversions, or many other pitfalls of limited visualization frameworks.  The result is a highly modular framework which is limited by your imagination.

When contributing new features to Plots (or the surrounding ecosystem), you should strive for this mentality as well.  New features should be left as generic as possible, while avoiding obvious feature clash.

As an example, you may want a new recipe that shows a histogram when passed Float64 numbers, but shows counts of every unique value for strings.  So you make a recipe that works perfectly for your purpose:

```@example contributing
using Plots, StatsBase
gr(size = (300, 300), leg = false)

@userplot MyCount
@recipe function f(mc::MyCount)
    # get the array from the args field
    arr = mc.args[1]

    T = typeof(arr)
    if T.parameters[1] == Float64
        seriestype := :histogram
        arr
    else
        seriestype := :bar
        cm = countmap(arr)
        x = sort!(collect(keys(cm)))
        y = [cm[xi] for xi ∈ x]
        x, y
    end
end
```

The recipe defined above is a "user recipe", which builds a histogram for arrays of Float64, and otherwise shows a "countmap" of sorted unique values and their observed counts.  You only care about Float64 and String, and so you're results are fine:

```@example contributing
mycount(rand(500))
```

```@example contributing
mycount(rand(["A","B","C"],100))
```

But you didn't consider the person that, in the future, might want to pass integers to this recipe:

```@example contributing
mycount(rand(1:500, 500))
```

This user expected integers to be treated as numbers and output a histogram, but instead they were treated like strings.  A simple solution would have been to replace `if T.parameters[1] == Float64` with `if T.parameters[1] <: Number`.  However, should we even depend on `T` having it's first parameter be the element type? (No)  So even better would be `if eltype(arr) <: Number`, which now allows any container with any numeric type to trigger the "histogram" logic.

This simple example outlines a common theme when developing Plots (or really any other Julia package).  Try to create the most generic implementation you can think of while maintaining correctness.  You don't know what crazy types someone else will use to try to access your functionality.

---

## Code Organization
Generally speaking, similar functionality is kept within the same file.  Within the `PlotsBase/src` directory, much of the files should be self explanatory (for example, you'll find animation methods/macros in the `animation.jl` file), but some could use a summary of contents:

- `PlotsBase.jl`: imports and exports
- `Commons/attrs.jl`: defaults, aliases, and attribute processing
- `Shapes.jl`, `Fonts.jl`, `Annotations.jl`, ...: shapes, fonts, and other assorted goodies
- `pipeline.jl`: code which builds the plots and subplots through recursive application of recipes
- `recipes.jl`: primarily core series recipes
- `Plots.jl`: the `Plot` type, including its `getindex`/`setindex!` and `push!`
- `DataSeries.jl`: the `Series` type and adding data to it (core input data handling is in `RecipesPipeline/src`)
- `utils.jl`: lots of functionality that didn't have a home, such as `Segments`

These files should probably be reorganized, but until then...

### Creating new backends
A backend is a package extension, `PlotsBase/ext/<Package>Ext.jl`; `UnicodePlotsExt.jl` is a small one to model it on. To register it, add its name to `_backend_packages` in `PlotsBase/src/backends.jl` and its package to `[weakdeps]`, `[extensions]` and `[compat]` in `PlotsBase/Project.toml`. An html page shows svg for a new name, so a backend without svg output also names its format in `_best_html_output_type` in `PlotsBase/src/output.jl`.

The extension needs these (`be` is the backend instance, `plt` a `Plot{MyBackend}`, and the methods are those of `PlotsBase`):

| Required | Without it |
| --- | --- |
| `struct MyBackend <: PlotsBase.AbstractBackend end` and `PlotsBase.@extension_static MyBackend mybackend`, which define `backend_name`, `backend_package_name` and the `is_*_supported` and `supported_*s` methods | the backend cannot be activated |
| the lists `_mybackend_attrs`, `_mybackend_seriestypes`, `_mybackend_markers`, `_mybackend_styles` and `_mybackend_scales`, read by those methods | `UndefVarError` naming the list, when plotting (for the scales, once a scale is given) |
| in `_mybackend_seriestypes`, the types it draws, at least `:path` | plotting throws, unless a series recipe turns the type into a listed one |
| at least one `_show(io, mime, plt)` or `_display(plt)` | there is no output |

The rest is optional:

| Method | Called | Without it |
| --- | --- | --- |
| `_show(io, ::MIME"image/png", plt)` | by `png` and `savefig` without an extension | they throw an `ArgumentError` |
| `_show(io, mime, plt)` for other MIME types | to write that format | that format throws an `ArgumentError`, except `text/html`, which embeds the svg or png one, and `text/plain`, which prints the plot object |
| `_display(plt)` | by `gui` and `display` | a warning |
| `_show_pages(io, be, plts)` | to save several plots in one pdf | an `ArgumentError` |
| `_create_backend_figure(plt)` | for a new plot, the result is stored in `plt.o` | `plt.o` is `nothing` |
| `_initialize_subplot(plt, sp)` | before the first series of a subplot | nothing is done |
| `_series_added(plt, series)` | for a new series, and again when `plot!(plt; kw...)` changes it | nothing is done |
| `_series_updated(plt, series)` | after `attr!(series; kw...)` | nothing is done |
| `_before_layout_calcs(plt)` | first thing before output | nothing is done |
| `_update_min_padding!(sp)` | to set `sp.minpad`, the room around a subplot | estimated from the ticks, guides, title and margins |
| `_update_plot_object(plt)` | after the layout is computed | nothing is done |
| `closeall(be)` | by `closeall` | nothing is done |
| `default_output_format(plt)` | by `savefig` without an extension | `"png"` |
| `labelfunc(scale, be)` | to format tick labels | generic labels |
| `is_marker_supported(be, ::Shape)` | for a `Shape` as marker | a warning that it is unsupported |
| `is_extra_kwarg_supported(be, k)` | for a keyword which is not an attribute | a warning that `k` is ignored |
| `should_warn_on_unsupported(be)` | for the default of `warn_on_unsupported` | the attribute's default, `true` |
| `extension_init(be)` | when the extension is loaded, not during precompilation | nothing is done |
| `html_head(plt)`, `html_body(plt)` | by `standalone_html` and `embeddable_html` only | those two throw a `MethodError` |

### Style/Design Guidelines
- Make every effort to minimize external dependencies and exports.  Requiring new dependencies is the most likely way to make your PR "unmergeable".
- Be careful adding method signatures on existing methods with Base types (Array, etc) as you may override key functionality.  This is especially true with recipes.  Consider wrapping inputs in a new type (like in "user recipes").
- Terse code is ok, as is verbose code.  What's important is understanding and context.  Will someone reading your code know what you mean?  If not, consider writing comments to describe your reason for the design, or describe the hack you just implemented in clear prose.  Sometimes [it's ok that your comments are longer than your code](https://github.com/JuliaPlots/Plots.jl/blob/master/src/pipeline.jl#L62-L67).
- Pick your project for yourself, but write code for others.  It should be generic and useful beyond your needs, and you should **never break functionality** because you can't figure out how to implement something well.  Spend more time on it... there's always a better way.

---

## Git-fu (or... the mechanics of contributing)
Many people have trouble with Git.  More have trouble with Github.  I think much of the confusion happens when you run commands without understanding what they do.  We're all guilty of it, but recovering usually means "starting over".  In this section, I'll try to keep a simple, practical approach to making PRs.  It's worked well for me, though YMMV.

### Guidelines
Here are some guidelines for the development workflow (Note: Even if you've made 20 PRs to Plots in the past, please read this as it may be different than past guidelines):

- **Commit to a branch that belongs to you.**  Typically that means you should give your branches names that are unique to you, and that might include information on the feature you're developing.  For example, I might choose to `git checkout -b tb-fonts` when starting work on fonts.
- **Open a PR against `v2`**, the default branch (`master` holds Plots v1).
- **Only merge others changes when absolutely necessary.** You should prefer to use `git rebase origin/v2` instead of `git merge origin/v2`.  A rebase replays your recent commits on top of the most recent `v2`, avoiding complicated and messy merge commits and generally avoiding confusion.  If you follow the first rule, then you likely won't get yourself in trouble.  Rebase horror stories generally result when many people are working on the same branch.  I find [this resource](https://git-scm.com/book/en/v2/Git-Branching-Rebasing) is great for understanding the important parts of `git rebase`.

---

### Development Workflow
My suggestions for a smooth development workflow:

#### Fork the repo
Navigate to the repo site (https://github.com/JuliaPlots/Plots.jl) and click the "Fork" button.  You might get a choice of which account or organization to place the fork.  I'll assume going forward that you forked to Github username `user123`.

#### Set up the git remote
Clone the repo and navigate to it.
Note: I'm assuming that you are using Mac/Linux.
Adjust as needed.

```bash
git clone https://github.com/JuliaPlots/Plots.jl.git
cd Plots.jl
git remote add forked git@github.com:user123/Plots.jl.git
```

After running these commands, `git remote -v` should show two remotes: `origin` (the main repo) and `forked` (your fork).  A remote is simply a reference/pointer to the github site hosting the repo, and a fork is simply any other git repo with a special link to the originating repo.

#### Create a new branch
If you're just starting work on a new feature:

```bash
git fetch origin
git checkout v2
git merge --ff-only origin/v2
git checkout -b user123-myfeature
git push -u forked user123-myfeature
```

The first three lines are meant to ensure you start from the main repo's `v2` branch.  The `--ff-only` flag ensures you will only "fast forward" to newer commits, and avoids creating a new merge commit when you didn't mean to.  The `git checkout` line both creates a new branch (the `-b`) pointing to the current commit and makes that branch current.  The `git push` line adds this branch to your Github fork, and sets up the local branch to "track" (`-u`) the remote branch for subsequent `git push` and `git pull` calls.

#### or... Reuse an old branch
If you have an ongoing development branch (say, `user123-dev`) which you'd prefer to use (and which has previously been merged into `v2`!) then you can get that up to date with:

```bash
git fetch origin
git checkout user123-dev
git merge --ff-only origin/v2
git push forked user123-dev
```

We update our local copy of origin, checkout the dev branch, then attempt to "fast-forward" to the current `v2`.  If successful, we push the branch back to our forked repo.

#### Write code, and format
Power up your favorite editor (maybe [Juno](https://junolab.org)?) and make some code changes to the repo.

Format your changes (code style consistency) using:
```bash
$ julia -e 'using Runic; exit(Runic.main(ARGS))' -- --inplace .
```

#### Commit
After applying changes, you'll want to "commit" or save a snapshot of all the changes you made.  After committing, you can "push" those changes to your forked repo on Github:

```bash
git add src/my_new_file.jl
git commit -am "my commit message"
git push forked user123-dev
```

The first line is optional, and is used when adding new files to the repo.  The `-a` means "commit all my changes", and the `-m` lets you write a note about the commit (you should always do this, and hopefully make it descriptive).

`Plots` has some [pre-commit](https://pre-commit.com) hooks configuration set in order to enhance code quality.
Run `pre-commit install` in the `Plots.jl` repository to set up the git hook scripts. After this, checks should automatically run when using `git commit`.
One can also run the `pre-commit` checks manually using `pre-commit run --all-files`.

#### Submit a PR
You're almost there!  Browse to your fork (https://github.com/user123/Plots.jl).  Most likely there will be a section just above the code that asks if you'd like to create a PR from the `user123-dev` branch.  If not, you can click the "New pull request" button.

Make sure the "base" branch is JuliaPlots `v2` and the "compare" branch is `user123-dev`.  Add an informative title and description, and link to relevant issues or discussions, then click "Create pull request".  You may get some questions about it, and possibly suggestions of how to fix it to be "merge-ready".  Then hopefully it gets merged... thanks for the contribution!!

#### Cleanup
After all of this, you will likely want to go back to using `v2` (or possibly using a tagged release, once your feature is tagged).  To clean up:

```bash
git fetch origin
git checkout v2
git merge --ff-only origin/v2
git branch -d user123-dev
```

This catches your local `v2` branch up to the remote `v2` branch, then deletes the dev branch.  If you want to return to tagged releases, run `Pkg.free("Plots")` from the Julia REPL.

---

### Tags
New tags should represent "stable releases"... those that you are happy to distribute to end-users.  Effort should be made to ensure tests pass before creating a new tag, and ideally new tests would be added which test your new functionality.  This is, of course, a much trickier problem for visualization libraries as compared to other software.  See the [testing section](#testing) below.

Only JuliaPlots members may release a new version.  A release is registered in the General registry by commenting `@JuliaRegistrator register subdir=Plots` on the release commit (use the directory of the package being released).  For `Plots`, [TagBot](https://github.com/JuliaRegistries/TagBot) then creates the tag and the GitHub release.

The version number (vMAJOR.MINOR.PATCH) should be incremented using [semver](https://semver.org/), which generally means that breaking changes should increment the major number, backwards compatible changes should increment the minor number, and bug fixes should increment the patch number.  For "v0.x.y" versions, this requirement is relaxed.  The minor version can be incremented for breaking changes.

---

### Testing
Testing individual `Plots` components suche as `PlotsBase` is as simple as :
```bash
$ cd Plots.jl/PlotsBase
$ julia --project=. -e 'using Pkg; Pkg.test()'
```

, or for `RecipesBase` :
```bash
$ cd Plots.jl
$ julia --project=RecipesBase -e 'using Pkg; Pkg.test()'
```

#### VisualRegressionTests
Testing in Plots is done with the help of [VisualRegressionTests](https://github.com/JuliaPlots/VisualRegressionTests.jl).  Reference images are tracked in this repository, in `assets/PlotsBase/<backend>/<PlotsBase version>`, and `PlotsBase/test/test_reference.jl` compares the `GR` examples against them.  Sometimes they need to be updated (if features change, or if the underlying backend changes).

The `PlotsBase` tests shown above include this comparison.  When an image differs too much from its reference, a GTK window pops up with a side-by-side comparison, and you can choose whether to replace the reference image.  Setting `CI=true` disables the window and uses the larger tolerance of CI (`PLOTSBASE_IMG_TOL` sets another one).

To replace all differing images at once, and add the missing ones, run:

```bash
cd Plots.jl/PlotsBase
CI=true VISUAL_REGRESSION_TESTS_AUTO=true PLOTSBASE_TEST_PACKAGES=GR julia --project=. -e 'using Pkg; Pkg.test()'
```

This only runs the reference image tests, and they don't fail on differences.  Look at the changed images, and commit them in the same PR as the code change.

If there are mismatches due to bugs, **don't update the reference image**.

#### CI
GitHub Actions runs the tests on pull requests and on pushes to `v2`.
This runs the same tests as above, comparing to the tracked reference images with a larger tolerance for differences.
In a pull request, the jobs for the minimal Julia version on Windows and macOS need the `windows` or `macOS` label, the docs are only built with the `documentation` label, and `skip ci` skips the tests.
When the tests error, it may be due to timeouts, stale reference images, or a host of other reasons.
Check the logs to determine the reason.
If the tests are broken because of a new commit, consider rolling back.
