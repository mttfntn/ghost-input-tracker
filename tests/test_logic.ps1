# Rules of the program: what is shown, learned, trusted and remembered. No window, no real device.
# Usage: powershell -ExecutionPolicy Bypass -File tests\test_logic.ps1

. (Join-Path $PSScriptRoot 'helpers.ps1')

# --- Keys pressed by programs: shortcuts have a name, text never does

$keyAction = [InputGuard].GetMethod('KeyAction', $private)
# Positive = key pressed, negative = key released. Call it with @(...): without it, 5.1 takes -0x5A as text.
function Get-KeyActions([int[]]$Keys) {
    $names = foreach ($key in $Keys) { $keyAction.Invoke($null, @([math]::Abs($key), ($key -gt 0))) }
    return @($names | Where-Object { $_ }) -join ' | '
}
$ctrl = 0xA2; $alt = 0xA4; $altGr = 0xA5; $shift = 0xA0; $win = 0x5B

Assert-Equal (Get-KeyActions @($ctrl, 0x5A, -0x5A, -$ctrl)) 'Ctrl+Z' 'shortcut with Ctrl'
Assert-Equal (Get-KeyActions @($alt, 9, -9, -$alt)) 'Alt+Tab' 'shortcut with Alt'
Assert-Equal (Get-KeyActions @($win, 0x52, -0x52, -$win)) 'Win+R' 'shortcut with Win'
Assert-Equal (Get-KeyActions @($ctrl, $shift, 0x1B, -0x1B, -$shift, -$ctrl)) 'Ctrl+Shift+Esc' 'shortcut with two modifiers'
Assert-Equal (Get-KeyActions @($win, -$win)) 'Win' 'Win pressed alone'
Assert-Equal (Get-KeyActions @(0x74, 0xAF, 0x0D)) 'F5 | Volume Up | Enter' 'special keys'
Assert-Equal (Get-KeyActions @($shift, 0x41, -0x41, -$shift, 0x42, -0x42, 0x31, -0x31)) 'text | text | text' 'letters and numbers stay hidden'
Assert-Equal (Get-KeyActions @($ctrl, $altGr, 0xC0, -0xC0, 0x45, -0x45, -$altGr, -$ctrl)) 'text | text' 'characters typed with AltGr stay hidden'
Assert-Equal (Get-KeyActions @($alt, 0x61, -0x61, 0x62, -0x62, -$alt)) 'text | text' 'Alt codes stay hidden'
Assert-Equal (Get-KeyActions @(0xE7, 0x20)) 'text | text' 'Unicode input and space stay hidden'
[void](Get-KeyActions @($ctrl)); Start-Sleep -Milliseconds 2200
Assert-Equal (Get-KeyActions @(0x41, -0x41)) 'text' 'a missed release of Ctrl does not reveal text'
[void](Get-KeyActions @(-$ctrl))

# --- Who generated the input

$recent = New-Object System.Collections.Generic.List[object]
$lastSource = @{}; $offset = 0; $problems = @{}
function Get-InputTools { 'Logitech Options+' }
function Get-ClaudeApps { @{} }
function Show-Notice { }

# Feeds the program what the listening thread would have collected
$marks = [InputGuard].GetField('marks', $private).GetValue($null)
function Set-Marks([string[]]$Keys) { $marks.Clear(); foreach ($key in $Keys) { $marks[$key] = 1 } }
function Get-SourceOf([string]$Kind, [string[]]$Keys) {
    Set-Marks $Keys
    return Get-Source $Kind @([InputGuard]::TakeMarks() | ForEach-Object { ConvertFrom-Mark $_ })
}
function Invoke-Learn([string]$Name, [string[]]$Keys) {
    Start-Learn $Name
    Set-Marks $Keys
    $script:learn.Until = Get-Date
    $script:recent.Clear()
    Update-Learn
    return @($script:recent | ForEach-Object { $_.Label } | Sort-Object) -join ', '
}

