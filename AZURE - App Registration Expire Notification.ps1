#########
# au2mator PS Services
# Type: Scheduled Task (no au2mator request, run it on a schedule, e.g. daily in Azure Automation or Windows Task Scheduler)
#
# Title: AZURE - App Registration Expire Notification
#
# Checks all App Registrations of the tenant for Secrets and Certificates which expire soon or are already expired
# and for App Registrations without Owner, and notifies the Owners and the IT team by mail.
#
# v 1.0 Initial Release
#
# Init Release: 07.12.2026
# Last Update: 07.12.2026
# Code Template V 2.0
#
# URL: https://au2mator.com/application-registration/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=PS1
# Github: https://github.com/au2mator/AZURE-App-Registration-Expire-Notification
#
# Part of the au2mator App Registration Management solution
# See https://au2mator.com/premier-services/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=PS1 for the complete bundle
#
# au2mator is happy to support you with your Automation
# Contact us here: https://au2mator.com/premier-services/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=PS1
#
#################

#region BasicVariables
#region BasicVariables_LogSettings
### Log Settings
[string]$a2m_LogPath = "C:\_SCOworkingDir\TFS\PS-Services\AZURE - App Registration Expire Notification\Logs" #used when LogLocation is Local or Hybrid
[string]$a2m_LogfileName = "AZURE - App Registration Expire Notification" #Logfile Name
[string]$a2m_LogLocation = "Hybrid" #Azure, Hybrid, Local
[string]$a2m_LogLevel = "DEBUG" #DEBUG, INFO, WARNING, ERROR # for INFO and DEBUG enable Verbose Mode in AA Runbook Settings
[int]$a2m_LogDeleteAfterDays = 30 #Delete Logfiles older than x days when LogLocation is Local or Hybrid
#endregion BasicVariables_LogSettings

#region BasicVariables_au2matorSettings
[string]$a2m_FallbackLanguage = "EN"
[string]$a2m_MailEnd = "au2mator Self Service Team" #change to your Team / Company Name, will be placed in the mail footer
#endregion BasicVariables_au2matorSettings

#region BasicVariables_Authentication
# https://click.au2mator.com/PSCreds/?utm_source=github&utm_medium=social&utm_campaign=PS_Template&utm_content=PS1
[string]$a2m_Authentication = "KeyVault" #KeyVault, Stored, Other

### KeyVault Settings
if ($a2m_Authentication -eq "KeyVault") {
    $global:a2m_AZKeyVaultResponse = $null #do not Change
    [string]$a2m_AZKeyVaultName = "<YOUR-KEYVAULT>" #your KeyVault Name
    [string]$a2m_AZKeyVaultEnvironment = "Cloud" #Hybrid, Cloud
    [string]$a2m_AZKeyVaultEnvironmentHybrid = "AzureVM" #AzureArc, AzureVM
}

## Stored
if ($a2m_Authentication -eq "Stored") {
    [string]$a2m_CredentialStorePath = "C:\_SCOworkingDir\TFS\PS-Services\CredentialStore"
}
#endregion BasicVariables_Authentication
#endregion BasicVariables


#region Functions
function Write-au2matorLog {
    [CmdletBinding()]
    param (
        [ValidateSet('DEBUG', 'INFO', 'WARNING', 'ERROR')]
        [string]$Type,
        [string]$Text
    )
    if ($a2m_LogLevel -eq "DEBUG" -and ($Type -eq "DEBUG" -or $Type -eq "INFO" -or $Type -eq "WARNING" -or $Type -eq "ERROR")) { $Logging = $true }
    elseif ($a2m_LogLevel -eq "INFO" -and ($Type -eq "INFO" -or $Type -eq "WARNING" -or $Type -eq "ERROR")) { $Logging = $true }
    elseif ($a2m_LogLevel -eq "WARNING" -and ($Type -eq "WARNING" -or $Type -eq "ERROR")) { $Logging = $true }
    elseif ($a2m_LogLevel -eq "ERROR" -and $Type -eq "ERROR") { $Logging = $true }
    else { $Logging = $false }

    if ($Logging) {
        if ($a2m_LogLocation -eq "Local" -or $a2m_LogLocation -eq "Hybrid") {
            if (!(Test-Path -Path $a2m_LogPath)) { try { $null = New-Item -Path $a2m_LogPath -ItemType Directory } catch { } }
            [string]$logFile = '{0}\{1}_{2}.log' -f $a2m_LogPath, $(Get-Date -Format 'yyyyMMdd'), $a2m_LogfileName
            $logEntry = '{0}: <{1}> {2}' -f $(Get-Date -Format dd.MM.yyyy-HH:mm:ss), $Type, $Text
            Out-File -FilePath $logFile -Append -InputObject $logEntry -Encoding utf8
        }
        if ($a2m_LogLocation -eq "Hybrid" -or $a2m_LogLocation -eq "Azure") {
            $logEntry = '{0}: <{1}> {2}' -f $(Get-Date -Format yyyyMMdd_HHmmss), $Type, $Text
            switch ($Type) {
                INFO { Write-Verbose $logEntry }
                WARNING { Write-Warning $logEntry }
                ERROR { Write-Error $logEntry }
                DEBUG { Write-Verbose $logEntry }
                Default { Write-Verbose $logEntry }
            }
        }
    }
}

