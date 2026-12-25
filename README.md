# Rheinwatt

Indoor cycling through an anime-style Düsseldorf. Your measured power sets the speed, hills slow you down, and some 5,700 km of
real streets and paths are ready to ride: free, offline and without an account.

![Riding along Luegallee in Oberkassel](docs/luegallee.jpg)

| | |
|---|---|
| ![The Rhine meadows with Rheinkniebrücke](docs/rhine.jpg) | ![First person view](docs/first_person.jpg) |
| ![Burgplatz at Christmas, at night](docs/night.jpg) | ![The training plan](docs/plan.jpg) |

- **A real city:** Düsseldorf, Meerbusch and Ratingen with surveyed ground, about 530,000 buildings, 44 landmarks modelled by hand, trams, trees and street signs.
- **Your own routes:** GPX files, free roam with a choice at every junction, or tours by length and effort.
- **Real sensors:** power, cadence and heart rate over Bluetooth and ANT+.
- **Training:** workouts, FTP tests and a [plan built on research](TRAINING.md) that adapts to missed days and to how you feel.
- **A radio:** five stations with 80 songs of its own that follow the effort, and a host.
- **Company:** other cyclists, races, sprints and your own ghost.

Rheinwatt is made for bikes whose resistance you set yourself. It tells you when to change it; it does not control the trainer.
It is a hobby project, made and tested on Linux. The interface is in English and German.

## Start

    git clone --depth 1 https://github.com/mikebarkmin/rheinwatt.git
    cd rheinwatt
    godot --headless --path . --import     # once, after cloning
    godot --path .

