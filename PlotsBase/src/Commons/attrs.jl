makeplural(s::Symbol) = last(string(s)) == 's' ? s : Symbol(string(s, "s"))
make_non_underscore(s::Symbol) = Symbol(replace(string(s), "_" => ""))

const _keyAliases = Dict{Symbol, Symbol}()

function add_aliases(sym::Symbol, aliases::Symbol...)
    for alias in aliases
        (haskey(_keyAliases, alias) || alias ≡ sym) && return
        _keyAliases[alias] = sym
    end
    return nothing
end

function add_axes_aliases(sym::Symbol, aliases::Symbol...; generic::Bool = true)
    sym in keys(_axis_defaults) || throw(ArgumentError("Invalid `$sym`"))
    generic && add_aliases(sym, aliases...)
    for letter in (:x, :y, :z)
        add_aliases(Symbol(letter, sym), (Symbol(letter, a) for a in aliases)...)
    end
    return
end

function add_non_underscore_aliases!(aliases::Dict{Symbol, Symbol})
    for (k, v) in aliases
        if '_' in string(k)
            aliases[make_non_underscore(k)] = v
        end
    end
    return
end

replaceAlias!(plotattributes::AKW, k::Symbol, aliases::Dict{Symbol, Symbol}) =
if haskey(aliases, k)
    plotattributes[aliases[k]] = RecipesPipeline.pop_kw!(plotattributes, k)
end

replaceAliases!(plotattributes::AKW, aliases::Dict{Symbol, Symbol}) =
    foreach(k -> replaceAlias!(plotattributes, k, aliases), collect(keys(plotattributes)))

macro attributes(expr::Expr)
    RecipesBase.process_recipe_body!(expr)
    return expr
end

# ------------------------------------------------------------

const _all_axes = [:auto, :left, :right]
const _axes_aliases = Dict{Symbol, Symbol}(:a => :auto, :l => :left, :r => :right)

const _3dTypes = [:path3d, :scatter3d, :surface, :wireframe, :contour3d, :volume, :mesh3d]
const _all_seriestypes = vcat(
    [
        :none,
        :line,
        :path,
        :steppre,
        :stepmid,
        :steppost,
        :sticks,
        :scatter,
        :heatmap,
        :hexbin,
        :barbins,
        :barhist,
        :histogram,
        :scatterbins,
        :scatterhist,
        :stepbins,
        :stephist,
        :bins2d,
        :histogram2d,
        :histogram3d,
        :bar,
        :hline,
        :vline,
        :contour,
        :pie,
        :shape,
        :image,
    ],
    _3dTypes,
)

const _z_colored_series = [:contour, :contour3d, :heatmap, :histogram2d, :surface, :hexbin]

const _typeAliases = Dict{Symbol, Symbol}(
    :n => :none,
    :no => :none,
    :l => :line,
    :p => :path,
    :stepinv => :steppre,
    :stepsinv => :steppre,
    :stepinverted => :steppre,
    :stepsinverted => :steppre,
    :step => :steppost,
    :steps => :steppost,
    :stair => :steppost,
    :stairs => :steppost,
    :stem => :sticks,
    :stems => :sticks,
    :dots => :scatter,
    :pdf => :density,
    :contours => :contour,
    :line3d => :path3d,
    :surf => :surface,
    :wire => :wireframe,
    :shapes => :shape,
    :poly => :shape,
    :polygon => :shape,
    :box => :boxplot,
    :velocity => :quiver,
    :vectorfield => :quiver,
    :gradient => :quiver,
    :img => :image,
    :imshow => :image,
    :imagesc => :image,
    :hist => :histogram,
    :hist2d => :histogram2d,
    :bezier => :curves,
    :bezier_curves => :curves,
)

add_non_underscore_aliases!(_typeAliases)

const _histogram_like = [:histogram, :barhist, :barbins]
const _line_like = [:line, :path, :steppre, :stepmid, :steppost]
const _surface_like =
    [:contour, :contourf, :contour3d, :heatmap, :surface, :wireframe, :image]

like_histogram(seriestype::Symbol) = seriestype in _histogram_like
like_line(seriestype::Symbol) = seriestype in _line_like
like_surface(seriestype::Symbol) = RecipesPipeline.is_surface(seriestype)

# ------------------------------------------------------------

const _all_styles = [:auto, :solid, :dash, :dot, :dashdot, :dashdotdot]
const _styleAliases = Dict{Symbol, Symbol}(
    :a => :auto,
    :s => :solid,
    :d => :dash,
    :dd => :dashdot,
    :ddd => :dashdotdot,
)

const _shape_keys = Symbol[
    :circle,
    :rect,
    :diamond,
    :hexagon,
    :cross,
    :xcross,
    :utriangle,
    :dtriangle,
    :rtriangle,
    :ltriangle,
    :pentagon,
    :heptagon,
    :octagon,
    :star4,
    :star5,
    :star6,
    :star7,
    :star8,
    :vline,
    :hline,
    :+,
    :x,
    :uparrow,
    :downarrow,
]

const _all_markers = vcat(:none, :auto, _shape_keys)  # sort(collect(keys(_shapes))))
const _marker_aliases = Dict{Symbol, Symbol}(
    :n => :none,
    :no => :none,
    :a => :auto,
    :ellipse => :circle,
    :c => :circle,
    :circ => :circle,
    :square => :rect,
    :sq => :rect,
    :r => :rect,
    :d => :diamond,
    :^ => :utriangle,
    :ut => :utriangle,
    :utri => :utriangle,
    :uptri => :utriangle,
    :uptriangle => :utriangle,
    :v => :dtriangle,
    :V => :dtriangle,
    :dt => :dtriangle,
    :dtri => :dtriangle,
    :downtri => :dtriangle,
    :downtriangle => :dtriangle,
    :> => :rtriangle,
    :rt => :rtriangle,
    :rtri => :rtriangle,
    :righttri => :rtriangle,
    :righttriangle => :rtriangle,
    :< => :ltriangle,
    :lt => :ltriangle,
    :ltri => :ltriangle,
    :lighttri => :ltriangle,
    :lighttriangle => :ltriangle,
    # :+           => :cross,
    :plus => :cross,
    # :x           => :xcross,
    :X => :xcross,
    :star => :star5,
    :s => :star5,
    :star1 => :star5,
    :s2 => :star8,
    :star2 => :star8,
    :p => :pentagon,
    :pent => :pentagon,
    :h => :hexagon,
    :hex => :hexagon,
    :hep => :heptagon,
    :o => :octagon,
    :oct => :octagon,
    :spike => :vline,
)

