import os
import re

KEEPS = [
    "════════════════════════════",
    "  Medieval Village 3D — Iniciando",
    "Seed:",
    "Ciclo día/noche cinematográfico",
    "DESACTIVADOS para testing",
    "ciervos spawneados",
    "Nubes]",
    "GrassDecoration:",
    "🗺️ Terreno:",
    "🌊",
    "💧 Lago:",
    " Blueberry:",
    "🫐",
    "🌸 Estación:",
    "🌧️ Clima",
    "🏕️ camp_pos",
    "[DEBUG] 🪵",
    "📦 DEBUG:",
    "💰 Camp vacío",
    "✅ Generado:",
    "⚡ Emergencia",
    "🌳 Total:",
    "---- All tests passed!",
    "----"
]

def clean_prints():
    for root, dirs, files in os.walk('scripts'):
        for file in files:
            if not file.endswith('.gd'): continue
            path = os.path.join(root, file)
            with open(path, 'r', encoding='utf-8') as f:
                lines = f.readlines()
            
            changed = False
            i = 0
            while i < len(lines):
                line = lines[i]
                
                # Check for print() that is not already commented out
                if re.search(r'\bprint\(', line) and not line.lstrip().startswith('#'):
                    # Handle multi-line prints
                    j = i
                    stmt = line
                    while stmt.count('(') > stmt.count(')') and j + 1 < len(lines):
                        j += 1
                        stmt += lines[j]
                    
                    # Check if this print should be kept
                    keep = False
                    for k in KEEPS:
                        if k in stmt:
                            keep = True
                            break
                    
                    if not keep:
                        # Comment it out with 'pass # ' prefix to prevent indentation errors
                        for idx in range(i, j + 1):
                            indent_len = len(lines[idx]) - len(lines[idx].lstrip())
                            indent = lines[idx][:indent_len]
                            content = lines[idx][indent_len:]
                            
                            if idx == i:
                                lines[idx] = indent + 'pass # ' + content
                            else:
                                lines[idx] = indent + '# ' + content
                        changed = True
                    i = j
                i += 1
            if changed:
                with open(path, 'w', encoding='utf-8') as f:
                    f.writelines(lines)

if __name__ == '__main__':
    clean_prints()
    print("Log cleanup re-applied (Clean 3).")
