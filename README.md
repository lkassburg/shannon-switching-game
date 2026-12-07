# Shannon Switching Game

Julia-Teamprojekt aus Computerorientierter Mathematik an der TU Berlin mit grafischer Oberfläche, einer klassischen Short-Strategie und eigenen Heuristiken für gewichtete Graphen.


## Spiel

Short und Cut wählen abwechselnd eine neutrale Kante in einem ungerichteten Graphen. Short beginnt und sichert Kanten, um die Knoten `s` und `t` zu verbinden. Cut entfernt Kanten und gewinnt, sobald keine Verbindung mehr möglich ist.

## Strategien

- **Ungewichtet:** Die Short-Strategie nutzt zwei Spannbäume und den Austausch von Baumkanten zur Zugauswahl.
- **Gewichtet:** Eigene Teamheuristiken kombinieren die Baumstruktur mit einer Bewertung von Wegkosten, gesicherten Short-Kanten und den Auswirkungen möglicher Cut-Züge. Strategien für Short und Cut sind im Quellcode enthalten.

## Mein Beitrag

Mein Schwerpunkt war die grafische Oberfläche mit **Gtk4 und Cairo** und ihre Anbindung an die Spiellogik:

- Darstellung des Graphen mit Kantenzuständen und Gewichten.
- Erkennung angeklickter Kanten und Verarbeitung menschlicher Spielzüge.
- Aktualisierung von Spielstand und Gewinneranzeige sowie Reset-Funktion.
- Anbindung der ungewichteten Short-Strategie als Computergegner.

Im Ordner `docs` liegt ein Screenshot der Oberfläche des gewichteten Spiels.

## Installation und Start

Voraussetzung ist eine installierte Julia-Version. Die vorliegende Fassung wurde mit **Julia 1.12.6** getestet.

Das Repository herunterladen oder klonen. Anschließend ein Terminal im Projektordner öffnen. In diesem Ordner liegen `Project.toml` und `Manifest.toml`.

Julia mit der Projektumgebung starten:

```sh
julia --project=.
```

Am Julia-Prompt die benötigten Pakete installieren. Das ist insbesondere beim ersten Start erforderlich:

```julia
import Pkg
Pkg.instantiate()
```

Danach das Modul laden und das Spielfenster öffnen:

```julia
using ShannonSwitching
ShannonSwitching.run_game()
```

Die Julia-Sitzung während des Spielens geöffnet lassen. `Project.toml` beschreibt die benötigten Pakete. `Manifest.toml` hält die konkreten Paketversionen der getesteten Umgebung fest.

## Bedienung und aktueller Funktionsumfang

Für das standardmäßig gewichtete Spiel beide Computeroptionen ausgeschaltet lassen. Computer Short berücksichtigt derzeit keine Kantengewichte.

- **Kanten anklicken:** Führt einen menschlichen Zug auf einer neutralen Kante aus.
- **Computer Short:** Aktiviert den ungewichteten Short-Computergegner. Wenn Short am Zug ist, erfolgt die Zugauswahl automatisch.
- **Reset:** Startet eine neue Partie auf einem gewichteten Zufallsgraphen.
- **Computer Cut:** Die Checkbox ist vorhanden, aber nicht mit einem Computergegner verbunden. Sie muss ausgeschaltet bleiben, damit menschliche Cut-Züge möglich sind.

Der Standardstart verwendet einen gewichteten Graphen. Ein gewichtetes Spiel für zwei menschliche Spieler lässt sich am Julia-Prompt so starten:

```julia
ShannonSwitching.run_game(
    ShannonSwitching.new_game(
        ShannonSwitching.random_graph(15, 40; weighted=true)
    )
)
```

Bei diesem Start beide Computeroptionen ausgeschaltet lassen. Die GUI ruft für Computer Short immer `short_strategy` auf und berücksichtigt damit keine Kantengewichte. Die gewichtete Strategie `weighted_short` ist nicht an die GUI angebunden. Reset erzeugt wieder einen gewichteten Graphen.

## Projektstruktur

| Datei oder Ordner | Inhalt |
| --- | --- |
| `src/ShannonSwitching.jl` | Modul und Einbindung der Projektbestandteile |
| `src/game.jl` | Datenstrukturen, Graphenerzeugung, Spielzüge und Gewinnerkennung |
| `src/gui.jl` | Grafische Oberfläche und Verarbeitung von Benutzereingaben |
| `src/unweighted_short_strategy_v2.jl` | Klassische Short-Strategie und gemeinsame Graphenhilfsfunktionen |
| `src/weighted_short_strategy.jl` | Wegbewertung und gewichtete Strategien |
| `test/` | Tests der Spiellogik und vollständiger Partien der Short-Strategie |
| `Project.toml` | Projektmetadaten und direkte Paketabhängigkeiten |
| `Manifest.toml` | Konkrete Versionen der Paketabhängigkeiten |
| `.gitignore` | Regeln für lokale Verwaltungs- und Editor-Dateien |

## Tests

Die Tests wurden mit Hilfe von KI erstellt. Beide Testdateien bestanden im Testlauf mit Julia 1.12.6.

`test/runtests_alt.jl` prüft Graphenerzeugung, Kantengewichte, Initialisierung des Spielzustands, legale Züge, Zustandsänderungen nach einem Zug und die Gewinnerkennung. Die Datei enthält 19 Prüfungen.

`test/runtestscopy3.jl` spielt 150 vollständige Partien der ungewichteten Short-Strategie gegen zufällige Cut-Züge auf zehn kleinen Graphen. Eine separate Minimax-Berechnung prüft vorab, ob Short auf dem jeweiligen Startgraphen gewinnen kann. Die Datei enthält insgesamt 151 Prüfungen. Die Zufallsversuche verwenden einen festen Seed zur Reproduzierbarkeit.

Die Partientests prüfen konkrete Fälle und belegen keine allgemeine Optimalität. Die gewichteten Strategien werden durch diese Partientests nicht geprüft.

Nach der Installation der Pakete im normalen Terminal aus dem Projektordner ausführen. Jeder Befehl startet einen eigenen Julia-Prozess:

```sh
julia --project=. test/runtests_alt.jl
julia --project=. test/runtestscopy3.jl
```

## Autoren

Darius Hartig, Elias Hartig und Lennart Kaßburg.
