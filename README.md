# Internet Identity Changer

A PowerShell script to automate changing your Network Identity on Windows. This tool changes your MAC Address and Computer Hostname to help appear as a new device on the network.

## Features

- **Random MAC Address Generation**: Generates valid locally administered unicast MAC addresses.
- **Hostname Randomization**: Changes the computer name to a random generic name (e.g., `Desktop-X9Y2Z`).
- **Adapter Support**: Works with `Wi-Fi` by default but supports any network adapter name via parameters.
- **Logging**: Keeps a transcript of all actions in `change_identity_log.txt`.
- **Safety**: Checks for Administrator privileges and prompts for elevation.

## Usage

Run the script as Administrator (it will ask to elevate if you don't).

```powershell
.\change_identity.ps1
```

### Options

**Specify a different Network Adapter:**
```powershell
.\change_identity.ps1 -AdapterName "Ethernet 2"
```

**Custom Log Path:**
```powershell
.\change_identity.ps1 -LogPath "C:\Logs\identity.log"
```

## Requirements

- Windows 10/11
- PowerShell 5.1 or newer
- **Note**: Changing MAC addresses may disconnect you from the internet temporarily. A restart is required to fully apply the Hostname change.

## Disclaimer

Use this tool responsibly. Changing network identifiers may violate the terms of service of certain networks or ISPs.
