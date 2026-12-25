#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["bleak>=1.0", "openant>=1.3.3"]
# ///
"""Reads multiple cycling sensors over Bluetooth or ANT+ and passes
the values to the game as JSON over UDP on localhost.

Check your sensors without the game:
    uv run bridge/sensor_bridge.py --power ble --hr ble --print
"""
import argparse
import asyncio
import json
import socket
import struct
import threading
import time

POWER_SERVICE = "00001818-0000-1000-8000-00805f9b34fb"
POWER_MEASUREMENT = "00002a63-0000-1000-8000-00805f9b34fb"
HR_SERVICE = "0000180d-0000-1000-8000-00805f9b34fb"
HR_MEASUREMENT = "00002a37-0000-1000-8000-00805f9b34fb"
BIKE_SERVICE = "00001826-0000-1000-8000-00805f9b34fb"
FTMS_FEATURE = "00002acc-0000-1000-8000-00805f9b34fb"
POWER_RANGE = "00002ad8-0000-1000-8000-00805f9b34fb"
CONTROL_POINT = "00002ad9-0000-1000-8000-00805f9b34fb"
BIKE_DATA = "00002ad2-0000-1000-8000-00805f9b34fb"
CSC_SERVICE = "00001816-0000-1000-8000-00805f9b34fb"
CSC_DATA = "00002a5b-0000-1000-8000-00805f9b34fb"
SERVICES = {
    "gr7": (BIKE_SERVICE, BIKE_DATA),
    "power": (POWER_SERVICE, POWER_MEASUREMENT),
    "hr": (HR_SERVICE, HR_MEASUREMENT),
    "cadence": (CSC_SERVICE, CSC_DATA),
}
GAME_TIMEOUT = 5.0   # stop when the game has been silent this long
STILL = 2.5          # seconds without a new pedal stroke before cadence is 0


def parse_heart_rate(data: bytes) -> int:
    """Bluetooth Heart Rate Measurement (0x2A37)."""
    return int.from_bytes(data[1:3], "little") if data[0] & 1 else data[1]


def parse_power(data: bytes):
    """Bluetooth Cycling Power Measurement (0x2A63) -> (watts, crank or None),
    where crank is (revolutions, time of the last one in 1/1024 s)."""
    flags = int.from_bytes(data[0:2], "little")
    watts = int.from_bytes(data[2:4], "little", signed=True)
    pos = 4
    pos += 1 if flags & 0x01 else 0   # pedal balance
    pos += 2 if flags & 0x04 else 0   # accumulated torque
    pos += 6 if flags & 0x10 else 0   # wheel revolutions
    crank = None
    if flags & 0x20 and len(data) >= pos + 4:
        crank = (int.from_bytes(data[pos:pos + 2], "little"), int.from_bytes(data[pos + 2:pos + 4], "little"))
    return max(watts, 0), crank


def parse_gr7(data: bytes, use_power: bool) -> dict:
    """FTMS Indoor Bike Data. Only forward watts and rpm for the selected meter."""
    flags, = struct.unpack_from("<H", data)
    pos = 2 if flags & 1 else 4
    message = {}
    for bit, size in enumerate((2, 2, 2, 3, 2, 2), 1):
        if not flags & (1 << bit):
            continue
        if bit == 2 and use_power:
            rpm, = struct.unpack_from("<H", data, pos)
            if rpm != 0xffff:
                message["cadence"] = rpm / 2
        elif bit == 5:
            level, = struct.unpack_from("<h", data, pos)
            message["resistance"] = level if 1 <= level <= 11 else 0
        elif bit == 6 and use_power:
            watts, = struct.unpack_from("<h", data, pos)
            if watts != -32768:
                message["power"] = max(0, watts)
        pos += size
    return message


class Cadence:
    """Turns crank revolution counters into rpm."""

    def __init__(self):
        self.last = None
        self.rpm = 0
        self.changed = 0.0

    def update(self, crank, now: float) -> int:
        if self.last is not None and crank != self.last:
            revs = (crank[0] - self.last[0]) & 0xFFFF
            ticks = (crank[1] - self.last[1]) & 0xFFFF
            if ticks and revs:
                rpm = revs * 60 * 1024 / ticks
                if rpm < 250:
                    self.rpm = round(rpm)
                self.changed = now
        elif now - self.changed > STILL:
            self.rpm = 0
        self.last = crank
        return self.rpm


