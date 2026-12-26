"""Build car models: python tools/cars/build.py [car ...] [--preview DIR]"""

import importlib
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))
CARS = ["volvo_240", "saab_900_turbo", "volvo_740_turbo", "toyota_celica"]


def main():
    args = sys.argv[1:]
    preview = None
    if "--preview" in args:
        i = args.index("--preview")
        preview = pathlib.Path(args[i + 1])
        del args[i:i + 2]
    for name in args or CARS:
        out = ROOT / "assets" / "cars" / name / f"{name}.glb"
        out.parent.mkdir(parents=True, exist_ok=True)
        importlib.import_module(name).build(out)
        if preview:
            import preview as pv
            preview.mkdir(parents=True, exist_ok=True)
            pv.render(name, preview)


if __name__ == "__main__":
    main()