$signatures = Read-Signatures
Assert-Equal (Invoke-Learn 'Mouse tool' 'Mouse|0x0|back click|', 'Keyboard|0x0|Ctrl+Z|') 'LEARNED, LEARNED' 'harmless actions are learned'
Assert-Equal (Invoke-Learn 'Mouse tool' 'Mouse|0x0|left click|', 'Mouse|0x0|movement|', 'Keyboard|0x0|text|', 'Keyboard|0x0|Win+R|') 'NO SIGNATURE, NO SIGNATURE, NO SIGNATURE, NO SIGNATURE' 'dangerous actions are never learned'
Assert-Equal (Invoke-Learn 'Marked tool' 'Mouse|0x77|left click|') 'LEARNED' 'a mark is learned for any action'
Assert-Equal (Invoke-Learn 'Other tool' 'Mouse|0x0|back click|') 'SAME SIGNATURE' 'two programs with the same signature'
Assert-Equal (Invoke-Learn 'Mouse tool' 'Keyboard|0x0|Ctrl+Y|Logitech Options+') 'CONFIRMED' 'a real button needs no learning'
Assert-Equal (Invoke-Learn 'Silent tool' @()) 'NOT LEARNED' 'a program that sends nothing'

$signatures = Read-Signatures
Assert-Equal $signatures.Count 3 'signatures are saved and read back'
Assert-Equal (Get-SourceOf Mouse 'Mouse|0x0|back click|').Text 'Mouse tool' 'learned action'
Assert-Equal (Get-SourceOf Mouse 'Mouse|0x77|movement|').Text 'Marked tool' 'learned mark'
Assert-Equal (Get-SourceOf Keyboard 'Keyboard|0x0|text|Logitech Options+').Text 'Logitech Options+' 'a real button names its software'
$unknown = Get-SourceOf Mouse 'Mouse|0x0|back click|', 'Mouse|0x0|left click|'
Assert-Equal $unknown.Known $false 'one unexplained action makes the input unknown'
Assert-Equal $lastSource.Mouse 'Mouse tool, UNKNOWN' 'the window shows both'
Assert-Equal (Get-SourceOf Keyboard 'Keyboard|0x0|Win+R|').Danger $true 'Win+R from an unknown program is dangerous'
Assert-Equal (Get-SourceOf Keyboard 'Keyboard|0x0|text|').Danger $false 'text from an unknown program is not'

$autoHotkey = Get-SourceOf Keyboard 'Keyboard|0xFFC3D44D|text|'
Assert-Equal "$($autoHotkey.Text) $($autoHotkey.Known)" 'AutoHotkey False' 'the public mark of AutoHotkey gives a name, not trust'
Assert-Equal (Get-SourceOf Keyboard 'Keyboard|0x101|Ctrl+C|').Text 'PowerToys' 'the public mark of PowerToys'
Assert-Equal ((Get-SourceOf Keyboard 'Keyboard|0xC2C2C2C2|text|').Text -like 'UNKNOWN, mark 0xC2C2C2C2*') $true 'an unlisted mark stays unknown'

# --- Trusted programs

