Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- LOAD .ENV VARIABLES ---
$envFile = "$PSScriptRoot\.env"
if (Test-Path $envFile) {
    Get-Content $envFile | Where-Object { $_ -match '=' -and $_ -notmatch '^#' } | ForEach-Object {
        $name, $value = $_ -split '=', 2
        [System.Environment]::SetEnvironmentVariable($name.Trim(), $value.Trim(), "Process")
    }
} else {
    [System.Windows.Forms.MessageBox]::Show("Error: .env file not found at $envFile", "Config Missing")
    return
}

# --- MAP VARIABLES FROM ENV ---
$adminUsername = $env:AD_ADMIN_USER
$Domains = $env:AD_DOMAINS -split "," 

# --- STAGE 0: INITIAL AUTHENTICATION ---
$adminCreds = Get-Credential -UserName $adminUsername -Message "Enter Admin Credentials"

# --- GUI FORM CONFIGURATION ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "AD User Discovery - Professional Profile"
$form.Size = New-Object System.Drawing.Size(650, 850)
$form.StartPosition = "CenterScreen"

$lblSearch = New-Object System.Windows.Forms.Label
$lblSearch.Text = "Enter User Name, ID, or Email:"; $lblSearch.Location = "20, 15"; $lblSearch.AutoSize = $true
$form.Controls.Add($lblSearch)

$txtSearch = New-Object System.Windows.Forms.TextBox
$txtSearch.Location = "20, 40"; $txtSearch.Size = "350, 25"
$form.Controls.Add($txtSearch)

$btnSearch = New-Object System.Windows.Forms.Button
$btnSearch.Text = "Search"; $btnSearch.Location = "380, 38"; $btnSearch.Size = "80, 25"; $btnSearch.BackColor = "LightBlue"
$form.Controls.Add($btnSearch)

$btnClear = New-Object System.Windows.Forms.Button
$btnClear.Text = "Clear All"; $btnClear.Location = "470, 38"; $btnClear.Size = "80, 25"
$form.Controls.Add($btnClear)

$txtDisplay = New-Object System.Windows.Forms.TextBox
$txtDisplay.Multiline = $true; $txtDisplay.Location = "20, 80"; $txtDisplay.Size = "590, 710"
$txtDisplay.ReadOnly = $true; $txtDisplay.ScrollBars = "Both"; $txtDisplay.BackColor = "Black"; $txtDisplay.ForeColor = "White"
$txtDisplay.Font = New-Object System.Drawing.Font("Consolas", 10)
$form.Controls.Add($txtDisplay)

# --- HELPER FUNCTIONS ---

function Write-Terminal($message) {
    $txtDisplay.AppendText("$message`r`n")
}

function Get-FriendlyPath($dn, $domain) {
    $ous = ($dn -split "," | Where-Object { $_ -match "OU=" } | ForEach-Object { $_ -replace "OU=", "" })
    [array]::Reverse($ous)
    $path = $ous -join "/"
    $userName = ($dn -split "," | Where-Object { $_ -match "CN=" } | Select-Object -First 1) -replace "CN=", ""
    return "$domain/$path/$userName"
}

function Invoke-Discovery {
    $txtDisplay.Clear()
    $inputUser = $txtSearch.Text.Trim()
    
    if ([string]::IsNullOrWhiteSpace($inputUser)) {
        Write-Terminal "ERROR: Please enter a user identity."
        return
    }

    Write-Terminal "Searching across configured domains..."
    
    $foundUser = $null
    $userDomain = $null

    foreach ($dom in $Domains) {
        $dom = $dom.Trim()
        try {
            # Added Title, Department, Office, and Manager to the properties list
            $foundUser = Get-ADUser -Filter "EmailAddress -eq '$inputUser' -or mail -eq '$inputUser' -or SamAccountName -eq '$inputUser'" `
                                    -Server $dom -Credential $adminCreds `
                                    -Properties MemberOf, DisplayName, DistinguishedName, Title, Department, Office, Manager -ErrorAction SilentlyContinue
            if ($foundUser) { 
                $userDomain = $dom
                break 
            }
        } catch {}
    }

    if ($foundUser) {
        $friendlyLocation = Get-FriendlyPath $foundUser.DistinguishedName $userDomain
        
        # Clean up Manager DN to just Display Name
        $mgrName = "Not Set"
        if ($foundUser.Manager) {
            $mgrName = ($foundUser.Manager -split ",*..=")[1]
        }

        Write-Terminal "------------------------------------------------"
        Write-Terminal "USER IDENTITY"
        Write-Terminal "Name:       $($foundUser.DisplayName)"
        Write-Terminal "ID:         $($foundUser.SamAccountName)"
        Write-Terminal "Domain:     $userDomain"
        Write-Terminal "`r`nPROFESSIONAL DETAILS"
        Write-Terminal "Title:      $($foundUser.Title)"
        Write-Terminal "Department: $($foundUser.Department)"
        Write-Terminal "Office:     $($foundUser.Office)"
        Write-Terminal "Manager:    $mgrName"
        Write-Terminal "`r`nOBJECT LOCATION"
        Write-Terminal "Path:       $friendlyLocation"
        Write-Terminal "------------------------------------------------"
        
        

        if ($foundUser.MemberOf) {
            $allGroups = foreach ($groupDN in $foundUser.MemberOf) {
                ($groupDN -split ",*..=")[1]
            }

            $securityGroups = $allGroups | Where-Object { $_ -match "^S_" } | Sort-Object
            $distributionGroups = $allGroups | Where-Object { $_ -match "^D_" } | Sort-Object
            $otherGroups = $allGroups | Where-Object { $_ -notmatch "^S_" -and $_ -notmatch "^D_" } | Sort-Object

            Write-Terminal "`r`nTOTAL GROUPS FOUND: $($allGroups.Count)"
            Write-Terminal "================================================"

            if ($securityGroups) {
                Write-Terminal "`r`n[ SECURITY GROUPS ]"
                foreach ($g in $securityGroups) { Write-Terminal " - $g" }
            }

            if ($distributionGroups) {
                Write-Terminal "`r`n[ DISTRIBUTION GROUPS ]"
                foreach ($g in $distributionGroups) { Write-Terminal " - $g" }
            }

            if ($otherGroups) {
                Write-Terminal "`r`n[ OTHER / GENERAL GROUPS ]"
                foreach ($g in $otherGroups) { Write-Terminal " - $g" }
            }
        } else {
            Write-Terminal "User is not a member of any security groups."
        }
    } else {
        Write-Terminal "!!! [FAILED] User '$inputUser' not found."
    }
}

# --- EVENT HANDLERS ---
$btnSearch.Add_Click({ Invoke-Discovery })
$txtSearch.Add_KeyDown({
    if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        Invoke-Discovery
        $_.SuppressKeyPress = $true
    }
})
$btnClear.Add_Click({ $txtSearch.Clear(); $txtDisplay.Clear() })

$form.ShowDialog()
