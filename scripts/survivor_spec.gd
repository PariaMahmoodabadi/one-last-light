class_name SurvivorSpec
extends Resource
## One survivor of a level: a stable id, a spot on the chart and its own oxygen budget.

@export_range(1, 99) var survivor_id: int = 1
@export var position: Vector2 = Vector2.ZERO
## Seconds of oxygen from the moment the level starts, until the boat picks the survivor up.
## For a last-signal survivor: seconds from the moment the signal goes up.
@export_range(1.0, 600.0) var oxygen_seconds: float = 120.0
## Not in the water at the start: the survivor's flare goes up only once every other survivor is
## out of the water (aboard, delivered or lost). Their oxygen starts then.
@export var last_signal: bool = false
