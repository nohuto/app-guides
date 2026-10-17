#requires -RunAsAdministrator
# LGHUB Toggle
# Copyright (C) 2026 Noverse

[console]::Title = "Noverse LGHUB Toggle"
cls

function log {
    param ([string]$HighlightMessage,[string]$Message,[string]$Sequence,[ConsoleColor]$TimeColor='DarkGray',[ConsoleColor]$HighlightColor='White',[ConsoleColor]$MessageColor='White',[ConsoleColor]$SequenceColor='White')
    $time=" [{0:HH:mm:ss}]" -f (Get-Date)
    Write-Host -ForegroundColor $TimeColor $time -NoNewline
    Write-Host -NoNewline " "
    Write-Host -ForegroundColor $HighlightColor $HighlightMessage -NoNewline
    Write-Host -ForegroundColor $MessageColor " $Message" -NoNewline
    Write-Host -ForegroundColor $SequenceColor " $Sequence"
}

function uninstalldrivers {
    if (Get-Process -Name lghub,lghub_agent -ErrorAction SilentlyContinue) {
        throw "Quit GHUB before removing drivers"
    }
    $names = 'logi_lamparray_hid.inf','logi_lamparray_usb.inf','logi_joy_vir_hid.inf','logi_joy_bus_enum.inf'
    $drivers = @(Get-WindowsDriver -Online -ErrorAction Stop | Where-Object {
        $_.ProviderName -match '^(Logitech|Logicool)$' -and (Split-Path $_.OriginalFileName -Leaf) -in $names
    })
    if (!$drivers.Count) {
        log "[/]" "No optional LGHUB driver packages found" -HighlightColor Yellow
        return
    }
    foreach ($driver in $drivers) {
        if ($driver.Driver -notmatch '^oem\d+\.inf$') { throw "Invalid published driver name: $($driver.Driver)" }
    }
    foreach ($name in 'LGHUBUpdaterService','logi_lamparray_service') {
        if (Get-Service -Name $name -ErrorAction SilentlyContinue) {
            Stop-Service -Name $name -ErrorAction Stop
        }
    }
    foreach ($driver in $drivers) {
        & pnputil.exe /delete-driver $driver.Driver /uninstall | Out-Host
        if ($LASTEXITCODE -notin 0,3010) { throw "Removal failed for $($driver.Driver)." }
        log "[+]" "Removed driver package" (Split-Path $driver.OriginalFileName -Leaf) -HighlightColor Green
    }
    log "[/]" "Restart Windows to finish driver removal" -HighlightColor Yellow
}

function nvmain {
    cls
    Write-Host ""
    Write-Host " [" -Nonewline
    Write-Host "1" -Nonewline -ForegroundColor Blue
    Write-Host "] Enable LGHUB"
    Write-Host " [" -Nonewline
    Write-Host "2" -Nonewline -ForegroundColor Blue
    Write-Host "] Disable LGHUB"
    Write-Host " [" -Nonewline
    Write-Host "3" -Nonewline -ForegroundColor Blue
    Write-Host "] Uninstall optional drivers"
    Write-Host " [" -Nonewline
    Write-Host "4" -Nonewline -ForegroundColor Blue
    Write-Host "] Exit"
    Write-Host ""
    Write-Host " >> " -ForegroundColor Blue -NoNewline

    $choice = Read-Host
    switch ($choice) {
        "1" {
            echo ""
            Set-Service -Name LGHUBUpdaterService -StartupType Manual -ErrorAction Stop | Out-Null
            log "[+]" "Set start to manual" "LGHUBUpdaterService" -HighlightColor Green -SequenceColor DarkGray
            sasv -Name LGHUBUpdaterService -ErrorAction Stop | Out-Null
            log "[+]" "Started service" "LGHUBUpdaterService" -HighlightColor Green -SequenceColor DarkGray
            sleep 1
            nvmain
        }
        "2" {
            echo ""
            spsv -Name LGHUBUpdaterService -ErrorAction Stop | Out-Null
            log "[+]" "Stopped" "LGHUBUpdaterService" -HighlightColor Green -SequenceColor DarkGray
            sp -Path "HKLM:\SYSTEM\CurrentControlSet\Services\LGHUBUpdaterService" -Name Start -Value 4 -ErrorAction Stop | Out-Null
            log "[+]" "Disabled" "LGHUBUpdaterService" -HighlightColor Green -SequenceColor DarkGray
            foreach ($name in 'logi_joy_bus_enum','logi_joy_vir_hid') {
                $path = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
                if (Test-Path -LiteralPath $path) {
                    Set-ItemProperty -LiteralPath $path -Name Start -Value 4 -ErrorAction Stop
                    log "[+]" "Disabled" $name -HighlightColor Green -SequenceColor DarkGray
                }
            }
            rp -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "LGHUB" -ErrorAction SilentlyContinue | Out-Null
            log "[+]" "Removed autostart" "LGHUB" -HighlightColor Green -SequenceColor DarkGray
            sleep 1
            nvmain
        }
        "3" {
            echo ""
            try { uninstalldrivers }
            catch { log "[-]" $_.Exception.Message -HighlightColor Red }
            Read-Host " Press Enter to return to the menu" | Out-Null
            nvmain
        }
        "4" {
            echo ""
            log "[/]" "Exiting" -HighlightColor Yellow
            sleep 1
            exit
        }
        default {
            echo ""
            log "[-]" "Invalid input" -HighlightColor Red
            sleep 1
            nvmain
        }
    }
}

nvmain
