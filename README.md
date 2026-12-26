# ClassicRacing

Ett rallyspel för Windows med klassiska bilar från 80- och 90-talet, gjort för att köras med ratt. Planen finns i [ärende 1](https://github.com/clbi/ClassicRacing/issues/1).

Just nu finns bara etapp 1: ett program som testar att ratten fungerar.

## Utveckling

Projektet använder [Godot 4.8](https://godotengine.org/). Öppna `project.godot` i Godot, eller kör från kommandoraden:

```sh
godot --headless --path . --import                                     # första gången
godot --headless --path . --script res://tests/run_tests.gd            # tester
mkdir -p build
godot --headless --path . --export-release Windows build/ClassicRacing.exe
```

Exporten kräver att Godots exportmallar för Windows är installerade.
