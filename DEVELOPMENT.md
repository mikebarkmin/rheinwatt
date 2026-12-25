# Working on Rheinwatt

    tests/all.sh                 # all checks, side by side
    tests/all.sh my_route.gpx    # also check the terrain of your own route
    tools/shots.sh /tmp/shots    # screenshots of every screen, without a window
    godot --headless --path . -s tests/osm_live.gd -- my_route.gpx   # fetch a real map (needs internet)

| File | Job |
|---|---|
| `scripts/route.gd` | GPX to smooth road: heights, gradients, positions |
| `scripts/ride_engine.gd` | Power to speed |
| `scripts/sensors.gd`, `bridge/` | Simulated and real sensors |
| `scripts/chunk_builder.gd`, `world.gd` | Land and road, loaded around the rider |
| `scripts/osm_source.gd`, `osm_land.gd` | Fetches OpenStreetMap data; turns it into ground, houses, trees and road surface |
| `scripts/streets.gd`, `roam.gd`, `street_map.gd` | The street network; the route made while riding; the small map |
| `scripts/track.gd`, `tools/street_profile.py` | What lies below the ride: lanes, kerbs, names; how it follows from map tags |
| `scripts/glide.gd` | The line the bicycle takes: even bends, gentle moves to the side |
| `scripts/trams.gd` | Tracks, wires and masts |
| `scripts/pace_group.gd` | Other cyclists, pace targets and sprint results |
| `scripts/life.gd` | Trams, cyclists, cars and ships that move; `city/map/rhine.json` is the shipping line |
| `scripts/crowd.gd`, `folk.gd`, `shaders/people*` | People on foot: where they are and what they do; how they look and move |
| `scripts/animals.gd`, `fauna.gd`, `shaders/animals*` | Animals: where they are and what they do; how they look and move |
| `scripts/ambience.gd` | What one hears of a place: voices, bells, animals, horns |
| `scripts/posters.gd` | Covers of the own bands on advertising columns and stop shelters |
| `scripts/goods.gd`, `tools/build_life.py` | Café terraces, stalls, bicycles, scooters; the tool chooses their places and those of the animals, writes `city/map/life.json` |
| `scripts/vehicles.gd`, `shaders/vehicle.gdshader`, `tools/make_vehicles.gd` | Cars, trams, buses and ships: which there are and how often. The tool draws them (`tools/vehicle_*.gd`) and writes `models/vehicles/*.res`; run it after a change of the shapes. The sailing and motor boats are CAD parts (`art/boats/make.py`), brought in by `tools/import_boat.gd`; `tools/vehicle_shot.gd` makes pictures of all of them |
| `scripts/transit_lines.gd`, `tools/build_lines.py` | Which tram and bus lines run where, for the signs on them; `city/map/lines.json`, from OpenStreetMap |
| `scripts/daylight.gd` | Sun, sky, haze, lamps and lit windows by time of day |
| `scripts/sound.gd`, `tools/make_sounds.py` | What one hears; writes `sounds/*.wav`, without recordings |
| `scripts/music.gd` | The music, note by note. A style needs `music/*.notes`, `music/*.json`, the kits it names, a sheet of covers and a line in `scripts/radio.gd` |
| `scripts/radio.gd`, `scripts/mpris.gd` | The radio, and the control of another music player |
| `tools/compose.py`, `tools/songs_*.py` | The songs and the bands that play them. `python3 tools/compose.py` writes `music/*.notes` (needs numpy); `tools/song_levels.json` makes all equally loud |
| `tools/make_covers.py` | Draws the covers, `music/covers/*.webp` (needs cairo and Pillow) |
| `tools/make_music.py`, `tools/pack_music.gd` | The instruments, `music/*.kit`: recorded ones from the free sound font *MS Basic* of MuseScore (licence in `music/LICENSE.md`) with amplifiers and effects, and computed synthesizers |
| `scripts/logbook.gd`, `progress_page.gd` | Rides of each rider, load, records, today's suggestion |
| `scripts/explorer.gd`, `explorer_page.gd` | Ridden streets and landmarks |
| `scripts/secrets.gd`, `secret_models.gd` | Hidden surprises: where, when, how close; their figures. `tests/secrets.gd` |
| `scripts/weather.gd` | Seasons, rain, snow, Christmas lights |
| `scripts/tours.gd`, `tools/build_tours.py` | Loops over the city map, and how effort is spread over a route |
| `scripts/plan.gd`, `plan_page.gd` | The weekly plan |
| `scripts/ride_page.gd` | One ride in detail, and the list of all rides |
| `scripts/own_workouts.gd`, `workout_page.gd` | Own workouts and `.zwo` files |
| `scripts/voice.gd`, `tools/make_voice.py`, `voice/` | Spoken cues: the player, the tool that made the recordings, one file for each language |
| `scripts/lang.gd`, `translations/`, `tools/strings.py` | The interface in German; the tool finds texts without a translation |
| `scripts/daily.gd`, `chase.gd` | Task of the day, somebody to catch during intervals |
| `scripts/race.gd`, `rivals.gd` | Races, and what the others remember |
| `scripts/polar.gd` | Reads workouts from Polar Flow |
| `scripts/ghost.gd`, `stretches.gd`, `workout.gd`, `fit.gd` | Best rides, timed stretches, workouts, FIT files |
| `scripts/things.gd`, `furniture.gd` | Street furniture: where it stands; the models |
| `scripts/city.gd`, `city_map.gd`, `city/` | The offline city: measured ground and buildings, map tiles |
| `scripts/houses.gd`, `landmarks.gd`, `horizon.gd` | House models by type, the 44 landmarks, the city in the distance |
| `scripts/cyclist.gd` | Puts rider and bike together: pedalling, grip, the bike computer's numbers |
| `scripts/rider_kit.gd`, `art/riders/` | The riders and their wardrobe: models, hair, colours, joints, CAD source |
| `scripts/wardrobe.gd` | The outfit menu |
| `scripts/bike_kit.gd`, `models/`, `art/*_bike/` | The bikes: looks, rider fit, game meshes, CAD source |
| `scripts/roadworks.gd` | Barriers and excavator where a street leaves the map; the ride turns round there |
| `scripts/shape.gd`, `props.gd` | Curved mesh builder; stones, grass, flowers, houses, roadside |
| `scripts/flora.gd`, `shaders/tree.gdshader` | Twelve kinds of trees, which kind stands where, what the seasons do to them |
| `scripts/gardens.gd`, `garden_models.gd` | Hedges, walls and fences before the houses, things in gardens, playgrounds and allotments, sheep |
| `shaders/ground.gdshader` | What the ground is made of: slabs, setts, asphalt, meadow, field, water, snow; see `Stuff` in `osm_land.gd` |
| `scripts/ui.gd`, `profile_view.gd` | Menu and ride display |
| `scripts/first_steps.gd` | The three questions at the first start |
| `scripts/graphics.gd` | Low, medium, high, and the automatic choice |
| `scripts/album.gd` | The picture of a ride, and those taken with F12 |
| `scripts/keep.gd` | Writes settings and rides so that a crash or a full disk costs nothing |
| `scripts/fly.gd` | Fly mode: free camera, coordinates, rideable streets in colour |
| `scripts/main.gd` | Game flow and cameras |

