extends Node3D
## Barn phase: ShoeOff. Peel the old shoe off heel to toe; nails pop as you pass them (demo: setupOldShoe, handleShoeOff, peelShoe, popNail, updatePeel, shoeComesOff).
##
## Phase contract (barn.gd drives this):
## - barn: the Barn node (set before begin). barn.hoof is the hoof (hoof.gd), barn.cam the camera.
## - reset(): a new hoof arrived; clear anything this phase left on the hoof.
## - begin(): this phase starts now.
## - on_input(e): mouse events while this phase is active (InputEventMouseButton / InputEventMouseMotion).
## - When done, call barn.next_phase().
## STUB: finishes immediately until it's ported.

var barn: Node3D

func reset() -> void:
	pass

func begin() -> void:
	barn.next_phase.call_deferred()

func on_input(_e: InputEvent) -> void:
	pass
