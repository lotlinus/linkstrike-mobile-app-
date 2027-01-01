class_name WeaponData
extends Resource
## One weapon, as data. Add a weapon by adding an entry in weapon_db.gd, no new code.

enum Kind { BULLET, PROJECTILE }

@export var id := "vosk"
@export var display_name := "Vosk"
@export var kind := Kind.BULLET
@export var damage := 12.0              # per bullet / pellet / explosion centre
@export var fire_interval := 0.28
@export var spread_deg := 1.5
@export var pellets := 1
@export var bullet_speed := 1900.0
@export var bullet_life := 0.6
@export var recoil := 1.0
@export var blast_radius := 0.0         # PROJECTILE weapons
@export var projectile_speed := 900.0   # PROJECTILE weapons
@export var move_mult := 1.0          # run speed while holding it (heavy guns are slower)
@export var spinup := 0.0              # seconds the trigger must be held before it starts firing
@export var burst := 1                 # shots per trigger pull (3 = three-round burst)
@export var burst_gap := 0.07          # seconds between shots inside a burst
@export var bloom := 0.0               # extra spread (degrees) once the gun is hot from continuous fire
@export var pierce := 0                # how many enemies a bolt passes through
@export var pierce_falloff := 0.7      # damage kept after each pierced enemy
@export var group := "energy"       # which collection the gun belongs to
@export var base := ""              # gun whose sound and shake it borrows until it has its own
@export var dual := false           # one in each hand
@export var casings := true
@export var recoil_deg := 1.0        # aim climb per shot (degrees)
@export var bink_self := 0.4         # extra spread added by each of your shots (degrees)
@export var self_push := 0.0         # pushes the shooter backwards
@export var knockback := 0.0           # push on the enemy hit
@export var chain_radius := 0.0        # bolt jumps to another enemy this close to the first
@export var chain_mult := 0.6          # damage kept on the jump
@export var lifesteal := 0.0           # fraction of damage dealt that heals the shooter
@export var mode_text := ""            # one line shown in the weapons screen
@export var gun_length := 20.0          # placeholder look of the gun in the soldier's hand
@export var gun_thickness := 7.0
@export var gun_color := Color("#3a3d44")
@export var accent := Color("#55B9E8")      # glow colour of the bolt, muzzle flash and hit sparks
