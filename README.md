# Shannon Switching Game

A team project written in Julia for the Computer-Oriented Mathematics course at TU Berlin, featuring a graphical interface, a classical Short strategy and our own heuristics for weighted graphs.

## Game

Short and Cut take turns choosing a neutral edge in an undirected graph. Short moves first and claims edges to connect the vertices `s` and `t`. Cut removes edges and wins as soon as no connection is possible.

## Strategies

- **Unweighted:** The Short strategy uses two spanning trees and exchanges tree edges to select moves.
- **Weighted:** Our team's heuristics combine the tree structure with an assessment of path costs, edges already claimed by Short and the effects of possible Cut moves. Strategies for both Short and Cut are included in the source code.

## My contribution

My main contribution was developing the graphical interface with **Gtk4 and Cairo** and connecting it to the game logic:

- Drawing the graph with edge states and weights.
- Detecting clicked edges and processing human moves.
- Updating the game status and winner display and implementing the reset function.
- Connecting the unweighted Short strategy as a computer opponent.

The `docs` folder contains a screenshot of the weighted game's interface.

## Installation and launch

Julia must be installed. This version was tested with **Julia 1.12.6**.

Download or clone the repository, then open a terminal in the project folder containing `Project.toml` and `Manifest.toml`.

Start Julia with the project environment:

```sh
julia --project=.
```

At the Julia prompt, install the required packages. This is particularly important when running the project for the first time:

```julia
import Pkg
Pkg.instantiate()
```

Then load the module and open the game window:

```julia
using ShannonSwitching
ShannonSwitching.run_game()
```

Keep the Julia session open while playing. `Project.toml` lists the required packages. `Manifest.toml` records the exact package versions of the tested environment.

## Controls and current functionality

For the default weighted game, leave both computer options switched off. Computer Short currently ignores edge weights.

- **Click an edge:** Make a human move on a neutral edge.
- **Computer Short:** Enable the unweighted Short computer opponent. Moves are selected automatically on Short's turn.
- **Reset:** Start a new game on a weighted random graph.
- **Computer Cut:** The checkbox is present but is not connected to a computer opponent. Leave it switched off to allow human Cut moves.

The default launch uses a weighted graph. To start a weighted game for two human players, enter the following at the Julia prompt:

```julia
ShannonSwitching.run_game(
    ShannonSwitching.new_game(
        ShannonSwitching.random_graph(15, 40; weighted=true)
    )
)
```

Leave both computer options switched off for this setup. The GUI always calls `short_strategy` for Computer Short, so it does not take edge weights into account. The weighted strategy `weighted_short` is not connected to the GUI. Reset generates another weighted graph.

## Project structure

| File or folder | Contents |
| --- | --- |
| `src/ShannonSwitching.jl` | Module definition and inclusion of project components |
| `src/game.jl` | Data structures, graph generation, moves and winner detection |
| `src/gui.jl` | Graphical interface and handling of user input |
| `src/unweighted_short_strategy_v2.jl` | Classical Short strategy and shared graph helper functions |
| `src/weighted_short_strategy.jl` | Path evaluation and weighted strategies |
| `test/` | Tests of the game logic and complete games using the Short strategy |
| `Project.toml` | Project metadata and direct package dependencies |
| `Manifest.toml` | Exact package dependency versions |
| `.gitignore` | Rules for local system and editor files |

## Tests

The tests were created with the help of AI. All tests in both files passed when run with Julia 1.12.6.

`test/runtests_alt.jl` checks graph generation, edge weights, the initial game state, legal moves, state changes after a move and winner detection. The file contains 19 checks.

`test/runtestscopy3.jl` runs 150 complete games of the unweighted Short strategy against random Cut moves on ten small graphs. A separate minimax calculation first checks whether Short can win on each starting graph. The file contains 151 checks in total. The random trials use a fixed seed for reproducibility.

These full-game tests cover specific cases and do not establish general optimality. They do not test the weighted strategies.

After installing the packages, run the following commands in a regular terminal from the project folder. Each command starts a separate Julia process:

```sh
julia --project=. test/runtests_alt.jl
julia --project=. test/runtestscopy3.jl
```

## Authors

Darius Hartig, Elias Hartig and Lennart Kaßburg.
