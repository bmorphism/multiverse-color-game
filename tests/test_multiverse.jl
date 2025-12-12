# Test Multiverse Color Game
# ==========================

using Test

include("../src/verse.jl")
include("../src/game.jl")

using .VerseCore
using .HolographicGame

@testset "Verse Core" begin
    @testset "Verse Creation" begin
        v = Verse(:TestVerse)
        @test v.name == :TestVerse
        @test v.fingerprint != 0
        @test all(0 .<= v.color .<= 1)
        @test !v.resolved
    end
    
    @testset "Root Verse" begin
        root = root_verse()
        @test root.name == :Universe
        @test root.parent === nothing
    end
    
    @testset "Partition" begin
        root = root_verse()
        children = partition(root, [:A, :B, :C])
        @test length(children) == 3
        @test all(c -> c.parent === root, children)
        @test root.children == children
    end
    
    @testset "Push/Pull" begin
        root = root_verse()
        root.assets[:USD] = 100.0
        children = partition(root, [:Yes, :No])
        
        pushdown!(root, :USD, 50.0)
        @test root.assets[:USD] == 50.0
        @test all(c -> c.assets[:USD] == 50.0, children)
        
        pullup!(root, :USD, 25.0)
        @test root.assets[:USD] == 75.0
        @test all(c -> c.assets[:USD] == 25.0, children)
    end
    
    @testset "Resolution" begin
        root = root_verse()
        children = partition(root, [:Yes, :No])
        
        survivor = resolve!(root, :Yes)
        @test survivor.name == :Yes
        @test !survivor.resolved
        @test children[2].resolved  # :No should be resolved
    end
    
    @testset "Fingerprint Compatibility" begin
        v1 = Verse(:A)
        v2 = Verse(:A)  # Same name = same fingerprint
        
        # Same fingerprint = perfect compatibility
        compat = fingerprint_compatibility(v1, v2)
        @test compat == 1.0
        
        # Different verses have variable compatibility
        v3 = Verse(:B; seed=0x12345)
        compat2 = fingerprint_compatibility(v1, v3)
        @test 0.0 <= compat2 <= 1.0
    end
end

@testset "Holographic Game" begin
    @testset "Game Creation" begin
        game = HolographicColorGame(4, 4)
        @test game.size == (4, 4)
        @test game.moves == 0
        @test !game.won
    end
    
    @testset "Game State" begin
        game = HolographicColorGame(3, 3)
        colors = game_state(game)
        @test size(colors) == (3, 3)
        @test all(c -> all(0 .<= c .<= 1), colors)
    end
    
    @testset "Make Move" begin
        game = HolographicColorGame(2, 2)
        
        # Force compatibility for testing
        v1 = game.grid[1, 1]
        v2 = game.grid[1, 2]
        if v1 !== nothing && v2 !== nothing
            v2.fingerprint = v1.fingerprint  # Make compatible
            
            success = make_move!(game, 1, 1, 1, 2)
            @test success
            @test game.moves == 1
        end
    end
    
    @testset "Holographic Principle" begin
        game = HolographicColorGame(3, 3)
        @test holographic_principle(game)
        
        # After moves, should still hold
        if game.grid[1, 1] !== nothing && game.grid[1, 2] !== nothing
            game.grid[1, 1].fingerprint = game.grid[1, 2].fingerprint
            make_move!(game, 1, 1, 1, 2)
            @test holographic_principle(game)
        end
    end
end

@testset "Color Distance" begin
    c1 = (1.0f0, 0.0f0, 0.0f0)  # Red
    c2 = (0.0f0, 1.0f0, 0.0f0)  # Green
    c3 = (1.0f0, 0.0f0, 0.0f0)  # Red again
    
    @test color_distance(c1, c3) ≈ 0.0
    @test color_distance(c1, c2) ≈ sqrt(2.0)
end

println("\n✓ All tests passed!")
