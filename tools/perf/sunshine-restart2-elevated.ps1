taskkill /F /IM sunshine.exe 2>&1 | Out-File -Encoding ascii C:\Users\mrburg\sunshine-restart.log
Start-Sleep -Seconds 3
Start-Process 'C:\Program Files\Sunshine\sunshine.exe' -WorkingDirectory 'C:\Program Files\Sunshine'
Start-Sleep -Seconds 12
Get-Process sunshine -ErrorAction SilentlyContinue | Select-Object Id, StartTime |
    Out-File -Append -Encoding ascii C:\Users\mrburg\sunshine-restart.log
Get-Content 'C:\Program Files\Sunshine\config\sunshine.log' -Tail 80 |
    Select-String -Pattern "config: '|NvEnc|Creating encoder|Capture size" |
    Select-Object -Last 14 |
    Out-File -Append -Encoding ascii C:\Users\mrburg\sunshine-restart.log
