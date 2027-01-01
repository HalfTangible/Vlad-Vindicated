# Vlad Vindicated

A small Godot 4 settlement-management prototype. Open `project.godot` in Godot 4.7 or later and run the main scene.

## Settlements

The map has two Christian villages and one larger Christian town. Villages have two building slots, towns three, and cities four. All slots start empty. The Mountain Village has iron veins, which permit mine construction; other prototype buildings can be constructed in any settlement. Each settlement owns its own population, workforce, inventory, militia, soldiers, construction projects, and completed buildings.

Settlements, building types, caravans, militia, and soldiers are reusable Godot scenes. Main assembles instances of `scenes/settlements/Village.tscn` and `Town.tscn`; buildings are instances of their own scenes under each settlement. Each settlement has its own caravan deployment controls and inventory of available empty caravans. Deploying creates a `scenes/units/Caravan.tscn` unit when needed, or reuses an empty caravan already at that settlement. The caravan carries its own cargo and travel state. Militia and trained soldiers are likewise instantiated from unit scenes. Instances keep independent state.

## Supply chain and controls

- Each settlement's building-slot controls list compatible building types. Select a building and press **Construct** to assign it to that empty slot. Construction takes eight seconds and reserves two available residents as workers; those residents return to the available population when work completes. A running project occupies its slot until completion.
- The Iron Mine is available only where the settlement has the `iron_veins` location feature. Other construction choices are the Smelter, Blacksmithy, and Barracks. Multiple instances remain independent. Production, mining, and soldier training become available only after the corresponding building has been constructed.
- In the Mountain Village, use **Assign 1 miner** to convert one available villager into a miner, or **Return 1 miner to population** to reverse it. Every active miner produces one iron ore every four seconds.
- In a settlement's **Caravans** controls, choose a destination, cargo item, and amount, then press **Deploy Caravan**. The shipment is manual; there are no persistent routes or automatic dispatch.
- Deploying deducts cargo immediately and sends a loaded caravan one-way to the destination. On arrival, it transfers its cargo into that settlement's inventory and becomes an empty, available caravan there. A later shipment from that settlement reuses the same unit; in-transit caravans cannot be dispatched again.
- For the supply chain demonstration, send five iron ore from the Mountain Village to the Ironworks Town. The town smelts five ore into one ingot, then the blacksmithy forges one ingot into one iron kit. Send iron kits from town to the River Village to supply soldier training.
- Every settlement can raise one militia by spending five population. At the River Village barracks, train one militia into a soldier by committing one delivered iron kit. Soldier training takes six seconds.
- Raise militia and operate buildings through the right-side settlement controls. Resource stores, populations, workforces, building jobs, and caravan journeys are displayed there.

Production assumptions for this prototype: construction takes eight seconds and reserves two workers; smelting takes five seconds per batch; blacksmithing takes six seconds per kit; caravan travel takes six seconds one-way. There are no merchants, guards, combat, or soldier movement yet.
