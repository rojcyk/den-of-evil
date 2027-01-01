# Section 14 · NPCs, merchants and quests

[Design decisions](../docs/npcs-and-quests.md) · [Roadmap](index.md) · [Progression and loot](sections-12-13.md)

Start with [25.1 · Villager identity](025-villagers/step-1.md). [18.1](018-discoveries/step-1.md) and [21.1](021-health-and-damage/step-1.md) already supply interactions and health. Use the existing [shared rules](index.md#shared-rules). Test current-build saves. Keep named quest stories outside these builds.

## Implementation order

| Design | Build and proof |
| --- | --- |
| 14.1 · Relationship and unlocks | [25.1–4](025-villagers/index.md) separates attitude, hidden trust and completed deeds. [34.1](034-abilities/step-1.md) uses each route to teach a skill. |
| 14.2 · Provocation | [30.1](030-encounters/step-1.md) adds explicit Attack targeting, immediate hostility and closure of interrupted services. [30.2](030-encounters/step-2.md) makes the victim respond. |
| 14.3 · Death | [30.1](030-encounters/step-1.md) owns permanent death. [35.5](035-trade/step-5.md) transfers remaining stock and [37.2](037-quests/step-2.md) fails dependent quests. Both use the same final outcome. |
| 14.4 · Dialogue | [25.4](025-villagers/step-4.md) approaches moving NPCs and holds only the participant still. [35.2](035-trade/step-2.md) opens actual trading. |
| 14.5 · Stock | [26.6](026-dungeon-lifecycle/step-6.md) records first visits. [26.4](026-dungeon-lifecycle/step-4.md) and [32.1](032-death/step-1.md) preserve qualification through escape and dungeon death. [35.3](035-trade/step-3.md) refreshes living merchants only. |
| 14.6 · Buyback and gambling | [35.2–5](035-trade/index.md) tests exact copies, expiry on real restock, basic-looking gambling offers and stock recovered on death. |
| 14.7–14.8 · Journal and objectives | [37.1](037-quests/step-1.md) distinguishes clues from commitments and recorded events from current possession. |
| 14.9 · Required NPCs | [37.2](037-quests/step-2.md) tests permanent failure before an offer, while active and during delivery. Completed outcomes survive. |
| 14.10–14.11 · Quest items and rewards | [37.3](037-quests/step-3.md) combines delivery, rewards and changes to Ashwick. A direct lesson applies immediately. An unread book is still inventory. |
| 14.12 · Story scope | [37.4](037-quests/step-4.md) verifies the whole journey with a generic test objective. The Missing Bell remains in the [quest backlog](../docs/dungeon.md#quest-todo). |

## Integration checks

**Service changes during approach.** A character qualifies by deed and reputation at the same time. Show one action. Start it, then cause hostility before commitment. The action must cancel without consuming the item, awarding a lesson or starting an attack. Reopening dialogue cannot increase reputation again.

**Stock and buyback.** Visit floors 1 and 2, then return and sell a sword. Revisit both and use a waypoint home. The same merchant still offers the sword for the original sale price. On the first visit to floor 3, die underground. Refresh once and expire the sword. Restore twice during grave arrival. Neither action runs again.

**Death before restock.** Repeat the sale and kill the seller while the sword is in buyback. Retain the proceeds. Transfer that exact sword, all other finite copies and the configured supply bundle once. A blocked landing tile, more items than one bag can hold and an interrupted save must not cause another roll, duplicate or loss. Keep unlimited purchasing funds out of the loot.

**Permanent consequences.** Retire a run after a named villager dies. The villager stays dead. Required unfinished quests stay failed. Unrelated quests remain available. Verify the campaign continues after every merchant dies with no replacement shop or guaranteed supplies. Keep the floor 50 challenge as an idea.

**Balance observations.** Selling before killing a merchant is intended. Keep the proceeds and recover the same finite copy at the permanent cost of that merchant. A scroll closes the run, but refresh still depends on a new visit that trip. Refresh changes offers and expires buyback. It grants no cash or free items. Measure identification costs, capacity, sale proceeds and time spent returning together.
