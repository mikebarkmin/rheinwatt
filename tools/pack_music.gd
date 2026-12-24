extends SceneTree
## Packs the instruments that tools/make_music.py has made:  godot --headless --path . -s tools/pack_music.gd -- FOLDER
## A .kit file is a line of JSON {sound: [rate, first byte, bytes, stereo]} and then the sounds as Godot keeps them (QOA), each after
## a quarter of a second of silence, see scripts/music.gd.

func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for genre: String in ["rock", "techno", "synthwave", "drumbass", "funk"]:
		var f := FileAccess.open("%s/%s.pcm" % [from, genre], FileAccess.READ)
		if f == null: continue
		var index: Dictionary = JSON.parse_string(f.get_line())
		var start := f.get_position()
		var out := {}
		var all := PackedByteArray()
		for what: String in index:
			var e: Dictionary = index[what]
			f.seek(start + int(e.at))
			var wide := 4 if e.stereo else 2
			var pcm := PackedByteArray()
			pcm.resize(int(Music.PAD * e.rate) * wide)
			pcm.append_array(f.get_buffer(int(e.size)))
			var s := AudioStreamWAV.load_from_buffer(_wav(pcm, int(e.rate), 2 if e.stereo else 1), {"compress/mode": 2})
			assert(s.format == AudioStreamWAV.FORMAT_QOA and s.stereo == e.stereo and s.mix_rate == int(e.rate))
			out[what] = [int(e.rate), all.size(), s.data.size(), 1 if e.stereo else 0]
			all.append_array(s.data)
		var w := FileAccess.open("res://music/%s.kit" % genre, FileAccess.WRITE)
		w.store_line(JSON.stringify(out))
		w.store_buffer(all)
		print(genre, " ", out.size(), " sounds, %.1f MB" % (all.size() / 1e6))
	quit()


func _wav(pcm: PackedByteArray, rate: int, sides: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_data("RIFF".to_ascii_buffer())
	b.put_u32(36 + pcm.size())
	b.put_data("WAVEfmt ".to_ascii_buffer())
	b.put_u32(16)
	b.put_u16(1)
	b.put_u16(sides)
	b.put_u32(rate)
	b.put_u32(rate * sides * 2)
	b.put_u16(sides * 2)
	b.put_u16(16)
	b.put_data("data".to_ascii_buffer())
	b.put_u32(pcm.size())
	b.put_data(pcm)
	return b.data_array
