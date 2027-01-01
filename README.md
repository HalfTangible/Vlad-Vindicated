# Vlad Vindicated

A small Redot settlement-management prototype. Open `project.godot` in Redot and run the main scene.

## Settlements

The map has two Christian villages and one larger Christian town. Villages have two building slots, towns three, and cities four. All slots start empty. The Mountain Village has iron veins, which permit mine construction; other prototype buildings can be constructed in any settlement. Each settlement owns its own population, workforce, inventory, militia, soldiers, construction projects, and completed buildings.

Settlements, building types, caravans, militia, and soldiers are reusable Redot scenes. Main assembles instances of `scenes/settlements/Village.tscn` and `Town.tscn`; buildings are instances of their own scenes under each settlement. Each settlement has its own caravan deployment controls and inventory of available empty caravans. Deploying creates a `scenes/units/Caravan.tscn` unit when needed, or reuses an empty caravan already at that settlement. The caravan carries its own cargo, crew, and travel state. Militia and trained soldiers are likewise instantiated from unit scenes. Instances keep independent state.

## Population and workers

Civilian population is conserved when people change jobs. Free population equals total civilians minus construction workers, minus workers assigned to buildings, minus anyone away with a caravan.

- Construction reserves two available residents for eight seconds. Those residents return to the free population when the project completes or is canceled.
- Every completed building has its own worker crew. Assign or remove workers on that specific building. A building needs its minimum staff (`workers_required`) before it will operate, and it cannot take more than its maximum capacity. Extra assigned workers speed up recipe production and soldier training. Mines produce one iron ore every four seconds for each assigned miner.
- Current staffing: Iron Mine 1–8, Smelter 1–4, Blacksmithy 1–3, Barracks 1–4.
- Demolishing a completed building frees its slot, returns assigned workers to the free population, refunds inputs from unfinished production, and aborts barracks training by returning the militia and iron kit.
- Raising militia still converts five free civilians into one militia unit.

## Supply chain and controls

- Each settlement's building-slot controls list compatible building types. Select a building and press **Construct** to assign it to that empty slot. A running project occupies its slot until completion or cancellation.
- The Iron Mine is available only where the settlement has the `iron_veins` location feature. Other construction choices are the Smelter, Blacksmithy, and Barracks. Multiple instances remain independent, including duplicate barracks or mines in the same settlement. Production, mining, and soldier training become available only after the corresponding building has been constructed and staffed.
- In a settlement's **Caravans** controls, choose a destination, cargo item, and amount, then press **Deploy Caravan**. The shipment is manual; there are no persistent routes or automatic dispatch.
- Deploying deducts cargo immediately, takes one free resident as a trader, and sends a loaded caravan one-way to the destination. On arrival, it transfers its cargo into that settlement's inventory, the trader joins the destination population, and the empty caravan stays there for reuse. A later shipment from that settlement needs another free trader. In-transit caravans cannot be dispatched again. Guard escorts are not implemented yet; caravans already carry a trader count and a reserved guard count so escorts can be added later.
- For the supply chain demonstration, staff a mine, send five iron ore from the Mountain Village to the Ironworks Town, then staff a smelter and blacksmithy. The town smelts five ore into one ingot, then the blacksmithy forges one ingot into one iron kit. Send iron kits from town to the River Village to supply soldier training.
- Every settlement can raise one militia by spending five population. At a staffed River Village barracks, train one militia into a soldier by committing one delivered iron kit. Soldier training takes six seconds at minimum staff.
- Raise militia and operate buildings through the right-side settlement controls. Resource stores, populations, workforces, building jobs, and caravan journeys are displayed there.

Production assumptions for this prototype: construction takes eight seconds and reserves two workers; smelting takes five seconds per batch at minimum staff; blacksmithing takes six seconds per kit at minimum staff; caravan travel takes six seconds one-way. There are no merchants beyond the traveling trader, no guards, combat, or soldier movement yet.
