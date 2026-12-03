# Starting Army Preset

Made by OpenAI.

A mod for Total War: Warhammer 3.

## Feature

1. Customize your starting crews when setting up the new campaign without entering the actual game.
2. Starting units can be saved as preset and only one exist. Every ledendary lords has their own starting units preset.
3. You starting unit will be replace immdiately when enter the game. This will be triggered only once per ledendary lord. Can be disabled when preset are completely empty. Original starting units will be retained.
4. Another ledendary lord's starting unit also apply the preset you save if you cofiderate at round 0.
5. Custom starting unit only effect player, AI won't be benefited.

## Build requirement

1. CMake 3.25 or higher
2. Python 3.8 or higher
3. Lua 5.1

## Build

```powershell
cmake --preset local
cmake --build --preset local
cmake --build --preset check
cmake --install out/build --config Release
```
