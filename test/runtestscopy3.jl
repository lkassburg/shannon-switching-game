# test_strategy_vs_random_cut.jl
#
# Monte-Carlo-Integrationstest:
#   - erzeugt zufällige zusammenhängende Graphen,
#   - behält nur Graphen, auf denen Short laut exaktem Minimax-Orakel
#     vom Startzustand aus gewinnen kann,
#   - spielt dann vollständige Partien:
#         Short = short_strategy
#         Cut   = zufällige neutrale Kante
#   - prüft, dass Short gewinnt.
#
# Dieser Test erzeugt KEINE künstlichen Zwischenpositionen mit beliebigen
# früheren Short-Zügen. Jeder Short-Zug in der History stammt tatsächlich
# aus deiner short_strategy.
#
# Ausführen:
#   julia --project=. test/test_strategy_vs_random_cut.jl
#
# Oder in test/runtests.jl ergänzen:
#   include("test_strategy_vs_random_cut.jl")
#
# Hinweis:
# Das ist ein stochastischer Gegenbeispieltest, kein mathematischer Beweis.
# Mit einem festen Seed sind alle erzeugten Graphen und Cut-Züge reproduzierbar.

using Test
using Random
using ShannonSwitching

const M = ShannonSwitching

# -----------------------------------------------------------------------------
# Konfiguration
# -----------------------------------------------------------------------------

const MASTER_SEED = 20260625

# Größerer, aber noch Minimax-tauglicher Testlauf.
const TARGET_WINNABLE_GRAPHS = 10
const RANDOM_CUT_GAMES_PER_GRAPH = 15

const MIN_VERTICES = 5
const MAX_VERTICES = 7
const MAX_EDGES = 10

const MAX_GENERATION_ATTEMPTS = 50_000

# -----------------------------------------------------------------------------
# Unabhängiges Minimax-Orakel
# -----------------------------------------------------------------------------
#
# Statuskodierung:
#   0 = neutral
#   1 = Short
#   2 = Cut

Spec(n, edges; s=1, t=n) = (
    n = n,
    edges = collect(edges),
    s = s,
    t = t,
)

function connected_in_spec(
    spec,
    statuses::Vector{Int},
    allowed_statuses::Set{Int},
)::Bool
    adjacency = [Int[] for _ in 1:spec.n]

    for (i, (u, v)) in enumerate(spec.edges)
        if statuses[i] in allowed_statuses
            push!(adjacency[u], v)
            push!(adjacency[v], u)
        end
    end

    visited = Set{Int}([spec.s])
    stack = Int[spec.s]

    while !isempty(stack)
        current = pop!(stack)

        current == spec.t && return true

        for neighbor in adjacency[current]
            if !(neighbor in visited)
                push!(visited, neighbor)
                push!(stack, neighbor)
            end
        end
    end

    return false
end

function terminal_winner(spec, statuses::Vector{Int})::Union{Symbol, Nothing}
    # Short gewinnt, sobald seine Kanten allein einen s-t-Weg bilden.
    if connected_in_spec(spec, statuses, Set([1]))
        return :short
    end

    # Cut gewinnt, sobald neutral + Short keinen s-t-Weg mehr enthalten.
    if !connected_in_spec(spec, statuses, Set([0, 1]))
        return :cut
    end

    return nothing
end

function exact_winner(
    spec,
    statuses::Vector{Int},
    player::Symbol,
    memo::Dict,
)::Symbol
    key = (Tuple(statuses), player)

    haskey(memo, key) && return memo[key]

    terminal = terminal_winner(spec, statuses)
    if terminal !== nothing
        memo[key] = terminal
        return terminal
    end

    neutral_edges = findall(==(0), statuses)
    isempty(neutral_edges) && error(
        "Nichtterminaler Zustand ohne neutrale Kante."
    )

    if player === :short
        # Short gewinnt, wenn es mindestens einen Zug gibt, der gewinnt.
        for edge_id in neutral_edges
            next_statuses = copy(statuses)
            next_statuses[edge_id] = 1

            if exact_winner(spec, next_statuses, :cut, memo) === :short
                memo[key] = :short
                return :short
            end
        end

        memo[key] = :cut
        return :cut

    elseif player === :cut
        # Cut gewinnt, wenn es mindestens einen Zug gibt, der Short verlieren lässt.
        for edge_id in neutral_edges
            next_statuses = copy(statuses)
            next_statuses[edge_id] = 2

            if exact_winner(spec, next_statuses, :short, memo) === :cut
                memo[key] = :cut
                return :cut
            end
        end

        memo[key] = :short
        return :short
    end

    error("Unbekannter Spieler: $player")
