# PCB designer (Godot 4)

An interactive 2D Printed Circuit Board (PCB) and electronic schematic design simulator built with **Godot 4**. Design circuits, route traces with a 45-degree directional A* pathfinder, switch seamlessly between PCB and Schematic views, and test real-time electrical behavior—including LED brightness scaling, capacitor charge/discharge curves, component burnout, and live multimeter probing.

---

## Download & Play

You can download and see the instructions add: https://github.com/kankern69-max/game-godot/releases/tag/v1.0.0

---

## Features

* **Directional A\* traces:** Routes traces using A* algorithm (`DirectionalAStar`) so they don't overlap and short circuit.
* **Real-Time Nodal Circuit Solver:** Uses Union-Find net grouping and Gaussian elimination with partial pivoting to solve voltages and currents across series, parallel, and mixed circuits.
* **Reactive & Non-Linear Components:** Simulates forward-voltage thresholds on diodes/LEDs (with proportional brightness dimming) and time-stepped exponential RC charging/discharging on capacitors.
* **Dual View Modes (`F5`):** Toggle between **PCB Layout View** (with ratsnest airwires) and **Schematic View** (with standard symbols, junction dots, and designator labels).
* **Built-in Multimeter:** Probe any pin or trace to inspect live node voltages.

--- 

## Controls

| Input | Context | Action |
| :--- | :--- | :--- |
| **Right-Click & Drag** | Anywhere on board | Draw and place a new trace (45° A* routing in PCB view, orthogonal 90° routing in Schematic view) |
| **Right-Click** | Placing a component | Cancel component placement and deselect the active component |
| **Left-Click** | Placing a component | Place the component onto the board |
| **Left-Click** | On a component or trace | Select the component or trace, or toggle a switch/push-button on and off |
| **Left-Click & Drag** | On a component or trace | Move the selected component to a new grid cell, or drag a trace to reroute its waypoints |
| **`R`** | Ghost, selected, or hovered component | Rotate the component by 90° |
| **`Delete` / `Backspace`** | Selected component or trace | Delete the currently selected component or trace |
| **`F5`** | Anywhere | Toggle between **PCB Layout View** and **Schematic View** |
