# Talk research with Codex.

![Talk research with Codex.](preview.gif)

Both project READMEs embed this silent, four-second loop. To rebuild it on macOS with Python 3.12, run these commands from the repository root.

```sh
python3 -m venv /tmp/bridge-teaser
/tmp/bridge-teaser/bin/python -m pip install skia-python numpy pillow
/tmp/bridge-teaser/bin/python docs/teaser/render.py
```
