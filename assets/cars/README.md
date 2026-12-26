# Bilmodeller

Modellerna byggs av skripten i `tools/cars/`, så ändra där och bygg om i stället för att redigera `.glb`-filerna. Skripten ritar allt från grunden och använder inga färdiga modeller.

```sh
pip install bpy==5.3.1   # Blender som Python-modul, kräver Python 3.13
python tools/cars/build.py volvo_240 --preview /tmp/bilder
```

## Gränssnitt

En enhet är en meter, framåt är -Z, uppåt +Y och +X är bilens högra sida. Origo ligger på marken mitt mellan axlarna.

| Nod | Innehåll |
| --- | --- |
| `Body` | Kaross, glas, lampor och inredning |
| `WheelFL`, `WheelFR`, `WheelRL`, `WheelRR` | Hjul med origo i navet, rullar runt lokala X |
| `SteeringWheel` | Ratt, vrids runt lokala Z som pekar mot föraren |
| `DriverEye` | Tom nod där förarens ögon är |

Material som kan ändras från kod: `Paint`, `Glass`, `HeadlightGlass`, `BrakeLight`, `ReverseLight`, `Indicator`. De vita lamporna fram heter `ClearLens`, så att de inte tänds med backljusen.

## Material i spelet

`scripts/car/car_model_import.gd` byter ut modellens material när Godot importerar den, utifrån materialets namn:

- Lack, plast, däck och fälgar får `shaders/car_surface.gdshader`, med klarlack och vägdamm. Parametern `dirt` går från 0 (nytvättad) till 1 (efter en lång sträcka).
- Rutorna får `shaders/car_glass.gdshader`, som speglar mer ju snedare man ser på dem.
- Lampor och klädsel får små reliefer från `textures/`, som skapas av `python tools/cars/textures.py`.

En ny modell behöver `import_script/path` i sin `.glb.import` för att få de här materialen.

## Mått

Måtten är i meter. Hjulens z är avståndet från origo till fram- och bakaxeln.

| Bil | Hjulbas | Spårvidd fram | Spårvidd bak | Hjulradie | Hjulens z | Längd | Bredd | Höjd |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `volvo_240` | 2,650 | 1,42 | 1,36 | 0,307 | ∓1,3250 | 4,785 | 1,71 | 1,43 |
| `saab_900_turbo` | 2,517 | 1,43 | 1,44 | 0,3075 | ∓1,2585 | 4,687 | 1,695 | 1,41 |
| `volvo_740_turbo` | 2,770 | 1,47 | 1,46 | 0,3075 | ∓1,3850 | 4,785 | 1,75 | 1,41 |
| `toyota_celica` | 2,525 | 1,51 | 1,51 | 0,310 | ∓1,2625 | 4,410 | 1,745 | 1,30 |

Bredden är karossens, utan backspeglar. Celican är GT-Four av typen ST185. Hjulbas, spårvidd och yttermått kommer från publicerade data. Överhäng och övriga former är uppskattade efter foton. Registreringsskyltarna är påhittade.