class Output:
    """Sends to the game and notices when the game has gone away."""

    def __init__(self, port: int, echo: bool):
        self.control = {}
        self.echo = echo
        self.address = ("127.0.0.1", port)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.setblocking(False)
        self.heard = time.monotonic()

    def send(self, **message):
        if self.echo:
            print(json.dumps(message), flush=True)
            return
        try:
            self.sock.sendto(json.dumps(message).encode(), self.address)
        except OSError:
            pass

    def status(self, sensor: str, text: str):
        self.send(sensor=sensor, status=text)

    def game_alive(self) -> bool:
        if self.echo:
            return True
        while True:
            try:
                packet, sender = self.sock.recvfrom(65535)
                if sender != self.address:
                    continue
                if packet.startswith(b"{"):
                    self.control = json.loads(packet)
                    if self.control.get("stop"):
                        return False
                self.heard = time.monotonic()
            except BlockingIOError:
                break
            except OSError:   # port closed
                break
        return time.monotonic() - self.heard < GAME_TIMEOUT


# --- Bluetooth

def advertised_kinds(name, services):
    kinds = [k for k, (service, _) in SERVICES.items() if service in services]
    if name.lower().startswith("jfic") and "gr7" not in kinds:
        kinds.insert(0, "gr7")
    if "assioma" in name.lower() and "power" not in kinds:
        kinds.append("power")
    return kinds


async def discover(out, lock, request):
    from bleak import BleakScanner

    try:
        async with lock:
            found = await BleakScanner.discover(timeout=5, return_adv=True)
        devices = []
        for device, adv in found.values():
            name = adv.local_name or device.name or ""
            kinds = advertised_kinds(name, adv.service_uuids)
            if kinds:
                devices.append(dict(name=name, address=device.address, kinds=kinds))
        out.send(scan=request, found=devices)
    except Exception as error:
        out.send(scan=request, found=[], error=str(error)[:100])


def measurement_fields(kind, data, cadence, bike_power):
    if kind == "gr7":
        return parse_gr7(data, bike_power)
    if kind == "hr":
        return {"hr": parse_heart_rate(data)} if data else {}
    fields = {}
    if kind == "cadence":
        if not data or not data[0] & 2:
            return {}
        crank = struct.unpack_from("<HH", data, 7 if data[0] & 1 else 1)
    else:
        if len(data) < 4:
            return {}
        fields["power"], crank = parse_power(data)
    if crank is not None:
        fields["cadence"] = cadence.update(crank, time.monotonic())
    return fields


class Trainer:
    """FTMS target power for one connection. Never replay a target after reconnect."""

    def __init__(self, client, sensor, out):
        self.client, self.sensor, self.out = client, sensor, out
        self.session = str(time.monotonic_ns())
        self.responses = asyncio.Queue()
        self.owned = False
        self.applied = 0

    async def command(self, data):
        await asyncio.wait_for(self.client.write_gatt_char(CONTROL_POINT, data, response=True), 2)
        reply = await asyncio.wait_for(self.responses.get(), 2)
        if reply[:3] != bytes([0x80, data[0], 1]):
            raise ValueError("Trainer rejected command")

    def wanted(self):
        req = self.out.control.get("erg", {})
        if req.get("sensor") != self.sensor or req.get("session") != self.session:
            return 0
        watts = req.get("watts", 0)
        return watts if type(watts) is int and 0 < watts <= 540 else 0

    async def release(self):
        if self.owned:
            self.owned = False
            self.applied = 0
            try:
                await self.command(bytes([0x01]))  # Reset control parameters
            except Exception:
                # A failed reset must not leave the trainer controlled by this link.
                await self.client.disconnect()

    async def run(self, gone):
        try:
            if not all(self.client.services.get_characteristic(c)
                       for c in (CONTROL_POINT, FTMS_FEATURE, POWER_RANGE)):
                return
            features = await self.client.read_gatt_char(FTMS_FEATURE)
            if not struct.unpack_from("<I", features, 4)[0] & (1 << 3):
                return
            low, high, increment = struct.unpack_from("<hhH", await self.client.read_gatt_char(POWER_RANGE))
            await self.client.start_notify(CONTROL_POINT, lambda _, data: self.responses.put_nowait(bytes(data)))
        except Exception:
            return  # Keep reading measurements on bikes without usable ERG control.
        last = 0
        try:
            while not gone.is_set() and self.client.is_connected:
                watts = self.wanted()
                if watts != last:
                    last = watts
                    if not watts:
                        await self.release()
                    elif low <= watts <= high and (watts - low) % max(increment, 1) == 0:
                        try:
                            if not self.owned:
                                await self.command(bytes([0x00]))  # Request control
                                self.owned = True
                            if self.wanted() == watts:
                                await self.command(struct.pack("<Bh", 0x05, watts))
                                self.applied = watts
                        except Exception:
                            await self.release()
                    else:
                        await self.release()
                self.out.send(sensor=self.sensor, erg_session=self.session, watts=watts,
                              erg_status="ERG" if self.applied else "Manual target")
                await asyncio.sleep(0.2)
        finally:
            if not gone.is_set():
                await self.release()