Set-Content -LiteralPath $trustFile -Encoding UTF8 -Value '# comment', 'StreamDeck = keyboard', '*\my-remote\* = keyboard, mouse', 'OldFormat'
$deck = [pscustomobject]@{ Id = 'C:\E\StreamDeck.exe'; Name = 'StreamDeck'; Path = 'C:\E\StreamDeck.exe'; Label = 'StreamDeck' }
$remote = [pscustomobject]@{ Id = 'C:\p\my-remote\adb.exe'; Name = 'adb'; Path = 'C:\p\my-remote\adb.exe'; Label = 'adb' }
$old = [pscustomobject]@{ Id = 'OldFormat'; Name = 'OldFormat'; Path = $null; Label = 'OldFormat' }
$equals = [pscustomobject]@{ Id = 'C:\a=b\x.exe'; Name = 'x'; Path = 'C:\a=b\x.exe'; Label = 'x' }
function Get-Programs { $deck, $remote, $old, $equals }
Assert-Equal ((Get-RunningTrusted Keyboard) -join ', ') 'my-remote, OldFormat, StreamDeck' 'trusted for the keyboard'
Assert-Equal ((Get-RunningTrusted Mouse) -join ', ') 'my-remote, OldFormat' 'trusted for the mouse'
Switch-Trust $deck Mouse; Switch-Trust $equals Mouse
Assert-Equal ((Get-RunningTrusted Mouse) -join ', ') 'my-remote, OldFormat, StreamDeck, x' 'permission added'
Switch-Trust $deck Mouse; Switch-Trust $equals Mouse
Assert-Equal ((Get-RunningTrusted Mouse) -join ', ') 'my-remote, OldFormat' 'permission removed'
Assert-Equal ((Get-RunningTrusted Keyboard) -join ', ') 'my-remote, OldFormat, StreamDeck' 'the other permission is untouched'

# --- Known devices

$devices = @{ 'Mouse|1:1' = @{ Type = 'Mouse'; Name = 'A'; Usb = '1:1' }; 'Microphone|m' = @{ Type = 'Microphone'; Name = 'M' } }
function Get-StartEvents {
    $script:known = @{}; $script:lastNotice = @{}; $script:alert = $false; $script:recent.Clear()
    Compare-KnownDevices
    return "$(@($script:recent | ForEach-Object { $_.Label }) -join ', ') alert=$script:alert"
}
Assert-Equal (Get-StartEvents) 'FIRST START alert=False' 'first start saves what is connected'
Assert-Equal (Get-StartEvents) ' alert=False' 'same devices, nothing to say'
$devices['Microphone|n'] = @{ Type = 'Microphone'; Name = 'N' }
Assert-Equal (Get-StartEvents) 'NEW DEVICE alert=False' 'a new microphone is logged without an alert'
$devices['Keyboard|2:2'] = @{ Type = 'Keyboard'; Name = 'B'; Usb = '2:2' }
Assert-Equal (Get-StartEvents) 'NEW DEVICE alert=True' 'a new keyboard raises an alert'
Assert-Equal (Get-StartEvents) ' alert=False' 'and only once'

# --- Device codes and log

Assert-Equal (Get-VendorProduct '\\?\USB#VID_054C&PID_0CE6#5&1#{x}') '054C:0CE6' 'codes of a USB device'
Assert-Equal (Get-VendorProduct 'HID\{00001124-0000-1000-8000-00805F9B34FB}_VID&0002054C_PID&0CE6') '054C:0CE6' 'codes of a Bluetooth device'
Assert-Equal (Get-VendorProduct 'HID\{00001812-0000-1000-8000-00805F9B34FB}_DEV_VID&02046D_PID&B023_REV&0015') '046D:B023' 'codes of a Bluetooth LE device'

$recent.Clear(); Remove-Item -LiteralPath $logFile -ErrorAction SilentlyContinue
Add-Entry 'SOFTWARE KEYBOARD (expected)' 'one' 'info' $true
Add-Entry 'SOFTWARE KEYBOARD (expected)' 'two' 'info' $true
Add-Entry 'USB DISCONNECTED' 'a device' 'alert'
Assert-Equal "$($recent.Count) rows, x$($recent[1].Count)" '2 rows, x2' 'repeated events share a row'
Assert-Equal @(Get-Content -LiteralPath $logFile).Count 3 'the log keeps them all'
$recent.Clear(); Import-Log
Assert-Equal (@($recent | ForEach-Object { $_.Level }) -join ', ') 'alert, info, info' 'the log is read back after a restart'

$logFile = Join-Path $dataFolder 'missing-folder/file.log'; $recent.Clear(); $logFailed = $false
Add-Entry 'A'; Add-Entry 'B'
Assert-Equal (@($recent | Where-Object { $_.Label -eq 'WARNING' }).Count) 1 'a log that cannot be written is reported once'

