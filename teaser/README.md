# Talk it through. Put Codex to work.

[Watch the narrated version](research-voice-bridge.mp4) · [Silent loop](preview.gif)

This 26.5-second illustration uses a fictional research question and a simulated smoke test. The three matches are an example. The synthetic voices are for the teaser. The extension uses macOS voices and may require approval in VS Code.

## Transcript

| Time | Speaker | Audio |
|---|---|---|
| 0:00 | Narrator | Step away from the keyboard. Talk research with one of Codex’s strongest reasoning models. |
| 0:06 | Researcher | Hmm. Why is our test accuracy so high? |
| 0:09.5 | Codex | Maybe some training samples leaked into the test set. |
| 0:13 | Researcher | Run a quick smoke test. Check for overlap. |
| 0:17.5 | Codex | Found three matches. Let’s fix the split and test again. |
| 0:21.5 | Narrator | Research Voice Bridge. Talk it through. Put Codex to work. |

## Rebuild

Run from this directory on macOS with Python 3.12 and FFmpeg. The artwork, motion and original instrumental track are generated in render.py. Change starts there to adjust shot timing. Narration WAV files are included.

```sh
python3 -m venv /tmp/bridge-video
source /tmp/bridge-video/bin/activate
pip install numpy soundfile skia-python pillow
python render.py check  # contact sheet at /tmp/teaser-check.jpg
python render.py
sh gif.sh
```

To change the script, edit voices.py, install kokoro-onnx and run python voices.py /path/to/models before rendering. The two required files, kokoro-v1.0.int8.onnx and voices-v1.0.bin, are available from the [Kokoro ONNX release](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0). The extension does not require these tools.