const _position_aliases = Dict{Symbol, Symbol}(
    :top_left => :topleft,
    :tl => :topleft,
    :top_center => :topcenter,
    :tc => :topcenter,
    :top_right => :topright,
    :tr => :topright,
    :bottom_left => :bottomleft,
    :bl => :bottomleft,
    :bottom_center => :bottomcenter,
    :bc => :bottomcenter,
    :bottom_right => :bottomright,
    :br => :bottomright,
)

const _all_grid_syms = [
    :x,
    :y,
    :z,
    :xy,
    :xz,
    :yx,
    :yz,
    :zx,
    :zy,
    :xyz,
    :xzy,
    :yxz,
    :yzx,
    :zxy,
    :zyx,
    :all,
    :both,
    :on,
    :yes,
    :show,
    :none,
    :off,
    :no,
    :hide,
]
const _all_grid_attrs = [_all_grid_syms; string.(_all_grid_syms); nothing]
hasgrid(arg::Nothing, letter) = false  # COV_EXCL_LINE
hasgrid(arg::Bool, letter) = arg
hasgrid(arg::Symbol, letter) = arg in (:all, :both, :on, :yes, :show) || occursin(string(letter), string(arg))
hasgrid(arg::AbstractString, letter) = hasgrid(Symbol(arg), letter)

const _all_showaxis_attrs = [_all_grid_syms; string.(_all_grid_syms)]
showaxis(arg, letter) = hasgrid(arg, letter)  # an axis is shown by the same values as its grid

const _all_framestyles = [:box, :semi, :axes, :origin, :zerolines, :grid, :none]
const _framestyle_aliases = Dict{Symbol, Symbol}(
    :frame => :box,
    :border => :box,
    :on => :box,
    :transparent => :semi,
    :semitransparent => :semi,
)

const _bar_width = 0.8
# -----------------------------------------------------------------------------

const _series_defaults = KW(
    :label => :none,
    :colorbar_entry => true,
    :seriescolor => :auto,
    :seriesalpha => nothing,
    :seriestype => :path,
    :linestyle => :solid,
    :linewidth => :auto,
    :linecolor => :auto,
    :linealpha => nothing,
    :fillrange => nothing,   # ribbons, areas, etc
    :fillcolor => :match,
    :fillalpha => nothing,
    :fillstyle => nothing,
    :markershape => :none,
    :markercolor => :match,
    :markeralpha => nothing,
    :markersize => 4,
    :markerstrokestyle => :solid,
    :markerstrokewidth => 1,
    :markerstrokecolor => :match,
    :markerstrokealpha => nothing,
    :bins => :auto,        # number of bins for hists
    :smooth => false,     # regression line?
    :group => nothing,   # groupby vector
    :facet => nothing,   # one subplot per value
    :x => nothing,
    :y => nothing,
    :z => nothing,   # depth for contour, surface, etc
    :marker_z => nothing,   # value for color scale
    :line_z => nothing,
    :fill_z => nothing,
    :levels => 15,
    :bar_position => :overlay,  # for bar plots and histograms: could also be stack (stack up) or dodge (side by side)
    :bar_width => nothing,
    :bar_edges => false,
    :xerror => nothing,
    :yerror => nothing,
    :zerror => nothing,
    :markevery => nothing,
    :decimate => nothing,
    :errorbar_capsize => :auto,
    :ribbon => nothing,
    :quiver => nothing,
    :arrow => nothing,   # allows for adding arrows to line/path... call `arrow(args...)`
    :normalize => false,     # do we want a normalized histogram?
    :weights => nothing,   # optional weights for histograms (1D and 2D)
    :show_empty_bins => false,     # should empty bins in 2D histogram be colored as zero (otherwise they are transparent)
    :contours => false,     # add contours to 3d surface and wireframe plots
    :contour_labels => false,
    :contour_label_positions => nothing,  # points to place the contour labels at
    :interpolate => false,
    :lighting => true,   # shade surfaces and meshes
    :subplot => :auto,     # which subplot(s) does this series belong to?
    :series_annotations => nothing,       # a list of annotations which apply to the coordinates of this series
    :primary => true,     # when true, this "counts" as a series for color selection, etc.  the main use is to allow
    #     one logical series to be broken up (path and markers, for example)
    :hover => nothing,  # text to display when hovering over the data points
    :stride => (1, 1),    # array stride for wireframe/surface, the first element is the row stride and the second is the column stride.
    :connections => nothing,  # tuple of arrays to specify connectivity of a 3d mesh
    :z_order => :front, # one of :front, :back or integer in 1:length(sp.series_list)
    :permute => :none, # tuple of two symbols to be permuted
    :extra_kwargs => Dict(),
)

const _plot_defaults = KW(
    :plot_title => "",
    :plot_titleindex => 0,
    :plot_title_font_size => 16,
    :plot_titlelocation => :center,           # also :left or :right
    :plot_title_font_family => :match,
    :plot_title_font_weight => :match,
    :plot_title_font_halign => :hcenter,
    :plot_title_font_valign => :vcenter,
    :plot_title_font_rotation => 0.0,
    :plot_title_font_color => :match,
    :plot_titlevspan => 0.05,              # vertical span of the plot title, here 5%
    :plot_xlabel => "",
    :plot_xlabelindex => 0,
    :plot_xlabel_font_size => 14,
    :plot_xlabel_font_family => :match,
    :plot_xlabel_font_weight => :match,
    :plot_xlabel_font_halign => :hcenter,
    :plot_xlabel_font_valign => :vcenter,
    :plot_xlabel_font_rotation => 0.0,
    :plot_xlabel_font_color => :match,
    :plot_xlabelvspan => 0.05,             # vertical span of the plot x label, here 5%
    :plot_ylabel => "",
    :plot_ylabelindex => 0,
    :plot_ylabel_font_size => 14,
    :plot_ylabel_font_family => :match,
    :plot_ylabel_font_weight => :match,
    :plot_ylabel_font_halign => :hcenter,
    :plot_ylabel_font_valign => :vcenter,
    :plot_ylabel_font_rotation => 90.0,
    :plot_ylabel_font_color => :match,
    :plot_ylabelhspan => 0.05,             # horizontal span of the plot y label, here 5%
    :background_color => colorant"white",   # default for all backgrounds,
    :background_color_outside => :match,            # background outside grid,
    :foreground_color => :auto,             # default for all foregrounds, and title color,
    :font_family => "sans-serif",
    :font_weight => :normal,
    :size => (600, 400),
    :pos => (0, 0),
    :window_title => "Plots.jl",
    :show => false,
    :layout => 1,
    :link => :none,
    :overwrite_figure => true,
    :html_output_format => :auto,
    :tex_output_standalone => false,
    :inset_subplots => nothing,   # optionally pass a vector of (parent,bbox) tuples which are
    # the parent layout and the relative bounding box of inset subplots
    :dpi => DPI,        # dots per inch for images, etc
    :thickness_scaling => 1,
    :scaling => NamedTuple(),
    :display_type => :auto,
    :warn_on_unsupported => true,
    :extra_plot_kwargs => Dict(),
    :extra_kwargs => :series,    # directs collection of extra_kwargs
)