end

# -----------------------------------------------------------------------------
# Zufällige zusammenhängende Graphen
# -----------------------------------------------------------------------------

function random_connected_spec(
    rng::AbstractRNG;
    min_vertices::Int = MIN_VERTICES,
    max_vertices::Int = MAX_VERTICES,
    max_edges::Int = MAX_EDGES,
)
    n = rand(rng, min_vertices:max_vertices)

    all_edges = [
        (u, v)
        for u in 1:(n - 1)
        for v in (u + 1):n
    ]

    # Zuerst einen zufälligen Spannbaum bauen.
    # Der Startgraph ist dadurch garantiert zusammenhängend.
    order = shuffle(rng, collect(1:n))
    tree_edges = Tuple{Int, Int}[]

    for i in 2:n
        vertex = order[i]
        parent = order[rand(rng, 1:(i - 1))]
        u, v = minmax(vertex, parent)
        push!(tree_edges, (u, v))
    end

    remaining_edges = [
        edge for edge in all_edges
        if !(edge in tree_edges)
    ]
    shuffle!(rng, remaining_edges)

    edge_count = rand(
        rng,
        length(tree_edges):min(max_edges, length(all_edges)),
    )

    extra_count = edge_count - length(tree_edges)
    edges = vcat(tree_edges, remaining_edges[1:extra_count])

    # Verschiedene Kantenreihenfolgen testen auch first(...)-Abhängigkeiten.
    shuffle!(rng, edges)

    return Spec(n, edges; s=1, t=n)
end

# -----------------------------------------------------------------------------
# Aufbau echter Spielzustände und Partiensimulation
# -----------------------------------------------------------------------------

function new_state_from_spec(spec)::M.GameState
    vertices = [M.Vertex(i) for i in 1:spec.n]

    edges = M.Edge[
        M.Edge(i, vertices[u], vertices[v], 0.0, :neutral)
        for (i, (u, v)) in enumerate(spec.edges)
    ]

    graph = M.GameGraph(
        vertices,
        edges,
        vertices[spec.s],
        vertices[spec.t],
    )

    return M.new_game(graph)
end

function state_status_codes(state::M.GameState)::Vector{Int}
    return [
        edge.state === :neutral ? 0 :
        edge.state === :short ? 1 :
        edge.state === :cut ? 2 :
        error("Unbekannter Kantenstatus: $(edge.state)")
        for edge in state.graph.edges
    ]
end

function history_as_text(state::M.GameState)::String
    isempty(state.history) && return "[]"

    parts = String[]

    for (index, (player, edge)) in enumerate(state.history)
        prefix = player === :short ? "S" : "C"

        push!(
            parts,
            "$(index). $(prefix):e$(edge.id)=($(edge.u.id),$(edge.v.id))",
        )
    end

    return join(parts, " -> ")
end


# -----------------------------------------------------------------------------
# Debug-Ausgabe der internen Strategie-Zwischenschritte
# -----------------------------------------------------------------------------

function debug_edge_text(edge::M.Edge)::String
    return "e$(edge.id)=($(edge.u.id),$(edge.v.id)) [$(edge.state)]"
end

function debug_edges_text(edges)::String
    edges === nothing && return "—"

    ordered = sort!(collect(edges); by = edge -> edge.id)
    isempty(ordered) && return "∅"

    return join(
        [debug_edge_text(edge) for edge in ordered],
        ", ",
    )
end

function debug_vertices_text(U)::String
    U === nothing && return "—"
    return "{" * join(sort!(collect(U)), ", ") * "}"
end

