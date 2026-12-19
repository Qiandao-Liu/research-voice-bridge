#!/bin/sh
set -eu
ffmpeg -v error -y -i research-voice-bridge.mp4 -filter_complex "fps=10,scale=880:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=112[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" -loop 0 preview.gif