const _subplot_defaults = KW(
    :title => "",
    :titlelocation => :center,           # also :left or :right
    :font_family_subplot => :match,
    :font_weight_subplot => :match,
    :title_font_family => :match,
    :title_font_weight => :match,
    :title_font_size => 14,
    :title_font_halign => :hcenter,
    :title_font_valign => :vcenter,
    :title_font_rotation => 0.0,
    :title_font_color => :match,
    :title_gap => 1mm,
    :background_color_subplot => :match,            # default for other bg colors... match takes plot default
    :background_color_inside => :match,            # background inside grid
    :foreground_color_subplot => :match,            # default for other fg colors... match takes plot default
    :foreground_color_title => :match,            # title color
    :color_palette => :auto,
    :marker_palette => :auto,
    :colorbar => :legend,
    :clims => :auto,
    :colorbar_font_family => :match,
    :colorbar_ticks => :auto,
    :colorbar_tick_font_family => :match,
    :colorbar_tick_font_weight => :match,
    :colorbar_tick_font_size => 8,
    :colorbar_tick_font_halign => :hcenter,
    :colorbar_tick_font_valign => :vcenter,
    :colorbar_tick_font_rotation => 0.0,
    :colorbar_tick_font_color => :match,
    :colorbar_scale => :identity,
    :colorbar_formatter => :auto,
    :colorbar_discrete_values => [],
    :colorbar_continuous_values => zeros(0),
    :colorbar_border_color => :match,
    :colorbar_border_width => :auto,
    :colorbar_tick_color => :match,
    :colorbar_tick_line_width => :auto,
    :colorbar_width => :auto,
    :colorbar_height => :auto,
    :colorbar_extend => :auto,
    :annotations => [],                # annotation tuples... list of (x,y,annotation)
    :annotation_font_family => :match,
    :annotation_font_weight => :match,
    :annotation_font_size => 14,
    :annotation_font_halign => :hcenter,
    :annotation_font_valign => :vcenter,
    :annotation_font_rotation => 0.0,
    :annotation_font_color => :match,
    :projection => :none,             # can also be :polar or :3d
    :projection_type => :auto,        # can also be :ortho(graphic) or :persp(ective)
    :theta_offset => 0,
    :aspect_ratio => :auto,           # choose from :none or :equal
    :margin => 3mm,
    :left_margin => :match,
    :top_margin => :match,
    :right_margin => :match,
    :bottom_margin => :match,
    :padding => nothing,
    :subplot_index => -1,
    :colorbar_title => "",
    :colorbar_title_font_size => 10,
    :colorbar_title_location => :center,           # also :left or :right
    :colorbar_title_font_family => :match,
    :colorbar_title_font_weight => :match,
    :colorbar_title_font_halign => :hcenter,
    :colorbar_title_font_valign => :vcenter,
    :colorbar_title_font_rotation => 0.0,
    :colorbar_title_font_color => :match,
    :framestyle => :axes,
    :camera => (30, 30),
    :extra_kwargs => Dict(),
)

const _axis_defaults = KW(
    :guide => "",
    :guide_position => :auto,
    :lims => :auto,
    :ticks => :auto,
    :scale => :identity,
    :rotation => 0,
    :flip => false,
    :link => [],
    :tick_font_family => :match,
    :tick_font_weight => :match,
    :tick_font_size => 8,
    :tick_font_halign => :hcenter,
    :tick_font_valign => :vcenter,
    :tick_font_rotation => 0.0,
    :tick_font_color => :match,
    :guide_font_family => :match,
    :guide_font_weight => :match,
    :guide_font_size => 11,
    :guide_font_halign => :hcenter,
    :guide_font_valign => :vcenter,
    :guide_font_rotation => 0.0,
    :guide_font_color => :match,
    :foreground_color_axis => :match,            # axis border/tick colors,
    :foreground_color_border => :match,            # plot area border/spines,
    :foreground_color_text => :match,            # tick text color,
    :foreground_color_guide => :match,            # guide text color,
    :discrete_values => [],
    :formatter => :auto,
    :mirror => false,
    :grid => true,
    :foreground_color_grid => :match,            # grid color
    :gridalpha => 0.1,
    :gridstyle => :solid,
    :gridlinewidth => 0.5,
    :foreground_color_minor_grid => :match,            # grid color
    :minorgridalpha => 0.05,
    :minorgridstyle => :solid,
    :minorgridlinewidth => 0.5,
    :tick_direction => :in,
    :border_width => :auto,
    :tick_line_width => :auto,
    :minorticks => :auto,
    :minorgrid => false,
    :showaxis => true,
    :limits_modifiers => :auto,
    :draw_arrow => false,
    :unitformat => :round,
    :unit => nothing,
)

# add defaults for the letter versions
const _axis_defaults_byletter = KW()

reset_axis_defaults_byletter!() =
    for letter in (:x, :y, :z)
    _axis_defaults_byletter[letter] = KW()
    for (k, v) in _axis_defaults
        _axis_defaults_byletter[letter][k] = v
    end
end
reset_axis_defaults_byletter!()