function Get-AZKeyVaultSecret {
    param ([string]$SecretName)
    $ResourceURL = "https://vault.azure.net/&api-version=2021-02-01"
    if ($null -eq $global:a2m_AZKeyVaultResponse) {
        if ($a2m_AZKeyVaultEnvironment -eq "Hybrid") {
            if ($a2m_AZKeyVaultEnvironmentHybrid -eq "AzureArc") {
                $endpoint = "http://localhost:40342/metadata/identity/oauth2/token?resource=$ResourceURL"
                try { Invoke-WebRequest -Method GET -Uri $endpoint -Headers @{Metadata = 'True' } -UseBasicParsing }
                catch { $wwwAuthHeader = $_.Exception.Response.Headers["WWW-Authenticate"] }
                if ($wwwAuthHeader -match "Basic realm=.+") { $secretFile = ($wwwAuthHeader -split "Basic realm=")[1] }
                $secret = Get-Content -Raw $secretFile
                $global:a2m_AZKeyVaultResponse = [System.Text.Encoding]::Default.GetString((Invoke-WebRequest -Method GET -Uri $endpoint -Headers @{Metadata = 'True'; Authorization = "Basic $secret" } -UseBasicParsing).RawContentStream.ToArray()) | ConvertFrom-Json
            }
            elseif ($a2m_AZKeyVaultEnvironmentHybrid -eq "AzureVM") {
                $endpoint = "http://169.254.169.254/metadata/identity/oauth2/token?resource=$ResourceURL"
                $global:a2m_AZKeyVaultResponse = [System.Text.Encoding]::Default.GetString((Invoke-WebRequest -Method GET -Uri $endpoint -Headers @{Metadata = 'True' } -UseBasicParsing).RawContentStream.ToArray()) | ConvertFrom-Json
            }
        }
        else {
            $global:a2m_AZKeyVaultResponse = [System.Text.Encoding]::Default.GetString((Invoke-WebRequest -UseBasicParsing -Uri "$($env:IDENTITY_ENDPOINT)?resource=$resourceURL" -Method 'GET' -Headers @{'X-IDENTITY-HEADER' = "$env:IDENTITY_HEADER"; 'Metadata' = 'True' }).RawContentStream.ToArray()) | ConvertFrom-Json
        }
    }
    $token = $global:a2m_AZKeyVaultResponse.access_token
    $Return = Invoke-RestMethod -Uri "https://$($a2m_AZKeyVaultName).vault.azure.net/secrets/$($SecretName)?api-version=7.4" -Method GET -Headers @{Authorization = "Bearer $($token)" }
    return $return.value
}

function Get-AzureResourcePaging {
    param ($URL, $AuthHeader)
    $Response = Invoke-RestMethod -Method GET -Uri $URL -Headers $AuthHeader
    $Resources = $Response.value
    $ResponseNextLink = $Response."@odata.nextLink"
    while ($null -ne $ResponseNextLink) {
        $Response = (Invoke-RestMethod -Uri $ResponseNextLink -Headers $AuthHeader -Method Get)
        $ResponseNextLink = $Response."@odata.nextLink"
        $Resources += $Response.value
    }
    return $Resources
}

Function Get-MailContent {
    [CmdletBinding()]
    param (
        [string]$AdditionalHTML,
        [string]$InputHTML,
        [ValidateSet('EN', 'DE', 'HU', 'FR')]
        [string]$Language,
        [string]$TargetDisplayName
    )

    $Phrases_EN = @{
        "Salutation" = "Dear"; "MailEnd1" = "Kind regards"; "MailEnd2" = $a2m_MailEnd
    }
    $Phrases_DE = @{
        "Salutation" = "Hallo"; "MailEnd1" = "Mit freundlichen Grüßen"; "MailEnd2" = $a2m_MailEnd
    }
    $MailPhrases = Get-Variable "Phrases_$($Language)" -ValueOnly -ErrorAction SilentlyContinue
    if (-not $MailPhrases) { $MailPhrases = $Phrases_EN }

    $LogoTag = if ($a2m_LogoType -eq 'URL') {
        '<img src="' + $a2m_LogoURL + '" alt="" width="' + $a2m_LogoWidth + '" height="' + $a2m_Logoheight + '" />'
    }
    else {
        '<img src="data:image/png;base64,' + $a2m_LogoBase64 + '" alt="" width="' + $a2m_LogoWidth + '" height="' + $a2m_Logoheight + '" />'
    }

    $html = '<table style="width:100%;background:#F7F8F3;" border="0" cellpadding="0"><tbody><tr><td>&nbsp;</td>'
    $html += '<td style="width:450pt;box-sizing:border-box;"><table style="width:100%;background:white;border:solid #E9E9E9 1pt;" border="1" cellspacing="0" cellpadding="0"><tbody>'
    $html += '<tr><td style="background:' + $a2m_MailBackgroundTableHeader + ';padding:15pt 0 15pt 15pt;">' + $LogoTag + '</td></tr>'
    $html += '<tr><td style="padding:15pt;">'
    $html += '<p><strong>' + $MailPhrases.Salutation + ' ' + $TargetDisplayName + ',</strong></p>'
    $html += '<p>' + $AdditionalHTML + '</p>'
    if ($InputHTML) { $html += '<div>' + $InputHTML + '</div>' }
    $html += '<p>' + $MailPhrases.MailEnd1 + '<br/>' + $MailPhrases.MailEnd2 + '</p>'
    $html += '</td></tr>'
    $html += '<tr><td style="background:' + $a2m_MailBackgroundTableFooter + ';padding:22pt 15pt;">&nbsp;</td></tr>'
    $html += '</tbody></table></td><td>&nbsp;</td></tr></tbody></table>'
    return $html
}

