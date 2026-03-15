$godot = "C:\Users\bryan\Downloads\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe"
$p = Start-Process $godot "--path=C:\Users\bryan\Documents\My Games\mg","--headless","--quit-after","3" -RedirectStandardOutput "godot_o.txt" -RedirectStandardError "godot_e.txt" -Wait -PassThru -NoNewWindow
Write-Host "Exit: $($p.ExitCode)"
$e = Get-Content "godot_e.txt" -ErrorAction SilentlyContinue
if ($e) { $e } else { Write-Host "OK" }
Remove-Item "godot_o.txt","godot_e.txt" -ErrorAction SilentlyContinue