const _suppress_warnings = Set{Symbol}(
    [
        :x_discrete_indices,
        :y_discrete_indices,
        :z_discrete_indices,
        :x_formatted,
        :y_formatted,
        :z_formatted,
        :subplot,
        :subplot_index,
        :series_plotindex,
        :series_callindex,
        :series_index,
        :auto_colors,
        :legend_markershape,
        :link,
        :plot_object,
        :primary,
        :smooth,
        :relative_bbox,
        :x_extrema,
        :y_extrema,
        :z_extrema,
        :clims_calculated,
    ]
)

const _internal_attrs = [
    :plot_object,
    :series_plotindex,
    :series_callindex,
    :series_index,
    :markershape_to_add,
    :letter,
    :idxfilter,
]

const _axis_attrs = Set(keys(_axis_defaults))
const _series_attrs = Set(keys(_series_defaults))
const _subplot_attrs = Set(keys(_subplot_defaults))
const _plot_attrs = Set(keys(_plot_defaults))

const _magic_axis_attrs = [:axis, :tick_font, :guide_font, :grid, :minorgrid]
const _magic_subplot_attrs = [
    :title_font,
    :legend_font,
    :legend_title_font,
    :plot_title_font,
    :plot_xlabel_font,
    :plot_ylabel_font,
    :colorbar_title_font,
    :colorbar_tick_font,
    :annotation_font,
]
const _magic_series_attrs = [:line, :marker, :fill]
const _all_magic_attrs =
    Set(union(_magic_axis_attrs, _magic_series_attrs, _magic_subplot_attrs))

const _font_parts = (:family, :size, :halign, :valign, :rotation, :color, :weight)
_font_components(name) = [Symbol(name, :_, part) for part in _font_parts]
# what each magic attribute sets, so `getattr` can read it back and a named tuple can set it
const _magic_components = Dict{Symbol, Vector{Symbol}}(
    :line => [:linestyle, :linewidth, :linecolor, :linealpha, :arrow],
    :marker => [
        :markershape,
        :markersize,
        :markercolor,
        :markeralpha,
        :markerstrokewidth,
        :markerstrokecolor,
        :markerstrokealpha,
        :markerstrokestyle,
    ],
    :fill => [:fillrange, :fillcolor, :fillalpha, :fillstyle],
    :axis => [
        :guide,
        :lims,
        :ticks,
        :scale,
        :flip,
        :rotation,
        :formatter,
        :showaxis,
        :foreground_color_axis,
        _font_components(:tick_font)...,
        _font_components(:guide_font)...,
    ],
)
for name in union(_magic_axis_attrs, _magic_subplot_attrs)
    endswith(string(name), "_font") && (_magic_components[name] = _font_components(name))
end

const _all_axis_attrs = union(_axis_attrs, _magic_axis_attrs)
const _lettered_all_axis_attrs =
    Set([Symbol(letter, kw) for letter in (:x, :y, :z) for kw in _all_axis_attrs])
const _all_subplot_attrs = union(_subplot_attrs, _magic_subplot_attrs)
const _all_series_attrs = union(_series_attrs, _magic_series_attrs)
const _all_plot_attrs = _plot_attrs

const _all_attrs =
    union(_lettered_all_axis_attrs, _all_subplot_attrs, _all_series_attrs, _all_plot_attrs)

# `@add_attributes` adds its attributes after the sets above are built, so it registers them too,
# and after `_initial_defaults` is copied, so it adds their defaults there for `reset_defaults`
function _register_attr!(level::Symbol, key::Symbol)
    push!(getfield(@__MODULE__, Symbol(:_, level, :_attrs)), key)
    push!(getfield(@__MODULE__, Symbol(:_all_, level, :_attrs)), key)
    push!(_all_attrs, key)
    defaults = getfield(@__MODULE__, Symbol(:_, level, :_defaults))
    initial = if level ≡ :axis
        _initial_axis_defaults
    else
        _initial_defaults[findfirst(d -> d ≡ defaults, _all_defaults)]
    end
    initial[key] = deepcopy(defaults[key])
    return nothing
end

const _deprecated_attributes = Dict{Symbol, Symbol}()

const _all_defaults = KW[_series_defaults, _plot_defaults, _subplot_defaults]

const _initial_defaults = deepcopy(_all_defaults)
const _initial_axis_defaults = deepcopy(_axis_defaults)

# to be able to reset font sizes to initial values
const _initial_plt_fontsizes =
    Dict(
    :plot_title_font_size => _plot_defaults[:plot_title_font_size],
    :plot_xlabel_font_size => _plot_defaults[:plot_xlabel_font_size],
    :plot_ylabel_font_size => _plot_defaults[:plot_ylabel_font_size],
)

const _initial_sp_fontsizes = Dict(
    :title_font_size => _subplot_defaults[:title_font_size],
    :annotation_font_size => _subplot_defaults[:annotation_font_size],
    :colorbar_tick_font_size => _subplot_defaults[:colorbar_tick_font_size],
    :colorbar_title_font_size => _subplot_defaults[:colorbar_title_font_size],
)

const _initial_ax_fontsizes = Dict(
    :tick_font_size => _axis_defaults[:tick_font_size],
    :guide_font_size => _axis_defaults[:guide_font_size],
)

const _initial_fontsizes =
    merge(_initial_plt_fontsizes, _initial_sp_fontsizes, _initial_ax_fontsizes)

# for the backends which draw bold text to add to what they support
const _font_weight_attrs = [
    :font_weight,
    :font_weight_subplot,
    :title_font_weight,
    :legend_font_weight,
    :legend_title_font_weight,
    :tick_font_weight,
    :guide_font_weight,
    :colorbar_title_font_weight,
    :colorbar_tick_font_weight,
    :annotation_font_weight,
    :plot_title_font_weight,
    :plot_xlabel_font_weight,
    :plot_ylabel_font_weight,
]

const _base_supported_attrs = [
    :color_palette,
    :marker_palette,
    :background_color,
    :background_color_subplot,
    :foreground_color,
    :foreground_color_subplot,
    :group,
    :facet,
    :seriestype,
    :seriescolor,
    :seriesalpha,
    :smooth,
    :xerror,
    :yerror,
    :zerror,
    :markevery,
    :decimate,
    :errorbar_capsize,
    :subplot,
    :x,
    :y,
    :z,
    :show,
    :size,
    :margin,
    :left_margin,
    :right_margin,
    :top_margin,
    :bottom_margin,
    :html_output_format,
    :layout,
    :link,
    :primary,
    :series_annotations,
    :subplot_index,
    :discrete_values,
    :projection,
    :show_empty_bins,
    :z_order,
    :permute,
    :lighting,
    :unitformat,
]

