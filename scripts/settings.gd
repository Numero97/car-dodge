class_name Settings
extends RefCounted
## EVERY tunable number in the game lives in this one file.
## Change a value, save, press F5 (or run the game again) and feel the difference.
## Other scripts read these as Settings.TOP_SPEED, Settings.LANES, and so on.
## "units" are Godot world units (a car is about 1.5 units wide).

# --- Lanes -------------------------------------------------------------------
const LANES := 3                 # how many lanes the road has
const LANE_WIDTH := 2.5          # units from the middle of one lane to the next
const LANE_CHANGE_TIME := 0.25   # seconds to slide across one lane

# --- Speed -------------------------------------------------------------------
const TOP_SPEED_START := 70.0    # top speed at the start line (units per second)
const TOP_SPEED := 70.0          # top speed at the finish. It rises smoothly along the road
const REBUILD_TIME := 3.0        # seconds to go from stopped to top speed
const BRAKE_DECEL := 40.0        # units/second lost per second while braking
const COAST_DECEL := 10.0        # units/second lost per second when not accelerating
const AUTO_ACCELERATE := true    # true: car always speeds up. false: hold accelerate button

# --- Getting hit -------------------------------------------------------------
const HIT_SPEED := 0.0           # speed right after a hit (0 = stop dead)
const SAFE_TIME := 1.5           # seconds you cannot be hit again after a hit
const HIT_HALF_LENGTH := 1.8     # how close front-to-back (units) counts as touching
const HIT_HALF_WIDTH := 1.3      # how close side-to-side (units) counts as touching

# --- Hearts, repairs ----------------------------------------------------------
const HEARTS := 5                # hearts at the start (and after a repair)
const REPAIR_TIME := 2.0         # seconds stopped for repairs when hearts hit zero

# --- Pickups (heart, fireball turbo, shield bubble) -------------------------------
const PICKUP_SPACING := 300.0    # units between pickups
const PICKUP_FIRST_AT := 300.0   # distance of the first pickup
const PICKUP_SCALE := 1.6        # how big the pickups are drawn
const HEART_CHANCE := 0.35       # chance a pickup is a heart (heals 1; skipped if hearts are full)
const SHIELD_CHANCE := 0.20      # chance a pickup is a shield
const MYSTERY_CHANCE := 0.12     # chance a pickup is a mystery box. The rest are fireballs
const TURBO_LENGTH := 2.5        # seconds of turbo from a fireball
const TURBO_MULTIPLIER := 1.35   # turbo top speed = normal top speed times this
const SHIELD_TIME := 5.0         # seconds you can't be hit after a shield
# Mystery box: one of four outcomes, picked at random (each equally likely).
const MYSTERY_HEARTS := 2        # outcome 1: this many hearts
const MYSTERY_TURBO_FACTOR := 2.0 # outcome 2: every turbo lasts this many times longer, for the rest of the race
const MYSTERY_SHIELD_TIME := 10.0 # outcome 3: a longer shield
const SPIN_OUT_TIME := 1.2       # outcome 4: seconds the car spins (then you lose all hearts and repair)
const SHIELD_BUMP_SLOWDOWN := 0.10 # hitting a car with the shield on costs this share of your speed

# --- Traffic -----------------------------------------------------------------
const TRAFFIC_SPEED := 15.0      # units per second. Closing speed = your speed minus this
const HIT_GAP_BEHIND := 3.5      # after a hit you are put this far behind the car you hit
const POPUP_DISTANCE := 60.0     # traffic appears this many units ahead of you
const OBSTACLE_SEED := 20000     # same number = same traffic layout every run
const FIRST_OBSTACLE_AT := 100.0 # where the first row of traffic starts
const OBSTACLE_SCALE := 1.6      # size of the (currently unused) cone