# --- Keyboards that behave like a machine

$onRealKey = [InputGuard].GetMethod('OnRealKey', $private)
$instance = [Reflection.BindingFlags]'NonPublic, Instance'
function New-Keyboard([string]$Path, $Connected) {
    $keyboard = New-Object InputDevice; $keyboard.Kind = 'Keyboard'; $keyboard.Path = $Path
    if ($Connected) { [InputDevice].GetField('Connected', $instance).SetValue($keyboard, [datetime]$Connected) }
    return $keyboard
}
# Count keys, one every Gap milliseconds. Held = no release in between, as when a key is kept down.
function Send-RealKeys($Keyboard, [int]$Count, [int]$Gap, [bool]$Held = $false) {
    foreach ($i in 1..$Count) {
        [void]$onRealKey.Invoke($null, @($Keyboard.PSObject.BaseObject, $true, [uint32](1000 + $i * $Gap)))
        if (-not $Held) { [void]$onRealKey.Invoke($null, @($Keyboard.PSObject.BaseObject, $false, [uint32](1000 + $i * $Gap))) }
    }
    return @([InputGuard]::TakeKeyboardEvents() | ForEach-Object { $_.Split('|')[0] }) -join ', '
}
$usbKeyboard = '\\?\HID#VID_2341&PID_8036#7&1#{x}'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard) 60 70) '' 'very fast typing, 14 keys a second, is a person'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard) 19 10) '' 'a short burst is not enough'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard) 100 30 $true) '' 'a key held down repeats, it does not type'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard) 60 10) 'fast' '100 keys a second is a machine, reported once'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard (Get-Date).AddSeconds(-2)) 8 150) 'early' 'typing right after being connected, at human speed'
Assert-Equal (Send-RealKeys (New-Keyboard $usbKeyboard (Get-Date).AddSeconds(-60)) 30 150) '' 'typing a minute later'

$logFile = Join-Path $dataFolder 'ghost-input-tracker.log'; $logFailed = $false; $paused = $false
$devices = @{ 'Keyboard|2341:8036' = @{ Type = 'Keyboard'; Name = 'Cable'; Usb = '2341:8036' } }
$keyboardEvents = [InputGuard].GetField('keyboardEvents', $private).GetValue($null)
$commandEvents = [InputGuard].GetField('commandEvents', $private).GetValue($null)
$commandStarts = @(); $newDevices = @{}; $suspicion = $null
function Get-KeyboardAlerts([string]$Event, [string]$Command) {
    if ($Event) { $keyboardEvents.Enqueue("$Event|$usbKeyboard") }
    if ($Command) { $commandEvents.Enqueue($Command) }
    $script:recent.Clear(); $script:lastNotice = @{}
    Invoke-KeyboardCheck; Invoke-CommandCheck
    return @($script:recent | ForEach-Object { $_.Label }) -join ', '
}
$known = @{ 'Keyboard|2341:8036' = 'x' }
Assert-Equal (Get-KeyboardAlerts 'early|3') '' 'your own keyboard may type at once'
Assert-Equal (Get-KeyboardAlerts '' 'cmd.exe') '' 'a command window alone is normal'
Assert-Equal (Get-KeyboardAlerts 'fast|200') 'COMMAND WINDOW OPENED, TYPING TOO FAST' 'a known keyboard that types too fast, and the window it had just opened'
Assert-Equal (Get-KeyboardAlerts '' 'powershell.exe') 'COMMAND WINDOW OPENED' 'a command window right after'
$suspicion.Since = (Get-Date).AddSeconds(-40)
Assert-Equal (Get-KeyboardAlerts '' 'powershell.exe') '' 'but not half a minute later'
$known = @{}
Assert-Equal (Get-KeyboardAlerts 'early|3') 'COMMAND WINDOW OPENED, NEW KEYBOARD TYPING' 'an unknown keyboard that types at once'

