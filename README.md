# ClassicRacing

Ett rallyspel för Windows med klassiska bilar från 80- och 90-talet, gjort för att köras med ratt. Planen finns i [ärende 1](https://github.com/clbi/ClassicRacing/issues/1).

Just nu går det att köra rallysträckan Skogsvägen på tid med fyra bilar (Volvo 240, Saab 900 Turbo, Volvo 740 Turbo och Toyota Celica GT-Four) och att ställa in ratten.

## Ladda ner

**[Ladda ner senaste versionen för Windows](https://github.com/clbi/ClassicRacing/releases/latest)**

Välj zip-filen under Assets, packa upp den och starta `ClassicRacing.exe`. Windows kan varna för en okänd utgivare, eftersom spelet inte är signerat. Välj då "Mer information" och "Kör ändå".

## Utveckling

Projektet använder [Godot 4.8](https://godotengine.org/). Öppna `project.godot` i Godot, eller kör från kommandoraden:

```sh
godot --headless --path . --import                                     # första gången
godot --headless --path . --fixed-fps 120 --script res://tests/run_tests.gd            # tester
godot --headless --path . --script res://tests/run_audio_tests.gd      # tester för ljudet
godot --headless --path . --fixed-fps 120 --script res://tests/run_stage_tests.gd      # tester för rallysträckan, en robot kör hela
mkdir -p build
godot --headless --path . --export-release Windows build/ClassicRacing.exe
```

Exporten kräver att Godots exportmallar för Windows är installerade.

## Så hänger det ihop

| Del | Var | Ansvar |
| --- | --- | --- |
| `Drive` | `scenes/drive.tscn`, `scripts/drive/` | Startscenen. Ställer en bil på en bana och kopplar in förare, kamera, instrument och meny. |
| `Stage` | `scripts/stage/stage.gd`, `scenes/stages/` | Banan: startplats, underlag, återställning och tidtagning. Varje bana ärver `Stage`. |
| `Surface` | `surfaces/<namn>.tres` | Grepp, rullmotstånd och ojämnhet för ett underlag. |
| `Car` | `scenes/car.tscn`, `scripts/car/` | Körfysiken. Samma scen för alla bilar. |
| `CarSpec` | `cars/<bil>/<bil>.tres` | Allt som skiljer en bil från en annan. |
| Modell | `assets/cars/<bil>/` | Bilens utseende. Utan modell visas en enkel låda. |
| `CarAudio` | `scenes/audio/car_audio.tscn` | Bilens ljud. Får sina värden av `Car`. |
| Ratten | `scripts/wheel/`, `scenes/wheel_test.tscn` | Tar reda på hur ratten är kopplad och sparar det. |

Mått är i meter, framåt är -Z och uppåt +Y. Bilens origo ligger på marken mitt mellan axlarna. Kollisionslager 1 är mark, 2 är bilar och 3 är lösa föremål.

En ny bil blir automatiskt provkörd av testerna när den får en mapp i `cars/`.

### Rallysträckan

`scripts/stage/skogsvagen.gd` beskriver sträckan: kurvor, krön, sjö, stugor och timmer. Allt annat byggs av koden när spelet startar, så en ändring där räcker för att lägga om vägen.

| Klass | Ansvar |
| --- | --- |
| `RallyStage` | Sätter ihop sträckan och följer bilen längs vägen. |
| `StageRoute` | Vägens mittlinje: läge, riktning och var på vägen något befinner sig. |
| `StageTerrain`, `StageForest`, `StageProps` | Väg och mark, växtlighet, portar och hus. |
| `NatureMeshes` | Träd, växter och stenar, byggda av fotograferade grenar och bark. |
| `StageClock`, `BestTimes`, `StageHud` | Nedräkning och tider, sparade bästa tider per bil, texten på skärmen. |

Texturer till mark, bark och himmel är fotografier med fri licens, se `CREDITS.md`. Grenar och gräs i `assets/nature` sätts ihop av `tools/nature/generate.py`. Träden på långt håll är bilder av de detaljerade träden. Gör om dem efter en ändring av ett träd (kräver en skärm):

```sh
godot --path . --rendering-method forward_plus --script res://tools/nature/bake_trees.gd
```

Grusplanen finns kvar i `scenes/stages/gravel_pad.tscn`. Byt `stage_scene` i `scenes/drive.tscn` för att köra där.

### Ljud

Ljuden i `assets/audio` byggs av `python3 tools/audio/generate.py` (kräver numpy, scipy och ffmpeg) från riktiga inspelningar i `tools/audio/sources`. Vem som spelat in vad står i [CREDITS.md](CREDITS.md), som ska följa med spelet. Volymen för motor, däck och omgivning ställs in per buss i `default_bus_layout.tres`.

Så här spelar du in en kort påhittad körning med spelets riktiga ljudmix, för att lyssna efter en ändring:

```sh
godot --headless --path . --script res://tests/record_audio.gd -- volvo_240 korning.wav
```