# Difficulty ramp: each pair goes from its START value at the start line to its
# END value at the finish line.
const GAP_MIN_START := 40.0      # fewest units between rows of traffic
const GAP_MAX_START := 65.0
const GAP_MIN_END := 32.0
const GAP_MAX_END := 45.0
const DOUBLE_ROW_START := 0.3   # chance a row has two cars (never three)
const DOUBLE_ROW_END := 0.5
# Stagger: each car in a row is pushed back by a random 0..STAGGER units, so
# cars in different lanes arrive at different moments. (It is capped at half the
# gap between rows so rows never run into each other.)
const STAGGER_START := 5.0
const STAGGER_END := 15.0

# Vehicle types. (Normal cars are the rest.) Types appear more as you go on.
const WEAVER_CHANCE_END := 0.45  # taxis/police: swerve toward your lane. Chance at the finish
const BRAKER_CHANCE_END := 0.45   # vans: slam on the brakes in front of you. Chance at the finish
const TRUCK_CHANCE := 0.2        # trucks are longer, so they stay in the way longer
const TRUCK_EXTRA_LENGTH := 1.5  # how much longer a truck is to hit (units)
const WEAVE_TRIGGER := 50.0      # a weaver swerves when you are this close (units)
const BRAKE_TRIGGER := 55.0      # a braker brakes when you are this close (units)
const BRAKER_SPEED := 3.0        # speed a braking van slows to

# --- Road --------------------------------------------------------------------
const LAPS := 3                  # laps in a race
const LAP_LENGTH := 1700.0       # about how long one lap is (units). Race = LAPS x this
const LOOP_RATIO := 1.4          # how long the loop is compared with how wide (1 = round)
const LOOP_WOBBLE := 1.0         # 0 = plain oval, 1 = bendy, 2 = very bendy
const ROAD_MARGIN := 1.5         # extra road width at each edge, beyond the outer lanes
const DASH_LENGTH := 4.0         # lane-line dash length
const DASH_GAP := 6.0            # space between dashes
const POST_SPACING := 20.0       # distance between roadside posts (they show your speed)

# --- Camera ------------------------------------------------------------------
const CAMERA_HEIGHT := 4.0       # how high above the road
const CAMERA_BACK := 8.0         # how far behind the car when stopped
const CAMERA_BACK_EXTRA := 4.0   # extra distance behind at top speed
const CAMERA_LOOK_AHEAD := 30.0  # how far down the road the camera looks
const CAMERA_FOV := 70.0         # field of view in degrees when stopped
const CAMERA_FOV_EXTRA := 12.0   # extra degrees at top speed (feels faster)
const CAMERA_TURBO_FOV := 14.0      # extra degrees while turbo is on (zoom-out rush)
const MUSIC_VOLUME_DB := -17.0   # background music loudness (press M to turn it off)
const CAMERA_LATERAL_FOLLOW := 0.5 # 0 = camera stays mid-road, 1 = camera follows car sideways

# --- Leaderboard (online, stored in Supabase) -----------------------------------
# The key below is the public "publishable" key. It is meant to be in the game.
# Never put the secret / service_role key here.
const LEADERBOARD_URL := "https://noloufovtmuaxdwzhtoc.supabase.co"
const LEADERBOARD_KEY := "sb_publishable_OEWF56xRzI96FKMlTbcXmg_k5RIhKM3"
# (Each track has its own name and leaderboard id: see tracks.gd.)
const LEADERBOARD_ROWS := 10     # how many scores the board shows

# --- Touch screen --------------------------------------------------------------
const SWIPE_DISTANCE := 70.0     # how far a finger must slide sideways to change lane (pixels). One swipe = one lane
const TOUCH_CONTROLS_ALWAYS := false # true: always draw the BRAKE button, even without a touch screen

# --- Input -------------------------------------------------------------------
const STICK_DEADZONE := 0.5      # how far you push the stick to change lane (0 to 1)
const TRIGGER_DEADZONE := 0.3    # how far you pull a trigger to count as pressed


## Sideways position (units from the road's middle) of a lane number.
## Lane 0 is the far left, so with 3 lanes: -2.5, 0.0, +2.5
static func lane_to_lateral(lane: int) -> float:
	return (lane - (LANES - 1) / 2.0) * LANE_WIDTH