function merge_with_base_supported(v::AVec)
    v = vcat(v, _base_supported_attrs)
    for vi in v
        if haskey(_axis_defaults, vi)
            for letter in (:x, :y, :z)
                push!(v, get_attr_symbol(letter, vi))
            end
        end
    end
    return Set(v)
end

is_subplot_attrs(k) = k in _all_subplot_attrs
is_series_attrs(k) = k in _all_series_attrs
is_axis_attrs(k) = Symbol(chop(string(k); head = 1, tail = 0)) in _all_axis_attrs
is_axis_attr_noletter(k) = k in _all_axis_attrs

RecipesBase.is_key_supported(k::Symbol) = PlotsBase.is_attr_supported(k)
RecipesBase.canonical_key(k::Symbol) = get(_keyAliases, k, k)

# keywords of recipes, set by `default(; check = false)`
const _recipe_defaults = KW()

function RecipesBase.set_recipe_default!(plotattributes::AbstractDict{Symbol, Any}, k::Symbol)
    haskey(_recipe_defaults, k) && get!(plotattributes, k, _recipe_defaults[k])
    return nothing
end

# -----------------------------------------------------------------------------
include("aliases.jl")
# -----------------------------------------------------------------------------

function parse_axis_kw(s::Symbol)
    s = string(s)
    for letter in ('x', 'y', 'z')
        startswith(s, letter) &&
            return (Symbol(letter), Symbol(chop(s, head = 1, tail = 0)))
    end
    return nothing
end

# update the defaults globally

"""
`default(key)` returns the current default value for that key.

`default(key, value)` sets the current default value for that key.

`default(; kw...)` will set the current default value for each key/value pair.

A keyword which is not an attribute errors, to catch typos. `default(; check = false, kw...)` stores it instead, as the
value of that keyword for every recipe which declares it, until `default()` or a call to `theme`.

`default(plotattributes, key)` returns the key from plotattributes if it exists, otherwise `default(key)`.

"""
function default(k::Symbol)
    k = get(_keyAliases, k, k)
    for defaults in _all_defaults
        haskey(defaults, k) && return defaults[k]
    end
    haskey(_axis_defaults, k) && return _axis_defaults[k]
    if (axis_k = parse_axis_kw(k)) ≢ nothing
        letter, key = axis_k
        haskey(_axis_defaults_byletter[letter], key) && return _axis_defaults_byletter[letter][key]
    end
    k ≡ :letter && return k # for type recipe processing
    return missing
end

function default(k::Symbol, v)
    k = get(_keyAliases, k, k)
    for defaults in _all_defaults
        if haskey(defaults, k)
            defaults[k] = v
            return v
        end
    end
    if haskey(_axis_defaults, k)
        _axis_defaults[k] = v
        return v
    end
    if (axis_k = parse_axis_kw(k)) ≢ nothing
        letter, key = axis_k
        # in a new dict, so that the axes made so far keep their defaults
        (_axis_defaults_byletter[letter] = copy(_axis_defaults_byletter[letter]))[key] = v
        return v
    end
    return k in _suppress_warnings || error("Unknown key: ", k)
end

function default(; reset = true, check = true, kw...)
    (reset && isempty(kw)) && reset_defaults()
    kw = KW(kw)
    preprocess_attributes!(kw)
    PlotsBase.Fonts._split_fontsize!(kw)
    for (k, v) in kw
        check || !ismissing(default(k)) ? default(k, v) : (_recipe_defaults[k] = v)
    end
    return
end

default(plotattributes::AKW, k::Symbol) = get(plotattributes, k, default(k))

function reset_defaults()
    empty!(_recipe_defaults)
    foreach(merge!, _all_defaults, _initial_defaults)
    merge!(_axis_defaults, _initial_axis_defaults)
    PlotsBase.Fonts.resetfontsizes()
    return reset_axis_defaults_byletter!()
end

# -----------------------------------------------------------------------------

# if arg is a valid color value, then set plotattributes[csym] and return true
function handle_colors!(plotattributes::AKW, arg, csym::Symbol)
    try
        plotattributes[csym] = if arg ≡ :auto
            :auto
        else
            plot_color(arg)
        end
        return true
    catch
    end
    return false
end

function process_line_attr(plotattributes::AKW, arg)
    # seriestype
    return if all_lineLtypes(arg)
        plotattributes[:seriestype] = arg

        # linestyle
    elseif all_styles(arg)
        plotattributes[:linestyle] = arg

    elseif typeof(arg) <: PlotsBase.Stroke
        arg.width ≡ nothing || (plotattributes[:linewidth] = arg.width)
        arg.color ≡ nothing ||
            (plotattributes[:linecolor] = arg.color ≡ :auto ? :auto : plot_color(arg.color))
        arg.alpha ≡ nothing || (plotattributes[:linealpha] = arg.alpha)
        arg.style ≡ nothing || (plotattributes[:linestyle] = arg.style)

    elseif typeof(arg) <: PlotsBase.Brush
        arg.size ≡ nothing || (plotattributes[:fillrange] = arg.size)
        arg.color ≡ nothing ||
            (plotattributes[:fillcolor] = arg.color ≡ :auto ? :auto : plot_color(arg.color))
        arg.alpha ≡ nothing || (plotattributes[:fillalpha] = arg.alpha)

    elseif typeof(arg) <: PlotsBase.Arrow || arg in (:arrow, :arrows)
        plotattributes[:arrow] = arg

        # linealpha
    elseif all_alphas(arg)
        plotattributes[:linealpha] = arg

        # linewidth
    elseif all_reals(arg)
        plotattributes[:linewidth] = arg

        # color
    elseif !handle_colors!(plotattributes, arg, :linecolor)
        @maxlog_warn "Skipped line arg $arg."
    end
end

