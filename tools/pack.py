"""Package the mod sources as an uncompressed WH3 PFH5 Mod pack."""

import argparse
from pathlib import Path
import struct
import tempfile


HEADER = struct.Struct("<4s6I")
ENTRY = struct.Struct("<IB")
MOD = 3


def source_files(source):
	files = []
	for path in sorted(source.rglob("*"), key=Path.as_posix):
		if not path.is_file() or not path.name.endswith((".lua", ".twui.xml")):
			continue

		key = path.relative_to(source).as_posix().replace("/", "\\").encode("ascii")
		data = path.read_bytes()
		data.decode("utf-8")
		if not data.endswith(b"\r\n") or b"\n" in data.replace(b"\r\n", b"") or b"\r" in data.replace(b"\r\n", b""):
			raise ValueError(f"{path} must use CRLF line endings")

		files.append((key, data))

	if not files:
		raise ValueError(f"No pack inputs in {source}")

	return files


def write_output(destination, data):
	destination.parent.mkdir(parents=True, exist_ok=True)
	with tempfile.NamedTemporaryFile(dir=destination.parent, suffix=".tmp", delete=False) as output:
		temporary = Path(output.name)

	try:
		temporary.write_bytes(data)
		temporary.replace(destination)
	finally:
		temporary.unlink(missing_ok=True)


def build(files, destination):
	index = b"".join(ENTRY.pack(len(data), 0) + key + b"\0" for key, data in files)
	header = HEADER.pack(b"PFH5", MOD, 0, 0, len(files), len(index), 0)
	write_output(destination, header + index + b"".join(data for _, data in files))


def verify(files, destination):
	pack = destination.read_bytes()
	magic, kind, dependencies, dependency_size, count, index_size, _ = HEADER.unpack_from(pack)
	if (magic, kind, dependencies, dependency_size, count) != (b"PFH5", MOD, 0, 0, len(files)):
		raise ValueError(f"{destination} has an unexpected PFH5 header")

	position = HEADER.size
	data_offset = position + index_size

	for key, data in files:
		size, compressed = ENTRY.unpack_from(pack, position)
		name_start = position + ENTRY.size
		name_end = pack.index(b"\0", name_start)
		position = name_end + 1

		if compressed or pack[name_start:name_end] != key or size != len(data):
			raise ValueError(f"Unexpected index entry for {key!r}")

		if pack[data_offset:data_offset + size] != data:
			raise ValueError(f"Incorrect packed data for {key!r}")

		data_offset += size

	if position != HEADER.size + index_size or data_offset != len(pack):
		raise ValueError(f"{destination} has unexpected trailing data")


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("source", type=Path)
	parser.add_argument("destination", type=Path)
	parser.add_argument("--verify", action="store_true")
	args = parser.parse_args()
	files = source_files(args.source)

	if args.verify:
		verify(files, args.destination)
	else:
		build(files, args.destination)


if __name__ == "__main__":
	main()