async def run_ble(sensor, wanted, out, scan_lock, bike_power=False, kinds=None):
    from bleak import BleakClient, BleakScanner

    kinds = kinds or [sensor]
    service = SERVICES[kinds[0]][0]

    def matches(device, adv):
        if kinds[0] == "gr7" and not wanted:
            return (adv.local_name or device.name or "").lower().startswith("jfic")
        if wanted:
            name = (adv.local_name or device.name or "").lower()
            return wanted.lower() in name or wanted.lower() == device.address.lower()
        return service in adv.service_uuids

    def callback(kind, address):
        cadence = Cadence()

        def received(_, data):
            try:
                fields = measurement_fields(kind, data, cadence, bike_power)
            except struct.error:
                return
            if fields:
                out.send(sensor=sensor, bike_id=address, **fields)
        return received

    while True:
        try:
            out.status(sensor, "Searching (Bluetooth)")
            async with scan_lock:   # adapters dislike two scans at once
                device = await BleakScanner.find_device_by_filter(matches, timeout=8.0)
            if device is None:
                await asyncio.sleep(1)
                continue
            name = device.name or device.address
            out.status(sensor, f"Connecting to {name}")
            gone = asyncio.Event()
            async with BleakClient(device, disconnected_callback=lambda _: gone.set()) as client:
                subscribed = False
                for kind in kinds:
                    measurement = SERVICES[kind][1]
                    if client.services.get_characteristic(measurement):
                        await client.start_notify(measurement, callback(kind, device.address))
                        subscribed = True
                if not subscribed:
                    raise ValueError("No matching measurement on this device")
                out.status(sensor, f"Connected: {name}")
                if "gr7" in kinds and not out.echo:
                    await Trainer(client, sensor, out).run(gone)
                while not gone.is_set() and client.is_connected:   # after a sleep nobody may tell that the link is gone
                    try:
                        await asyncio.wait_for(gone.wait(), 5)
                    except asyncio.TimeoutError:
                        pass
            out.status(sensor, "Connection lost, retrying")
        except asyncio.CancelledError:
            raise
        except Exception as error:
            out.status(sensor, f"Bluetooth: {str(error) or type(error).__name__}"[:90])
            await asyncio.sleep(3)


# --- ANT+

def bind_ant(device, sensor, kind, out):
    """Keep callbacks and last-update time private to this ANT+ channel."""
    device.on_found = lambda: out.status(sensor, f"Connected: ANT+ {device.device_id}")
    if kind == "hr":
        device.on_device_data = lambda _p, _n, data: out.send(sensor=sensor, hr=data.heart_rate)
        return
    last = time.monotonic()

    def power(_page, page_name, data):
        nonlocal last
        last = time.monotonic()
        watts = data.instantaneous_power if page_name == "standard_power" else data.average_power
        fields = {"power": watts}
        if data.cadence != 0xFF:
            fields["cadence"] = data.cadence
        out.send(sensor=sensor, **fields)

    def heartbeat(_data):
        if time.monotonic() - last > STILL:
            out.send(sensor=sensor, power=0, cadence=0)

    device.on_device_data = power
    device.on_update = heartbeat


