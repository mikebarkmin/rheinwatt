# Credits and licences

The [MIT licence](LICENSE) covers what was made for Rheinwatt: the code, the bike and rider models, the landmarks, the songs, the covers,
the sounds and the texts. The parts below come from others, or are made from their work, and keep their own terms.

| Part | From | Terms |
|---|---|---|
| `city/`, `routes/oberkassel.gpx` | Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors | [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |
| `city/`: ground, buildings, trees | Geobasis NRW; Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt | [Datenlizenz Deutschland – Zero 2.0](https://www.govdata.de/dl-de/zero-2-0) |
| `city/facades.json`, `tools/facades.txt` | Descriptions of house fronts after photos on Wikimedia Commons and lists of protected buildings in the German Wikipedia; authors in `tools/facades.txt` | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| `music/*.kit` | Recorded instruments of the sound font MuseScore_General (*MS Basic*), with amplifiers and effects | MIT, see [music/LICENSE.md](music/LICENSE.md) |
| Heads of the riders | Anime [girl](https://mint.gg/free-3d-models/anime-girl-base-mesh) and [boy](https://mint.gg/free-3d-models/anime-boy-base-mesh) base meshes by mint.gg | CC0 |
| `voice/de.voice`, `voice/host_de.voice` | Computer voice "Livia" by [ElevenLabs](https://elevenlabs.io), recorded with the free plan | **Not for commercial use**; name elevenlabs.io when you pass it on |
| `voice/en.voice`, `voice/host_en.voice` | Computer voice "Jane" by [Mistral AI](https://mistral.ai) (Voxtral TTS) | Mistral's terms |

**If you pass on a changed map**, the Open Database License asks you to share it under the same licence. If you use the game commercially, take
the two German voice files out, then the game gives its cues only as text, or record them again with a paid plan (`tools/make_voice.py`).

No photos are in the game. The songs, bands, stations and artists are invented.

Rheinwatt has no connection to the makers of the devices and services it works with. Their names belong to them and only say
what works together: Polar, Spotify, Strava, Garmin, ANT+, Bluetooth and others.

Built with [Godot](https://godotengine.org/license) (MIT). The program for the sensors fetches its Python packages, named at the top of
`bridge/sensor_bridge.py`, when it is first started.
