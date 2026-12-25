"""python3 tests/test_bridge.py   (needs no packages and no hardware)"""
import asyncio
import struct
from types import SimpleNamespace
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent.parent / "bridge"))
import sensor_bridge as b


class Parsing(unittest.TestCase):
    def test_heart_rate(self):
        self.assertEqual(b.parse_heart_rate(bytes([0x00, 142])), 142)
        self.assertEqual(b.parse_heart_rate(bytes([0x01, 0x2C, 0x01])), 300)

    def test_power_only(self):
        self.assertEqual(b.parse_power(bytes([0, 0, 210, 0])), (210, None))

    def test_negative_power_is_zero(self):
        self.assertEqual(b.parse_power(bytes([0, 0, 0xFE, 0xFF]))[0], 0)

    def test_crank_after_all_optional_fields(self):
        flags = 0x01 | 0x04 | 0x10 | 0x20
        data = flags.to_bytes(2, "little") + (250).to_bytes(2, "little") + bytes(1 + 2 + 6)
        data += (1000).to_bytes(2, "little") + (2048).to_bytes(2, "little")
        self.assertEqual(b.parse_power(data), (250, (1000, 2048)))

    def test_cut_off_packet(self):
        self.assertEqual(b.parse_power(bytes([0x20, 0, 100, 0])), (100, None))


class IndoorBike(unittest.TestCase):
    def test_external_meter_keeps_only_resistance(self):
        packet = bytes.fromhex("6400 0000 b400 0600 2c01")
        self.assertEqual(b.parse_gr7(packet, False), {"resistance": 6})
        self.assertEqual(b.parse_gr7(packet, True), {"resistance": 6, "cadence": 90, "power": 300})

    def test_split_packet_and_brake(self):
        packet = bytes.fromhex("7f00 0000 a100 0000 000000 0c00 0100")
        self.assertEqual(b.parse_gr7(packet, True), {"cadence": 80.5, "resistance": 0, "power": 1})
        self.assertEqual(b.parse_gr7(bytes.fromhex("4100 ff00"), False), {})

    def test_missing_power_and_truncation(self):
        self.assertEqual(b.parse_gr7(bytes.fromhex("2100 0500"), True), {"resistance": 5})
        with self.assertRaises(b.struct.error):
            b.parse_gr7(bytes.fromhex("2100 05"), False)


class CadenceTest(unittest.TestCase):
    def test_rpm_with_counter_overflow(self):
        c = b.Cadence()
        c.update((65535, 65000), 0)
        self.assertEqual(c.update((0, (65000 + 683) & 0xFFFF), 1), 90)

    def test_holds_briefly_then_zero(self):
        c = b.Cadence()
        c.update((1, 0), 0)
        c.update((2, 1024), 1)
        self.assertEqual(c.update((2, 1024), 2), 60)
        self.assertEqual(c.update((2, 1024), 4), 0)


class MultipleDevices(unittest.TestCase):
    def test_discovery(self):
        self.assertEqual(b.advertised_kinds("JFICcycle", []), ["gr7"])
        self.assertEqual(b.advertised_kinds("Assioma", [b.POWER_SERVICE]), ["power"])
        self.assertEqual(b.advertised_kinds("", [b.CSC_SERVICE, b.HR_SERVICE]), ["hr", "cadence"])
        self.assertEqual(b.advertised_kinds("other", []), [])

    def test_cadence_sensor(self):
        cadence = b.Cadence()
        for rev in [1, 2]:
            packet = bytes([3]) + bytes(6) + b.struct.pack("<HH", rev, 1024 * rev)
            fields = b.measurement_fields("cadence", packet, cadence, True)
        self.assertEqual(fields, {"cadence": 60})

    def test_independent_ant_channels(self):
        from types import SimpleNamespace
        messages = []
        output = SimpleNamespace(send=lambda **fields: messages.append(fields))
        a, b_device = SimpleNamespace(), SimpleNamespace()
        b.bind_ant(a, "one", "power", output)
        b.bind_ant(b_device, "two", "power", output)
        for device, watts in [(a, 111), (b_device, 222)]:
            device.on_device_data(0, "standard_power", SimpleNamespace(instantaneous_power=watts, cadence=80))
        self.assertEqual([(m["sensor"], m["power"]) for m in messages], [("one", 111), ("two", 222)])


class TrainerTests(unittest.IsolatedAsyncioTestCase):
    is_connected = True

    def setUp(self):
        self.services = SimpleNamespace(get_characteristic=lambda c: True)
        self.writes = []
        self.reject = None
        self.control = {}
        self.messages = asyncio.Queue()
        self.trainer = b.Trainer(self, "bike", self)
        self.request = dict(sensor="bike", session=self.trainer.session, watts=180)

    async def read_gatt_char(self, key):
        if key == b.FTMS_FEATURE:
            return struct.pack("<II", 0, 8)
        return struct.pack("<hhH", 40, 400, 5)

    async def start_notify(self, key, callback):
        self.notify = callback

    async def write_gatt_char(self, key, data, response):
        self.writes.append(data)
        self.notify(key, bytes([128, data[0], 4 if data[0] == self.reject else 1]))

    def send(self, **msg):
        self.messages.put_nowait(msg)

    async def status(self):
        return (await asyncio.wait_for(self.messages.get(), 2))["erg_status"]

    async def test_follow_release_and_shutdown(self):
        task = asyncio.create_task(self.trainer.run(asyncio.Event()))
        self.assertEqual(await self.status(), "Manual target")
        self.assertEqual(self.writes, [])
        for _ in range(2):
            self.control["erg"] = self.request
            self.assertEqual(await self.status(), "ERG")
            self.assertEqual(self.writes[-2:], [bytes([0]), bytes([5, 180, 0])])
            if len(self.writes) == 2:
                self.control.clear()
                self.assertEqual(await self.status(), "Manual target")
                self.assertEqual(self.writes[-1], bytes([1]))
        task.cancel()
        with self.assertRaises(asyncio.CancelledError):
            await task
        self.assertEqual(self.writes[-1], bytes([1]))

    async def test_wrong_device_session_range_and_rejection(self):
        task = asyncio.create_task(self.trainer.run(asyncio.Event()))
        for change in (dict(session="old"), dict(sensor="other"), dict(watts=450), dict(watts=181)):
            self.control["erg"] = dict(self.request, **change)
            self.assertEqual(await self.status(), "Manual target")
            self.assertEqual(self.writes, [])
        self.reject = 5
        self.control["erg"] = self.request
        self.assertEqual(await self.status(), "Manual target")
        self.assertEqual([data[0] for data in self.writes], [0, 5, 1])
        task.cancel()
        with self.assertRaises(asyncio.CancelledError):
            await task


unittest.main()
