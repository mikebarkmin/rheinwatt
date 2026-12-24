class_name Fit extends RefCounted
## Writes a ride as a FIT activity, the file that Strava, Polar Flow, Garmin Connect and others read.

const EPOCH := 631065600           # FIT counts seconds from 31 December 1989
const NO8 := 0xFF
const CRC := [0x0000, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401, 0xA001, 0x6C00, 0x7800, 0xB401, 0x5000, 0x9C01, 0x8801, 0x4400]
# base types: size, code
const ENUM := [1, 0x00]
const U8 := [1, 0x02]
const S16 := [2, 0x83]
const U16 := [2, 0x84]
const S32 := [4, 0x85]
const U32 := [4, 0x86]
const U32Z := [4, 0x8C]
const RECORD := [[253, U32], [0, S32], [1, S32], [2, U16], [3, U8], [4, U8], [5, U32], [6, U16], [7, U16], [9, S16]]


static func crc(data: PackedByteArray, sum := 0) -> int:
	for b in data:
		for half: int in [b & 0xF, b >> 4]:
			sum = ((sum >> 4) & 0x0FFF) ^ CRC[sum & 0xF] ^ CRC[half]
	return sum


static func _define(out: StreamPeerBuffer, slot: int, number: int, fields: Array) -> void:
	out.put_u8(0x40 | slot)
	out.put_u8(0)
	out.put_u8(0)                  # little end first
	out.put_u16(number)
	out.put_u8(fields.size())
	for f: Array in fields:
		out.put_u8(f[0])
		out.put_u8(f[1][0])
		out.put_u8(f[1][1])


static func _put(out: StreamPeerBuffer, slot: int, fields: Array, values: Array) -> void:
	out.put_u8(slot)
	for i in fields.size():
		var v := int(values[i])
		match fields[i][1]:
			ENUM, U8: out.put_u8(v)
			S16: out.put_16(v)
			U16: out.put_u16(v)
			S32: out.put_32(v)
			_: out.put_u32(v)


## points: [second, metres, watts, rpm, bpm (0: none), m/s, gradient, height, lat, lon] once a second; start: unix time.
## total: {seconds, metres, joules}
static func pack(points: Array, start: int, total: Dictionary) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	var t0 := start - EPOCH
	var file := [[0, ENUM], [1, U16], [2, U16], [3, U32Z], [4, U32]]
	_define(out, 0, 0, file)
	_put(out, 0, file, [4, 255, 1, 1, t0])                    # an activity, maker "development"
	var event := [[253, U32], [0, ENUM], [1, ENUM]]
	_define(out, 1, 21, event)
	_put(out, 1, event, [t0, 0, 0])                            # the timer starts
	_define(out, 2, 20, RECORD)
	var climbed := 0.0
	var heart := [0.0, 0, 0]                                     # sum, number, most
	var most := [0.0, 0.0, 0.0]                                  # speed, power, cadence
	var turns := 0.0
	var level: float = points[0][7]
	for p: Array in points:
		_put(out, 2, RECORD, [t0 + p[0], p[8] / 180.0 * 2147483648.0, p[9] / 180.0 * 2147483648.0, clampf((p[7] + 500.0) * 5.0, 0, 65534),
			p[4] if p[4] > 0 else NO8, clampf(p[3], 0, 254), p[1] * 100.0, p[5] * 1000.0, p[2], p[6] * 10000.0])
		if p[4] > 0:
			heart = [heart[0] + p[4], heart[1] + 1, maxi(heart[2], p[4])]
		most = [maxf(most[0], p[5]), maxf(most[1], p[2]), maxf(most[2], p[3])]
		turns += p[3]
		if absf(p[7] - level) > 1.0:                               # as bike computers do: small ups and downs do not count
			climbed += maxf(p[7] - level, 0.0)
			level = p[7]
	var end: int = t0 + ceili(total.seconds)
	_put(out, 1, event, [end, 0, 4])
	var mean: float = total.metres / maxf(total.seconds, 0.1)
	# one lap and one session with the same totals
	var both := [[253, U32], [2, U32], [7, U32], [8, U32], [9, U32]]
	var values := [end, t0, total.seconds * 1000.0, total.seconds * 1000.0, total.metres * 100.0]
	var sums := [clampf(mean * 1000.0, 0, 65534), most[0] * 1000.0, heart[0] / heart[1] if heart[1] else NO8, heart[2] if heart[1] else NO8,
		turns / points.size(), most[2], total.joules / maxf(total.seconds, 0.1), most[1], climbed]
	var lap := both + [[13, U16], [14, U16], [15, U8], [16, U8], [17, U8], [18, U8], [19, U16], [20, U16], [21, U16]]
	_define(out, 3, 19, lap)
	_put(out, 3, lap, values + sums)
	var session := both + [[14, U16], [15, U16], [16, U8], [17, U8], [18, U8], [19, U8], [20, U16], [21, U16], [22, U16], [5, ENUM], [6, ENUM], [25, U16], [26, U16]]
	_define(out, 4, 18, session)
	_put(out, 4, session, values + sums + [2, 58, 0, 1])       # cycling, virtual activity
	var act := [[253, U32], [0, U32], [1, U16], [2, ENUM], [3, ENUM], [4, ENUM]]
	_define(out, 5, 34, act)
	_put(out, 5, act, [end, total.seconds * 1000.0, 1, 0, 26, 1])
	var body := out.data_array
	var head := StreamPeerBuffer.new()
	head.put_u8(14)
	head.put_u8(0x20)
	head.put_u16(2140)
	head.put_u32(body.size())
	head.put_data(".FIT".to_ascii_buffer())
	head.put_u16(crc(head.data_array))
	var all := head.data_array + body
	var tail := crc(all)
	all.append_array([tail & 0xFF, tail >> 8])
	return all