## Correcting the map

The map in `city/` is finished and is the master copy: the game needs nothing else, and corrections go straight into it.
Streets are corrected in `city/map/streets.bin`, without any of the original data:

    python3 tools/edit_streets.py show 51.2465 6.7368     # which streets are there; fly mode (F3) shows the coordinates
    python3 tools/edit_streets.py set 77651 walk_r=20     # width, parking strips and pavements in decimetres
    python3 tools/edit_streets.py join 51.2337 6.7745     # a junction where two streets cross without one
    python3 tools/edit_streets.py move 51.2465 6.7368 1.5 0    # moves the nearest point of a street, metres east and south
    python3 tools/edit_streets.py tidy                    # takes out tiny stubs that end nowhere, closes short dead ends for riding
    python3 tools/edit_streets.py level                   # lets paths and side streets arrive at the height of the street they join
    python3 tools/edit_streets.py clean                   # takes out pieces of a few centimetres, after larger corrections
    python3 tools/mend_streets.py land                    # paths that cut into a hillside or run on a dam go back onto the land
    python3 tools/mend_streets.py even                    # pavements, cycle lanes and markings that break off for some metres go through
    python3 tools/mend_streets.py slope 51.2095 6.6901 - 51.2101 6.6902 46.6    # new heights from place to place, for bridges; - keeps one
    python3 tools/mend_streets.py passage 51.1938 6.8216 8                      # a street leads through a house, which gets a gate
    python3 tools/mend_houses.py show 51.2084 6.8528      # buildings around a place; drop NUMBER takes one out, hidden all that stand inside others

