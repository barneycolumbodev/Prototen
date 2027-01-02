class_name RequisitionKeyData
extends ActivePartData
## The RK-8 carries an old recovery crew's command transponder. The first
## cassette can reassign a unit. Later ones can carry the pilot's feed too.

@export_group("Command link")
@export_range(1, 3) var mark: int = 3
## Seconds on the link. `inf`: until the machine goes down or you let it go.
@export var duration: float = INF
@export var reach: float = 65.0
## Half angle in degrees at the normal FOV. A moving lock can stray a little.
@export var cone_deg: float = 12.0
@export var retain_deg: float = 7.0
## Count hits within the armoured thorax at point-blank range.
@export var lock_radius_m: float = 0.32
@export var warning_s: float = 4.0
@export var link_color := Color(0.33, 1.0, 0.82)
@export var lock_color := Color(1.0, 0.74, 0.27)

@export_group("Pilot transfer")
@export var viewmodel: ViewmodelConfig
@export var press_s: float = 0.36
@export var transfer_s: float = 0.46
