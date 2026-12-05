extends Node
## Autoload singleton (registered as "RTSEconomyManager") that tracks the
## player's credits and supply. Edit starting values on
## rts_economy_manager.tscn, or set them from your level script.
##
## Supply works like population: units occupy [member supply] while alive, and
## you can't exceed min([member max_supply], [member supply_cap]).

signal credits_changed(new_amount: int)
signal supply_changed(new_amount: int)
## Emits the effective cap: min(max_supply, supply_cap).
signal max_supply_changed(new_amount: int)

## Debug: everything is free and supply is unlimited.
@export var free_mode: bool = false
@export var credits: int = 50
@export var max_supply: int = 7
## Hard limit no amount of supply providers can raise max supply past.
@export var supply_cap: int = 100

var supply: int = 0


func get_supply_limit() -> int:
	return mini(max_supply, supply_cap)


func can_afford(credit_cost: int, supply_cost: int) -> bool:
	if free_mode:
		return true
	return credits >= credit_cost and supply + supply_cost <= get_supply_limit()


func add_credits(amount: int) -> void:
	credits += amount
	credits_changed.emit(credits)


## Returns false (and spends nothing) if there aren't enough credits.
func spend_credits(amount: int) -> bool:
	if free_mode:
		return true
	if credits < amount:
		return false
	credits -= amount
	credits_changed.emit(credits)
	return true


## Occupies supply. Returns false if it would exceed the limit, unless
## [param force] is true (used for units placed directly in a level).
func use_supply(amount: int, force: bool = false) -> bool:
	if not (free_mode or force) and supply + amount > get_supply_limit():
		return false
	supply += amount
	supply_changed.emit(supply)
	return true


func free_supply(amount: int) -> void:
	supply = maxi(supply - amount, 0)
	supply_changed.emit(supply)


func mod_max_supply(amount: int) -> void:
	max_supply += amount
	max_supply_changed.emit(get_supply_limit())
