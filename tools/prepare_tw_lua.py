"""Point the VS Code launch at the current CMake-built WH3 mod pack."""

import argparse
import os
from pathlib import Path
import sys

from pack import write_output


def prepare(game, pack, list_name):
	if not (game / "Warhammer3.exe").is_file():
		raise ValueError(f"Warhammer3.exe is missing in {game}")

	if not pack.is_file() or pack.suffix.casefold() != ".pack":
		raise ValueError(f"Build the mod pack before debugging: {pack}")

	if Path(list_name).name != list_name or not list_name.endswith(".tw-lua-mods.txt"):
		raise ValueError("Use a project-specific .tw-lua-mods.txt name")

	folder = pack.parent.as_posix()
	for value in (folder, pack.name):
		if any(character in value for character in '"\r\n'):
			raise ValueError(f"Cannot use this path in a Warhammer mod list: {value!r}")

	lines = [
		f'add_working_directory "{folder}";',
		f'mod "{pack.name}";'
	]
	mod_list = game / list_name
	write_output(mod_list, ("\r\n".join(lines) + "\r\n").encode("utf-8"))
	return mod_list


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--pack", type=Path, required=True)
	parser.add_argument("--mod-list", required=True)
	args = parser.parse_args()

	try:
		game_setting = os.environ.get("WH3_GAME_DIR")
		if not game_setting:
			raise ValueError("Set WH3_GAME_DIR to the folder containing Warhammer3.exe before starting VS Code.")

		game = Path(game_setting).expanduser().resolve()
		mod_list = prepare(game, args.pack.resolve(), args.mod_list)
		print(f"Prepared {mod_list}")
	except (OSError, ValueError) as error:
		print(f"TW Lua debug preparation failed: {error}", file=sys.stderr)
		return 1

	return 0


if __name__ == "__main__":
	sys.exit(main())
