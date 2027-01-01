# Character progression and builds

**Section 12 · V1 design.** Each character develops through equipment, a connected passive tree and learned abilities. A character can learn a spell before having enough Intelligence to cast it. The [current Character panel](attributes.md#statistics-in-the-current-build) shows stats and requirements. Leveling, trainers and the tree are planned.

See the [implementation handoff](../plan/sections-12-13.md) for the sequence from the current character to [progression](../plan/033-progression/index.md) and [learned abilities](../plan/034-abilities/index.md).

## 12.1 Experience and levels

Award XP for kills, including neutral villagers. Each eligible NPC definition supplies base XP. Apply the defeated NPC's level and rank multipliers once on [final death](combat.md#death-and-destruction). Only the defeated NPC's values enter the calculation. A rat worth 5 XP awards 5 XP to a level 1 character and a level 50 character alike. A phase change, resurrection or restored death record cannot award a second kill.

Completing a quest, discovering a secret, reaching a new floor, opening a chest, breaking an object and using an ability grant no XP. A quest can lead to a fight that awards kill XP. Exploration can reveal loot, shortcuts and teachers.

Use an increasing XP requirement for each transition in a tunable table. A formula can generate the first draft. The larger cost of later levels makes weak enemies less effective for leveling without a player-level penalty. Cap character level. **100 is a provisional cap.** Area, enemy and item levels remain independent.

## 12.2 Level rewards

Each level gained grants **+10 maximum HP, +2 maximum mana and 1 skill point** for the [shared tree](#127-one-connected-passive-tree). Increase current HP and mana by the same amounts. A wounded character goes from 35/100 HP and 8/50 mana to 45/110 HP and 10/52 mana. Each level pays once, including when a single kill grants multiple levels.

Players can level, retain unspent points and allocate them underground. Changing gear or reallocating points cannot repeat the level-up recovery. [Current pool changes](attributes.md#statistics-in-the-current-build) still clamp to a lower maximum.

**Example.** Starting from the level 1 base of 100 HP and 50 mana, the 49 gains through level 50 give 590 HP, 148 mana and 49 earned skill points before applying starting choices, tree bonuses or equipment. At the current coefficients, choosing +5 Vitality adds 25 maximum HP and choosing +5 Intelligence adds 15 maximum mana.

## 12.3 Attributes

**Strength only qualifies the character for equipment and abilities for now.** It grants no inherent armor, damage or other secondary benefit. See [primary attributes](attributes.md#primary-attributes) for the other four attributes. Weapon and spell damage do not automatically scale with attributes. Willpower slows madness. Preparation and protective gear offer another way to survive deep floors.

## 12.4 Weapons and off-hands

A weapon definition specifies its damage range and types, attacks per second, hand use, requirements, compatible abilities, [inherent properties](item-generation.md#inherent-weapon-properties) and pool of random properties. An ordinary weapon can specialize in area or single-target damage without granting an active ability.

Support a single equipped weapon set in V1. Players can change the items through Inventory. A two-handed weapon occupies both hand slots. Wands can pair with an off-hand book, talisman or magical focus. Shields and religious relics are also off-hand options. Leave dual wielding and quick switching between weapon sets for later.

## 12.5 Learning abilities

| Source | Result |
| --- | --- |
| Manuscript | Reading consumes one copy and teaches the ability permanently. Find manuscripts on defeated monsters or by searching the world, such as a bookshelf. |
| NPC or spirit | A good relationship or story event can unlock a permanent lesson. |
| Quest | A reward can teach an ability directly or supply a manuscript. |
| Unique weapon | Access lasts while the weapon is equipped and active. Keep permanent knowledge separate from the weapon's grant. |

Two possible lessons are a villager offering help after the traveller first crawls out of the grave and a warrior's spirit teaching a technique in a hidden crypt. These are encounter ideas. A dead teacher no longer offers the lesson. Independent sources of the same skill can still exist. Death never removes an ability already learned.

A direct lesson and a manuscript can teach the same ability. A lesson takes effect immediately without using a backpack slot. A manuscript occupies inventory space and can be stored, sold, lost or read later. Only reading it applies the rank. See [quest rewards](npcs-and-quests.md#1411-rewards-and-lasting-consequences).

**Learning and using an ability are separate.** A character with 15 Intelligence can learn a spell requiring 40. Keep it in the learned list and show the requirement. If eligibility is lost later, preserve its rank and slot. The player can use it again as soon as the requirements are satisfied.

## 12.6 Ability ranks

The first manuscript teaches rank 1. Each additional copy consumed increases the learned rank by one, including for a skill first learned from a teacher. **The maximum learned rank is 10.** At that rank, keep surplus manuscripts available for sale. Active abilities cost no skill points to learn or improve.

An active Unique weapon can grant access to an unlearned ability. If the character already knows it, the weapon adds ranks while active. These bonus ranks can take the effective rank above 10. For example, rank 9 with a +2 weapon becomes 11. The player can still read one more copy to reach learned rank 10 and effective rank 12. Removing the weapon leaves rank 10.

Save consumption and the learned rank together. A loose manuscript in the backpack is lost on dungeon death. A consumed copy's benefit survives. [Manuscripts](economy.md#1311-manuscripts) have no item level, though some require a minimum source level to drop. Repeated lessons and manuscript identification remain open. Branching skill evolutions can come later.

## 12.7 One connected passive tree

Use a single interconnected tree with a common starting point for all characters. Players can cross between specializations. Include [keystones](combat.md#passives-and-effects) with meaningful trade-offs. Permanent discoveries, such as a one-time shrine blessing, can grant passives independently of the tree. Record the discovery per character so a fresh dungeon cannot grant it again.

**One skill point pool covers attributes and passives.** Spend each earned point on a connected passive or an attribute node. At each attribute node choose **+5** to Strength, Dexterity, Vitality, Intelligence or Willpower. These choices count toward requirements. After [character creation](#1212-character-creation-and-saves), all point allocation happens in the tree. Active ability ranks still come from manuscripts.

For example, a player at 45 Strength takes a connecting node on the way to a blocking passive. Choosing Strength activates a breastplate requiring 50. At the shrine they can change the same node to Intelligence. The path to blocking stays connected and the breastplate becomes inactive. Removing the node itself would require another path or a refund of the disconnected nodes as well.

When laying out the tree, test whether characters can reach early gear requirements without a long detour. Try a heavy weapon, a bow, a caster and a hybrid using the same number of points.

## 12.8 Controls and loadout

Give the player one weapon-based basic attack, four active ability slots and two quick consumable slots. Quick slots reference the backpack. They provide no extra storage or protection on death.

| Intent | Mouse | Touch |
| --- | --- | --- |
| Repeat a basic attack | Click a hostile target | Tap a hostile target |
| Use a targeted or area skill | Select the skill, then click the target or ground | Select the skill, then tap the target or ground |
| Use a self skill or quick item | Click the slot | Tap the slot |
| Cancel targeting | Right click or Escape | Tap the selected skill again |

Preview the affected shape before a targeted area attack. Keep normal [context actions](controls-and-camera.md#input-mapping) when no skill is selected. Allies, bystanders and objects follow [deliberate attack and collateral rules](combat.md#collateral-damage). Keyboard shortcuts can supplement mouse input.

**Changing an active ability slot takes three uninterrupted seconds.** Players can prepare a change anywhere. Movement, damage or stun cancels it and leaves the original slot intact. Preserve cooldowns by ability across reassignment.

## 12.9 Equipment eligibility

Apply the [inactive gear rule](attributes.md#requirements). An invalidated item stays worn and keeps its slot. It supplies no benefits until eligibility returns. Track equipped ownership separately from the active contributions.

## 12.10 Redistribution

At the [shrine](attributes.md#allocation-and-redistribution), refund attribute and passive allocations only. Charge gold per refunded point based on character level. Show the implications for gear and abilities before committing. Learned abilities, their ranks and permanent discoveries are outside the refund.

## 12.11 Endgame records

[The campaign ending](dungeon.md#campaign-and-endless) unlocks Endless for all characters. Keep the campaign victory, rewards and ending state with the character who won. Other characters gain access without receiving that victory or progress. Store shared availability independently of the selected character’s save.

**Endless depth.** Record the deepest Endless floor actually entered in the current attempt and the highest such depth this character has reached across all attempts. Entering a floor counts even if the player dies there. Preview, generation, area level, a campaign floor with the same number and the number of enemies defeated do not count. A first visit to a room at area level 12 on Endless floor 8 still scores 8. Keep the best on death or escape. Begin the next attempt on floor 1. Walking home, taking a waypoint and restoring a save preserve the current attempt.

Track campaign depth separately. Record the highest area level conquered, Unique and Boss victories, shortcuts and waypoints, learned manuscripts and discovered Unique items per character. Preserve records through death and dungeon regeneration. Decide the precise criteria for conquering an area and discovering an item when designing the journal. At depth, use [overlapping base item ranges and stronger properties](item-generation.md#area-source-and-item-levels). Additional endgame rewards can wait.

**Achievement idea.** Reach dungeon floor 50 without villagers. Decide later whether the challenge requires a village empty from the start, loss of all villagers by a particular floor, or foregoing their services. Leave tracking and rewards undecided.

## 12.12 Character creation and saves

Support multiple independent characters. Each starts without a class or background. Allow a name and appearance choices. Give each new character **two free +5 attribute choices** on top of the current base of 10 in each attribute. These choices consume no earned skill points. Starting equipment and abilities remain open.

Each character owns their XP, level, point allocations, tree choices, learned ranks, slots, achievements, equipment, inventory, personal stash, quest journal, village deaths, hidden NPC reputation, hostility, merchant stock, buyback, permanent routes and dungeon instance. Keep [one save timeline](dungeon.md#saving-a-descent) with recovery backups per character. Loading another character must never move items, grant lessons or share discoveries across their worlds.

On [death anywhere](dungeon.md#death-and-the-grave) preserve progression, unspent points, learned abilities, equipped gear, equipped bags and personal storage. A simultaneous confirmed boss victory grants XP once. Level gains never reverse final death. Commit rewards, purchases, lesson consumption and refunds with their corresponding changes. Restore twice in tests to rule out duplicate XP, rank gains, charges or passives.
