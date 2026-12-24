# Car dodge racer: build plan and resources

Dec 24, 2026

A three-lane racer where speed is the risk: the faster you go, the less time you have to dodge. Build a complete single-player time trial in the first four days, then add split-screen for January 1. AI rivals and network play come after that.

## Decided

- **Race:** first across the line after 3 laps, with about 5 racers eventually.
- **Steering:** lane-based.
- **On the road:** neutral traffic first, active rivals later. Obstacles sit in fixed places on each track.
- **Hit:** speed drops to zero and you lose 1 of 5 hearts. At zero hearts you sit for 5 seconds of repairs.
- **Rewards:** a close dodge gives turbo, and wrenches on the track restore hearts. A dodge is close only if you were in the obstacle’s lane and left it less than 0.6 seconds before impact.
- **Multiplayer:** split-screen first, provided network play stays possible.
- **Controls:** Xbox controllers over Bluetooth, with keyboard as the fallback.
- **Platforms:** PC and mobile, possibly through a browser.

## Rules that need an answer

The defaults below let you start building. Each is cheap to change later.

| Gap in the rules | Why it matters | Default until you decide |
| --- | --- | --- |
| What happens to the thing you hit? | You stop dead right behind it, so you would hit it again at once. | It breaks away, and you can’t be hit for 1.5 seconds |
| Is a hit too harsh? | You lose speed, a heart and possibly 5 seconds, so one mistake may decide a race. | Your rule as stated. If a beginner can’t finish a lap in testing, try dropping to 30% speed instead |
| How many hearts after a repair? | Returning with one heart sends you straight back to repairs. | All 5 |
| What if you run into a rival? | Treating it like traffic lets a rival end your race by braking. | You slow to their speed and lose no heart |

## Build stages

Each stage ends in something you can play. Don’t start the next one until its “done when” is true. The dates are targets, since your hours per day aren’t set.

| Stage | Build | Done when | Target |
| --- | --- | --- | --- |
| 1. Is dodging fun? | One straight road, one car, three lanes, one obstacle type. Grey boxes are fine. | You both want another go after five minutes | Day 1 |
| 2. Time trial | A looped track, 3 laps, timer, traffic, hearts, repairs, wrenches, turbo | Someone who has never seen it can finish a race without help | Days 2 and 3 |
| 3. Share it | Browser version, touch controls, sounds, start and finish screens | A friend plays it on their phone from a link | Day 4 |
| 4. Split-screen | Two cars, two cameras, two controllers | You race your cousin on one PC | January 1 |
| 5. AI rivals | Three or four cars that change lanes to avoid obstacles | They finish within a few seconds of you, and sometimes win | After January 1 |
| 6. Network play | Two PCs on the same home network | You race from separate PCs | After January 1 |

Split-screen comes before AI rivals because you have a date for multiplayer and none for AI. It also reuses the car you already have.

**If time runs short,** cut touch controls first, then sounds. Don’t cut stage 1: if dodging isn’t fun with grey boxes, better art won’t fix it.

## The one structural decision

Store each car as three numbers: **distance along the track, lane and speed**. The track is a single curve (Godot’s `Path3D`), and each car is drawn at its distance along that curve, shifted sideways to its lane.

This makes the later stages much cheaper:

- **Laps and positions:** divide distance by track length, and sort the cars by distance.
- **Traffic and rivals:** the same car with a different driver.
- **Network play:** you send a few small numbers per car instead of a full physics state.

Keep the driver separate from the car. The car only receives “go left”, “go right”, “accelerate”, “brake” and “turbo”. It never checks whether they came from a keyboard, a controller, an AI or another PC.

## What you already have

Your three downloads cover the cars, track, scenery and basic car sounds. All of it is free to use, including commercially.

| Need | Use | Where it is |
| --- | --- | --- |
| Player and rival cars | `race`, `race-future`, `sedan-sports`, `hatchback-sports`, five karts | Car Kit |
| Traffic | `taxi`, `van`, `delivery`, `truck`, `garbage-truck`, `ambulance`, `police` | Car Kit |
| Obstacles | `cone`, `box`, `debris-tire`, `debris-bumper`; `barrierRed`, `barrierWhite`, `pylon` | Car Kit; Racing Kit |
| Road and start line | `roadStart`, `overheadLights`, `flagCheckers` | Racing Kit |
| Scenery | Grandstands, pit garages, tents, trees, billboards | Racing Kit |
| Sounds | `engine`, `skid`, `impact` | Starter Kit |
| Tyre smoke | `smoke.png` and its particle setup | Starter Kit |

**The kits are built at different sizes.** A Racing Kit road tile is 1 unit wide, but a Car Kit sedan is 1.5 units wide. Scale Racing Kit pieces up about 10 times and check by eye. Don’t mix in the Racing Kit’s own cars, which would become huge.

### Godot version

