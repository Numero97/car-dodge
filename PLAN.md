# Car Dodge: where we are and what's next

Updated Dec 25, 2026

A three-lane dodge racer where speed is the risk: the faster you go, the less time you have to react. It runs on PC and phones from a link, and up to 4 people can race live online.

- **Play it:** https://numero97.github.io/car-dodge/
- **Code:** https://github.com/Numero97/car-dodge
- **Built with:** Godot 4.6, GDScript, the Compatibility renderer (the only one that works on the web).

## How the game works

- **Race:** 3 laps, fastest time wins. Steering is lane-based (keyboard, Xbox controller, or swipe on a phone).
- **Hits:** you stop dead and lose 1 of 5 hearts. At zero hearts you sit through a short repair stop (`REPAIR_TIME`), then come back with all hearts.
- **Pickups:** hearts heal, fireballs give turbo, bubbles shield you, and `?` boxes are a gamble.
- **Traffic kinds:** normal, truck, weaver (changes lanes) and braker (slams on the brakes). Each track decides what these look like.
- **Leaderboard:** online, one board per track.
- **Multiplayer:** up to 4 players, live. One player creates a room and picks the track, friends join with a 4-letter code. Cars don't collide with each other. The host can start a rematch.

## Tracks

| Track | Shape | Theme | Obstacles |
| --- | --- | --- | --- |
| Holmes Beach Raceway | Loop | Florida beach: palms, hotels, joke road signs, Anna Maria Island welcome | Cars, trucks and vans |
| Beach Cafe Super Loop | Figure 8 (crosses itself, no crash between legs) | The beach cafe: tiki huts, cafe building, crossing signs | Moving golf carts, people, crabs and seagulls, plus small standing sandcastles that show up sooner |
| Bay Shore Bash | Long rounded loop with a big jump | Tampa waterfront: balustrade, condos, skyline, Gasparilla pirate ship | Joggers, pirates, cyclists, scooters, dogs, parade floats, treasure chests; in the air: clouds, gulls, airplanes, hot air balloons, cannonballs, pirate flags |

Adding a track means adding one entry in `tracks.gd` (name, shape, theme, seed, spacing, speeds) and, for a new look, a new theme in `scenery.gd`. The track select screen and leaderboards pick it up on their own.

## The one structural decision (still true)

Every car is three numbers: **distance along the track, lane and speed**. The track is one closed curve (`Path3D`) and each car is drawn at its distance, shifted sideways to its lane. That is why laps, positions, traffic, the leaderboard and online play are all cheap: you only ever send a few small numbers.

The driver is separate from the car. The car only hears "left", "right", "brake" and "turbo", and never knows if they came from a keyboard, a swipe, traffic AI or another player.

## Where things live (`scripts/`)

| File | What it does |
| --- | --- |
| `settings.gd` | Every tunable number: speeds, lanes, hearts, spawn odds, and so on. Change numbers here, not in the code. |
| `tracks.gd`, `track_def.gd` | The list of tracks and each one's settings and shape. |
| `track.gd`, `scenery.gd`, `beach_props.gd`, `bay_props.gd` | Builds the road (including the ramps and the cloud lane lines in the air), the scenery (sky, clouds, start arch, signs, the Tampa waterfront and pirate ship) and the obstacle models. |
| `car.gd`, `traffic_driver.gd`, `player_input.gd` | The car, the traffic that drives it, and the player's controls. |
| `race.gd` | The race itself: countdown, laps, hits, pickups, sounds, finish, online hookup. |
| `start_screen.gd`, `track_select.gd` | Title menu (SINGLE PLAYER, MULTIPLAYER, LEADERBOARD) and the track cards. |
| `online_lobby.gd`, `online_session.gd`, `net_room.gd`, `remote_field.gd` | Rooms, the live connection, and drawing the other players' cars. |
| `leaderboard.gd`, `leaderboard_view.gd`, `initials_entry.gd` | The online high scores. |
| `game_audio.gd`, `touch_hud.gd`, `chase_camera.gd`, `pickup.gd` | Sound (some made from maths, no files), phone buttons, camera, pickups. |

Online play and the leaderboard use Supabase. The key in `settings.gd` is the public one meant for games. **Never put the secret or service key, or the database password, in the game.**

## Publishing

1. Export: `cd /d/GoDot && ./Godot_v4.6.2-stable_win64.exe --headless --path car_dodge --export-release "Web" docs/index.html`
2. Commit and push. GitHub Pages serves the `docs/` folder.

Run `--headless --import` after adding a new script with a `class_name`. Commit whenever the game runs so there's always a working version to go back to.

## Done so far

1. Straight road, three lanes, dodging
2. Looped 3-lap track, traffic that gets harder, hearts, repairs, pickups
3. Title screen, sounds, touch controls, web build on GitHub Pages
4. Online leaderboard with initials
5. Live online multiplayer for 4, with rematch
6. Florida beach theme, joke signs
7. Second track (Beach Cafe Super Loop), track select screen, per-track leaderboards
8. Polish pass: sky and clouds, bigger start arch, crab, seagull and golf-cart sounds, more local signs
9. Turbo zoom and flames, tyre smoke, looping beach music (press M to mute), results card with a saved personal best per track

10. Bay Shore Bash: ramp, a long flight over the bay and round the far corner (your car turns into an airplane) with cloud lane lines and flying obstacles, pirate ship underneath

## Next

- **Test with friends and phones.** Check real frame rate, a full online room on the cafe track, and whether the difficulty feels right (tune in `settings.gd` and `tracks.gd`).
- **More polish:** a music on/off button for phones, and any sound or effect that feels off in testing.
- **Test the Bay Shore jump** with real players: ramp height and length, flight obstacle density, how it looks on phones.
- **South Tampa Night Life track** as a possible fourth: neon city at night, new obstacles, new theme.

## Later ideas (not planned yet)

- Split-screen on one PC with two controllers (each player tied to one controller number).
- AI rivals that change lanes to avoid obstacles. Paused on purpose, because real players beat bots.
- Tracks with 5 lanes, if we want more cars side by side.
- Installed phone apps (an iPhone app needs a Mac to build).

## Credits and licences

Cars, road kit and starter sounds are Kenney assets (CC0, free for any use). The beach scenery, obstacles and most beeps are built in code.
