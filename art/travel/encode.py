"""Encode each complete capture as a silent, looping H.264 clip with Blender 5."""
from pathlib import Path
import sys

import bpy

dest = Path(__file__).resolve().parents[2] / 'browser-preview' / 'travel'
folder, *keys = sys.argv[sys.argv.index('--') + 1:]
folder = Path(folder)
if not keys:
    keys = sorted(p.name for p in folder.iterdir() if p.is_dir())
for key in keys:
    frames = [folder / key / f'{i:04d}.jpg' for i in range(120)]
    assert all(path.is_file() for path in frames), f'Incomplete capture for {key}'
    scene = bpy.context.scene
    scene.sequence_editor_clear()
    editor = scene.sequence_editor_create()
    render = scene.render
    first = bpy.data.images.load(str(frames[0].resolve()))
    render.resolution_x, render.resolution_y = first.size
    bpy.data.images.remove(first)
    render.resolution_percentage = 100
    strip = editor.strips.new_image(key, str(frames[0].resolve()), channel=1, frame_start=1)
    for frame in frames[1:]:
        strip.elements.append(frame.name)
    strip.frame_final_duration = len(frames)
    scene.frame_start, scene.frame_end = 1, len(frames)
    scene.view_settings.view_transform = 'Standard'
    render.use_sequencer = True
    render.threads_mode = 'FIXED'
    render.threads = 4
    render.fps, render.fps_base = 30, 1
    render.image_settings.media_type = 'VIDEO'
    render.image_settings.file_format = 'FFMPEG'
    render.ffmpeg.format = 'MPEG4'
    render.ffmpeg.codec = 'H264'
    render.ffmpeg.audio_codec = 'NONE'
    render.ffmpeg.constant_rate_factor = 'MEDIUM'
    render.ffmpeg.ffmpeg_preset = 'GOOD'
    render.filepath = str(dest / f'{key}.mp4')
    render.use_file_extension = False
    bpy.ops.render.render(animation=True)
    print('Encoded', key, flush=True)
