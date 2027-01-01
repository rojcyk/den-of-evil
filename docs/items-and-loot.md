# Items, equipment and loot

See the [follow-up steps for existing items and storage](../plan/index.md#changes-to-built-systems) and the [loot and economy handoff](../plan/sections-12-13.md) for upcoming work.

## Item functions

An [item](entities.md#five-entity-categories) can serve several purposes. A ring can grant fire resistance while worn and also be the object of a quest. Picking it up or dropping it preserves those properties.

| Function | What the player can do |
| --- | --- |
| Equippable | Wear or wield the item. Equipment can change attributes or resistances and grant [passives](combat.md#passives-and-effects). |
| Consumable | Use the item for an immediate effect or a temporary or permanent passive. |
| Quest item | Occupies ordinary space. Drop or store it, then carry it for hand-in. [Story objects](npcs-and-quests.md#1410-quest-items-and-loss) are unsellable by default. |
| Key | Operate a matching [lock](interactions.md#keys-and-access). |
| Currency | Spend coins in a trade. |
| Container | Store other items in a bag or pouch. |
| Readable | Read a book, journal or letter. |
| Usable | Use a tool such as a shovel. |
| Crafting supply (deferred) | Supply an ingredient such as iron ore. |

In the world, [Examine](interactions.md#examine-and-discoveries) gives a short description or a discovery. Inspect an item in the **Bag**, **Inventory** or an open container to read its known details. [Identification scrolls](item-generation.md#names-and-identification) are planned.

Unidentified equipment can be sold, but must be identified before equipping it. [Gambling offers](npcs-and-quests.md#146-buyback-and-gambling) hide even rarity until payment. Check [attribute requirements](attributes.md#requirements) when equipping an item. A temporary bonus can improve a character's statistics during play without qualifying them to wear new gear. If a previously equipped item loses eligibility, keep it in its slot and suppress its benefits until eligibility returns.

## Supplies for the descent

In the [V1 dungeon](dungeon.md), the player weighs the value of loot against the supplies needed to go deeper. A [torch](dungeon.md#light-sources) reveals more ground but burns out sooner than a lantern. Preserve the remaining burn time of a partly used light through floor changes and [Save and Exit](dungeon.md#saving-a-descent).

Plan for [scarce potions and recurring expenses](economy.md#1313-supplies-and-prices). Drinking consumes a potion immediately. Recovery is gradual and multiple doses stack. [Bag slots](economy.md#1312-carrying-capacity) let the player equip smaller bags to add backpack space. Personal storage expands separately. No item weight applies.

## Personal storage

Open the [iron-bound chest against the church wall](ashwick.md#personal-stash) to see **Stash** beside **Bag**. The stash belongs to your character and starts with **16 empty slots** in four rows of four. Storage is free. The [cellar chest](ashwick.md#storage-cellar) and [display chests](ashwick.md#asset-map) each keep separate contents.

- Click or tap an item in Bag to deposit it, or in Stash to withdraw it. **Take All** withdraws as much as your backpack can hold.
- Drag to choose a slot. Coins stack to **9,999**. Dragging 37 coins onto a stack of 9,996 moves three and leaves 34 in place. There is no quantity picker. If nothing fits or you release outside the slots, the item stays where it was.
- Walk away or change maps to end access. Choosing another destination on the way cancels the approach. Return to the chest to open Stash again.

Your deposits survive leaving Ashwick and [Save and Exit](settings-and-debug.md#save-and-exit). Even if two swords have the same name, each keeps its own [rolled properties and identification state](item-generation.md#saving-generated-items). Store one and the other stays in your backpack. A stored key must be withdrawn before you can use it.

**Planned dungeon rules.** A new dungeon instance will leave the stash intact. On [death anywhere](dungeon.md#death-and-the-grave), lose backpack contents including carried gold. Keep [equipped items](#equipment-slots), equipped bags and stored belongings. A [Scroll of Escape](dungeon.md#getting-back-to-ashwick) closes the run while preserving carried loot.

In the planned [merchant system](economy.md#1315-stored-gold-and-recovery), purchases in Ashwick can use stored gold directly. Dungeon purchases require carried gold.

## Equipment preview

Choose **M → Previews → Equipment → Anvil**. Select the anvil or tap **Preview equipment**. The traveller approaches the anvil, then play pauses while you dress a separate figure. Choose **Rows** to compare all [117 fitted designs](ashwick.md#equipment-rows).

Each slot has its own dropdown. Mix **Headgear**, **Body**, **Gloves**, **Belt**, **Pants** and **Boots** with a **One-handed** weapon and **Shield**. Choosing **Two-handed** clears both hand slots. Choosing a one-handed weapon or shield clears the two-handed weapon. Scroll the list on a short or narrow screen.

Drag across the figure with the left or middle mouse button, swipe, or use **Turn left** and **Turn right**. Point at the part you want to inspect and scroll the wheel to zoom up to 4×. Changing a piece preserves the rotation and zoom level. **Reset** restores the front view, starting clothes and empty hands. Close with **×** or **Escape**. The selections disappear when you leave the window. They never enter your bag, affect your attributes or get saved.

## Equipment slots

Select the backpack to open two [movable windows](platforms-and-ui.md#bag-and-inventory). **Bag** holds carried items. **Inventory** shows what you wear and wield. Each copy occupies just one place. The silhouettes in the **ten equipment slots** show what fits. Select an empty slot to read its name.

| Slots | What fits |
| --- | --- |
| Head, body, pants, gloves, shoes, amulet | One matching piece each. The belt belongs to the [anvil preview](#equipment-preview). |
| Ring 1 and Ring 2 | Choose either slot. Swapping one leaves the other in place. Two copies of the same Unique can have different rolls and each contributes independently. |
| Main hand and off hand | One weapon with an optional shield, book, talisman or magical focus. A two-handed weapon belongs to the main hand and reserves both hands. Removing it from either hand returns one copy. |

**Equip or replace.** Right-click a piece in Bag or press and hold it on touch, then choose **Equip**. For a ring, compare the two current bonuses and choose **Ring 1** or **Ring 2**. You can also drag from Bag with the mouse or one finger and release on a matching Inventory slot. The highlight shows whether the item type fits. The [equipment check](architecture.md#equipment-commands) runs on release. Let go outside the slots or press Escape to cancel. Inspecting, starting a drag and opening the ring choice all leave the current gear in place.

**Make room.** A replacement returns the displaced piece to the incoming item’s Bag slot. Replacing a sword and shield with a two-handed weapon needs one more free slot. Only the main hand shows the weapon icon. **2H** marks the reserved off hand. To remove an item, select its occupied slot and choose **Unequip**. Either hand returns the same two-handed weapon to one free Bag slot.

**If a change fails**, read the reason. A full Bag, a mismatched slot, an unidentified item or unmet [requirements](attributes.md#requirements) can prevent a change. The traveller’s appearance, every item and all bonuses stay as they were. [Save and Exit](settings-and-debug.md#save-and-exit) preserves each copy’s owner, including inactive gear and a weapon reserving both hands.

There is one [weapon set](progression.md#124-weapons-and-off-hands). Dual wielding and switching between sets are deferred. [Graveyard practice](ashwick.md#graveyard-sword-practice) keeps your outfit and uses its own attack values.

### Smithy gear

On a fresh start in Ashwick, open the [loot bag west of the anvil](ashwick.md#smithy-equipment) at **(11, 4)**. It contains eight fixed pieces. Taking them leaves the bag empty and removes it. Travel and restart preserve your choices.

| Item | Values on this copy |
| --- | --- |
| Iron ring | +15 Strength |
| Iron breastplate | 12 armor. Requires 25 Strength after a reduction of 25. |
| Iron sword | 12–20 damage, 1 attack/s, inherent +5% Damage. Requires 25 Strength. |
| Iron shield | 5 armor |
| Iron longsword | Both hands, 20–30 damage, 0.8 attacks/s. Requires 10 Strength and 10 Dexterity after a reduction of 5 Dexterity. |
| Two more iron rings | Each gives +20 maximum HP and +20 maximum mana. |
| Unidentified iron sword | Must be identified before use. Its rolls stay hidden. |

**Lose and recover a bonus.** Equip the Strength ring to raise starting Strength from 10 to 25, then equip the breastplate and sword. Remove the ring. Both pieces stay visible and worn, marked **!** in Inventory. Inspect either to see why it is inactive. You have 10 of the required 25 Strength. Equip the ring again to clear both warnings and restore each benefit once.

**Swap the matching rings.** Wear one of the two rings that raise HP and mana. Equip the other directly into the same slot. The [swap](attributes.md#equipment-swaps) preserves current HP and mana because the final limits are unchanged. Removing the first ring separately can cut current values to the lower limits. Equipping the second ring afterward increases capacity without refilling either pool.

## Inventory and chest contents

Select the backpack at the top of the left menu to open **Bag** and [**Inventory**](#equipment-slots). The starter Bag has 20 empty slots in four columns and five rows. Opening a container pairs it with Bag in place of Inventory. The [chest in the test yard](interactions.md#test-yard) has eight slots with a stack of 100 coins and a separate house key.

| Action | How to use it |
| --- | --- |
| View details | Hover, right-click or press and hold an item in Bag or a container. With no container open, a click or tap also inspects a Bag item. Select a worn piece in Inventory to inspect it. |
| [Drop](#ground-items-and-pickups) | Inspect a Bag item with a click, tap, right-click or hold, then select **Drop**. With a container open, use right-click or hold. |
| Take or deposit | With a container open, click or tap an item to move it between Bag and the container. |
| Choose a slot | Drag with the mouse or one finger to a visible slot. A window covering a slot blocks drops onto it. |
| Take All | Move as much as fits from the container into Bag. The button disables when the container is empty. |
| Close Chest | Select **×** on Chest to shut the lid and leave Bag open. Closing Bag instead shuts both windows and the lid. |
| Close Bag or Inventory | With no container open, each **×** closes just that window. Use the other window’s **Bag** or **Inventory** button to reopen it. Select the backpack while Bag is open to close both. Escape cancels an active drag or item action first, then closes the windows. |

Coins stack to **9,999 per slot**. Each coil of rope takes one slot. Stacks of two or more show their quantity in the slot. Automatic transfers fill matching stacks before empty slots. A drag targets only the chosen slot. Anything that cannot fit stays at the source. Releasing a drag outside the slots cancels it and leaves the stack in place.

Taking items from your [stash](#personal-storage), [Ashwick's cellar chest](ashwick.md#storage-cellar) or a loot bag briefly highlights the receiving slots. If taking the last item closes a loot bag, watch the backpack instead. **Take All** plays one sound for the whole transfer. If only part fits, the message reports how much moved and the remaining items stay visible in the container. If nothing fits, you hear a soft sound and see a message instead of the pickup highlight.

Only the finger that pressed an item can drag or drop it. Moving another finger already on the screen leaves the gesture intact. Putting another finger down during the gesture cancels it without moving any items.

Drag a title bar to [move Bag, Inventory or a container](settings-and-debug.md#window-positions). Managing items leaves the world running. Opening Settings, resizing the window or losing focus cancels an unfinished drag.

**Keeping loot.** [Replacing the map](world.md#try-the-second-layout) or restarting after [Save and Exit](settings-and-debug.md#save-and-exit) closes the lid and ends access. The bag and chest keep their exact slots together, even for stacks above a newly reduced stack limit. To check, use **Take All** on the fresh yard chest, close and lock it, then save and restart. The bag should hold 100 coins and both keys. Unlock and open the chest to confirm that it stayed empty.

The [west and east vaults](world.md#visit-the-watch-vaults) each start with 61 coins. Both use the same player bag. Deposits, withdrawals and locks affect only the chest you used. Returning to an empty vault chest leaves it empty.

### Stacks and individual items

Coins, rope and keys need only an item ID and a count. Each key still occupies a slot of its own. Each individual item keeps its own ID, hidden level, inherent and magical rolls, identification state and optional Unique ID. It occupies one slot and never merges.

Inspect a stack or key to see its name, quantity and description. Bag, Inventory, stash, chest and loot bag show the same [known details](item-generation.md#names-and-identification) for an individual piece, including armor, weapon damage, attack speed and adjusted requirements where applicable. Item level stays hidden even after identification.

#### Try the two swords

Run the [sword preview scene](../game/items/sword_preview.tscn) from the project root. It has its own settings and saves. A fresh start here replaces the smithy sample with two fixed swords near the traveller. They use the regular Bag and Inventory rules. Identification scrolls and random drops are planned.

```sh
godot --path . --scene res://game/items/sword_preview.tscn
```

1. In Ashwick, click or tap the **Loot bag** one tile east of the traveller at **(1, 0)**. Hold **Alt** on desktop to find it.
2. Hover over each sword or right-click it with the mouse. On a touchscreen, press and hold. Both show **Iron sword · Weapon** and “The edge bears old nicks.” The first shows **Inherent · +5% Damage** and **Magical · +2 Strength** on separate blue lines. The second shows **Unidentified** in antique gold. Its personal name and both kinds of bonuses stay hidden.
3. Choose **Take All** and reopen the backpack. Select the second sword, choose **Drop** and step aside. Its ground label reads **Iron sword · Unidentified**. Right-click or hold the blade and choose **Examine** for the short description. Click or tap the blade or its tile to take it again.
4. Open the [stash against the church wall](ashwick.md#personal-stash) and click or tap the sword with **+2 Strength** in Bag to deposit it. [Pull the lever in the western cottage](ashwick.md#western-cottage-lever) and leave the unidentified sword in the [cellar chest](ashwick.md#storage-cellar).
5. Use **Save and Exit** and launch the same scene again. Reopen each container and inspect the swords. Each keeps its [location and details](architecture.md#individual-items), and the emptied loot bag stays gone.

Older preview saves that stored all properties together are incompatible. If no compatible save is available, choose [Start new game](settings-and-debug.md#save-and-exit) in the preview to try the new samples. The original files stay intact.

## Yard keys

From the starting crossroads (0, 0), **Take** the brass chest key at (1, −1). Use it to [unlock the courtyard chest](interactions.md#test-yard) at (0, −6). Open the chest and take the iron house key for the door at (−3, 4). Unlock that door to reach the rope.

Each key uses **one Bag slot**, even if you have another copy of the same key. Locking and unlocking leave the key in your bag. You can deposit a key, [drop it](#ground-items-and-pickups) or take it again. The lock keeps its current state. Retrieve the key before trying to change that state.

## Ground items and pickups

On desktop, hold **Alt** to spot small keys and other items on the ground, then click the item or its tile to pick it up. Labels show stack quantities and identify each **Loot bag** without revealing its contents.

After unlocking the house, find the rope inside at **(−5, 2)**. Click or tap the coil or its floor tile to **Take** it. The player walks onto that tile and stops before picking it up. Right-click or hold for **Examine** or **Walk here**. Walking over an item leaves it in place.

**Take** moves as much as fits. A full Bag leaves the item on the floor. If only some coins fit, the rest stay in the same pile. The message shows how many you took and how many remain. In Ashwick the backpack briefly brightens when you take a loose item. A full bag gives the same refusal sound as a failed withdrawal.

**Drop** places the entire selected stack or individual item at your feet. While moving, you drop from the last tile center reached. Each tile has **one ground slot per floor**, so the bridge and the road below can both hold items. A character can share the tile with a ground item.

If that slot is taken or reserved for a stone doorway, the game tries the nearest free slot along open paths on the same loaded floor. Thin walls leave the slot usable but block passage across the wall. Drops cannot cross a closed door. If no slot is reachable, **No space to drop here** appears and the item stays in its original Bag slot.

**Try a round trip.** Take the rope, walk one tile east and drop it. Leave the region or use [Save and Exit](settings-and-debug.md#save-and-exit) and restart. The original spot stays empty and the rope remains where you dropped it. Each vault keeps its own drops, including the exact contents of any partly emptied bag.

## Loot bags

Stacks and individual items can share a single eight-slot bag on the floor. Select **Open** to walk onto its tile and use the same transfers and **Take All** as a chest. Walking away ends access. Taking the last item removes the bag and frees the ground slot.

The [bag creation API](architecture.md#ground-items) is available to game systems. [Item generation](item-generation.md) and expanding the backpack through equipped bags are future work.

## Responsibilities

| Area | Owns | Can vary with content |
| --- | --- | --- |
| [Interactions](interactions.md) | Selecting a target, approaching and requesting an action | Actions offered by each item or container |
| [Inventory](../game/items/inventory.gd) | Bag and container storage, capacity, stacking and transfers | Item types and special containers |
| Equipment | Validating what can be equipped and applying its stat changes | Weapons, armor and modifiers |
| Loot | Creating drops and finding valid ground positions | Source tables, eligible properties, weights and value ranges |

The `Inventory` class decides whether a transfer succeeds. A loot table decides what drops. Changing a table should have no effect on storage capacity, stacking or where the bag can land.

## Placing enemy loot

Future enemy loot follows the same [ground placement rules](#ground-items-and-pickups).

1. If an enemy leaves loot, put the items together in a single bag.
2. Try the enemy's tile first. Check that the surface can hold a drop and that its ground slot is free.
3. If the tile is unavailable, place the bag on the nearest available tile. Preserve any object already on the ground.

A character standing over a tile does not consume its ground slot. The player or an NPC can stand above an item or bag. An NPC can still block the player's approach under the normal [collision rules](grid-and-occupancy.md).

| Situation | Expected outcome |
| --- | --- |
| Three items drop on a free tile | One bag holds all three items. |
| A sword is already on the death tile | The sword stays. The new bag goes to the nearest available tile. |
| A second enemy drops loot on a tile with a bag | The existing bag stays. The second bag needs its own tile. |
| An NPC stands over a bag | The bag remains present and takes up the tile's only ground slot. |

Any equally near slot is valid. If there is no free slot, bag creation fails and the source keeps its loot.