"""
Erzeugt denselben internen Zwischenstand wie short_strategy, ohne den
Spielzustand zu verändern. Alle Daten werden sofort als Strings gespeichert,
damit spätere make_move!-Aufrufe die Debug-Ausgabe nicht verfälschen.
"""
function short_debug_snapshot(state::M.GameState)
    moves = M.valid_moves(state)
    history_text = history_as_text(state)

    # Gleiche virtuelle Wiederherstellung der letzten Cut-Kante
    # wie in short_strategy.
    if isempty(state.history)
        e_virtual = M.Edge(-1, state.graph.s, state.graph.t, 0.0, :neutral)
    else
        last_cut = nothing

        for (player, edge) in Iterators.reverse(state.history)
            if player === :cut
                last_cut = edge
                break
            end
        end

        if last_cut === nothing
            return (
                history = history_text,
                legal_moves = debug_edges_text(moves),
                virtual_cut = "—",
                working_edges = "—",
                s_component_edges = "—",
                tree_status = "Keine Cut-Kante in der History gefunden.",
                At_before_U = "—",
                Bt_before_U = "—",
                U = "—",
                At_after_U = "—",
                Bt_after_U = "—",
                shared_neutral_after_U = "—",
            )
        end

        e_virtual = M.Edge(
            last_cut.id,
            last_cut.u,
            last_cut.v,
            last_cut.weight,
            :neutral,
        )
    end

    working_edges = [
        edge for edge in state.graph.edges
        if edge.state !== :cut
    ]
    push!(working_edges, e_virtual)

    G_work = M.GameGraph(
        state.graph.vertices,
        working_edges,
        state.graph.s,
        state.graph.t,
    )

    G_s = M.s_component_graph(G_work)

    base = (
        history = history_text,
        legal_moves = debug_edges_text(moves),
        virtual_cut = debug_edge_text(e_virtual),
        working_edges = debug_edges_text(working_edges),
        s_component_edges = G_s === nothing ? "—" : debug_edges_text(G_s.edges),
        tree_status = "",
        At_before_U = "—",
        Bt_before_U = "—",
        U = "—",
        At_after_U = "—",
        Bt_after_U = "—",
        shared_neutral_after_U = "—",
    )

    G_s === nothing && return merge(
        base,
        (tree_status = "s_component_graph(G_work) == nothing",),
    )

    trees = try
        M.create_short_trees(G_s)
    catch err
        return merge(
            base,
            (
                tree_status =
                    "create_short_trees warf einen Fehler: " *
                    sprint(showerror, err),
            ),
        )
    end

    trees === nothing && return merge(
        base,
        (tree_status = "create_short_trees(G_s) == nothing",),
    )

    At, Bt = trees
    base = merge(
        base,
        (
            tree_status = "Bäume konstruiert",
            At_before_U = debug_edges_text(At),
            Bt_before_U = debug_edges_text(Bt),
        ),
    )

    U = try
        M.find_U(
            At,
            Bt,
            M.Edge(-2, state.graph.s, state.graph.t, 0.0, :neutral),
        )
    catch err
        return merge(
            base,
            (
                tree_status =
                    "find_U warf einen Fehler: " *
                    sprint(showerror, err),
            ),
        )
    end

    U === nothing && return merge(
        base,
        (tree_status = "find_U(...) == nothing",),
    )

    At_U = M.restrict_to_U(U, At)
    Bt_U = M.restrict_to_U(U, Bt)

    shared_neutral = M.Edge[
        edge for edge in intersect(At_U, Bt_U)
        if edge.state === :neutral
    ]

    return merge(
        base,
        (
            tree_status = "ok",
            U = debug_vertices_text(U),
            At_after_U = debug_edges_text(At_U),
            Bt_after_U = debug_edges_text(Bt_U),
            shared_neutral_after_U = debug_edges_text(shared_neutral),
        ),
    )
end

