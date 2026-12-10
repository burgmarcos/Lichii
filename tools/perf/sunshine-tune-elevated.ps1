$cfg = 'C:\Program Files\Sunshine\config\sunshine.conf'
Copy-Item $cfg "$cfg.bak-dec9" -Force
$new = @'
# Lichii host: 4 GB laptop, CPU-bound emulation. Keep the encoder cheap so NVENC does not take
# power/thermal budget from the game.
dd_configuration_option = ensure_primary
gamepad = x360
encoder = nvenc
fps = 60
nvenc_preset = p1
nvenc_twopass = disabled
# RTX 3050 has no AV1 encoder; do not offer it to clients.
av1_mode = 0
'@
Set-Content -LiteralPath $cfg -Value $new -Encoding ASCII
Get-Content $cfg
