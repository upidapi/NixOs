function refresh-path {
    $env:Path =
        [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" +
        [System.Environment]::GetEnvironmentVariable("Path","User")
}

function run-winutil {
    # "WPFTweaksDiskCleanup",
    $winutilCfg = '[
        "WPFTweaksActivity",
        "WPFTweaksConsumerFeatures",
        "WPFTweaksDisableExplorerAutoDiscovery",
        "WPFTweaksWPBT",
        "WPFTweaksLocation",
        "WPFTweaksServices",
        "WPFTweaksTelemetry",
        "WPFTweaksDeliveryOptimization",
        "WPFTweaksDeleteTempFiles",
        "WPFTweaksEndTaskOnTaskbar",
        "WPFTweaksDisableStoreSearch",
        "WPFTweaksRevertStartMenu",
        "WPFTweaksWidget",
        "WPFTweaksRemoveOneDrive",
        "WPFTweaksWindowsAI",
        "WPFTweaksRightClickMenu",
        "WPFTweaksEdgeDebloat",
        "WPFTweaksBraveDebloat",
        "WPFTweaksRazerBlock",
        "WPFTweaksRemoveHomeAndGallery",
        "WPFTweaksUTC",
        "WPFToggleDetailedBSoD",
        "WPFToggleDarkMode",
        "WPFToggleShowExt",
        "WPFToggleHiddenFiles",
        "WPFToggleVerboseLogon",
        "WPFFeatureshyperv",
        "WPFFeatureEnableLegacyRecovery",
        "WPFFeatureslegacymedia",
        "WPFFeaturenfs",
        "WPFFeaturesSandbox",
        "WPFFeaturewsl"
    ]'

    $tempFile = New-TemporaryFile
    $winutilCfg | Out-File -FilePath $tempFile

    powershell -Command "
        & ([scriptblock]::Create(`$(irm `"https://christitus.com/win`"))) ``
            -Config '$tempFile' -Run -Noui
    "
}


function set-display-res {
    Install-PackageProvider -Name NuGet -Force
    Install-Module -Name DisplaySettings -Force
    Set-DisplayResolution -Width 1920 -Height 1200
}

function set-default-browser {
    choco install SetDefaultBrowser -y

    $browserName = "Firefox"
    $regex = "HKLM ([^\n\r]+)\r\n  name: " + [regex]::Escape($browserName) + "\r\n"
    $output = SetDefaultBrowser | Out-String

    if ($output -match $regex) {
        $hklm = $Matches[1]  # Captured value is likely a Browser ID

        SetDefaultBrowser HKLM $hklm
    } else {
        Write-Warning "Failed to find the HKLM for the browser"
    }
}


function disable-startup-apps {
    $32bit = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
    $32bitRunOnce = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce"
    $64bit = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
    $64bitRunOnce = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce"
    $currentLOU = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
    $currentLOURunOnce = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce"

    $paths = $32bit,$32bitRunOnce,$64bit,$64bitRunOnce,$currentLOU,$currentLOURunOnce

    $regStartList = Get-Item -path $paths |
        Where-Object {$_.ValueCount -ne 0} |
        Select-Object  property,name

    foreach ($regData in $regStartList) {
        $regName = $regData.Name

        $regNumber = ($regName).IndexOf("\")
        $regLocation = ($regName).Insert("$regNumber",":")
        if ($regLocation -like "*HKEY_LOCAL_MACHINE*"){
            $regLocation = $regLocation.Replace("HKEY_LOCAL_MACHINE","HKLM")
        }
        if ($regLocation -like "*HKEY_CURRENT_USER*"){
            $regLocation = $regLocation.Replace("HKEY_CURRENT_USER","HKCU")
        }

        # currently it removes the links
        # could instead figure out how to set them to disabled
        foreach($disable in $regData.Property) {
            if (Get-ItemProperty -Path "$reglocation" -name "$disable" -ErrorAction SilentlyContinue) {
                Write-Host "Disabling" $disable
                Remove-ItemProperty -Path "$reglocation" -Name "$disable"
            } else {
                Write-Host "Could not find" $disable
            }
        }
    }
}

function setup-shared-drives {
    # REF: https://braheezy.github.io/posts/some-things-virtiofs-and-windows/
    Invoke-WebRequest https://github.com/winfsp/winfsp/releases/download/v1.10/winfsp-1.10.22006.msi -OutFile winfsp-1.10.22006.msi
    winfsp-1.10.22006.msi /qn /norestart

    # pnputil /install /add-driver E:\viofs\w11\amd64\viofs.inf

    cp E:\viofs\w11\amd64\virtiofs.exe C:\Windows\virtiofs.exe
    New-Service `
        -Name "VirtioFsSvc" `
        -BinaryPathName "C:\Windows\virtiofs.exe" `
        -DisplayName "Virtio FS Service" `
        -Description "Enables Windows virtual machines to access directories on the host that have been shared with them using virtiofs." `
        -StartupType Automatic `
        -DependsOn "WinFsp.Launcher"
    
    sc.exe config VirtioFsSvc start= auto depend= VirtioFsDrv

    Start-Service VirtioFsSvc
}

function disable-web-search {
    $path1 = "HKCU:\Software\Policies\Microsoft\Windows\Explorer"
    $path2 = "HKCU:\Software\Policies\Microsoft\Windows\Windows Search"

    New-Item -Path $path1 -Force | Out-Null
    New-Item -Path $path2 -Force | Out-Null

    Set-ItemProperty -Path $path1 -Name "DisableSearchBoxSuggestions" -Type DWord -Value 1

    Set-ItemProperty -Path $path2 -Name "DisableWebSearch" -Type DWord -Value 1
    Set-ItemProperty -Path $path2 -Name "ConnectedSearchUseWeb" -Type DWord -Value 0

    Write-Host "Windows web search disabled." -ForegroundColor Green

    Stop-Process -Name explorer -Force
}

function install-winget {
    $progressPreference = 'silentlyContinue'

    Install-PackageProvider -Name NuGet -Force

    Install-Module Microsoft.WinGet.Client -Force -Repository PSGallery

    Import-Module Microsoft.WinGet.Client

    Repair-WinGetPackageManager -Force -Latest -AllUsers
}

function install-scoop {
    Write-Host "Installing Scoop"
    # Invoke-RestMethod -Uri https://get.scoop.sh | Invoke-Expression
    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        iex "& {$(irm get.scoop.sh)} -RunAsAdmin"
    }

    # 2. Scoop requires Git to add custom buckets
    Write-Host "Ensuring git is installed..." -ForegroundColor Cyan
    scoop install git

    # 3. Add necessary buckets
    $buckets = @("extras", "games", "nonportable")
    foreach ($bucket in $buckets) {
        Write-Host "Adding bucket: $bucket..." -ForegroundColor Cyan
        scoop bucket add $bucket
    }

    # 4. Update buckets
    scoop update
}

