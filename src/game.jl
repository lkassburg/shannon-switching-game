struct Vertex
    id::Int
end

mutable struct Edge
    id::Int
    u::Vertex
    v::Vertex
    weight::Float64
    state::Symbol   # :neutral, :short, :cut
end

struct GameGraph
    vertices::Vector{Vertex}
    edges::Vector{Edge}
    s::Vertex
    t::Vertex
end

mutable struct GameState
    graph::GameGraph
    current_player::Symbol
    history::Vector{Tuple{Symbol, Edge}}
    winner::Union{Symbol, Nothing}
end


function new_game(g::GameGraph)::GameState
    # alle Kanten zurücksetzen
    for edge in g.edges
        edge.state = :neutral
    end

    return GameState(g, :short, Tuple{Symbol, Edge}[], nothing)
end


function valid_moves(state::GameState)::Vector{Edge}
    [e for e in state.graph.edges if e.state == :neutral]
end


#Hilfsfunktion für bfs - check_winner
# δ(v) bestimmen
function get_neighbors(g::GameGraph, v::Vertex, allowed_states)::Vector{Vertex}
    neighbors = Vertex[]

    for e in g.edges
        if e.state in allowed_states
            if e.u.id == v.id
                push!(neighbors, e.v)
            elseif e.v.id == v.id
                push!(neighbors, e.u)
            end
        end
    end

    return neighbors
end

#Hilfsfunktion für check_winner
function bfs(g::GameGraph, allowed_states)::Vector{Vertex}
    R = Vertex[g.s]                    # schon erreichte/besuchte Knoten
    F = Tuple{Vertex,Vertex}[]         # BFS-Baum-Kanten
    Q = Vertex[g.s]                    # Queue

    while !isempty(Q)
        v = first(Q)
        i = 1

        neighbors = get_neighbors(g, v, allowed_states)

        # schon besuchte Knoten überspringen
        while i <= length(neighbors) && neighbors[i] in R
            i += 1
        end

        if i <= length(neighbors)
            w = neighbors[i]
            push!(R, w)
            push!(Q, w)
            push!(F, (v, w))
        else
            popfirst!(Q)
        end
    end

    return R
end


function check_winner(state::GameState)::Union{Symbol, Nothing}
    
    if state.graph.t in bfs(state.graph, [:short])
        return :short
    elseif !(state.graph.t in bfs(state.graph, [:neutral, :short]))
        return :cut
    else
        return nothing
    end

end


#=
hier noch schauen, ob das das ist was die Funktion machen soll, 
das ist nicht ganz klar formulier in der Aufgabe
=#
function make_move!(state::GameState, e::Edge)::Nothing

    # Nur neutrale Kanten dürfen gewählt werden
    if !(e in valid_moves(state))
        error("Die Kante wurde bereits gespielt.")
    end

    # Zug ausführen
    e.state = state.current_player

    # Historie aktualisieren
    push!(state.history, (state.current_player, e))

    # Gewinner prüfen
    state.winner = check_winner(state)

    # Spieler wechseln, falls das Spiel noch läuft
    if state.winner === nothing
        if state.current_player == :short
            state.current_player = :cut
        else
            state.current_player = :short
        end
    end

    return nothing
end


function new_edge(vertices::Vector{Vertex}, edges::Vector{Edge}, edge_id::Int, weighted::Bool)::Edge
    while true
        from = rand(vertices)
        to = rand(vertices)

        while from == to
            to = rand(vertices)
        end

        exists = false

        for e in edges
            if (e.u == from && e.v == to) ||
               (e.u == to && e.v == from)
                exists = true
                break
            end
        end

        if !exists
            weight = 0.0

            if weighted
                weight = rand() * 9 + 1
            end

            return Edge(edge_id, from, to, weight, :neutral)
        end
    end
end


function random_graph(n::Int, m::Int; weighted=false)::GameGraph
    @assert m >= n - 1
    @assert m <= n * (n - 1) ÷ 2
    # Knotenliste erstellen
    vertices = [Vertex(i) for i in 1:n]

    # Kantenliste erstellen
    edges = Edge[]
    used = []
    unused = copy(vertices)

    first = rand(1:length(unused))
    push!(used, unused[first])
    deleteat!(unused, first)

    edge_id = 1

    while !isempty(unused)
        from = rand(used)
        to_num = rand(1:length(unused))

        to = unused[to_num]

        weight = 0.0
        if weighted
            weight = rand() * 9 + 1
        end

        push!(edges,
            Edge(edge_id, from, to, weight, :neutral)
        )

        push!(used, to)
        deleteat!(unused, to_num)

        edge_id += 1
    end

    while length(edges) < m
        next_edge = new_edge(vertices, edges, edge_id, weighted)
        push!(edges, next_edge)
        edge_id += 1
    end

    game = GameGraph(vertices, edges, vertices[1], vertices[end])

    return game
end