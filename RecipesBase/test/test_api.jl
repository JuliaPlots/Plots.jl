using RecipesBase, Test

@testset "Cycling attributes" begin
    c1 = cycle([:red, :green])
    @test c1[1] == :red
    @test c1[2] == :green
    @test c1[3] == :red
    @test c1[4] == :green
    c2 = cycle([:red :green; :blue :yellow])
    @test c2[1] == :red
    @test c2[2] == :blue
    @test c2[3] == :green
    @test c2[4] == :yellow
    @test c2[5] == :red
    @test c2[6] == :blue
    @test c2[7] == :green
    @test c2[8] == :yellow
    @test c2[1, :] == [:red, :green]
    @test c2[:, 1] == [:red, :blue]
    @test c2[3, :] == [:red, :green]
    @test c2[:, 3] == [:red, :blue]
    c3 = cycle(:blue)
    @test c3[1] == :blue
    @test c3[2] == :blue
    c4 = cycle((1, 2))
    @test c4[1] == 1
    @test c4[2] == 2
    @test c4[3] == 1
    @test c4[4] == 2
    # an index is the array's own, and any range of them cycles
    c5 = cycle(Base.IdentityUnitRange(-1:2))
    @test c5[2:-1:-1] == [2, 1, 0, -1]
    @test c5[3] == -1
    @test c1[1:3] == [:red, :green, :red]
    @test cycle(0)[1:2] == [0, 0]
end