**Stay on Godot 4.6 for this project.** Your `car_dodge` project was last saved by 4.6, and the starter kit is [made for 4.6](https://store.godotengine.org/asset/kenney/starter-kit-racing/). Godot 4.8 came out on December 10, but upgrading mid-project adds risk and nothing you need. You and your cousin should use the same version.

### Starter kit: keep the effects, replace the driving

Its car is a hidden ball that rolls under physics while the player steers freely. That works against lanes, so write new movement code. These parts of `vehicle.gd` are worth copying:

| Part | Verdict |
| --- | --- |
| Engine sound that rises with speed (`effect_engine`) | Keep |
| Body lean, spinning wheels, tyre smoke (`effect_body`, `effect_wheels`, `effect_trails`) | Keep, fed by your new speed and lane changes |
| Camera that pulls back with speed (`view.gd`) | Keep the zoom idea; the camera needs to sit behind the car and look far ahead |
| Steering, rolling ball, ground alignment | Replace |
| Track grid | Skip; the track follows a curve instead |

The effects expect speed as a number from 0 to 1, so pass them current speed divided by top speed. They find the wheels by name, and the Car Kit cars I checked use the same names. The karts name their body differently, so they need a small change.

### Where the files are

The game uses only what is in `assets`. Godot and Git both ignore `_unused`.

| Folder | What is in it |
| --- | --- |
| `assets/car_kit` | 50 Car Kit models and their colour texture |
| `assets/racing_kit` | 112 Racing Kit models |
| `_unused/Starter-Kit-Racing-main` | The starter kit, to copy sounds, smoke and effects from. It is a separate Godot project, so it can’t run inside this one. |
| `_unused/kenney_downloads` | Duplicate formats and preview pictures. Safe to delete if you still have the original downloads. |

Keep the `Textures` folder inside `assets/car_kit`, or the cars lose their colours. Both kits are CC0 ([Racing Kit licence](https://kenney.nl/assets/racing-kit)).

## What is missing

Nothing here blocks stage 1. The wrench is the only 3D model you lack.

| Missing | Needed in | Plan |
| --- | --- | --- |
| Wrench pickup | Stage 2 | Use the Car Kit’s `debris-nut` as a stand-in, scaled up and spinning. Later, build a wrench from simple shapes in Godot. |
| Heart icons | Stage 2 | Claude Code can write a simple heart as an SVG image |
| Turbo effect | Stage 2 | Recolour the starter kit’s smoke, and widen the camera view briefly |
| Pickup, turbo, countdown and menu sounds | Stage 3 | Kenney’s [Interface Sounds](https://kenney.nl/assets/interface-sounds): 100 files, CC0 |
| Music | Stage 3 | One looping CC0 track, not yet chosen |
| Touch controls | Stage 3 | Swipe left or right to change lane, so no artwork is needed |
| Second Xbox controller | Stage 4 | Check that you have two; otherwise one player uses the keyboard |

## Browser, phones and network play

A browser link is the simplest way onto phones, but a browser version can’t host a match. Network play should start between two installed PC copies.

### Browser and phones

- **Keep the project on the Compatibility renderer.** It is [the only one that works on the web](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html). Your project is already set to it. Switching away can mean redoing lighting.
- **GitHub Pages can host it for free.** Godot’s [default web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) needs no special server settings. On a free account the repository must be [public, with the site under 1 GB](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits).
- **Phones have less power to spare.** Godot’s docs warn about this for web games. Test on your own phones on day 1, with just the road and one car.
- **Sound starts after the first tap** in some browsers, so begin with a “Tap to start” screen.
- **Installed phone apps can wait.** An iPhone app also needs a Mac to build.

### Controllers and split-screen

- **Give each player their own controller.** The starter kit’s controls listen to every controller at once, so both would steer both cars. Tie each player to one device number.
- **Windows is limited to [4 controllers at a time](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)** in Godot, which is enough here.
- **Test two controllers at once early.** Xbox controllers already work on your PC over Bluetooth, but split-screen needs both connected together. A USB cable is the fallback.
- **In a browser, a controller is only noticed after a button press,** and support is less reliable than in the installed game.
- **Keyboard fallback:** A and D for player 1, left and right arrows for player 2.

### Network play

- **PC to PC is the easy case.** One PC hosts, and the other joins using its [local network address](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html). Windows may ask you to allow the game through its firewall.
- **Browsers can’t use Godot’s default network connection.** They need [WebRTC](https://docs.godotengine.org/en/stable/tutorials/networking/webrtc.html) or WebSockets, which means running an extra server. Leave browser network play out of this project.

## Settings to tune

Put every number below in one settings file so you can change it without touching code. The hit, heart and repair values are your rules. The rest are starting guesses to test.

| Setting | Start at |
| --- | --- |
| Lanes; lane width | 3; 2.5 units |
| Top speed; turbo speed | 40; 55 units per second |
| Traffic speed | 15 units per second |
| Distance at which obstacles pop up | 80 units |
| Time to change lane | 0.25 seconds |
| Speed after a hit | 0 |
| Time to rebuild to top speed | 3 seconds |
| Hearts; repair stop | 5; 5 seconds |
| Safe time after a hit | 1.5 seconds |
| Close-dodge window; turbo length | 0.6 seconds; 1.5 seconds |

**Speed sets your warning time:** divide the pop-up distance by your speed. At 80 units you get 2 seconds at top speed and about 1.5 seconds on turbo. If turbo feels unfair, raise the pop-up distance before lowering the speed.

**Always leave a way through.** Never block all three lanes at once. Traffic moves, so it can fill the gap beside a fixed obstacle; keep traffic from entering the last open lane.

## Moving to Claude Code

Before the first session:

- [x] Tidy the folder as described above
- [x] Switch the renderer to Compatibility
- [ ] Connect both controllers to the PC at the same time
- [ ] Install Git, and create a public GitHub repository for the project
- [x] Save this plan as `PLAN.md` in the project folder

Then open Claude Code in `D:\GoDot\car_dodge` and paste this:

```
Read PLAN.md. We are two beginners using Godot 4.6 and GDScript.

Build stage 1 only: a straight three-lane road, one car and one obstacle
type. Store each car as distance, lane and speed along a Path3D. Keep the
player's input separate from the car. Put all tunable numbers in one
settings file.

Support one Xbox controller, with the keyboard as fallback. Use the
Compatibility renderer.

Explain each file in plain words, tell us how to run and test it, then stop
so we can play it before you go further.
```

Work one stage at a time, and commit to Git whenever the game runs. If a change breaks something, you can then go back to the last working version.
