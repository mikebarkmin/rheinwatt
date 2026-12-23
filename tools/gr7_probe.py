# /// script
# requires-python = ">=3.10"
# dependencies = ["bleak>=1.0"]
# ///
"""Run uv run tools/gr7_probe.py to list devices, then repeat with the bike address."""
import argparse
import asyncio
import struct
import time

from bleak import BleakClient, BleakScanner


def uuid(short):
    return f"0000{short}-0000-1000-8000-00805f9b34fb"


def resistance(data):
    """Return the raw FTMS Indoor Bike Data resistance field, if present."""
    flags, = struct.unpack_from("<H", data)
    if not flags & (1 << 5):
        return None
    # More Data suppresses instantaneous speed. Optional fields precede resistance.
    offset = 2 if flags & 1 else 4
    for bit, size in enumerate((2, 2, 2, 3), start=1):
        if flags & (1 << bit):
            offset += size
    return struct.unpack_from("<h", data, offset)[0]


async def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("address", nargs="?")
    parser.add_argument("--seconds", type=int, default=60)
    args = parser.parse_args()
    if not args.address:
        devices = await BleakScanner.discover(timeout=10, return_adv=True)
        for device, adv in devices.values():
            label = "FTMS" if uuid("1826") in adv.service_uuids else ""
            print(device.address, adv.local_name or device.name or "unnamed", label)
        return

    async with BleakClient(args.address) as bike:
        for service in bike.services:
            print(service.uuid, service.description)
            for char in service.characteristics:
                print(" ", char.uuid, char.description, ",".join(char.properties))
        feature = bike.services.get_characteristic(uuid("2acc"))
        if feature and "read" in feature.properties:
            try:
                fields, targets = struct.unpack_from("<II", await bike.read_gatt_char(feature))
                print("Advertised resistance reporting:", bool(fields & 128))
                print("Advertised resistance target:", bool(targets & 4))
                print("Advertised power target:", bool(targets & 8))
            except Exception as error:
                print("Feature read failed:", error)
        stream = bike.services.get_characteristic(uuid("2ad2"))
        if not stream:
            print("No standard Indoor Bike Data characteristic found.")
            return
        levels = set()
        start = time.monotonic()

        def sample(_, data):
            try:
                value = resistance(data)
                if value is not None:
                    levels.add(value)
            except struct.error:
                value = "truncated"
            print(f"{time.monotonic()-start:5.1f}s resistance_raw={value} {data.hex()}", flush=True)

        await bike.start_notify(stream, sample)
        await asyncio.sleep(args.seconds)
        print("Distinct raw resistance values:", sorted(levels))


if __name__ == "__main__":
    asyncio.run(main())