function print_short_debug_steps(debug_steps)
    isempty(debug_steps) && return

    println(stderr)
    println(stderr, "-"^88)
    println(stderr, "DEBUG: U, At und Bt vor JEDEM Short-Zug")
    println(stderr, "-"^88)

    for (step_number, step) in enumerate(debug_steps)
        println(stderr, "\nShort-Schritt #", step_number)
        println(stderr, "History davor: ", step.history)
        println(stderr, "Von short_strategy gewählt: ", step.chosen_move)
        println(stderr, "Legale Züge: ", step.legal_moves)
        println(stderr, "Virtuell wiederhergestellte Cut-Kante: ", step.virtual_cut)
        println(stderr, "Arbeitsgraph G_: ", step.working_edges)
        println(stderr, "s-Komponente von G_: ", step.s_component_edges)
        println(stderr, "Status: ", step.tree_status)
        println(stderr, "At vor U: ", step.At_before_U)
        println(stderr, "Bt vor U: ", step.Bt_before_U)
        println(stderr, "U: ", step.U)
        println(stderr, "At nach U: ", step.At_after_U)
        println(stderr, "Bt nach U: ", step.Bt_after_U)
        println(
            stderr,
            "Gemeinsame neutrale Kanten nach U: ",
            step.shared_neutral_after_U,
        )
    end

    println(stderr, "-"^88)
end


function print_playthrough_failure(
    spec,
    state::M.GameState,
    graph_number::Int,
    trial_number::Int,
    trial_seed,
    reason::String,
    debug_steps,
)
    println(stderr)
    println(stderr, "="^88)
    println(stderr, "FEHLER: SHORT-STRATEGIE GEGEN ZUFÄLLIGEN CUT")
    println(stderr, "="^88)
    println(stderr, "Grund: ", reason)
    println(stderr, "Graph #: ", graph_number)
    println(stderr, "Trial #: ", trial_number)
    println(stderr, "Trial-Seed: ", trial_seed)
    println(
        stderr,
        "spec = Spec(",
        spec.n,
        ", ",
        repr(spec.edges),
        "; s=",
        spec.s,
        ", t=",
        spec.t,
        ")",
    )
    println(stderr, "Endstatus-Codes: ", repr(state_status_codes(state)))
    println(stderr, "History: ", history_as_text(state))
    println(stderr)

    for edge in state.graph.edges
        println(
            stderr,
            "  e", edge.id,
            " = (", edge.u.id, ", ", edge.v.id, ")",
            " | ", edge.state,
        )
    end

    print_short_debug_steps(debug_steps)

    println(stderr, "="^88)
    println(stderr)
end

