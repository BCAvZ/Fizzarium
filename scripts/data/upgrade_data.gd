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
## Only shown in the shop once this upgrade is owned (empty = always).
@export var requires: StringName


func cost_at(level: int) -> int:
	return int(round(base_cost * pow(cost_growth, level)))
