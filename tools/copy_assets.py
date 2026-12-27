"""Copies what the scene uses from the installed mod and Minecraft into assets/, which git ignores.

python tools/copy_assets.py [belowland.jar] [minecraft 1.21.1.jar]
"""
import glob
import gzip
import json
import os
import shutil
import subprocess
import sys
import zipfile

MODRINTH = os.path.join(os.environ.get('APPDATA', ''), 'ModrinthApp')
MOD = 'assets/belowland/'
PACK = 'resourcepacks/theoriginalworkalpha/assets/minecraft/'


def find(pattern):
    found = glob.glob(os.path.join(MODRINTH, pattern))
    if not found:
        sys.exit('Could not find ' + pattern + ', give its path')
    return found[0]


def save(name, data):
    path = os.path.join(os.path.dirname(__file__), '..', 'assets', name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as file:
        file.write(data)


mod = zipfile.ZipFile(sys.argv[1] if len(sys.argv) > 1 else find('profiles/*/mods/belowland-*.jar'))
minecraft = zipfile.ZipFile(sys.argv[2] if len(sys.argv) > 2 else find('meta/versions/1.21.1*/*.jar'))

for block in ('concrete_light', 'concrete_mid', 'concrete_dark', 'titanium_plating', 'scrambled_wires', 'steel_ladder'):
    save(f'blocks/{block}.png', mod.read(f'{MOD}textures/block/{block}.png'))
for effect in ('ladder_peak_clouds', 'ladder_peak_curtain', 'chain_fire_wisps', 'chain_fire_cloud', 'ladder_drops', 'flashlight_beam'):
    save(f'effects/{effect}.png', mod.read(f'{MOD}textures/effect/{effect}.png'))
for shader in ('program/ladder_peak_bg', 'program/ladder_peak_world', 'program/ladder_peak_bright', 'program/ladder_peak_rays',
               'program/ladder_peak_final', 'program/flamethrower_blur', 'program/ladder_fx', 'program/belowland_distortion', 'core/ladder_peak', 'core/ladder_drops', 'core/hotbar_vines'):
    save(f'peak/{shader.replace("core/ladder_peak", "ladder").split("/")[-1]}.txt', mod.read(f'{MOD}shaders/{shader}.fsh'))
HUD = 'textures/gui/sprites/hud/'
for sprite in ('crosshair', 'hotbar', 'experience_bar_background'):
    save(f'hud/{sprite}.png', minecraft.read(f'assets/minecraft/{HUD}{sprite}.png'))
save('hud/vignette.png', mod.read(f'{PACK}textures/misc/vignette.png'))
save('hud/font.png', minecraft.read('assets/minecraft/textures/font/ascii.png'))
for sprite in ('button', 'button_highlighted', 'button_disabled'):
    save(f'hud/{sprite}.png', minecraft.read(f'assets/minecraft/textures/gui/sprites/widget/{sprite}.png'))
for sprite, name in (('heart/container', 'heart_container'), ('hotbar/vines', 'vines'), ('hotbar/selection', 'selection'),
                     ('hotbar/dust_1', 'dust_1'), ('hotbar/dust_2', 'dust_2'), ('hotbar/dust_3', 'dust_3')):
    save(f'hud/{name}.png', mod.read(f'{MOD}{HUD}belowland_{sprite}.png'))
for kind in ('full', 'half', 'full_damaged', 'half_damaged'):
    for style in range(1, 4):
        save(f'hud/heart_{kind}_{style}.png', mod.read(f'{MOD}{HUD}belowland_heart/{kind}_{style}.png'))
save('hud/heart_container_damaged.png', mod.read(f'{MOD}{HUD}belowland_heart/container_damaged.png'))
for structure in ('ladder_start', 'ladder_south'):
    save(f'structures/{structure}.nbt', gzip.decompress(mod.read(f'data/belowland/structure/{structure}.nbt')))
for sound, name in (('ambient/laddercalm', 'calm'), ('ambient/ladderstart', 'start'), ('music/ladder_peak', 'peak')):
    save(f'sounds/{name}.ogg', mod.read(f'{MOD}sounds/{sound}.ogg'))
save('sounds/flood.ogg', mod.read(f'{MOD}sounds/cutscene/flood_death.ogg'))
# Minecraft's own sounds are not in its jar
with open(find('meta/assets/indexes/17.json')) as file:
    click = json.load(file)['objects']['minecraft/sounds/random/click_stereo.ogg']['hash']
with open(find(f'meta/assets/objects/{click[:2]}/{click}'), 'rb') as file:
    save('sounds/click.ogg', file.read())
save('sounds/hurt.ogg', mod.read(f'{PACK}sounds/damage/hurtclassic.ogg'))
for step in range(1, 5):
    save(f'sounds/stone{step}.ogg', mod.read(f'{PACK}sounds/dig/stone{step}.ogg'))
for step in range(1, 6):
    save(f'sounds/step{step}.ogg', mod.read(f'{PACK}sounds/step/ladder{step}.ogg'))
if not os.path.exists(os.path.join(os.path.dirname(__file__), '..', 'assets', 'skin.png')):
    save('skin.png', minecraft.read('assets/minecraft/textures/entity/player/wide/steve.png'))
# The cutscene as pictures. The ones that are there are kept, only making them again needs ffmpeg
frames = os.path.join(os.path.dirname(__file__), '..', 'assets', 'flood')
if not os.path.exists(os.path.join(frames, '97.png')):
    if shutil.which('ffmpeg'):
        os.makedirs(frames, exist_ok=True)
        video = os.path.join(frames, 'video.mp4')
        with open(video, 'wb') as file:
            file.write(mod.read('assets/belowland/cutscene/flood_death.mp4'))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', video, '-vf', 'split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=none',
                        '-start_number', '0', os.path.join(frames, '%d.png')], check=True)
        os.remove(video)
    else:
        print('No ffmpeg: copy assets/flood from another PC, or the cutscene is skipped')
print('Done')