Function Send-ServiceMail ($HTMLBody, $Subject, $Recipient) {
    Write-au2matorLog -Type DEBUG -Text "Function Send-ServiceMail - To: $Recipient - Subject: $Subject"
    try {
        if ($a2m_MailMethod -eq "SMTP") {
            $smtpParams = @{
                SmtpServer = $a2m_SMTPServer; To = $Recipient; From = $a2m_SMTPSender
                Subject    = $Subject; Body = $HTMLBody; BodyAsHtml = $true
                Priority   = "high"; Port = $a2m_SMTPPort; Encoding = ([System.Text.Encoding]::UTF8)
            }
            if ($a2m_SMPTAuthentication) { $smtpParams.Credential = $a2m_SMTPcredential }
            if ($a2m_EnableSSLforSMTP) { $smtpParams.UseSsl = $true }
            Send-MailMessage @smtpParams
        }
        elseif ($a2m_MailMethod -eq "GRAPHAPI") {
            $tokenBody = @{
                Grant_Type    = "client_credentials"
                Scope         = "https://graph.microsoft.com/.default"
                Client_Id     = $a2m_AzureGraphMailCred_clientID
                Client_Secret = $a2m_AzureGraphMailCred_Clientsecret
            }
            $tokenResponse = Invoke-RestMethod -Uri "https://login.microsoftonline.com/$a2m_AzureGraphMailCred_tenantID/oauth2/v2.0/token" -Method POST -Body $tokenBody
            $mailHeaders = @{ "Authorization" = "Bearer $($tokenResponse.access_token)"; "Content-type" = "application/json" }
            $mailBody = @{
                message         = @{
                    subject      = $Subject
                    body         = @{ contentType = "HTML"; content = $HTMLBody }
                    toRecipients = @(@{ emailAddress = @{ address = $Recipient } })
                }
                saveToSentItems = $a2m_saveToSentItems
            } | ConvertTo-Json -Depth 10
            Invoke-RestMethod -Method POST -Uri "https://graph.microsoft.com/v1.0/users/$a2m_SMTPSender/sendMail" -Headers $mailHeaders -Body ([System.Text.Encoding]::UTF8.GetBytes($mailBody)) -ContentType "application/json; charset=utf-8"
        }
    }
    catch {
        Write-au2matorLog -Type WARNING -Text "Error sending mail to $Recipient`: $($_.Exception.Message)"
    }
}

function Get-ActionButton ([string]$ServiceID, [string]$Text, [string]$Color = "#6ddc36") {
    # Builds a button with a direct link to an au2mator service, only if a Service ID is configured
    if ([string]::IsNullOrEmpty($ServiceID)) { return "" }
    $Link = "$($a2m_PortalURL.TrimEnd('/'))/StartRequest?serviceId=$ServiceID"
    return "<br/><br/><a href='$Link' style='background:$Color;color:white;padding:8pt 16pt;text-decoration:none;border-radius:3px;display:inline-block;'>$Text</a>"
}
#endregion Functions


#region AdvancedVariables
Write-au2matorLog -Type DEBUG -Text "Start AdvancedVariables"

#region AdvancedVariables_MailSettings
[string]$a2m_MailMethod = "GRAPHAPI" #SMTP, GRAPHAPI
[string]$a2m_SMTPSender = "SelfService@au2mator.com" #change to your sender mailbox

#Mail Design
[string]$a2m_MailBackgroundTableHeader = "#6ddc36"
[string]$a2m_MailBackgroundButton = "#6ddc36"
[string]$a2m_MailBackgroundRequestID = "#333333"
[string]$a2m_MailBackgroundTableFooter = "#333333"

