using Test
using ShannonSwitching

@testset "ShannonSwitching Teil 1" begin

    @testset "random_graph" begin
        g = random_graph(5, 6)

        @test length(g.vertices) == 5
        @test length(g.edges) == 6
        @test g.s == g.vertices[1]
        @test g.t == g.vertices[end]
        @test all(e.state == :neutral for e in g.edges)
        @test all(e.weight == 0.0 for e in g.edges)
    end

    @testset "random_graph weighted" begin
        g = random_graph(5, 6; weighted=true)

        @test length(g.edges) == 6
        @test all(e.weight > 0.0 for e in g.edges)
        @test all(e.weight < 10.0 for e in g.edges)
    end

    @testset "new_game und valid_moves" begin
        g = random_graph(4, 3)
        state = new_game(g)

        @test state.current_player == :short
        @test state.winner === nothing
        @test isempty(state.history)
        @test length(valid_moves(state)) == 3
    end

    @testset "make_move!" begin
        g = random_graph(4, 3)
        state = new_game(g)

        e = valid_moves(state)[1]

        make_move!(state, e)

        @test e.state == :short
        @test length(state.history) == 1
        @test state.history[1] == (:short, e)

        if state.winner === nothing
            @test state.current_player == :cut
        end
    end

    @testset "check_winner short wins" begin
        v1 = Vertex(1)
        v2 = Vertex(2)
        v3 = Vertex(3)

        e1 = Edge(1, v1, v2, 0.0, :short)
        e2 = Edge(2, v2, v3, 0.0, :short)

        g = GameGraph([v1, v2, v3], [e1, e2], v1, v3)
        state = GameState(g, :short, Tuple{Symbol,Edge}[], nothing)

        @test check_winner(state) == :short
    end

    @testset "check_winner cut wins" begin
        v1 = Vertex(1)
        v2 = Vertex(2)
        v3 = Vertex(3)

        e1 = Edge(1, v1, v2, 0.0, :cut)
        e2 = Edge(2, v2, v3, 0.0, :neutral)

        g = GameGraph([v1, v2, v3], [e1, e2], v1, v3)
        state = GameState(g, :short, Tuple{Symbol,Edge}[], nothing)

        @test check_winner(state) == :cut
    end

    @testset "check_winner no winner yet" begin
        v1 = Vertex(1)
        v2 = Vertex(2)
        v3 = Vertex(3)

        e1 = Edge(1, v1, v2, 0.0, :short)
        e2 = Edge(2, v2, v3, 0.0, :neutral)

        g = GameGraph([v1, v2, v3], [e1, e2], v1, v3)
        state = GameState(g, :short, Tuple{Symbol,Edge}[], nothing)

        @test check_winner(state) === nothing
    end
end