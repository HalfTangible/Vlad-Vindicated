# Vlad Vindicated

A small, runnable Godot 4 prototype for managing Vlad Dracul's Wallachian village and its crossing with an Ottoman-controlled town. Open `project.godot` in Godot 4 or run the project directly.

## Prototype

The map is a top-down 3D scene with simple block settlements, a river, and a bridge. The Wallachian village starts with 120 Christians and 20 Turks; the Ottoman town starts with 110 Turks and 15 Christians. The Ottoman settlement is NPC-controlled. The interface shows both populations and lets the player manage only the Wallachian smith and recruitment.

- A smithing job reserves the chosen number of Christian villagers until it completes; the workers then return to the available population and are not consumed. A kit uses 1 iron and takes 8 seconds, with at least 2 workers.
- The Wallachian village starts with 4 iron. Deliver iron to the local blacksmith for manual production. Kit automation pulls iron from the village stores and keeps forging whenever the selected workers and iron are available.
- Set the minimum Wallachian garrison size in the horizontal control and choose its culture. Recruitment automatically fills the minimum, counting completed and in-training units so the minimum orders do not overshoot. Use **Queue Additional Unit** to enqueue extra recruits beyond the minimum; each click captures the currently selected culture. Both queues wait for available population and a finished kit, then train sequentially.
- Starting training spends 5 people and reserves 1 kit; training takes 10 seconds, and the unit joins the tracked roster only when training completes. Each completed unit has its own **Deploy** button; deployed soldiers appear as red capsules in spaced positions outside the Wallachian Village.
- Left-click **Forge 1 kit** to start one manual job; right-click that button to toggle automatic kit production. Kit production and recruitment run independently, so each kit is consumed exactly once when training starts.

## Run

Open `project.godot` with Godot 4.7 or later, then press **F6/F5** (or run the project from the editor).
