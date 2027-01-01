extends RefCounted
## The one place that says which deer the game uses. Nothing else names a deer class, so another set could take their place by changing these three lines.
## (scripts/kin.gd and scripts/horns.gd are what is left of the first deer. Only deer/kin.gd reads them, to match the bucks in an old save to new ones.)
static var Body: GDScript = preload("res://deer/body.gd")
static var Kin: GDScript = preload("res://deer/kin.gd")
static var Horns: GDScript = preload("res://deer/horns.gd")
static func new_body() -> Node3D: return Body.new()