function install-choco {
    irm 'https://community.chocolatey.org/install.ps1' | iex
}

function install-packages {
    $scoopPackages = @(
        "git",
        "gh",
        "neovim",
        "uv",
        "python",
        "pwsh",
        "ripgrep",
        "fzf",

        "helium",
        "bitwarden",
        "zen-browser",
        "vesktop",
        "vscodium",
        "powertoys",
        "obs-studio", 
        "vlc",
        "ventoy",         

        "steam",           
        "epic-games-launcher", 
        "prismlauncher"
    )

    Write-Host "Installing scoop packages"
    foreach ($app in $scoopPackages) {
        Write-Host "Installing: $app"
        scoop install $app
    }

    $wingetPackages = @(
        "ItchIo.Itch",
        "Proton.ProtonVPN",
        "MullvadVPN.MullvadVPN"
    )

    Write-Host "Installing winget packages"
    foreach ($app in $wingetPackages) {
        Write-Host "Installing: $app"
        
        winget install --exact --id $app --accept-package-agreements --accept-source-agreements
    }

    $chocoPackages = @(
    )

    Write-Host "Installing choco packages"
    foreach ($app in $chocoPackages) {
        Write-Host "Installing: $app"
        
        choco install $app -y --no-progress
    }
}


Set-ExecutionPolicy Unrestricted -Force

# apparently VIRTIO_WIN_GUEST_TOOLS installs this
# Write-Host
# Write-Host "Installing driver certs"
# certutil -addstore "TrustedPublisher" E:\CERT\VIRTIO_WIN_RED_HAT_CA.CER
#
# Write-Host
# Write-Host "Installing drivers"
#
# # you may have to restart after this
# # missing?!
# # ..\Sysnative\pnputil.exe /add-driver E:\*.inf /install /subdirs 
# # could use this to pre sign, and therefore skip the verification part
# # https://superuser.com/questions/1420011/how-do-i-install-drivers-silently-with-pnputil-exe
# pnputil /add-driver E:\*.inf /install /subdirs 

Write-Host
Write-Host "Installing guest tools"
E:\VIRTIO_WIN_GUEST_TOOLS.EXE -silent


Write-Host
Write-Host "Setup remote desktop"
# enable remote desktop
Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name "fDenyTSConnections" -Value 0
Enable-NetFirewallRule -DisplayGroup "Remote Desktop"

# allow password less remote desktop
Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Lsa' -Name "LimitBlankPasswordUse" -Value 0

# apparently VIRTIO_WIN_GUEST_TOOLS installs this
# # install spice guest tools
# choco install spice-agent -y
#
# choco install winfsp -y # Idk if this is needed
# choco install qemu-guest-agent -y

Write-Host
Write-Host "Installing package managers"
install-scoop
install-winget
install-choco

refresh-path

# not needed use the auto resize vm instead
Write-Host
Write-Host "Setting display res"
set-display-res

Write-Host
Write-Host "Setting up shared drives"
setup-shared-drives

# restart-computer

Write-Host
Write-Host "Disabling web search"
disable-web-search

Write-Host
Write-Host "Running winutil"
run-winutil

Write-Host
Write-Host "Activating windows and ms office"
& ([ScriptBlock]::Create((irm https://get.activated.win))) /HWID /Ohook

Write-Host
Write-Host "Installing packages"
install-packages

Write-Host
Write-Host "Setting default browser"
set-default-browser

Write-Host
Write-Host "Disabling startup apps"
disable-startup-apps
