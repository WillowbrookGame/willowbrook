"""Encode the offscreen Godot camera pass with Blender's video sequencer."""
import sys
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2]
folder = Path(sys.argv[sys.argv.index('--') + 1])
dive = 'drop' in sys.argv
hd = 'hd' in sys.argv
frames = [folder / f'{i:04d}.png' for i in range(240)]
assert all(f.exists() for f in frames)
scene = bpy.context.scene
r = scene.render
r.resolution_x, r.resolution_y = (1536,720) if hd else (1024,480)
r.resolution_percentage = 100
editor = scene.sequence_editor_create()
for i, f in enumerate(frames):
    editor.strips.new_image('Flight %03d' % i, str(f.resolve()), channel=1, frame_start=1+i, fit_method="FIT")
scene.frame_start, scene.frame_end = 1, len(frames)
scene.view_settings.view_transform = 'Standard'
r.use_sequencer = True
r.threads_mode = 'FIXED'
r.threads = 4
r.fps, r.fps_base = 30, 1
r.image_settings.media_type = 'VIDEO'
r.image_settings.file_format = 'FFMPEG'
r.ffmpeg.format = 'MPEG4'
r.ffmpeg.codec = 'H264'
r.ffmpeg.audio_codec = 'NONE'
r.ffmpeg.constant_rate_factor = 'HIGH' if hd else 'MEDIUM'
r.ffmpeg.ffmpeg_preset = 'GOOD'
name = 'halo-flight.mp4' if dive else 'balloon-flight.mp4'
r.filepath = str(root.parent / ('Starfall-HD.mp4' if dive else 'Climb-HD.mp4') if hd else root / 'browser-preview' / name)
r.use_file_extension = False
bpy.ops.render.render(animation=True)