#Logo Settings
[string]$a2m_LogoType = "Base64" #URL, Base64
[string]$a2m_Logoheight = "43"
[string]$a2m_LogoWidth = "198"
[string]$a2m_LogoURL = "https://au2mator.com/wp-content/uploads/2018/02/HPLogoau2mator-1.png"
[string]$a2m_LogoBase64 = "iVBORw0KGgoAAAANSUhEUgAAAMYAAAArCAYAAAAjQfcBAAAACXBIWXMAAC4jAAAuIwF4pT92AAAF6GlUWHRYTUw6Y29tLmFkb2JlLnhtcAAAAAAAPD94cGFja2V0IGJlZ2luPSLvu78iIGlkPSJXNU0wTXBDZWhpSHpyZVN6TlRjemtjOWQiPz4gPHg6eG1wbWV0YSB4bWxuczp4PSJhZG9iZTpuczptZXRhLyIgeDp4bXB0az0iQWRvYmUgWE1QIENvcmUgNS42LWMxNDAgNzkuMTYwNDUxLCAyMDE3LzA1LzA2LTAxOjA4OjIxICAgICAgICAiPiA8cmRmOlJERiB4bWxuczpyZGY9Imh0dHA6Ly93d3cudzMub3JnLzE5OTkvMDIvMjItcmRmLXN5bnRheC1ucyMiPiA8cmRmOkRlc2NyaXB0aW9uIHJkZjphYm91dD0iIiB4bWxuczp4bXA9Imh0dHA6Ly9ucy5hZG9iZS5jb20veGFwLzEuMC8iIHhtbG5zOmRjPSJodHRwOi8vcHVybC5vcmcvZGMvZWxlbWVudHMvMS4xLyIgeG1sbnM6cGhvdG9zaG9wPSJodHRwOi8vbnMuYWRvYmUuY29tL3Bob3Rvc2hvcC8xLjAvIiB4bWxuczp4bXBNTT0iaHR0cDovL25zLmFkb2JlLmNvbS94YXAvMS4wL21tLyIgeG1sbnM6c3RFdnQ9Imh0dHA6Ly9ucy5hZG9iZS5jb20veGFwLzEuMC9zVHlwZS9SZXNvdXJjZUV2ZW50IyIgeG1wOkNyZWF0b3JUb29sPSJBZG9iZSBQaG90b3Nob3AgQ0MgKE1hY2ludG9zaCkiIHhtcDpDcmVhdGVEYXRlPSIyMDE4LTAyLTE0VDE3OjA2OjE4KzAxOjAwIiB4bXA6TW9kaWZ5RGF0ZT0iMjAxOC0wMi0yMVQyMDowMiswMTowMCIgeG1wOk1ldGFkYXRhRGF0ZT0iMjAxOC0wMi0yMVQyMDowMiswMTowMCIgZGM6Zm9ybWF0PSJpbWFnZS9wbmciIHBob3Rvc2hvcDpDb2xvck1vZGU9IjMiIHBob3Rvc2hvcDpJQ0NQcm9maWxlPSJzUkdCIElFQzYxOTY2LTIuMSIgeG1wTU06SW5zdGFuY2VJRD0ieG1wLmlpZDo2Y2IwOTE1Ni1mNDU4LTQwMzUtOThlMy0zMDZjODcxMDgyYTkiIHhtcE1NOkRvY3VtZW50SUQ9ImFkb2JlOmRvY2lkOnBob3Rvc2hvcDowZWE1YWNiZi0wMWI0LTUzNGMtOTM0MS04NTM2OGZiOWU1OGUiIHhtcE1NOk9yaWdpbmFsRG9jdW1lbnRJRD0ieG1wLmRpZDplZTgwMjE0NS05M2UyLTRkMTAtYmZiMi1mMWMyMDZlMDFkYTgiPiA8eG1wTU06SGlzdG9yeT4gPHJkZjpTZXE+IDxyZGY6bGkgc3RFdnQ6YWN0aW9uPSJjcmVhdGVkIiBzdEV2dDppbnN0YW5jZUlEPSJ4bXAuaWlkOmVlODAyMTQ1LTkzZTItNGQxMC1iZmIyLWYxYzIwNmUwMWRhOCIgc3RFdnQ6d2hlbj0iMjAxOC0wMi0xNFQxNzowNjoxOCswMTowMCIgc3RFdnQ6c29mdHdhcmVBZ2VudD0iQWRvYmUgUGhvdG9zaG9wIENDIChNYWNpbnRvc2gpIi8+IDxyZGY6bGkgc3RFdnQ6YWN0aW9uPSJzYXZlZCIgc3RFdnQ6aW5zdGFuY2VJRD0ieG1wLmlpZDo2Y2IwOTE1Ni1mNDU4LTQwMzUtOThlMy0zMDZjODcxMDgyYTkiIHN0RXZ0OndoZW49IjIwMTgtMDItMjFUMjA6MDIrMDE6MDAiIHN0RXZ0OnNvZnR3YXJlQWdlbnQ9IkFkb2JlIFBob3Rvc2hvcCBDQyAoTWFjaW50b3NoKSIgc3RFdnQ6Y2hhbmdlZD0iLyIvPiA8L3JkZjpTZXE+IDwveG1wTU06SGlzdG9yeT4gPC9yZGY6RGVzY3JpcHRpb24+IDwvcmRmOlJERj4gPC94OnhtcG1ldGE+IDw/eHBhY2tldCBlbmQ9InIiPz5fFtFdAAAafElEQVR4nO2debRnVXXnP/vc+/u9VwOvqAEKKIJhksEgLZpygEYmo5IEMaKlqI0rkWBcSkSFUjRJG4NDi9go0sZ0TCAEUaJGgoAaDUsUEWic4gIKQYoZC6qo8b33u/fs3X+cc3733N/7vZqkqOrVb6911/vde8898z577+/e5zzZd9+D2E6aCxwIHAW8GHg2sBgYAymBGmwd8ChwN3AL8FNgBbBpewsdJFWl2x1hv/0OBAwA5xzOFTjnEJF+2vTbzADDe52S5umiHZFnTqEN7fvpyvTe470HjLIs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"

