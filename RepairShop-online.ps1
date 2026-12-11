Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Microsoft.VisualBasic
[Windows.Forms.Application]::EnableVisualStyles()

$ShopPassword = "CHANGE-ME"   # เปลี่ยนรหัสตรงนี้
$QrPath = "https://raw.githubusercontent.com/USERNAME/REPO/main/qr.png"   # แก้เป็นลิงก์รูป QR ของร้าน

function Ask($text) { [Windows.Forms.MessageBox]::Show($text, "ร้านซ่อมคอม", "YesNo", "Question") -eq "Yes" }
function Say($text) { [void][Windows.Forms.MessageBox]::Show($text, "ร้านซ่อมคอม") }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole("Administrator")
if (-not $isAdmin) { Say "กรุณาเปิด PowerShell แบบ Run as administrator"; return }

$p = [Microsoft.VisualBasic.Interaction]::InputBox("ใส่รหัสร้าน", "เข้าสู่ระบบ")
if ($p -cne $ShopPassword) { Say "รหัสไม่ถูกต้อง"; return }

$form = New-Object Windows.Forms.Form -Property @{Text="ร้านซ่อมคอม"; Width=640; Height=520; StartPosition="CenterScreen"}
$log = New-Object Windows.Forms.TextBox -Property @{Multiline=$true; ReadOnly=$true; ScrollBars="Vertical"; Left=10; Top=60; Width=600; Height=410}
$form.Controls.Add($log)
function Write-Log($t) { $log.AppendText("$t`r`n"); [Windows.Forms.Application]::DoEvents() }

function Add-Button($text, $left, $action) {
    $b = New-Object Windows.Forms.Button -Property @{Text=$text; Left=$left; Top=10; Width=190; Height=40}
    $b.Add_Click($action); $form.Controls.Add($b); $b
}

$null = Add-Button "1. เช็กเครื่อง" 10 {
    $os = Get-CimInstance Win32_OperatingSystem
    Write-Log "Windows: $($os.Caption)"
    Write-Log ("แรม: {0:N1} GB (ว่าง {1:N1} GB)" -f ($os.TotalVisibleMemorySize/1MB), ($os.FreePhysicalMemory/1MB))
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    Write-Log ("พื้นที่ว่าง: {0:N1} / {1:N1} GB" -f ($d.FreeSpace/1GB), ($d.Size/1GB))
    Get-PhysicalDisk | ForEach-Object { Write-Log "ดิสก์: $($_.FriendlyName) - $($_.HealthStatus)" }
    Get-CimInstance Win32_StartupCommand | ForEach-Object { Write-Log "เปิดพร้อมเครื่อง: $($_.Name)" }
}

$null = Add-Button "2. จ่ายเงิน (QR)" 215 {
    $price = [Microsoft.VisualBasic.Interaction]::InputBox("ราคา (บาท)", "คิดราคา")
    if (-not $price) { return }
    $q = New-Object Windows.Forms.Form -Property @{Text="ยอดชำระ $price บาท (ได้รับเงินแล้วร้านจะปิดหน้านี้)"; Width=460; Height=500; StartPosition="CenterScreen"}
    $img = New-Object Windows.Forms.PictureBox -Property @{Dock="Fill"; SizeMode="Zoom"; ImageLocation=$QrPath}
    $q.Controls.Add($img); [void]$q.ShowDialog()
    Write-Log "ปิดหน้า QR แล้ว ยอด $price บาท"
}

$list = New-Object Windows.Forms.CheckedListBox -Property @{Left=10; Top=60; Width=600; Height=110; CheckOnClick=$true}
$form.Controls.Add($list); $log.Top=180; $log.Height=290

$fix = [ordered]@{
  "พื้นที่ดิสก์เหลือน้อย" = { Get-ChildItem $env:TEMP -File -Recurse -EA SilentlyContinue | Where-Object LastWriteTime -lt (Get-Date).AddDays(-7) | Remove-Item -Force -EA SilentlyContinue }
  "ไฟล์ระบบ Windows" = { DISM /Online /Cleanup-Image /RestoreHealth | Out-Null; Write-Log "DISM: $LASTEXITCODE"; sfc /scannow | Out-Null; Write-Log "SFC: $LASTEXITCODE" }
  "อินเทอร์เน็ต/DNS" = { ipconfig /flushdns | Out-Null }
  "เครื่องพิมพ์ค้าง" = { Restart-Service Spooler -Force }
  "สแกนไวรัสด้วย Windows Defender" = { Start-MpScan -ScanType QuickScan }
}

$null = Add-Button "3. ซ่อมหมวดที่เลือก" 420 {
    $picked = @($list.CheckedItems)
    if (-not $picked) { Say "เช็กเครื่องแล้วเลือกหมวดก่อน"; return }
    if (-not (Ask "ลูกค้ายินยอม สำรองข้อมูลแล้ว และร้านได้รับเงินแล้วใช่ไหม`n`n$($picked -join "`n")")) { return }
    foreach ($c in $picked) {
        Write-Log "กำลังทำ: $c (ห้ามปิดหน้าต่าง)"
        try { & $fix[$c]; Write-Log "ทำเสร็จ: $c" } catch { Write-Log "ไม่สำเร็จ: $c - $_" }
    }
    if (Ask "ต้องการรีสตาร์ตเครื่องไหม") { Restart-Computer }
}

# หมวดที่ตรวจพบจะถูกติ๊กไว้ให้
$null = Add-Button "ตรวจหาอาการ" 215 {
    $list.Items.Clear()
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    DISM /Online /Cleanup-Image /CheckHealth | Out-String | Set-Variable h
    $found = @{
      "พื้นที่ดิสก์เหลือน้อย" = ($d.FreeSpace / $d.Size) -lt 0.15
      "ไฟล์ระบบ Windows" = $h -match "repairable"
      "อินเทอร์เน็ต/DNS" = -not (Resolve-DnsName microsoft.com -EA SilentlyContinue)
      "เครื่องพิมพ์ค้าง" = @(Get-Printer -EA SilentlyContinue | Get-PrintJob -EA SilentlyContinue).Count -gt 0
      "สแกนไวรัสด้วย Windows Defender" = $false
    }
    foreach ($k in $fix.Keys) { [void]$list.Items.Add($k, [bool]$found[$k]); if ($found[$k]) { Write-Log "พบอาการ: $k" } }
    Write-Log "ตรวจเสร็จ เลือกหมวดเพิ่มเองได้"
}
$form.Controls[$form.Controls.Count-1].Top = 475
$form.Height = 570

[void]$form.ShowDialog()
