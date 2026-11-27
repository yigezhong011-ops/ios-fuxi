# Claude 11-27: runs elevated; restarts the phone's USB debug device and logs to E:
$log = 'E:\DSH-Fuxi\logs\usb-restart-admin.txt'
"start $(Get-Date -Format s)" | Out-File $log -Encoding utf8
$devs = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match 'VID_1209&PID_316D|VID_18D1|VID_05C6' }
$devs | Format-Table -AutoSize Status,Class,InstanceId,FriendlyName | Out-String -Width 220 | Out-File $log -Append -Encoding utf8
foreach ($d in $devs) {
  "restart $($d.InstanceId)" | Out-File $log -Append -Encoding utf8
  & pnputil /restart-device "$($d.InstanceId)" 2>&1 | Out-File $log -Append -Encoding utf8
}
# also cycle the parent hub port of the debug device
foreach ($d in $devs) {
  $p = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_Parent -ErrorAction SilentlyContinue).Data
  if ($p) { "parent $p" | Out-File $log -Append -Encoding utf8; & pnputil /restart-device "$p" 2>&1 | Out-File $log -Append -Encoding utf8 }
}
"end $(Get-Date -Format s)" | Out-File $log -Append -Encoding utf8