#### GRAPH API Settings
if ($a2m_MailMethod -eq "GRAPHAPI") {
    Write-au2matorLog -Type DEBUG -Text "MailMethod is GRAPHAPI"
    $a2m_saveToSentItems = "true"

    if ($a2m_Authentication -eq "KeyVault") {
        $a2m_AzureGraphMailCred_clientID = Get-AZKeyVaultSecret -SecretName "SendMail-clientID" #Change with your KeyVault Secret
        $a2m_AzureGraphMailCred_Clientsecret = Get-AZKeyVaultSecret -SecretName "SendMail-Clientsecret" #Change with your KeyVault Secret
        $a2m_AzureGraphMailCred_tenantID = Get-AZKeyVaultSecret -SecretName "SendMail-tenantID" #Change with your KeyVault Secret
    }
    if ($a2m_Authentication -eq "Stored") {
        $a2m_AzureGraphMailCred_File = "AzureGraphMailCreds.xml" #enter your File name
        $a2m_AzureGraphMailCred = Import-CliXml -Path (Get-ChildItem -Path $a2m_CredentialStorePath -Filter $a2m_AzureGraphMailCred_File).FullName
        $a2m_AzureGraphMailCred_clientID = $a2m_AzureGraphMailCred.clientid
        $a2m_AzureGraphMailCred_Clientsecret = $a2m_AzureGraphMailCred.clientsecret
        $a2m_AzureGraphMailCred_tenantID = $a2m_AzureGraphMailCred.tenantID
    }
    if ($a2m_Authentication -eq "Other") {
        $a2m_AzureGraphMailCred_clientID = Get-AutomationVariable -Name "SendMail-clientID" #Change with your Automation Variable
        $a2m_AzureGraphMailCred_Clientsecret = Get-AutomationVariable -Name "SendMail-Clientsecret" #Change with your Automation Variable
        $a2m_AzureGraphMailCred_tenantID = Get-AutomationVariable -Name "SendMail-tenantID" #Change with your Automation Variable
    }
}

#### SMTP Settings
if ($a2m_MailMethod -eq "SMTP") {
    Write-au2matorLog -Type DEBUG -Text "MailMethod is SMTP"
    $a2m_SMTPServer = "smtp.office365.com"
    $a2m_SMPTAuthentication = $true #When True, User and Password needed
    $a2m_EnableSSLforSMTP = $true
    $a2m_SMTPPort = "587"

    if ($a2m_SMPTAuthentication) {
        if ($a2m_Authentication -eq "KeyVault") {
            $a2m_SMTPUser = Get-AZKeyVaultSecret -SecretName "SMTPUser"
            $a2m_SMTPPassword = Get-AZKeyVaultSecret -SecretName "SMTPUserPassword"
            $a2m_SMTPPasswordSEC = ConvertTo-SecureString $a2m_SMTPPassword -AsPlainText -Force
            $a2m_SMTPcredential = New-Object System.Management.Automation.PSCredential ($a2m_SMTPUser, $a2m_SMTPPasswordSEC)
        }
        if ($a2m_Authentication -eq "Stored") {
            $a2m_SMTPcredential_File = "SMTPCreds.xml"
            $a2m_SMTPcredential = Import-CliXml -Path (Get-ChildItem -Path $a2m_CredentialStorePath -Filter $a2m_SMTPcredential_File).FullName
        }
        if ($a2m_Authentication -eq "Other") {
            $a2m_SMTPcredential = Get-AutomationPSCredential -Name "SMTPCredential"
        }
    }
}
#endregion AdvancedVariables_MailSettings
#endregion AdvancedVariables


#region CustomVariables
## MS Graph API App Registration which reads the App Registrations, see https://click.au2mator.com/PSCreds/?utm_source=github&utm_medium=social&utm_campaign=PS_Template&utm_content=PS1
## Needs Microsoft Graph application permissions Application.Read.All and User.Read.All (admin consent)
$MSGRAPHAPI_BaseURL = "https://graph.microsoft.com/v1.0"

if ($a2m_Authentication -eq "KeyVault") {
    $AppRegGraph_clientId = Get-AZKeyVaultSecret -SecretName "AppRegManagement-clientID" #Change with your KeyVault Secret
    $AppRegGraph_clientSecret = Get-AZKeyVaultSecret -SecretName "AppRegManagement-clientSecret" #Change with your KeyVault Secret
    $AppRegGraph_tenantID = Get-AZKeyVaultSecret -SecretName "AppRegManagement-tenantID" #Change with your KeyVault Secret
}
if ($a2m_Authentication -eq "Stored") {
    $AppRegGraphCred_File = "AppRegManagementCred.xml" #Object with the properties clientId, clientSecret, tenantID
    $AppRegGraphCred = Import-CliXml -Path (Get-ChildItem -Path $a2m_CredentialStorePath -Filter $AppRegGraphCred_File).FullName
    $AppRegGraph_clientId = $AppRegGraphCred.clientId
    $AppRegGraph_clientSecret = $AppRegGraphCred.clientSecret
    $AppRegGraph_tenantID = $AppRegGraphCred.tenantID
}
if ($a2m_Authentication -eq "Other") {
    $AppRegGraph_clientId = Get-AutomationVariable -Name "AppRegManagement-clientID" #Change with your Automation Variable
    $AppRegGraph_clientSecret = Get-AutomationVariable -Name "AppRegManagement-clientSecret" #Change with your Automation Variable
    $AppRegGraph_tenantID = Get-AutomationVariable -Name "AppRegManagement-tenantID" #Change with your Automation Variable
}

## Notification Settings
[int]$DaysToExpire = 60                              # Notify for credentials expiring within this many days
[string]$NotificationMail = "<YOUR-IT-MAILBOX>"      # IT mailbox - receives a notification per App Reg, the expired report and the orphan report
[string]$NotificationLang = "EN"                     # Language for notification mails: EN or DE
[bool]$NotifyOwners = $true                          # Send the expiry warning also to the Owners of the App Reg
[bool]$CheckOrphanedAppRegs = $true                  # Report App Regs without Owner to the IT mailbox

