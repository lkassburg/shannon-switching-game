# Shannon Switching Game

Ein in Julia entwickeltes Studienprojekt mit grafischer Oberfläche für das Shannon Switching Game. Das Projekt entstand als Teamarbeit; mein Schwerpunkt war die grafische Oberfläche und ihre Anbindung an die Spiellogik.

## Installation und Start

Getestet mit Julia 1.12.6. Im heruntergeladenen Projektordner ein Terminal öffnen und die benötigten Pakete installieren:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

Anschließend Julia mit der Projektumgebung starten:

```sh
julia --project=.
```

Am Julia-Prompt (`julia>`) eingeben:

```julia
using ShannonSwitching
ShannonSwitching.run_game()
```

Die Julia-Sitzung während des Spielens geöffnet lassen. Der Standardstart erzeugt einen ungewichteten Graphen. „Computer Short“ aktiviert den Short-Computergegner; Cut wird von einem Menschen gespielt. „Computer Cut“ ist derzeit nicht implementiert und muss ausgeschaltet bleiben.

## Projektdateien

- `src/`: Spiellogik, Oberfläche und Strategien.
- `test/`: die beiden ausgewählten, erfolgreich ausgeführten Testdateien.
- `Project.toml`: Projektmetadaten und direkte Paketabhängigkeiten.
- `Manifest.toml`: die konkreten Paketversionen der getesteten Umgebung.
- `.gitignore`: Regeln zum Ignorieren lokaler Verwaltungs- und Editor-Dateien bei der Arbeit mit Git.

## Tests

Die Tests wurden von meinen Teammitgliedern mithilfe generativer KI erstellt. Die beiden enthaltenen Testdateien wurden in der für dieses Repository vorbereiteten Fassung separat erfolgreich ausgeführt (Julia 1.12.6).

- `test/runtests_alt.jl`: 19 Prüfungen zu Graphenerzeugung, Spielzustand, legalen Zügen, Zugausführung und Gewinnerkennung.
- `test/runtestscopy3.jl`: 150 vollständige Partien der ungewichteten Short-Strategie gegen zufällige Cut-Züge auf zehn kleinen, laut separater Minimax-Berechnung für Short gewinnbaren Startgraphen; insgesamt 151 erfolgreiche Prüfungen. Dies ist kein Beweis allgemeiner Optimalität.

Ausführen im Projektverzeichnis, jeweils als separater Prozess:

```sh
julia --project=. test/runtests_alt.jl
julia --project=. test/runtestscopy3.jl
```

## Autoren

Darius Hartig, Elias Hartig und Lennart Kaßburg.
