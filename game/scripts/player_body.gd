extends CharacterBody3D
## The player's physics body. Enemies call take_damage(); main.gd listens to `damaged` (health bar, flash, respawn).

signal damaged(amount: float)


func take_damage(amount: float) -> void:
	damaged.emit(amount)


## Where enemies aim: roughly the chest (the body origin is the middle of the capsule, 0.9 m above the feet).
func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.25, 0)