"""
Spielt genau eine echte Partie.

Short wird bei jedem eigenen Zug über `short_strategy` gewählt.
Cut wählt bei jedem eigenen Zug eine zufällige aktuell neutrale Kante.

Die Funktion korrigiert NICHT die Wahl von short_strategy. Falls die Strategie
eine nicht-legale Kanten-ID zurückgibt, wird das explizit als Fehler gemeldet.
"""
function play_short_vs_random_cut(
    spec,
    rng::AbstractRNG,
)
    state = new_state_from_spec(spec)
    debug_steps = Any[]

    while state.winner === nothing
        moves = M.valid_moves(state)

        # check_winner/make_move! sollten bei terminalem Zustand bereits winner
        # gesetzt haben. Diese Absicherung hilft bei Inkonsistenzen.
        if isempty(moves)
            winner = M.check_winner(state)
            return (
                winner = winner,
                state = state,
                reason = "Keine neutralen Kanten, aber winner war vorher nothing.",
                debug_steps = debug_steps,
            )
        end

        if state.current_player === :short
            before_states = [edge.state for edge in state.graph.edges]

            snapshot = try
                short_debug_snapshot(state)
            catch err
                (
                    history = history_as_text(state),
                    legal_moves = debug_edges_text(moves),
                    virtual_cut = "—",
                    working_edges = "—",
                    s_component_edges = "—",
                    tree_status =
                        "Debug-Snapshot warf einen Fehler: " *
                        sprint(showerror, err),
                    At_before_U = "—",
                    Bt_before_U = "—",
                    U = "—",
                    At_after_U = "—",
                    Bt_after_U = "—",
                    shared_neutral_after_U = "—",
                )
            end

            suggested_move = try
                M.short_strategy(state)
            catch err
                push!(
                    debug_steps,
                    merge(
                        snapshot,
                        (
                            chosen_move = "short_strategy FEHLER: " *
                                sprint(showerror, err),
                        ),
                    ),
                )

                return (
                    winner = :cut,
                    state = state,
                    reason =
                        "short_strategy warf einen Fehler: " *
                        sprint(showerror, err),
                    debug_steps = debug_steps,
                )
            end

            chosen_move_text = suggested_move isa M.Edge ?
                debug_edge_text(suggested_move) :
                repr(suggested_move)

            push!(
                debug_steps,
                merge(snapshot, (chosen_move = chosen_move_text,)),
            )

            suggested_move isa M.Edge || return (
                winner = :cut,
                state = state,
                reason = "short_strategy gab keine Edge zurück.",
                debug_steps = debug_steps,
            )

            legal_ids = Set(edge.id for edge in moves)

            suggested_move.id in legal_ids || return (
                winner = :cut,
                state = state,
                reason = "short_strategy gab eine nicht-legale Kanten-ID zurück: e$(suggested_move.id).",
                debug_steps = debug_steps,
            )

            # Die Strategie darf den Eingabezustand nicht selbst verändern.
            [edge.state for edge in state.graph.edges] == before_states || return (
                winner = :cut,
                state = state,
                reason = "short_strategy hat den Spielzustand selbst mutiert.",
                debug_steps = debug_steps,
            )

            # Immer das echte Edge-Objekt aus dem aktuellen State verwenden.
            # So bleibt die Simulation robust, falls intern ein Klon mit
            # derselben ID zurückgegeben wurde.
            actual_move = only([
                edge for edge in moves
                if edge.id == suggested_move.id
            ])

            M.make_move!(state, actual_move)

        elseif state.current_player === :cut
            cut_move = rand(rng, moves)
            M.make_move!(state, cut_move)

        else
            return (
                winner = :cut,
                state = state,
                reason = "Unbekannter current_player: $(state.current_player)",
                debug_steps = debug_steps,
            )
        end
    end

    return (
        winner = state.winner,
        state = state,
        reason = "",
        debug_steps = debug_steps,
    )
end

# -----------------------------------------------------------------------------
# Test
# -----------------------------------------------------------------------------

@testset "Short-Strategie gegen zufälligen Cut – vollständige Partien" begin
    master_rng = MersenneTwister(MASTER_SEED)

    accepted_graphs = 0
    generation_attempts = 0
    total_games = 0

    while accepted_graphs < TARGET_WINNABLE_GRAPHS &&
          generation_attempts < MAX_GENERATION_ATTEMPTS

        generation_attempts += 1

        spec = random_connected_spec(master_rng)
        initial_statuses = fill(0, length(spec.edges))
        minimax_memo = Dict()

        # Nur Graphen testen, auf denen Short in der Startposition laut
        # unabhängigem exakten Minimax-Orakel eine Gewinnstrategie hat.
        exact_winner(
            spec,
            initial_statuses,
            :short,
            minimax_memo,
        ) === :short || continue

        accepted_graphs += 1

        @testset "Gewinngraph #$accepted_graphs | n=$(spec.n), m=$(length(spec.edges))" begin
            for trial in 1:RANDOM_CUT_GAMES_PER_GRAPH
                # Eigener Seed pro Partie: Jeder Fehler kann isoliert
                # reproduziert werden.
                trial_seed = rand(master_rng, UInt)
                trial_rng = MersenneTwister(trial_seed)

                result = play_short_vs_random_cut(spec, trial_rng)
                total_games += 1

                if result.winner !== :short
                    print_playthrough_failure(
                        spec,
                        result.state,
                        accepted_graphs,
                        trial,
                        trial_seed,
                        result.reason == "" ?
                            "Cut gewann die vollständige Partie." :
                            result.reason,
                        result.debug_steps,
                    )
                end

                @test result.winner === :short
            end
        end
    end

    println(
        "\nVollständige-Partien-Test: ",
        accepted_graphs,
        " Minimax-gewinnbare Graphen akzeptiert; ",
        total_games,
        " Partien gespielt.",
    )

    @test accepted_graphs == TARGET_WINNABLE_GRAPHS
end
