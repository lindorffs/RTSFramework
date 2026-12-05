class_name RTSUI
extends CanvasLayer
## Minimal HUD: credits, supply / max supply, and the drag-selection rectangle.
## Restyle rts_ui.tscn freely; the controller only needs the SelectionBox node.

@onready var selection_box: ColorRect = $SelectionBox


func _ready() -> void:
	RTSEconomyManager.credits_changed.connect(_update_credits)
	RTSEconomyManager.supply_changed.connect(_update_supply)
	RTSEconomyManager.max_supply_changed.connect(_update_max_supply)
	_update_credits(RTSEconomyManager.credits)
	_update_supply(RTSEconomyManager.supply)
	_update_max_supply(RTSEconomyManager.get_supply_limit())


func _update_credits(value: int) -> void:
	%CreditDisplay.text = str(value)


func _update_supply(value: int) -> void:
	%SupplyDisplay.text = str(value)


func _update_max_supply(value: int) -> void:
	%MaxSupplyDisplay.text = "/%d" % value