The game draws every street, junction and kerb from this one file (`scripts/paving.gd`), and one rides right on it. Its bends are
already rounded (`tools/round_bends.py`).

## How the city was made

The scripts below made the map once. **Running them again replaces the finished map and every correction in it**, so it is not
needed for playing or for changing the game.

`city/` (200 MB) is made from three sources, named in [CREDITS.md](CREDITS.md). Each script says at the top what it needs. In this order:

    uv run --script tools/build_city.py           # ground and buildings; downloads 5.5 GB, about 10 minutes
    python tools/build_map.py ...                 # map tiles, from a Geofabrik extract
    uv run --script tools/renew_houses.py         # newer houses from the city's 3D model (tools/fetch_city3d.py), no stumps
    python tools/build_streets.py city/map city/duesseldorf    # also moves and narrows streets between the houses (street_room.py)
    python tools/round_bends.py                   # rounds the bends of the streets
    uv run --script tools/level_ground.py         # takes the earth away in front of ground-floor windows; about 8 minutes
    python tools/build_trees.py CACHE city/map    # the city's trees; about 250 small downloads
    python tools/build_ground.py city/map city/duesseldorf EXTRACT.osm.pbf    # banks, brooks, boats, parked cars, fences; about 5 minutes
    python tools/build_furniture.py EXTRACT.osm.pbf city/map    # lamps, stops, traffic lights, benches; again after every build_streets
    python tools/build_overview.py city/map       # the land in the distance
    python tools/build_skytrain.py EXTRACT.osm.pbf city/duesseldorf    # the hanging railway at the airport
    python tools/aerial.py fetch                  # optional NRW aerial cache
    python tools/build_scenery.py                 # uses build_city dependencies and the cache

The optional scenery pass matches surveyed structures to industrial land and mapped golf bunkers.
It estimates extra trees in gardens, parks and open land from aerial colour and texture; one avenue and one old
willow that had no leaves in the photo are set by hand (`ROWS`, `GIANTS`), and strips of wood beside ways, belts and
scrub are marked, so that the game closes them below with bushes. `build_trees.py mend city/map` corrects heights that
the register has ten times too high, without a download. These trees are kept
separate from the measured public trees. Rebuild `gardens.bin` and `structures.json` together
after updating the map tiles or surveyed buildings.

`tools/fetch_city3d.py` downloads the city's houses with photos of their walls into `reference/city3d` (about 1 GB). They are only
a reference for the drawn facades; the game does not need the folder.

    python tools/build_facades.py                # storeys, windows and colours from that folder, see the script
    python tools/build_looks.py                  # which houses are silos, kiosks, shelters, estates; again after build_city, build_map or build_facades

`tools/ride_check.gd` rides through free roam and reports stutter. `tools/ride_lines.sh OUT.jsonl` rides every street by calculation and notes jerks, bumps and jumps.

## Changing a bike

The bikes were designed as CAD parts with Claude's 3D Builds. The designs themselves are private; their source is here, in
`art/road_bike/` and `art/cross_bike/`.

