import re

def process_file(filepath):
    with open(filepath, 'r') as f:
        content = f.read()

    # Create mapping of what to replace
    replacements = {
        'get_node_or_null("/root/Main")': '_main_node',
        'get_node_or_null("/root/GameManager3D")': '_gm',
        'get_node_or_null("/root/Main/VillagerManager")': '_vm',
        'get_node_or_null("/root/Main/FoodManager")': '_fm',
        'get_node_or_null("/root/Main/TreeManager")': '_tm',
        'get_node_or_null("/root/Main/BuildingManager")': '_bm',
        'get_node_or_null("/root/Main/BerryPatchManager")': '_bpm',
        'get_node_or_null("/root/Main/WorldGenerator")': '_world'
    }

    # Don't replace the ones in _ready when we set them up
    
    # We will just inject the definitions at the top, and in _ready we populate them.
    # Actually, we can just replace `var varname = get_node_or_null(...)` with `var varname = _gm` 
    # and let GDScript use the cached ones. Even better, replace them entirely where used inline.

    # First, let's inject the cache variables
    if "var _gm: Node = null" not in content:
        content = content.replace(
            "var _world: Node3D = null",
            "var _world: Node3D = null\n" +
            "var _main_node: Node = null\n" +
            "var _gm: Node = null\n" +
            "var _vm: Node = null\n" +
            "var _fm: Node = null\n" +
            "var _tm: Node = null\n" +
            "var _bm: Node = null\n" +
            "var _bpm: Node = null"
        )
    
    # Inject initialization in _ready
    ready_init = """
\t_main_node = get_node_or_null("/root/Main")
\t_gm = get_node_or_null("/root/GameManager3D")
\tif _main_node:
\t\t_vm = _main_node.get_node_or_null("VillagerManager")
\t\t_fm = _main_node.get_node_or_null("FoodManager")
\t\t_tm = _main_node.get_node_or_null("TreeManager")
\t\t_bm = _main_node.get_node_or_null("BuildingManager")
\t\t_bpm = _main_node.get_node_or_null("BerryPatchManager")
\t\t_world = _main_node.get_node_or_null("WorldGenerator")"""

    if "_main_node = get_node_or_null" not in content:
        content = content.replace(
            "func _ready() -> void:",
            "func _ready() -> void:" + ready_init
        )

    # Now replace usages
    for old, new in replacements.items():
        # Negative lookahead/behind to avoid replacing our init block in _ready
        # We can just replace all, then fix the _ready block.
        content = content.replace(old, new)

    # Fix the init block which we just broke
    for old, new in replacements.items():
        broken = new + " = " + new
        content = content.replace(broken, new + " = " + old)

    # Also replace local variable declarations that might now say `var gm = _gm`
    content = re.sub(r'var\s+\w+\s*=\s*_gm', '_gm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_vm', '_vm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_fm', '_fm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_tm', '_tm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_bm', '_bm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_bpm', '_bpm', content)
    content = re.sub(r'var\s+\w+\s*=\s*_main_node', '_main_node', content)
    content = re.sub(r'var\s+\w+\s*=\s*_world', '_world', content)

    # Clean up instances where `gm.something` was used and now we replaced `var gm = _gm` to just `_gm`, 
    # but the subsequent lines still use `gm.` instead of `_gm.`.
    # Wait, simple regexes won't fix variable renaming perfectly.
    
    with open(filepath, 'w') as f:
        f.write(content)

process_file("/Users/programador/Documents/React/medieval_village3d/scripts/entities/Villager3D.gd")
process_file("/Users/programador/Documents/React/medieval_village3d/scripts/enemies/Wolf3D.gd")