function process_marker_attr(plotattributes::AKW, arg)
    # markershape
    return if all_shapes(arg) && !haskey(plotattributes, :markershape)
        plotattributes[:markershape] = arg

        # stroke style
    elseif all_styles(arg)
        plotattributes[:markerstrokestyle] = arg

    elseif typeof(arg) <: PlotsBase.Stroke
        arg.width ≡ nothing || (plotattributes[:markerstrokewidth] = arg.width)
        arg.color ≡ nothing || (
            plotattributes[:markerstrokecolor] =
                arg.color ≡ :auto ? :auto : plot_color(arg.color)
        )
        arg.alpha ≡ nothing || (plotattributes[:markerstrokealpha] = arg.alpha)
        arg.style ≡ nothing || (plotattributes[:markerstrokestyle] = arg.style)

    elseif typeof(arg) <: PlotsBase.Brush
        arg.size ≡ nothing || (plotattributes[:markersize] = arg.size)
        arg.color ≡ nothing || (
            plotattributes[:markercolor] =
                arg.color ≡ :auto ? :auto : plot_color(arg.color)
        )
        arg.alpha ≡ nothing || (plotattributes[:markeralpha] = arg.alpha)

        # linealpha
    elseif all_alphas(arg)
        plotattributes[:markeralpha] = arg

        # bool
    elseif typeof(arg) <: Bool
        plotattributes[:markershape] = arg ? :circle : :none

        # markersize
    elseif all_reals(arg)
        plotattributes[:markersize] = arg

        # markercolor
    elseif !handle_colors!(plotattributes, arg, :markercolor)
        @maxlog_warn "Skipped marker arg $arg."
    end
end

function process_fill_attr(plotattributes::AKW, arg)
    # fr = get(plotattributes, :fillrange, 0)
    if typeof(arg) <: PlotsBase.Brush
        arg.size ≡ nothing || (plotattributes[:fillrange] = arg.size)
        arg.color ≡ nothing ||
            (plotattributes[:fillcolor] = arg.color ≡ :auto ? :auto : plot_color(arg.color))
        arg.alpha ≡ nothing || (plotattributes[:fillalpha] = arg.alpha)

    elseif typeof(arg) <: Bool
        plotattributes[:fillrange] = arg ? 0 : nothing

        # fillrange function
    elseif all_functionss(arg)
        plotattributes[:fillrange] = arg

        # fillalpha
    elseif all_alphas(arg)
        plotattributes[:fillalpha] = arg

        # fillrange provided as vector or number
    elseif typeof(arg) <: Union{AbstractArray{<:Real}, Real}
        plotattributes[:fillrange] = arg

    elseif !handle_colors!(plotattributes, arg, :fillcolor)
        plotattributes[:fillrange] = arg
    end
    # plotattributes[:fillrange] = fr
    return nothing
end

function process_grid_attr!(plotattributes::AKW, arg, letter)
    return if arg in _all_grid_attrs || isa(arg, Bool)
        plotattributes[get_attr_symbol(letter, :grid)] = hasgrid(arg, letter)

        # a row switches it per subplot, where the numbers below would read `true` as a width
    elseif arg isa AbstractMatrix && all(a -> a in _all_grid_attrs || a isa Bool, arg)
        plotattributes[get_attr_symbol(letter, :grid)] = map(a -> hasgrid(a, letter), arg)

    elseif all_styles(arg)
        plotattributes[get_attr_symbol(letter, :gridstyle)] = arg

    elseif typeof(arg) <: PlotsBase.Stroke
        arg.width ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :gridlinewidth)] = arg.width)
        arg.color ≡ nothing || (
            plotattributes[get_attr_symbol(letter, :foreground_color_grid)] =
                arg.color in (:auto, :match) ? :match : plot_color(arg.color)
        )
        arg.alpha ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :gridalpha)] = arg.alpha)
        arg.style ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :gridstyle)] = arg.style)

        # linealpha
    elseif all_alphas(arg)
        plotattributes[get_attr_symbol(letter, :gridalpha)] = arg

        # linewidth
    elseif all_reals(arg)
        plotattributes[get_attr_symbol(letter, :gridlinewidth)] = arg

        # color
    elseif !handle_colors!(
            plotattributes,
            arg,
            get_attr_symbol(letter, :foreground_color_grid),
        )
        @maxlog_warn "Skipped grid arg $arg."
    end
end

function process_minor_grid_attr!(plotattributes::AKW, arg, letter)
    return if arg in _all_grid_attrs || isa(arg, Bool)
        plotattributes[get_attr_symbol(letter, :minorgrid)] = hasgrid(arg, letter)

        # a row switches it per subplot, where the numbers below would read `true` as a width
    elseif arg isa AbstractMatrix && all(a -> a in _all_grid_attrs || a isa Bool, arg)
        plotattributes[get_attr_symbol(letter, :minorgrid)] = map(a -> hasgrid(a, letter), arg)

    elseif all_styles(arg)
        plotattributes[get_attr_symbol(letter, :minorgridstyle)] = arg
        plotattributes[get_attr_symbol(letter, :minorgrid)] = true

    elseif typeof(arg) <: PlotsBase.Stroke
        arg.width ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :minorgridlinewidth)] = arg.width)
        arg.color ≡ nothing || (
            plotattributes[get_attr_symbol(letter, :foreground_color_minor_grid)] =
                arg.color in (:auto, :match) ? :match : plot_color(arg.color)
        )
        arg.alpha ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :minorgridalpha)] = arg.alpha)
        arg.style ≡ nothing ||
            (plotattributes[get_attr_symbol(letter, :minorgridstyle)] = arg.style)
        plotattributes[get_attr_symbol(letter, :minorgrid)] = true

        # linealpha
    elseif all_alphas(arg)
        plotattributes[get_attr_symbol(letter, :minorgridalpha)] = arg
        plotattributes[get_attr_symbol(letter, :minorgrid)] = true

        # linewidth
    elseif all_reals(arg)
        plotattributes[get_attr_symbol(letter, :minorgridlinewidth)] = arg
        plotattributes[get_attr_symbol(letter, :minorgrid)] = true

        # color
    elseif handle_colors!(
            plotattributes,
            arg,
            get_attr_symbol(letter, :foreground_color_minor_grid),
        )
        plotattributes[get_attr_symbol(letter, :minorgrid)] = true
    else
        @maxlog_warn "Skipped minorgrid arg $arg."
    end
end

