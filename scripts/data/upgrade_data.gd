class_name UpgradeData
extends Resource
## One shop upgrade. Each lives in data/upgrades/*.tres, so adding or tuning
## an upgrade is a data edit, not a code change.

## Stable key used in saves and code. Never rename after release.
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var base_cost: int = 50
## Each level costs this much more than the last (1.6 = +60%).
@export var cost_growth: float = 1.6
@export var max_level: int = 5
## Can only be bought once this upgrade is owned (empty = always).
## In the skill tree it draws the line between the two.
@export var requires: StringName
## Skill tree placement: which column (sun, garden, tools, tricks) and how
## far down it (0 = top).
@export var branch: StringName = &"garden"
@export var tier: int = 0
## White silhouette, tinted by the tree (Kenney icon packs, CC0).
@export var icon: Texture2D
## Place in the skill web, in grid steps from the middle (+y = down).
@export var pos: Vector2
## Neighbours in the web. Owning any one of them makes this buyable (and
## visible); `requires` counts as one more. No links at all = a starting node.
@export var links: Array[StringName] = []
## Small "stat" nodes: each level adds `amount` to GameState.stat(stat).
## Big unlocks leave this empty and are checked by id in the game code.
@export var stat: StringName
@export var amount: float = 0.0


func all_links() -> Array[StringName]:
	var out := links.duplicate()
	if requires != &"" and not out.has(requires):
		out.append(requires)
	return out


func cost_at(level: int) -> int:
	return int(round(base_cost * pow(cost_growth, level)))