## Optional: direct links to your au2mator services in the notification mails (leave empty to hide the button)
[string]$a2m_PortalURL = "https://avmsrv002.au2mator.local/"   # your au2mator Portal URL
[string]$a2m_ServiceID_AddSecret_Owner = ""     # Service to create a new Secret/Certificate (Owner version)
[string]$a2m_ServiceID_AddSecret_Admin = ""     # Service to create a new Secret/Certificate (Admin version)
[string]$a2m_ServiceID_ManageOwner_Admin = ""   # Service to add an Owner (for App Regs without Owner)
[string]$a2m_ServiceID_DeleteAppReg_Admin = ""  # Service to delete an App Reg (for already expired credentials), e.g. https://github.com/au2mator/AZURE-Delete-or-Disable-App-Registration
#endregion CustomVariables


#region Script
Write-au2matorLog -Type DEBUG -Text "Start Script"
$error.Clear()

$NotifyBefore = (Get-Date).AddDays($DaysToExpire)
Write-au2matorLog -Type INFO -Text "Checking credentials expiring before: $NotifyBefore"

try {
    Write-au2matorLog -Type INFO -Text "TRY to authenticate with MS GRAPH API"
    $AppRegGraph_tokenBody = @{
        Grant_Type    = "client_credentials"
        Scope         = "https://graph.microsoft.com/.default"
        Client_Id     = $AppRegGraph_clientId
        Client_Secret = $AppRegGraph_clientSecret
    }
    $AppRegGraph_tokenResponse = Invoke-RestMethod -Uri "https://login.microsoftonline.com/$AppRegGraph_tenantID/oauth2/v2.0/token" -Method POST -Body $AppRegGraph_tokenBody
    $AppRegGraph_headers = @{
        "Authorization" = "Bearer $($AppRegGraph_tokenResponse.access_token)"
        "Content-type"  = "application/json"
    }
    Write-au2matorLog -Type INFO -Text "Received Bearer Token"

    # Get all App Registrations
    $AllAppRegs = Get-AzureResourcePaging -URL "$MSGRAPHAPI_BaseURL/applications?`$select=id,displayName,appId,passwordCredentials,keyCredentials" -AuthHeader $AppRegGraph_headers
    Write-au2matorLog -Type INFO -Text "Total App Registrations found: $($AllAppRegs.Count)"

    $Phrases_DE = @{
        "MailSubject"            = "au2mator - App Reg Ablauf-Warnung: {AppName}"
        "MailBody"               = "die folgenden Credentials der App-Registrierung <b>{AppName}</b> (Application ID: {AppID}) laufen in Kürze ab:"
        "SecretExpiry"           = "Secret '{Name}': läuft ab am {ExpiryDate} ({DaysLeft} Tage)"
        "CertExpiry"             = "Zertifikat '{Name}': läuft ab am {ExpiryDate} ({DaysLeft} Tage)"
        "AdminNote"              = "Bitte erneuern Sie diese Credentials rechtzeitig, um Ausfälle zu vermeiden."
        "ActionLinkOwner"        = "Jetzt neues Secret / Zertifikat erstellen"
        "ActionLinkAdmin"        = "Jetzt neues Secret / Zertifikat erstellen (Admin)"
        "OrphanSubject"          = "au2mator - App Regs ohne Owner"
        "OrphanBody"             = "Die folgenden App-Registrierungen haben keinen Owner. Bitte weisen Sie einen Owner zu:"
        "ActionLinkOwnerMgmt"    = "Owner hinzufügen"
        "ExpiredSubject"         = "au2mator - Abgelaufene Credentials in App Regs"
        "ExpiredBody"            = "Die folgenden App-Registrierungen haben bereits abgelaufene Secrets oder Zertifikate. Bitte prüfen und ggf. löschen oder erneuern:"
        "ExpiredSecretEntry"     = "Secret '{Name}' in App Reg <b>{AppName}</b> (AppID: {AppID}): abgelaufen am {ExpiryDate}"
        "ExpiredCertEntry"       = "Zertifikat '{Name}' in App Reg <b>{AppName}</b> (AppID: {AppID}): abgelaufen am {ExpiryDate}"
        "ActionLinkDeleteAppReg" = "App Reg löschen"
    }
    $Phrases_EN = @{
        "MailSubject"            = "au2mator - App Reg Expiry Warning: {AppName}"
        "MailBody"               = "the following credentials of App Registration <b>{AppName}</b> (Application ID: {AppID}) are expiring soon:"
        "SecretExpiry"           = "Secret '{Name}': expires on {ExpiryDate} ({DaysLeft} days)"
        "CertExpiry"             = "Certificate '{Name}': expires on {ExpiryDate} ({DaysLeft} days)"
        "AdminNote"              = "Please renew these credentials in time to avoid service interruptions."
        "ActionLinkOwner"        = "Create new Secret / Certificate now"
        "ActionLinkAdmin"        = "Create new Secret / Certificate now (Admin)"
        "OrphanSubject"          = "au2mator - App Registrations without Owner"
        "OrphanBody"             = "The following App Registrations have no owner assigned. Please assign an owner:"
        "ActionLinkOwnerMgmt"    = "Add Owner"
        "ExpiredSubject"         = "au2mator - Expired Credentials in App Regs"
        "ExpiredBody"            = "The following App Registrations have already expired Secrets or Certificates. Please review and delete or renew as needed:"
        "ExpiredSecretEntry"     = "Secret '{Name}' in App Reg <b>{AppName}</b> (AppID: {AppID}): expired on {ExpiryDate}"
        "ExpiredCertEntry"       = "Certificate '{Name}' in App Reg <b>{AppName}</b> (AppID: {AppID}): expired on {ExpiryDate}"
        "ActionLinkDeleteAppReg" = "Delete App Reg"
    }
    $Phrases = if ($NotificationLang -eq "DE") { $Phrases_DE } else { $Phrases_EN }
    $Now = Get-Date

    # Collect already-expired items for bundled IT mail
    $AllExpiredItems = @()

    foreach ($AppReg in $AllAppRegs) {
        Write-au2matorLog -Type DEBUG -Text "Checking App Reg: $($AppReg.displayName)"

        $ExpiringItems = @()  # future expiry - Owner + IT mail per App Reg

        # Check Secrets
        foreach ($secret in $AppReg.passwordCredentials) {
            $expiry = [datetime]$secret.endDateTime
            $daysLeft = ($expiry - $Now).Days
            $credName = if ($secret.displayName) { $secret.displayName } else { $secret.keyId }

            if ($expiry -lt $Now) {
                # Already expired - collect for bundled IT mail only
                Write-au2matorLog -Type INFO -Text "EXPIRED secret in '$($AppReg.displayName)': $credName"
                $AllExpiredItems += $Phrases.ExpiredSecretEntry.replace("{Name}", $credName).replace("{AppName}", $AppReg.displayName).replace("{AppID}", $AppReg.appId).replace("{ExpiryDate}", $expiry.ToString("yyyy-MM-dd"))
            }
            elseif ($expiry -le $NotifyBefore) {
                # Expiring soon - individual Owner + IT mail
                Write-au2matorLog -Type INFO -Text "Expiring secret in '$($AppReg.displayName)': $credName - $daysLeft days"
                $ExpiringItems += $Phrases.SecretExpiry.replace("{Name}", $credName).replace("{ExpiryDate}", $expiry.ToString("yyyy-MM-dd")).replace("{DaysLeft}", $daysLeft)
            }
        }

        # Check Certificates
        foreach ($cert in $AppReg.keyCredentials) {
            $expiry = [datetime]$cert.endDateTime
            $daysLeft = ($expiry - $Now).Days
            $credName = if ($cert.displayName) { $cert.displayName } else { $cert.keyId }

            if ($expiry -lt $Now) {
                # Already expired - collect for bundled IT mail only
                Write-au2matorLog -Type INFO -Text "EXPIRED certificate in '$($AppReg.displayName)': $credName"
                $AllExpiredItems += $Phrases.ExpiredCertEntry.replace("{Name}", $credName).replace("{AppName}", $AppReg.displayName).replace("{AppID}", $AppReg.appId).replace("{ExpiryDate}", $expiry.ToString("yyyy-MM-dd"))
            }
            elseif ($expiry -le $NotifyBefore) {
                # Expiring soon - individual Owner + IT mail
                Write-au2matorLog -Type INFO -Text "Expiring certificate in '$($AppReg.displayName)': $credName - $daysLeft days"
                $ExpiringItems += $Phrases.CertExpiry.replace("{Name}", $credName).replace("{ExpiryDate}", $expiry.ToString("yyyy-MM-dd")).replace("{DaysLeft}", $daysLeft)
            }
        }

        # Send individual expiry warning (future) to Owners + IT
        if ($ExpiringItems.Count -gt 0) {
            $itemsHtml = "<ul>" + (($ExpiringItems | ForEach-Object { "<li>$_</li>" }) -join "") + "</ul>"
            $bodyText = $Phrases.MailBody.replace("{AppName}", $AppReg.displayName).replace("{AppID}", $AppReg.appId)
            $subject = $Phrases.MailSubject.replace("{AppName}", $AppReg.displayName)
            $ActionBtnOwner = Get-ActionButton -ServiceID $a2m_ServiceID_AddSecret_Owner -Text $Phrases.ActionLinkOwner -Color $a2m_MailBackgroundButton
            $ActionBtnAdmin = Get-ActionButton -ServiceID $a2m_ServiceID_AddSecret_Admin -Text $Phrases.ActionLinkAdmin -Color $a2m_MailBackgroundButton

            if ($NotifyOwners) {
                # Get owners
                $OwnerUPNs = @()
                try {
                    $OwnersResp = Invoke-RestMethod -Method GET -Uri "$MSGRAPHAPI_BaseURL/applications/$($AppReg.id)/owners" -Headers $AppRegGraph_headers
                    foreach ($Owner in $OwnersResp.value) { if ($Owner.userPrincipalName) { $OwnerUPNs += $Owner.userPrincipalName } }
                }
                catch { Write-au2matorLog -Type WARNING -Text "Could not get owners for '$($AppReg.displayName)': $($_.Exception.Message)" }

                foreach ($OwnerUPN in $OwnerUPNs) {
                    Write-au2matorLog -Type INFO -Text "Sending expiry warning to owner: $OwnerUPN"
                    $fullInfo = "$bodyText<br/><br/>$itemsHtml<br/>$($Phrases.AdminNote)$ActionBtnOwner"
                    $HTML = Get-MailContent -AdditionalHTML $fullInfo -Language $NotificationLang -TargetDisplayName $OwnerUPN
                    Send-ServiceMail -HTMLBody $HTML -Subject $subject -Recipient $OwnerUPN
                }
            }

            Write-au2matorLog -Type INFO -Text "Sending expiry warning to IT mailbox: $NotificationMail"
            $fullInfoAdmin = "$bodyText<br/><br/>$itemsHtml<br/>$($Phrases.AdminNote)$ActionBtnAdmin"
            $HTMLAdmin = Get-MailContent -AdditionalHTML $fullInfoAdmin -Language $NotificationLang -TargetDisplayName $NotificationMail
            Send-ServiceMail -HTMLBody $HTMLAdmin -Subject $subject -Recipient $NotificationMail
        }
    }

    # Send bundled expired credentials mail to IT mailbox only
    if ($AllExpiredItems.Count -gt 0) {
        Write-au2matorLog -Type INFO -Text "Sending bundled expired credentials report to IT mailbox ($($AllExpiredItems.Count) item(s))"
        $expiredList = "<ul>" + (($AllExpiredItems | ForEach-Object { "<li>$_</li>" }) -join "") + "</ul>"
        $ActionBtnDel = Get-ActionButton -ServiceID $a2m_ServiceID_DeleteAppReg_Admin -Text $Phrases.ActionLinkDeleteAppReg -Color "#c0392b"
        $expiredFullInfo = "$($Phrases.ExpiredBody)<br/><br/>$expiredList$ActionBtnDel"
        $HTMLExpired = Get-MailContent -AdditionalHTML $expiredFullInfo -Language $NotificationLang -TargetDisplayName $NotificationMail
        Send-ServiceMail -HTMLBody $HTMLExpired -Subject $Phrases.ExpiredSubject -Recipient $NotificationMail
    }
    else {
        Write-au2matorLog -Type INFO -Text "No already-expired credentials found"
    }

    Write-au2matorLog -Type INFO -Text "Expiry notification run completed"

    # --- Orphaned App Regs (no owner) - notify IT mailbox only ---
    if ($CheckOrphanedAppRegs) {
        Write-au2matorLog -Type INFO -Text "Checking for App Regs without owner..."

        $OrphanedAppRegs = @()
        foreach ($AppReg in $AllAppRegs) {
            try {
                $Owners = Invoke-RestMethod -Method GET -Uri "$MSGRAPHAPI_BaseURL/applications/$($AppReg.id)/owners" -Headers $AppRegGraph_headers
                if (-not $Owners.value -or $Owners.value.Count -eq 0) {
                    Write-au2matorLog -Type INFO -Text "No owner: $($AppReg.displayName) ($($AppReg.appId))"
                    $OrphanedAppRegs += $AppReg
                }
            }
            catch {
                Write-au2matorLog -Type WARNING -Text "Could not check owners for '$($AppReg.displayName)': $($_.Exception.Message)"
            }
        }

        if ($OrphanedAppRegs.Count -gt 0) {
            Write-au2matorLog -Type INFO -Text "Found $($OrphanedAppRegs.Count) App Reg(s) without owner - notifying IT mailbox"

            $ActionBtnOwnerMgmt = Get-ActionButton -ServiceID $a2m_ServiceID_ManageOwner_Admin -Text $Phrases.ActionLinkOwnerMgmt -Color $a2m_MailBackgroundButton
            $orphanRows = $OrphanedAppRegs | ForEach-Object { "<li><b>$($_.displayName)</b> - Application ID: $($_.appId)</li>" }
            $orphanList = "<ul>" + ($orphanRows -join "") + "</ul>"
            $orphanFullInfo = "$($Phrases.OrphanBody)<br/><br/>$orphanList$ActionBtnOwnerMgmt"

            $HTMLOrphan = Get-MailContent -AdditionalHTML $orphanFullInfo -Language $NotificationLang -TargetDisplayName $NotificationMail
            Send-ServiceMail -HTMLBody $HTMLOrphan -Subject $Phrases.OrphanSubject -Recipient $NotificationMail
            Write-au2matorLog -Type INFO -Text "Orphan notification sent to: $NotificationMail"
        }
        else {
            Write-au2matorLog -Type INFO -Text "No orphaned App Regs found"
        }
    }

    Write-au2matorLog -Type INFO -Text "Script completed successfully"
}
catch {
    Write-au2matorLog -Type ERROR -Text "Fatal error: $($_.Exception.Message)"
}
#endregion Script


#region Cleanup
if ($a2m_LogLocation -eq "Hybrid" -or $a2m_LogLocation -eq "Local") {
    Write-au2matorLog -Type DEBUG -Text "Clean Log Files"
    $limit = (Get-Date).AddDays(-$a2m_LogDeleteAfterDays)
    Get-ChildItem -Path $a2m_LogPath -Filter "*$a2m_LogfileName.log" -ErrorAction SilentlyContinue | Where-Object { !$_.PSIsContainer -and $_.CreationTime -lt $limit } | Remove-Item -Force -ErrorAction SilentlyContinue
}
#endregion Cleanup