Export every part of a design as a binary STL in mm, in the
part's own axes, named after its file (`levers.stl`), into one folder. Then:

    godot --headless --path . -s tools/import_bike.gd -- cross FOLDER
    godot --headless --path . -s tools/bike_letters.gd           # the words on the frame, in our own block letters
    godot --headless --path . -s tools/bike_extras.gd            # places for the tape's patterns, and the bottles
    godot --headless --path . -s tools/make_light_models.gd      # lighter copies for the other riders

That simplifies the parts into `models/`. The bottles are not part of a design: `tools/bike_extras.gd` draws them from their outlines,
and `bottles` in the bike's entry says where they stand. To look at them: `tools/outfit_shots.gd -- OUT_FOLDER tape,bottle`. Everything else about a bike is its entry in
`scripts/bike_kit.gd`: name, weight, colours, which parts turn together, cables, and where
the hands and the bike computer go. A new entry there appears in the menu by itself.

The aero, steel, gravel, touring and future bikes have no design. `art/bikes/make.py` makes their frames, forks and wheels from a few lines of
measurements and takes levers, bar and brakes from the exported parts of the two others:

    uv run --with numpy,scipy,scikit-image python art/bikes/make.py ROAD_FOLDER CROSS_FOLDER OUT
    godot --headless --path . -s tools/import_bike.gd -- aero OUT/aero      # and the same for the others, then the three scripts above

Every bike keeps the saddle, the pedals and the grips of the road or the cross bike (`cockpit` in its entry), so the riders fit without further work.
The word on a frame needs a look of its own (such as `cream_word`): `tools/bike_letters.gd` replaces the whole surface of that look. `neon` in the entry says where light tubes go.

## Changing a rider

Both riders are one 3D Builds design as well, with its source in `art/riders/`. The part files are written by `art/riders/generate.py`, which holds
the body measurements. Parts named `man_...` belong to the man; the rest are the woman's, and he
uses hers wherever he has none of his own (gloves, shoes, helmet).

The heads come from two free (CC0) models by mint.gg, the
[girl](https://mint.gg/free-3d-models/anime-girl-base-mesh) and
[boy](https://mint.gg/free-3d-models/anime-boy-base-mesh) base meshes. `art/riders/heads.py` fits
them to the helmet and neck and draws the eyes, brows, mouth and helmet straps on them; its first
lines say how to run it. It writes those parts as finished STL files.

Export every other part as for a bike, one part at a time, into the same folder. That is the team kit.
`art/riders/wardrobe.py` makes all other clothes from those files, in about a minute and a half, and writes them
into the folder too. `art/riders/hair.py` then makes the hairstyles and the glasses for both heads, in half a minute.
Then import everything:

    uv run --with numpy,scipy,scikit-image python art/riders/wardrobe.py FOLDER
    uv run --with numpy,scipy,scikit-image python art/riders/hair.py FOLDER
    godot --headless --path . -s tools/import_rider.gd -- FOLDER
    godot --headless --path . -s tools/make_light_models.gd      # lighter copies for the other riders, after either import

The riders are sculpted in one pose, with their hands on the road bike's hoods. The importer works
out how skin and cloth follow the joints in `scripts/rider_kit.gd`. If you move a joint there, move
it in `generate.py` as well. Hands and shoes are sculpted for the left side and mirrored in the game.
Clothes are the body's own shape plus a few millimetres; `tests/bikes.gd` checks that no skin shows
through and that nothing floats.

To add a garment, write a function for it in `wardrobe.py` and an entry in `WEAR` in
`scripts/rider_kit.gd`; it then appears in the menu by itself. The first entry of each kind is the team kit.
A hairstyle is a function in `hair.py`: locks drawn along lines round the head, pressed flat under every helmet and
kept out of the clothes where they hang. Look at it on both riders before you keep it:

    godot --path . -s tools/outfit_shots.gd -- OUT_FOLDER helmet,jersey,bibs,gloves,shoes,pedal
    godot --path . -s tools/outfit_shots.gd -- OUT_FOLDER hair,hats,sway,face,glasses,colours
