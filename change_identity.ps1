<#
.SYNOPSIS
    Changes the Network Identity (MAC Address) and Hostname of the PC.
.DESCRIPTION
    This script generates a random MAC address and Hostname, applies them, and logs the process.
    It requires Administrator privileges.
    It supports modifying the MAC address of a specific network adapter (default: Wi-Fi).
.PARAMETER AdapterName
    The name of the network adapter to modify. Default is "Wi-Fi".
.PARAMETER LogPath
    The path to the log file. Default is script directory + \change_identity_log.txt.
.EXAMPLE
    .\change_identity.ps1 -AdapterName "Ethernet"
#>
param(
    [string]$AdapterName = "Wi-Fi",
    [string]$LogPath = "$PSScriptRoot\change_identity_log.txt"
)

# --- Self-Elevation ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Host "Requesting Administrator privileges..." -ForegroundColor Yellow
    $newProcess = Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoExit -ExecutionPolicy Bypass -File `"$PSCommandPath`" -AdapterName `"$AdapterName`" -LogPath `"$LogPath`"" -PassThru
    exit
}

# --- Logging Setup ---
Start-Transcript -Path $LogPath -Append
Write-Host "Started Identity Change Process at $(Get-Date)" -ForegroundColor Cyan

# --- Helper Functions ---

function Get-RandomMacAddress {
    <#
    .SYNOPSIS
        Generates a valid unicast, locally administered MAC address.
    #>
    $bytes = Get-Random -Count 6 -InputObject (0..255)
    # The second hex digit of the first byte must be 2, 6, A, or E.
    # Logic: Clear lower 4 bits (-band 240), then OR with a random valid nibble.
    $validNibbles = @(0x2, 0x6, 0xA, 0xE)
    $randomNibble = $validNibbles | Get-Random
    $bytes[0] = ($bytes[0] -band 0xF0) -bor $randomNibble
    
    return ($bytes | ForEach-Object { "{0:X2}" -f $_ }) -join ""
}

function Get-RandomHostname {
    $prefixes = @("Desktop", "Laptop", "Workstation", "PC", "Dev", "Node", "Sys")
    $prefix = $prefixes | Get-Random
    # Generate a random suffix: 3-5 alphanumeric characters for variety
    $length = Get-Random -Min 3 -Max 6
    $chars = (0..9) + (65..90) # Numbers + Uppercase Letters
    $suffix = -join ($chars | Get-Random -Count $length | ForEach-Object { [char]$_ })
    return "$prefix-$suffix"
}

function Set-MacAddress {
    param([string]$Name)
    
    Write-Host "`n[MAC Address Change]" -ForegroundColor Cyan
    $adapter = Get-NetAdapter -Name $Name -ErrorAction SilentlyContinue
    
    if (-not $adapter) {
        Write-Error "Adapter '$Name' not found!"
        return $false
    }
    
    Write-Host "Target Adapter: $($adapter.Name)"
    Write-Host "Current MAC:    $($adapter.MacAddress)"
    
    $newMac = Get-RandomMacAddress
    Write-Host "Generated MAC:  $newMac" -ForegroundColor Yellow
    
    # Registry Key Search
    # We look for the registry key where DriverDesc matches the adapter's InterfaceDescription
    $basePath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}"
    $targetKey = $null
    
    $subKeys = Get-ChildItem $basePath -ErrorAction SilentlyContinue
    foreach ($key in $subKeys) {
        $props = Get-ItemProperty $key.PSPath
        if ($props.DriverDesc -eq $adapter.InterfaceDescription) {
            $targetKey = $key
            break
        }
    }
    
    if ($targetKey) {
        Try {
            Set-ItemProperty -Path $targetKey.PSPath -Name "NetworkAddress" -Value $newMac -ErrorAction Stop
            Write-Host "Registry updated successfully."
            
            Write-Host "Restarting adapter to apply changes..." -NoNewline
            Disable-NetAdapter -Name $Name -Confirm:$false
            Start-Sleep -Seconds 2
            Enable-NetAdapter -Name $Name -Confirm:$false
            Start-Sleep -Seconds 5
            Write-Host " Done."
            
            # Verify
            $refreshed = Get-NetAdapter -Name $Name
            $cleanCurrent = $refreshed.MacAddress.Replace("-", "")
            if ($cleanCurrent -eq $newMac) {
                Write-Host "SUCCESS: MAC Address changed to $($refreshed.MacAddress)" -ForegroundColor Green
                return $true
            }
            else {
                Write-Host "WARNING: Adapter active, but MAC does not match yet. A reboot may be required." -ForegroundColor Yellow
                return $true # Treat as partial success requiring reboot
            }
        }
        Catch {
            Write-Error "Failed to update MAC: $_"
            return $false
        }
    }
    else {
        Write-Error "Could not locate registry key for adapter '$($adapter.InterfaceDescription)'."
        return $false
    }
}

function Set-Hostname {
    Write-Host "`n[Hostname Change]" -ForegroundColor Cyan
    $current = $env:COMPUTERNAME
    $new = Get-RandomHostname
    
    Write-Host "Current Name: $current"
    Write-Host "New Name:     $new" -ForegroundColor Yellow
    
    if ($current -eq $new) {
        Write-Host "Hostname matches (highly unlikely!). Skipping."
        return $false
    }
    
    Try {
        Rename-Computer -NewName $new -Force -ErrorAction Stop
        Write-Host "Hostname change scheduled (requires restart)." -ForegroundColor Green
        return $true
    }
    Catch {
        Write-Error "Failed to rename computer: $_"
        return $false
    }
}

# --- Main Execution Flow ---

$macChange = Set-MacAddress -Name $AdapterName
$hostChange = Set-Hostname

Write-Host "`n----------------------------------------" -ForegroundColor Gray
if ($macChange -or $hostChange) {
    Write-Host "Changes verification:"
    if ($macChange) { Write-Host " - MAC Address: CHANGED (or Pending)" -ForegroundColor Green }
    if ($hostChange) { Write-Host " - Hostname:    PENDING RESTART" -ForegroundColor Green }
    
    Write-Host "`nIMPORTANT: A computer restart is recommended/required to fully apply these changes." -ForegroundColor Magenta
    $response = Read-Host "Do you want to restart now? (Y/N)"
    if ($response -match "^y") {
        Stop-Transcript
        Restart-Computer -Force
    }
    else {
        Write-Host "Please restart manually later."
    }
}
else {
    Write-Host "No changes were successfully applied." -ForegroundColor Red
}

Stop-Transcript
Write-Host "Press Enter to exit..."
Read-Host