You need [Godot](https://godotengine.org) 4.7 or newer. For real sensors you also need
[uv](https://docs.astral.sh/uv/), which fetches the Python packages on first use. The download is large, because the city is in it.

To have it in the app menu, with its own icon, run this once, and again after changes:

    sh tools/install_app.sh                # --remove takes it away again; rides and settings stay

It packs the game with the program for the sensors into one file under `~/.local/share/rheinwatt`, checks that nothing private is in it, and
starts it with your installed Godot (command `rheinwatt`). Rides and settings are shared with the version you start from this folder. Put your
own GPX files into `routes/` beside the saved rides, in `~/.local/share/godot/app_userdata/Rheinwatt`.

Choose a route, your sensors, bike and rider, then **Ride**. **On the map** shows where every route goes, how
high it climbs and how long you need for it at your FTP; there you can also
open a GPX track (the game keeps a copy) and delete your own ones. **Rider and bike** is where riders are added, renamed and deleted.
The route list includes GPX files in the project root and in `routes/`, regardless of extension case.
A ride that leaves the city map keeps its longest part inside, and the menu says so.

To ride your own tours from a Polar data export:

    python3 tools/polar_rides.py polar-user-data-export_...    # the newest 20 different ones; a number after it takes more

They appear in the route list by date. The export and `my_rides/` stay on your computer: git ignores both.
"Simulated" lets you try everything without hardware.

There are seven bikes, and the game remembers your choice:

![The seven bikes](docs/bikes.jpg)

| Bike | Weight | Air resistance | On gravel and cobbles |
|---|---|---|---|
| Road bike, red and white | 9.0 kg | as usual | as usual |
| Cross bike, grey and orange | 10.3 kg | as usual | loses half as much |
| Aero bike, mint | 8.4 kg | 5 % less | as usual |
| Classic steel bike, petrol | 10.6 kg | 2 % more | as usual |
| Gravel bike, sand and olive | 10.2 kg | 2 % more | loses about a third |
| Touring bike, green | 13.5 kg | 5 % more | loses about 60 % |
| Future bike, night blue with light | 7.0 kg | 8 % less | as usual |

The future bike has wheels without hubs and lines that glow in the dark. Any other bike can have neon tubes on its frame and in its wheels: menu, Outfit, Neon. The numbers are estimates that make the bikes feel different, not measurements. On smooth asphalt they all roll the same.

There are also two riders, a woman and a man. Either can ride either bike, and the choice is
remembered too. It only changes the look; your weight is a setting of its own.

**Outfit** beside the bike dresses the rider and changes their face. Drag to turn them, scroll to come closer:

| | Models |
|---|---|
| Hair | ponytail, short, bob, long, two braids, curls, undercut, low bun; 16 colours, the brows follow |
| Eyes | 11 colours |
| Glasses | none, sport shield, half rim, round, classic; frame and lens in 16 colours each |
| Helmet | road with vents, aero, round city helmet, trail with visor, cycling cap |
| Jersey | short sleeves, long sleeves, loose gravel shirt, wind vest over a jersey; six patterns |
| Bibs | race shorts, below the knee, long tights, loose gravel shorts |
| Gloves | short fingers, long fingers, padded winter gloves, none |
| Shoes | road with dials, lace-up, high gravel boot, rain overshoe |
| Bar tape | eight patterns: as the bike came, plain, two parts, spiral, hoops, dots, splashes, fade; two colours |
| Bottles | sport, insulated, steel flask, aero or none; one or two; seven prints with the skyline of Düsseldorf among them; bottle, print, lid, nozzle and cage in 16 colours each |

Clothes have two or three colours of their own. **Surprise me** picks something at random and **Team kit**
goes back to the start, without glasses. Both leave hair and eyes alone; **Surprise me** changes those
when Hair or Eyes is open. Every rider profile keeps its own outfit. The riders you meet wear theirs.

## Düsseldorf, Meerbusch and Ratingen

Choose **Free roam** as the route to ride wherever you like: about 5,700 km of real streets and paths,
offline, from Osterath to Mettmann and the Neandertal, and from the south of Düsseldorf to Lintorf. Type where to start: a street, a district, a park, a lake, a museum, a sight
("Rheinturm", "Kö-Bogen", "Aaper Wald"), a street in a certain place ("Dorfstraße, Ratingen"), or an openstreetmap.org link. Before each junction a list on the left shows where the streets lead;
← and → choose, otherwise you ride straight on. One-way streets are respected. The small map shows
the way ahead.

Inside this area, for free roam and for GPX files with real surroundings on, the ground and some 530,000
buildings have their surveyed heights and roofs. 44 landmarks, among them the Rheinturm, the Gehry
buildings and the Rhine bridges, are modelled by hand. The big bridges have their own railings, walls,
paving and lamps.

Streets have their own cross-section: lanes, cycle lanes (also protected ones), parking strips and pavements
come from the map's tags. Where a tag is missing, the usual German width for that type of street is used, and
in side streets the measured space between the houses decides how much parking and pavement fits. You ride where a cyclist would:
in the cycle lane, or about a metre from the edge. Tram and light rail lines have rails, wires and masts. Some
120,000 trees on public ground in Düsseldorf stand where they really are, with their real height, crown and kind.

## Real surroundings elsewhere

**Real surroundings (OpenStreetMap)** in the menu replaces the invented land with the mapped one:
buildings with their heights and roofs, woods, water, fields, side roads, railways, trees, street
lamps, hedges, and gravel where the road is gravel. Signs show the street you turn into, side streets
with arrows, bus and tram stops, and in yellow each new district or town; the blue strip under the
numbers always says where you are. It works for any GPX file where
OpenStreetMap has data; the sample route Oberkassel (Düsseldorf) shows it. The map is fetched 5 km
at a time from the public server overpass-api.de, **which gets to see where your route runs**, and
is kept in `~/.local/share/godot/app_userdata/Rheinwatt/osm/`, so each stretch is fetched only once.
The server can take a minute; until then the land is plain. The switch is off by default.

| Key | Action |
|---|---|
| V | Next view: third person, first person, side, overview |
| Space / Esc | Pause |
| ← / → | Free roam: choose the street at the next junction |
| B | Free roam: turn round |
| Up / Down | Change simulated power |
| R | Choose which cyclist you meet next |
| F | Call a cyclist; when they are there: follow or leave |
| S | Start or cancel a sprint while somebody is there |
| M | Sound off and on |
| T | Radio |
| N / Shift+N | Next track / next station |
| L | Next time of day |
| F3 | Fly mode, see below |
| F11 | Full screen |
| F12 | Picture without the display, in the folder behind Settings, My pictures |

**Fly mode** (F3, or "Fly" in the menu) is for checking the map. Move with WASD, Q and E, look
with the mouse; Shift is fast, Ctrl slow, the wheel sets the speed. Streets that can be ridden are pink, junctions
yellow, dead ends red (H hides the colours). The panel shows frame rate, position and what the cross points at. C copies
the position; pasted into the "Go to" field (G), it gives the same view again. F3 or Esc goes back; a ride stays paused.

Press **M** to mark a fault. **Ctrl+V** pastes a copied image into the mark and can also start a mark directly.
Paste again to replace the reference, or press Ctrl+Backspace to remove it. Enter saves the note, game screenshot
and optional reference PNG in `review/`. Esc discards the draft. N visits the next open finding.

`python3 tools/findings.py list` shows all findings. `sh tools/scan.sh` searches the map for houses and trees in the road, low
bridges and missing links; `python3 tools/findings.py sync` takes these and the marks into the list and closes what is repaired.
`tools/look.sh` makes pictures of any place, `tools/aerial.py` the aerial photo of it.

Move the mouse to see the buttons; they fade away after three seconds. Averages are on the pause screen.

The road edges show the gradient where it is not flat: blue is downhill, then yellow, orange
and red. On manual bikes, a banner suggests resistance changes during free riding.

Rides are saved as CSV, one row per second, in
`~/.local/share/godot/app_userdata/Rheinwatt/rides/`, and as FIT activities in `rides/fit/` there, which you can upload
to the usual training sites as a virtual ride.

## How it feels

- **Ground:** gravel and cobbles slow you down a little, sound different and shake the view in first person
  (**Rough roads shake** in the menu turns that off).
- **Bends:** the bicycle brakes by itself before a sharp bend and never pushes you faster than your power does.
- **Slipstream:** close behind another cyclist you need clearly less power. The card shows when you are in it.
- **Sound:** tyres, wind, freewheel, birds and leaves, the city, gulls and water by the Rhine. The slider is in the menu.
- **Time of day:** misty morning, midday, evening sun, night, or as it is outside now. At night windows, shops, street
  lamps and trams are lit. Every bicycle has a white front and a red rear lamp, lit from the evening on,
  and the bike computer has a backlight.

In the city the streets are alive: trams on their rails, people on pavements and promenades, now and then a cyclist or a car
coming the other way, and ships on the Rhine. They all keep out of your way.

## Reasons to come back

- **Your best ride:** on a GPX route a pale figure rides your best time so far, and the display shows how far you are ahead or behind.
- **Timed stretches:** bridges, climbs and long straight roads in the city are timed in both directions, in free roam as well.
  Each rider profile keeps its own best times.
- **Workouts:** choose one under **Sensors**. The steps follow your FTP, a compatible trainer holds the power (ERG), and nobody interrupts you.

### Tours

The **Tour:** entries in the list of routes are loops over the city map: nine of them, flat or hilly. Choose a **Length** (5 to 60 km,
depending on the tour) and an **Effort**. *Easy* and *Steady* ask for even power with a little more on climbs; *Brisk* adds pieces of about
seven minutes at 88 % of your FTP; *Hard* adds pieces of about three minutes at 108 %, on climbs where there are any. *As I like* sets no targets.
Effort also works with your own GPX files. The menu shows the distance, the climbing and about how long it takes.

### Seasons

**Season** in the menu, or K during a ride: summer, rain, autumn leaves, autumn rain, snow, and Christmas with lights in the pedestrian streets and the old town. "As the calendar says" picks by date. It is not the real weather: the game looks nothing up. Rain and snow do not make you slower.

### Workouts that fit

- **Easier / Harder** (- and +) turns the targets by 3 % during a workout. Next time the same workout starts a little harder if you held
  it well and easier if you could not. A new FTP starts at 100 % again. FTP tests cannot be turned.
- *Strong legs* and *Quick legs* train the cadence. *Endurance by pulse* lets the power follow your heart rate zone 2.
- **Own** beside the workout list makes your own workouts, and opens `.zwo` files from other programs. They are kept in `user://workouts`.

### While you ride

- **Pause when I stop:** four seconds without pedalling stop the clock and the workout until you go on. Rolling downhill counts as riding.
  Not with simulated power, and not in races.
- **Spoken cues** says intervals, climbs and pauses. The sentences are put together from recordings, so nothing is needed from your system or from the internet. The language can be chosen beside the switch.
- **Language** is at the top of the menu: English or German, at first the one of your system. The spoken cues go along, but have their own choice as well.
- **Radio** (T): five stations play music that follows your ride: rock, techno, synthwave, drum and bass, and funk, with sixteen songs each. Every
  song has a title, an invented artist and a cover; click a cover to hear that song. The arrows tune and change the volume, N is the next track.
  Watts and cadence drive the music. The cadence sets the tempo: one beat is one turn of the pedals (one leg below 72 rpm, unless it is calm).
  The watts, as a share of your FTP, set how wild it is: four levels from calm to all out, and within them it gets louder and brighter with every
  watt. In a workout the prescribed watts and cadence lead and you follow the music; steps without a cadence get 84 rpm when easy up to 92
  when hard. Before a hard interval or a race the music builds up, and the chorus begins with it. After it the music winds down over four bars,
  or two in a short recovery. It gets quieter while the cues are spoken.
- **The host:** Livia greets you when you tune in, names every second song and has a word for the half of a workout, a whole hour, or rain and snow.
  She keeps silent in hard parts, in races and while the cues are spoken. In English the voice does not name songs, as it cannot say the
  German names. The switch is in the radio.
- **Your own player:** on Linux the station *Player* (AUX) shows and controls Spotify or any other player that speaks MPRIS: title, artist, cover,
  play, back and next. It starts when you tune to it and pauses when you tune away. Such music does not follow your ride. Covers come from the
  address the player names, for Spotify from its own server.
- **Drink reminder:** every 15 minutes. **Training zones** has a pulse limit of your own choice; it is off at first and no medical advice.
- Before a climb the GR7 display names a resistance level, once it knows your bike (see *Sensors*). You set it yourself.
- **Nothing gets lost:** the ride is written to disk every eight seconds. After a crash the game offers to go on where you were, or to save it.

### Rides and plan

**Progress > All rides** shows power, pulse and height over time, the time in each zone and the way you took. *Watts for each heartbeat* in the
steady parts rises when your endurance does.

**Progress > Weekly plan** makes a training plan. Choose what for (raise your FTP, ride a long distance, climb better, keep your form), how many
weeks, how many hours and which days. It then

- begins with what you really did in the last four weeks, workouts from your Polar watch included, and grows by about 7 % a week;
- goes through base, build and peak, with an easier week every fourth and less riding before the goal, and ends with an FTP test or your long ride;
- gives you one or two hard rides a week (three if you have six days and eight hours) and keeps the rest easy;
- makes a workout longer once you have held it, and repeats it if you have not;
- moves a hard ride you missed to a later day of the week that has room, lets easy ones go, and steps back after two empty weeks. After three
  weeks without training it asks for a new FTP test first;
- listens to how you feel today (fresh, tired, ill), to a bad night and to days that were much more than usual;
- names two days for heavy strength training if you want it, and ticks them off when the watch has recorded it.

**Why like this?** on that page names the studies behind each rule and how sure they are; [TRAINING.md](TRAINING.md) has the details and links.

### Progress

**Progress** in the menu shows the last twelve weeks (training load, hours or kilometres), your best power over 5 seconds, 1, 5 and 20 minutes, and one suggestion for today: easy, long and steady, hard, a test or rest. It never suggests hard training two days running. A load of 100 is one hour at your FTP. Only rides with measured power count for load and records; simulated power counts as time and distance. New records are announced during the ride. Each rider has their own logbook; rides from before there was one can be taken over there.

The workout list has two **FTP tests**: a ramp that gets harder every minute until you can no more (FTP = 75 % of your best minute), and twenty minutes as hard as you can (95 % of the mean). The game offers the result as your new FTP; power zones follow unless you have set them by hand.

### Workouts in the city

Hard intervals give you somebody to catch: a tram where one can run ahead of you, otherwise Mika, Liv or Sam. Hold the target and you arrive just before the interval ends; fall short and they get away. After each hard interval the game says how steadily you held power and cadence. On a GR7 bike it also names the resistance level for the present and the next target, once it has learnt enough from your rides with a power meter. You still set the level yourself.

### Today's task

The menu shows one small task a day, for example two Rhine bridges or ten minutes in zone 2. The game counts how many days in a row you have done it.

### Polar Flow

If you record with a Polar watch, **Progress > Polar Flow** also counts your workouts of all sports, and last night's Nightly Recharge, for load and suggestion. The game only reads. A ride in the game that the watch records as well counts once.

1. Open https://admin.polaraccesslink.com, log in and create a client. Redirect URL: `http://localhost:8723/polar`
2. Copy its client ID and client secret into the game, press Connect, and log in with your browser.

Polar only hands out workouts that were synchronised after you connected, and at most 30 days back. The load of other sports is an estimate from the mean pulse; the beginning of your heart rate zone 5 counts as the threshold. Key and permission are kept unencrypted in `user://polar.cfg`, readable for your user account only. **Disconnect** deletes them and ends the permission at Polar.

### Explorer map

Every street with a name that you ride is coloured on the **Explorer map** and on the small map, with a percentage for each of the 105 districts. 48 landmarks and Rhine bridges can be collected; click one to start there. After changing the streets of the map, run `godot --headless --path . -s tools/explore_totals.gd`.

The city also hides a few **secrets**. The page tells how many there are and gives a hint for each; the rest is up to you.

## Meeting other cyclists

You start alone. After a while somebody comes into view about 110 m ahead, with their name above them. You
catch up, they say hello, and you have 20 seconds to answer: **F** follows them, **S** challenges them to a sprint,
or you simply ride on. Then they let you go and you are alone again for one or two kilometres. Mika, Liv and
Sam take turns; every fourth time all three ride together. At the end of the ride you see how many you met and
how many sprints you won.

While you are alone, **R** chooses who comes next and **F** calls them at once.
If you turn off or turn round before you have caught up, you miss them.

Set your functional threshold power (FTP) in your rider profile. It starts at 200 W.
It sets the power for all three:

| Level | Cyclist | Follow | Sprint opponent |
|---|---|---|---|
| 1 | Mika | 60% FTP | 105% FTP |
| 2 | Liv | 75% FTP | 125% FTP |
| 3 | Sam | 90% FTP | 150% FTP |

Select a compatible Bluetooth FTMS trainer as the power source for automatic ERG.
**Follow** requests the selected power and shows **ERG** when the trainer accepts.
**Manual target** means you adjust the resistance yourself, including on the GR7.
**Sim ERG** holds simulated power at the target. Leaving, pausing, starting a sprint
or losing the power signal ends Follow.

**Sprint** lets you catch up, then gives you a three-second countdown and a 15-second race.
Your opponent starts alongside you at your speed with the same total mass.
The gap is positive when you lead. Reaching the finish gate ends the sprint early.

**Races.** Press **E** while riding alone, or when all three turn up together: 4 km against eight others from a rolling start. They sit in the slipstream, take turns at the front, attack and sprint. At your FTP you can stay with them if you use their wheels. The way is set until the finish; E again stops the race.

Mika, Liv and Sam **remember** every sprint. Whoever you beat trains harder, whoever beats you gets a little easier, and they ask for a rematch. Their power is a share of your FTP, so they grow with you.

## Training zones

Choose **Training zones** under **Sensors**. Enter the lowest value for each
of zones 2 through 5 in watts and beats per minute. Lower readings fall in zone 1.
The initial thresholds are examples. **Save** stores your changes for the selected rider.
During a ride the number colour, zone label and highlighted bar segment show your current zone.

## Sensors

Open **Select sensors** for the current rider. Wake the devices, press **Scan
Bluetooth**, choose a device and press **Connect**. Repeat for each device.
For manual pairing choose a Bluetooth sensor type and enter its name or address,
or choose ANT+ power or heart rate and enter its device number. Press **Add manually**.
Use the address to distinguish two Bluetooth sensors with the same name.

Check live readings in **Devices**. Under **Use for**, choose power, cadence,
resistance and heart rate separately. One device can supply several measurements.
For example, choose the Assiomas for power and cadence, JFICcycle for resistance,
and a chest strap for heart rate. Press **Done** to save. Choose a real power
source before riding if you want measured watts. New riders start in simulation.

The menu shows potential measurements based on the device's services. Some
devices omit optional fields. A missing measurement never switches to another
sensor. **Remove** forgets a device for this rider and turns off its assignments.
Previous settings are imported when you open the rider profile.

With an external meter and a GR7 connected, Rheinwatt saves stable five-second
samples in `user://gr7_calibration.cfg`, grouped by bike, level and 5 rpm cadence
bin. Riders share this data. Gradient cues still use the route alone.

To check both sensors without the game, use one of these commands.

    uv run bridge/sensor_bridge.py --power assioma --gr7 --print
    uv run bridge/sensor_bridge.py --power ant --power-id 12345 --gr7 --print

- **Bluetooth:** many sensors allow only one or two connections. Disconnect your phone or
  bike computer if yours is not found.
- **ANT+:** needs a USB stick and permission to use it:

      sudo cp bridge/99-ant-usb.rules /etc/udev/rules.d/
      sudo udevadm control --reload-rules && sudo udevadm trigger

- If a sensor goes quiet, the last value is held for 3 seconds and then drops to 0.
- Some Assioma Duo owners report that Bluetooth doubles the left pedal instead of
  adding both. Compare the reading with ANT+.

## Known limits

- The land beside the road is invented unless you switch on real surroundings; only the road follows
  your GPX heights.
- Outside the city area there are no measured heights, so mapped land follows the road's
  height. Bridges become embankments there. Tunnels are open road everywhere. In the city map a short
  tunnel below a street or a railway becomes an open cutting with a bridge over it (`underpasses` in `tools/build_streets.py`).
  Where the houses end for 120 m or more, streets have no pavements or parked cars, unless the map says so. The same goes for a side of a street where a field begins.
- The ground survey leaves out the banks at the ends of many bridges. `tools/street_level.py` therefore takes the height of the
  measured deck for the bridge and the road up to it, and brings streets that share asphalt to one height.
- Shape, height and position of all buildings are measured. In Oberkassel, Niederkassel, Lörick, Heerdt and the old town most facades
  also have their real number of storeys, wall colour and (about half of them) number of windows, read from the city's 3D model. Doors, bays and
  balconies, and all facades elsewhere, are made up to suit the type of building. Trees inside woods are invented too. Trams, cars, ships and people are made up on the way: no timetable, and they stop only for you.
- Cars are parked on one out of five places of the parking strips. Which places are taken is made up; the strips follow the map and the space between the houses.
- Parking strips mostly follow the map. We estimate tram mast locations and whether tracks lie in
  grass or gravel. Lamps on wires hang only over Luegallee, because the map does not say where else.
- Lamps, stops, traffic lights, benches and bins stand where the map has them, moved to the kerb where our street is wider.
  Streets between houses without any mapped lamp got invented ones. Most stops say which way they face only by their side of the street.
- The lower quay wall of the old town stands up to 9 m too far out in the river.
- Free roam cannot cross the Rhine on the Josef-Kardinal-Frings-Brücke (Südbrücke) yet.
- Where the map is silent, looks are guessed: house colours, and heights without a tag. Buildings
  closer than 4 m to the middle of your track are left out, because GPS tracks are not exact.
- A GPX file without elevation becomes a flat ride (the menu tells you).
- Distances can be slightly shorter than in the file, because GPS jitter is smoothed out.
- You cannot brake yourself; downhill speed is capped at 75 km/h.
- Settings and rides are plain files. There is no upload from the game.

## Working on it

[DEVELOPMENT.md](DEVELOPMENT.md) says how the game is built, how to correct the map and how to add bikes, clothes and songs.
`tests/all.sh` runs all checks.

## Licence

The code, the models, the songs and the covers are under the [MIT licence](LICENSE). **The map and the recorded voices are not:** the
map data is under the Open Database License, and the German voice must not be used commercially. [CREDITS.md](CREDITS.md) has the details.