@attributes function process_font_attr!(plotattributes::AKW, fontname::Symbol, arg)
    T = typeof(arg)
    fontname = Symbol(fontname, :_)
    if T <: PlotsBase.Font
        if arg.weight ≢ :normal  # as for the fields of a `PlotText`
            Symbol(fontname, :weight) --> arg.weight
        end
        Symbol(fontname, :family) --> arg.family
        Symbol(fontname, :size) --> arg.pointsize
        Symbol(fontname, :halign) --> arg.halign
        Symbol(fontname, :valign) --> arg.valign
        Symbol(fontname, :rotation) --> arg.rotation
        Symbol(fontname, :color) --> arg.color
    elseif arg ≡ :center
        Symbol(fontname, :halign) --> :hcenter
        Symbol(fontname, :valign) --> :vcenter
    elseif arg ∈ _haligns
        Symbol(fontname, :halign) --> arg
    elseif arg ∈ _valigns
        Symbol(fontname, :valign) --> arg
    elseif arg ∈ _font_weights
        Symbol(fontname, :weight) --> arg
    elseif T <: Colorant
        Symbol(fontname, :color) --> arg
    elseif T <: Symbol || T <: AbstractString
        try
            color = parse(Colorant, string(arg))  # outside `-->`, which skips it once a color is set
            Symbol(fontname, :color) --> color
        catch
            Symbol(fontname, :family) --> string(arg)
        end
    elseif typeof(arg) <: Integer
        Symbol(fontname, :size) --> arg
    elseif typeof(arg) <: Real
        Symbol(fontname, :rotation) --> convert(Float64, arg)
    else
        @maxlog_warn "Skipped font arg: $arg ($(typeof(arg)))"
    end
end

_replace_markershape(shape::Symbol) = get(_marker_aliases, shape, shape)
_replace_markershape(shapes::AVec) = map(_replace_markershape, shapes)
_replace_markershape(shape) = shape

function _add_markershape(plotattributes::AKW)
    # add the markershape if it needs to be added... hack to allow "m=10" to add a shape,
    # and still allow overriding in _apply_recipe
    ms = pop!(plotattributes, :markershape_to_add, :none)
    return if !haskey(plotattributes, :markershape) && ms ≢ :none
        plotattributes[:markershape] = ms
    end
end

function convert_legend_value(val::Symbol)
    return if val in (:both, :all, :yes)
        :best
    elseif val in (:no, :none)
        :none
    elseif val in (
            :right,
            :left,
            :top,
            :bottom,
            :inside,
            :best,
            :legend,
            :topright,
            :topleft,
            :bottomleft,
            :bottomright,
            :outertopright,
            :outertopleft,
            :outertop,
            :outerright,
            :outerleft,
            :outerbottomright,
            :outerbottomleft,
            :outerbottom,
            :inline,
        )
        val
    else
        error("Invalid symbol for legend: $val")
    end
end
convert_legend_value(val::Real) = val
convert_legend_value(val::Bool) = val ? :best : :none
convert_legend_value(val::Nothing) = :none  # COV_EXCL_LINE
convert_legend_value(v::Tuple) = convert_legend_value.(v)
convert_legend_value(v::NamedTuple) = v
convert_legend_value(v::Tuple{<:Real, <:Real}) = v
convert_legend_value(v::Tuple{<:Real, Symbol}) = v
convert_legend_value(v::AbstractArray) = map(convert_legend_value, v)

# -----------------------------------------------------------------------------

"""Throw an error if the `levels` keyword argument is not of the correct type
or `levels` is less than 1"""
function check_contour_levels(levels)
    return if !(levels isa Union{Integer, AVec})
        "the levels keyword argument must be an integer or AbstractVector" |>
            ArgumentError |>
            throw
    elseif levels isa Integer && levels ≤ 0
        "must pass a positive number of contours to the levels keyword argument" |>
            ArgumentError |>
            throw
    end
end
# a row holds one per series, a matrix one column of levels per series
check_contour_levels(levels::AMat) =
    foreach(check_contour_levels, size(levels, 1) == 1 ? levels : eachcol(levels))

# -----------------------------------------------------------------------------

# when a value can be `:match`, this is the key that should be used instead for value retrieval
const _match_map = Dict(
    :background_color_outside => :background_color,
    :legend_background_color => :background_color_subplot,
    :background_color_inside => :background_color_subplot,
    :legend_foreground_color => :foreground_color_subplot,
    :foreground_color_title => :foreground_color_subplot,
    :left_margin => :margin,
    :top_margin => :margin,
    :right_margin => :margin,
    :bottom_margin => :margin,
    :title_font_family => :font_family_subplot,
    :title_font_weight => :font_weight_subplot,
    :title_font_color => :foreground_color_subplot,
    :legend_font_family => :font_family_subplot,
    :legend_font_weight => :font_weight_subplot,
    :legend_font_color => :foreground_color_subplot,
    :legend_title_font_family => :font_family_subplot,
    :legend_title_font_weight => :font_weight_subplot,
    :legend_title_font_color => :foreground_color_subplot,
    :colorbar_font_family => :font_family_subplot,
    :colorbar_title_font_family => :font_family_subplot,
    :colorbar_title_font_weight => :font_weight_subplot,
    :colorbar_title_font_color => :foreground_color_subplot,
    :colorbar_tick_font_family => :font_family_subplot,
    :colorbar_tick_font_weight => :font_weight_subplot,
    :colorbar_tick_font_color => :foreground_color_subplot,
    :colorbar_border_color => :foreground_color_subplot,
    :colorbar_tick_color => :foreground_color_subplot,
    :plot_title_font_family => :font_family,
    :plot_title_font_weight => :font_weight,
    :plot_title_font_color => :foreground_color,
    :plot_xlabel_font_family => :font_family,
    :plot_xlabel_font_weight => :font_weight,
    :plot_xlabel_font_color => :foreground_color,
    :plot_ylabel_font_family => :font_family,
    :plot_ylabel_font_weight => :font_weight,
    :plot_ylabel_font_color => :foreground_color,
    :tick_font_color => :foreground_color_text,
    :guide_font_color => :foreground_color_guide,
    :annotation_font_family => :font_family_subplot,
    :annotation_font_weight => :font_weight_subplot,
    :annotation_font_color => :foreground_color_subplot,
)

