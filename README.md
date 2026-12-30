# PCB designer (Godot 4)

An interactive 2D Printed Circuit Board (PCB) and electronic schematic design simulator built in **Godot 4**. You can draw a circuit, route the traces with a 45° A* pathfinder, switch between PCB and Schematic view (`F5`), and test how it actually runs complete with LED brightness dimming, capacitor charging/discharging, and a live multimeter.

---

## Download & Play

You can download and see the instructions at: **[v1.0.0 release page](https://github.com/kankern69-max/game-godot/releases/tag/v1.0.0)**, unzip it, and run the executable.

---

## Features

* **Directional A\* traces:** Routes traces using A* algorithm (`DirectionalAStar`) so they don't overlap and short circuit.

* **Live circuit solver:** Groups connected pins with Union-Find and solves voltages and currents across series, parallel, and mixed circuits.

* **Diodes, LEDs & capacitors:** Handles forward voltage thresholds (LEDs dim/brighten with current) and RC charge/discharge curves over time.

* **PCB & Schematic views (`F5`):** Flip between the board layout (with ratsnest airwires) and a standard schematic with symbols, junction dots, and labels.

* **Multimeter:** Click any pin or trace to check its live voltage.

* **Career:** Work through the tutorials and the repeatable 2-input diode AND gate contract to earn money and RP for the tech tree.

--- 

## How to Play

### 1. Build the schematic
Press **`F5`** to switch to **Schematic view**, grab your components from the green **Components** tab, and Right-Click & Drag between pins to wire the circuit.

![Schematic View](screenshot_here)

### 2. Lay out the PCB and route traces
Press **`F5`** to jump back to **PCB view**. Place the same parts on the board, follow the thin ratsnest guide lines, and lay copper traces. If two traces need to cross, click the color swatch in the top left corner to switch PCB layers.

![PCB Layout View](screenshot_here)

### 3. Test and probe your circuit
Flip switches with Left-Click to see the circuit run in real time—LEDs light up based on current, and capacitors charge and discharge over time. Use the **Multimeter** to probe any pin or trace and check the live voltage.

![Multimeter](screenshot_here)

### 4. Earn money & unlock new parts
Once your PCB matches your schematic and meets the order requirements, you earn money and Research Points. Open the **Research** menu to unlock new components (like capacitors and diodes).

![Tech Tree](screenshot_here)


## Controls

| Input | Context | Action |
| :--- | :--- | :--- |
| **Right-Click & Drag** | Anywhere on board | Draw a trace |
| **Right-Click** | Placing a component | Cancel placement |
| **Left-Click** | Placing a component | Place the component |
| **Left-Click** | On a component or trace | Select it, or flip a switch/button |
| **Left-Click & Drag** | On a component or trace | Move a component or reroute a trace's waypoints |
| **Left-Click** | Top-left color swatch | Switch copper layer |
| **`R`** | Ghost, selected, or hovered part | Rotate 90° |
| **`Delete` / `Backspace`** | Selected part or trace | Delete it |
| **`F5`** | Anywhere | Switch between PCB and Schematic view |