# --- Programs that go online

$isInternet = [InputGuard].GetMethod('IsInternet', $private)
function Get-PublicAddresses([string[]]$Addresses) { @($Addresses | Where-Object { $isInternet.Invoke($null, @([Net.IPAddress]::Parse($_))) }) -join ' ' }
Assert-Equal (Get-PublicAddresses '127.0.0.1', '10.0.0.5', '172.16.0.1', '172.31.9.9', '192.168.1.7', '169.254.1.1', '100.64.0.1', '0.0.0.0', '239.1.1.1', '::1', 'fe80::1', 'fd00::1', '::ffff:192.168.1.7') '' 'home addresses are not the internet'
Assert-Equal (Get-PublicAddresses '8.8.8.8', '172.32.0.1', '100.128.0.1', '2606:4700::1111', '::ffff:8.8.8.8') '8.8.8.8 172.32.0.1 100.128.0.1 2606:4700::1111 ::ffff:8.8.8.8' 'public addresses are'

Assert-Equal (Get-OnlineId 'C:\Apps\Discord\app-1.0.9\Discord.exe') (Get-OnlineId 'C:\Apps\Discord\app-1.0.12\Discord.exe') 'an update is the same program'
Assert-Equal (Get-OnlineId 'C:\Program Files\WindowsApps\Tool_1.2.3.0_x64__abc\t.exe') 'c:\program files\windowsapps\tool_*_x64__abc\t.exe' 'also for apps from the Store'
Assert-Equal ((Get-OnlineId 'C:\a\one.exe') -eq (Get-OnlineId 'C:\b\one.exe')) $false 'the same name in another folder is another program'

$logFile = Join-Path $dataFolder 'ghost-input-tracker.log'; $logFailed = $false; $paused = $false; $lastNotice = @{}
$events = [InputGuard].GetField('onlineEvents', $private).GetValue($null)
function Get-OnlineEvents([string[]]$Paths) {
    foreach ($path in $Paths) { $events.Enqueue("$path|8.8.8.8 port 443") }
    $script:recent.Clear(); $script:alert = $false
    Invoke-NetworkCheck
    return "$(@($script:recent | ForEach-Object { "$($_.Label) $($_.Level)" }) -join ', ') alert=$script:alert"
}
# Split-Path needs the separator of this system
$folder = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'C:\Apps' } else { '/Apps' }
$slash = [IO.Path]::DirectorySeparatorChar
$onlineKnown = @{}; $onlineSetup = (Get-Date).AddMinutes(1)
Assert-Equal (Get-OnlineEvents "$folder${slash}browser.exe") ' alert=False' 'the first minute only saves'
Assert-Equal (Get-OnlineEvents 'C:\Users\Public\x.exe') 'NEW ONLINE PROGRAM alert alert=True' 'but an unusual folder is always reported'
$onlineSetup = (Get-Date).AddSeconds(-1)
Assert-Equal (Get-OnlineEvents @()) 'ONLINE PROGRAMS info alert=False' 'end of the first minute'
$onlineKnown = Read-KnownPrograms
Assert-Equal $onlineKnown.Count 2 'the list is saved and read back'
Assert-Equal (Get-OnlineEvents "$folder${slash}browser.exe") ' alert=False' 'a known program says nothing'
Assert-Equal (Get-OnlineEvents "$folder${slash}new.exe") 'NEW ONLINE PROGRAM network alert=False' 'a new one is reported, without the red icon'
Assert-Equal (Get-OnlineEvents "$folder${slash}new.exe") ' alert=False' 'and only once'
$recent.Clear(); Import-Log
Assert-Equal (@($recent | Where-Object { $_.Label -eq 'NEW ONLINE PROGRAM' } | ForEach-Object { $_.Level }) -join ', ') 'network, alert' 'colors are kept after a restart'

Remove-Item -LiteralPath $dataFolder -Recurse -Force
Write-Host 'All logic tests passed'