# these can match values from the parent container (axis --> subplot --> plot)
const _match_map2 = Dict(
    :background_color_subplot => :background_color,
    :foreground_color_subplot => :foreground_color,
    :foreground_color_axis => :foreground_color_subplot,
    :foreground_color_border => :foreground_color_subplot,
    :foreground_color_grid => :foreground_color_subplot,
    :foreground_color_minor_grid => :foreground_color_subplot,
    :foreground_color_guide => :foreground_color_subplot,
    :foreground_color_text => :foreground_color_subplot,
    :font_family_subplot => :font_family,
    :font_weight_subplot => :font_weight,
    :tick_font_family => :font_family_subplot,
    :tick_font_weight => :font_weight_subplot,
    :guide_font_family => :font_family_subplot,
    :guide_font_weight => :font_weight_subplot,
)

# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------

has_black_border_for_default(st) = error(
    "The seriestype attribute only accepts Symbols, you passed the $(typeof(st)) $st.",
)
has_black_border_for_default(st::Function) =
    error("The seriestype attribute only accepts Symbols, you passed the function $st.")
has_black_border_for_default(st::Symbol) =
    like_histogram(st) || st in (:hexbin, :bar, :shape)

ensure_gradient!(plotattributes::AKW, csym::Symbol, asym::Symbol) =
if plotattributes[csym] isa ColorPalette
    α = nothing
    plotattributes[asym] isa AbstractVector || (α = plotattributes[asym])
    plotattributes[csym] = cgrad(plotattributes[csym], categorical = true, alpha = α)
elseif !(plotattributes[csym] isa ColorGradient)
    plotattributes[csym] = if (sc = get(plotattributes, :seriescolor, nothing)) isa ColorGradient
        sc
    else
        typeof(plotattributes[asym]) <: AbstractVector ? cgrad() :
            cgrad(alpha = plotattributes[asym])
    end
end

# get a good default linewidth... 0 for surface and heatmaps
_replace_linewidth(plotattributes::AKW) =
if plotattributes[:linewidth] ≡ :auto
    plotattributes[:linewidth] =
        (get(plotattributes, :seriestype, :path) ∉ (:surface, :heatmap, :image)) *
        DEFAULT_LINEWIDTH[]
end

label_to_string(label::Bool, series_plotindex) =
    label ? label_to_string(:auto, series_plotindex) : ""
label_to_string(label::Nothing, series_plotindex) = ""  # COV_EXCL_LINE
label_to_string(label::Missing, series_plotindex) = ""  # COV_EXCL_LINE
label_to_string(label::Symbol, series_plotindex) =
if label ≡ :auto
    string("y", series_plotindex)
elseif label ≡ :none
    ""
else
    throw(ArgumentError("unsupported symbol $(label) passed to `label`"))
end
label_to_string(label, series_plotindex) = string(label)  # Fallback to string promotion

_series_index(plotattributes, sp, group = (sp,)) =
if haskey(plotattributes, :series_index)
    plotattributes[:series_index]::Int
elseif get(plotattributes, :primary, true)
    plotattributes[:series_index] = sp.primary_series_count = maximum(s -> s.primary_series_count, group) + 1
else
    plotattributes[:series_index] = sp.primary_series_count
end

#--------------------------------------------------
## inspired by Base.@kwdef
"""
    add_attributes(level, expr, match_table)

Takes a `struct` definition and recurses into its fields to create keywords by chaining the field names with the structs' name with underscore.
Also creates pluralized and non-underscore aliases for these keywords.
- `level` indicates which group of `plot`, `subplot`, `series`, etc. the keywords belong to.
- `expr` is the struct definition with default values like `Base.@kwdef`
- `match_table` is an expression of the form `:match = (symbols)`, with symbols whose default value should be `:match`
"""
macro add_attributes(level, expr, match_table)
    expr = macroexpand(__module__, expr) # to expand @static
    expr isa Expr && expr.head ≡ :struct || error("Invalid usage of @add_attributes")
    if (T = expr.args[2]) isa Expr && T.head ≡ :<:
        T = T.args[1]
    end

    key_dict = KW()
    _splitdef!(expr.args[3], key_dict)

    insert_block = Expr(:block)
    for (key, value) in key_dict
        # e.g. _series_defaults[key] = value
        exp_key = Symbol(lowercase(string(T)), "_", key)
        pl_key = makeplural(exp_key)
        if QuoteNode(exp_key) in match_table.args[2].args
            value = QuoteNode(:match)
        end
        field = QuoteNode(Symbol("_", level, "_defaults"))
        push!(
            insert_block.args,
            Expr(
                :(=),
                Expr(:ref, Expr(:call, getfield, PlotsBase, field), QuoteNode(exp_key)),
                value,
            ),
            :($_register_attr!($(QuoteNode(level)), $(QuoteNode(exp_key)))),
            :($add_aliases($(QuoteNode(exp_key)), $(QuoteNode(pl_key)))),
            :(
                $add_aliases(
                    $(QuoteNode(exp_key)),
                    $(QuoteNode(make_non_underscore(exp_key))),
                )
            ),
            :(
                $add_aliases(
                    $(QuoteNode(exp_key)),
                    $(QuoteNode(make_non_underscore(pl_key))),
                )
            ),
        )
    end
    return quote
        $expr
        $insert_block
    end |> esc
end

function _splitdef!(blk, key_dict)
    for i in eachindex(blk.args)
        if (ei = blk.args[i]) isa Symbol
            #  var
            continue
        elseif ei isa Expr
            if ei.head ≡ :(=)
                lhs = ei.args[1]
                if lhs isa Symbol
                    #  var = defexpr
                    var = lhs
                elseif lhs isa Expr && lhs.head ≡ :(::) && lhs.args[1] isa Symbol
                    #  var::T = defexpr
                    var = lhs.args[1]
                    type = lhs.args[2]
                    if @isdefined type
                        for field in fieldnames(getproperty(PlotsBase, type))
                            # `Font.pointsize` spells the attribute `<name>_font_size`
                            name = field ≡ :pointsize ? :size : field
                            key_dict[Symbol(var, "_", name)] =
                                :(getfield($(ei.args[2]), $(QuoteNode(field))))
                        end
                    end
                else
                    # something else, e.g. inline inner constructor
                    #   F(...) = ...
                    continue
                end
                defexpr = ei.args[2]  # defexpr
                key_dict[var] = defexpr
                blk.args[i] = lhs
            end
        end
    end
    return blk
end