def run_ant(wanted: dict, out: Output):
    """One USB stick serves all requested ANT+ channels."""
    from openant.devices import ANTPLUS_NETWORK_KEY
    from openant.devices.heart_rate import HeartRate
    from openant.devices.power_meter import PowerMeter
    from openant.easy.node import Node

    while True:
        node = None
        try:
            node = Node()
            node.set_network_key(0x00, ANTPLUS_NETWORK_KEY)
            for sensor, (kind, device_id) in wanted.items():
                out.status(sensor, "Searching (ANT+)")
                device = (PowerMeter if kind == "power" else HeartRate)(node, device_id=device_id)
                bind_ant(device, sensor, kind, out)
            node.start()   # blocks
        except Exception as error:
            text = str(error) or type(error).__name__
            if "No backend" in text or type(error).__name__ == "DriverNotFound" or "not find" in text.lower():
                text = "no USB stick found"
            for sensor in wanted:
                out.status(sensor, f"ANT+: {text}"[:90])
        finally:
            if node is not None:
                try:
                    node.stop()
                except Exception:
                    pass
        time.sleep(4)


async def managed(out, ant_devices):
    """Apply the menu's Bluetooth connection list without interrupting other links."""
    lock = asyncio.Lock()
    tasks = {}
    scan = None
    request = 0
    ant = {}
    for key, spec in ant_devices.items():
        number = spec["wanted"]
        if number and (not number.isdecimal() or not 1 <= int(number) <= 65535):
            out.status(key, "Invalid ANT+ number")
        else:
            ant[key] = (spec["kinds"][0], int(number or 0))
    if ant:
        threading.Thread(target=run_ant, args=(ant, out), daemon=True).start()
    while out.game_alive():
        out.send(alive=True)
        devices = out.control.get("ble", {})
        for key in tasks.keys() - devices.keys():
            task = tasks.pop(key)
            task.cancel()
            await asyncio.gather(task, return_exceptions=True)
        for key, spec in devices.items():
            if key not in tasks:
                tasks[key] = asyncio.create_task(run_ble(key, spec["wanted"], out, lock, True, spec["kinds"]))
        if out.control.get("scan", 0) > request and (scan is None or scan.done()):
            request = out.control["scan"]
            scan = asyncio.create_task(discover(out, lock, request))
        await asyncio.sleep(0.5)
    pending = list(tasks.values()) + ([scan] if scan else [])
    for task in pending:
        task.cancel()
    await asyncio.gather(*pending, return_exceptions=True)


async def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--managed", type=json.loads, help="ANT+ devices for the interactive sensor menu")
    p.add_argument("--power", choices=["off", "ble", "ant", "assioma", "gr7"], default="off")
    p.add_argument("--gr7", action="store_true", help="read GR7 resistance over Bluetooth")
    p.add_argument("--gr7-id", default="", help="bike Bluetooth name or address (default JFIC prefix)")
    p.add_argument("--hr", choices=["off", "ble", "ant"], default="off")
    p.add_argument("--power-id", default="", help="Bluetooth name/address or ANT+ number; empty = first found")
    p.add_argument("--hr-id", default="")
    p.add_argument("--port", type=int, default=47800)
    p.add_argument("--print", action="store_true", help="print values instead of sending them to the game")
    args = p.parse_args()
    out = Output(args.port, args.print)

    if args.managed is not None:
        return await managed(out, args.managed)

    chosen = {"power": (args.power, args.power_id.strip()), "hr": (args.hr, args.hr_id.strip())}
    if args.power == "assioma":
        chosen["power"] = ("ble", args.power_id.strip() or "assioma")
    if args.gr7 or args.power == "gr7":
        chosen["gr7"] = ("ble", args.gr7_id.strip())
    ant = {}
    lock = asyncio.Lock()
    tasks = []
    for sensor, (radio, wanted) in chosen.items():
        if radio == "ble":
            tasks.append(asyncio.create_task(run_ble(sensor, wanted, out, lock, args.power == "gr7")))
        elif radio == "ant":
            if wanted and (not wanted.isdecimal() or not 1 <= int(wanted) <= 65535):
                out.status(sensor, "Enter an ANT+ number from 1 to 65535")
            else:
                ant[sensor] = (sensor, int(wanted or 0))
    if ant:
        threading.Thread(target=run_ant, args=(ant, out), daemon=True).start()
    while out.game_alive():
        out.send(alive=True)
        await asyncio.sleep(1)
    for t in tasks:   # disconnect cleanly, so the sensor is free again
        t.cancel()
    await asyncio.gather(*tasks, return_exceptions=True)


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
