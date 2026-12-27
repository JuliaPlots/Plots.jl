module RecipesBaseREPLExt

using RecipesBase: RecipesBase, plot, plot!
using PrecompileTools
using REPL: REPLCompletions

# the REPL has no API for this: `complete_methods!` lists the signatures at `plot(<TAB>`, the recipes are added to it
const STOCK = isdefined(REPLCompletions, :Completion) ?
    Tuple{Vector{REPLCompletions.Completion}, Any, Vector{Any}, Set{Symbol}, Int, Bool} : nothing

# a recipe's signature as a `plot` call, `nothing` for the recipes which are not one
function signature(m::Method, name::String)
    params = Base.unwrap_unionall(m.sig).parameters
    # series, plot and type recipes take a type first
    arg = length(params) > 2 ? Base.unwrap_unionall(params[3]) : nothing
    arg isa DataType && arg.name === Type.body.name && return nothing
    # the internal recipes of the plotting packages
    nameof(Base.moduleroot(m.module)) in (:RecipesBase, :RecipesPipeline, :PlotsBase) && return nothing
    return replace(sprint(show, m), r"^.*?AbstractDict\{Symbol, Any\}(, )?"s => "$name(")
end

function recipe_signatures(name::String, args::Vector{Any})
    # the last argument is the `plotattributes` of `apply_recipe`
    matches = Base._methods_by_ftype(
        Tuple{typeof(RecipesBase.apply_recipe), AbstractDict{Symbol, Any}, args...}, -1, Base.get_world_counter(),
    )
    return sort!(String[s for s in (signature(match.method, name) for match in matches) if s ≢ nothing])
end

@static if STOCK ≢ nothing && isdefined(REPLCompletions, :complete_methods!) &&
        isdefined(REPLCompletions, :TextCompletion) && hasmethod(REPLCompletions.complete_methods!, STOCK)
    function REPLCompletions.complete_methods!(
            out::Vector{REPLCompletions.Completion}, funct::Union{Type{typeof(plot)}, Type{typeof(plot!)}},
            args_ex::Vector{Any}, kwargs_ex::Set{Symbol}, max_method_completions::Int, exact_nargs::Bool,
        )
        ret = invoke(
            REPLCompletions.complete_methods!, STOCK,
            out, funct, args_ex, kwargs_ex, max_method_completions, exact_nargs,
        )
        try
            name = funct === typeof(plot!) ? "plot!" : "plot"
            append!(out, map(REPLCompletions.TextCompletion, recipe_signatures(name, args_ex)))
        catch err
            @debug "cannot list the recipes" exception = (err, catch_backtrace())
        end
        return ret
    end

    # the new method invalidates the compiled completions of the REPL, so compile them again here
    @compile_workload begin
        try
            REPLCompletions.completions("plot(", 5, @__MODULE__, false, false)
            foreach(m -> signature(m, "plot"), methods(RecipesBase.apply_recipe))
        catch
        end
    end
end

end
