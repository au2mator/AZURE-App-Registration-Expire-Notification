# Azure App Registration Secret and Certificate Expiry Notification with PowerShell

A ready-to-use, scheduled PowerShell script from the **au2mator** team: it checks all Azure (Microsoft Entra ID) App Registrations of your tenant and warns the owners and your IT team **before** a client secret or certificate expires - so expired credentials no longer take down your integrations.

> Part of the au2mator **App Registration Management** solution - see [au2mator.com/premier-services](https://au2mator.com/premier-services/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme) for the complete bundle (request, approval, owner management, permissions, expiry notifications and reports).

## What it does

On every run (e.g. once a day) the script:

- reads all App Registrations with their secrets (`passwordCredentials`) and certificates (`keyCredentials`),
- **expiring soon** (within `$DaysToExpire`, default 60 days): sends one mail per App Registration to every **owner** and to your **IT mailbox**,
- **already expired**: sends one bundled report to the IT mailbox,
- **App Registrations without owner**: sends one bundled report to the IT mailbox (`$CheckOrphanedAppRegs`),
- optionally adds buttons with direct links to your au2mator services (create a new secret, add an owner, delete an App Registration) - set the service IDs, leave them empty to hide the buttons,
- mails in English or German (`$NotificationLang`), via Microsoft Graph or SMTP,
- writes a log file for every run.

This is a **scheduled task**, not a portal service: it has no `c_*` parameters and no au2mator request.

## Requirements

- A place to run it on a schedule: an **Azure Automation** runbook (PowerShell 5.1 or 7.x) with a schedule, or Windows Task Scheduler on a server (for example your au2mator server).
- An App Registration in Microsoft Entra ID for the script with these **Microsoft Graph application permissions** (admin consent):
  - `Application.Read.All` - read App Registrations, their credentials and owners.
  - `User.Read.All` - read the user principal name of the owners (mail recipient).
- For mails via Microsoft Graph: an App Registration with `Mail.Send` (application permission, ideally limited with an application access policy to the sender mailbox). Or SMTP.
- Credentials in Azure Key Vault (default, works with the managed identity of the Automation Account), the credential store or Azure Automation variables (`$a2m_Authentication` = `KeyVault`, `Stored` or `Other`).
- au2mator is **not** required to run it. The optional buttons in the mails need the au2mator Self-Service Portal.

## Getting Started

1. Download `AZURE - App Registration Expire Notification.ps1`.
2. Create the App Registration with the Graph permissions above and store its credentials (Key Vault secrets `AppRegManagement-clientID`, `AppRegManagement-clientSecret`, `AppRegManagement-tenantID`, or the file `AppRegManagementCred.xml` in your credential store). Do the same for the mail credentials (`SendMail-clientID`, `SendMail-Clientsecret`, `SendMail-tenantID`).
3. Edit the variables at the top of the script:
   - `$a2m_Authentication`, Key Vault name (`<YOUR-KEYVAULT>`), log settings,
   - `$a2m_MailMethod`, `$a2m_SMTPSender`, `$a2m_MailEnd`,
   - `$NotificationMail` (`<YOUR-IT-MAILBOX>`), `$DaysToExpire`, `$NotificationLang`, `$NotifyOwners`, `$CheckOrphanedAppRegs`,
   - optional: `$a2m_PortalURL` and the `$a2m_ServiceID_*` variables for the buttons.
4. Import it as Azure Automation runbook and link a daily schedule (or create a daily task in Windows Task Scheduler).
5. Run it once manually and check the log and the mails.

Tip: if `$DaysToExpire` is 60 and the script runs daily, owners get a mail every day during the last 60 days. Run it weekly or lower the value if that is too much.

## Version history

- v 1.0 Initial Release (07.12.2026), Code Template V 2.0

## FAQ

**Does the script change anything in my tenant?** No. It only reads App Registrations and sends mails.

**Can the owners renew the secret themselves?** Yes, with the au2mator Self-Service Portal, e.g. with [AZURE-Add-Secret-to-Azure-App-Reg](https://github.com/au2mator/AZURE-Add-Secret-to-Azure-App-Reg). Enter the service ID in `$a2m_ServiceID_AddSecret_Owner` and the mail gets a button.

**Where do I find more solutions like this?** On the [au2mator App Registration page](https://au2mator.com/application-registration/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme) and in the [au2mator GitHub organization](https://github.com/au2mator).

## Getting more with au2mator

The [au2mator Self-Service Portal](https://click.au2mator.com/au2matorInstall/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme) starts processes in your Microsoft automation engines: [System Center Orchestrator](https://au2mator.com/scorch-automation/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme), [Azure Automation](https://au2mator.com/azure-automation-self-service/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme) and [PowerShell](https://au2mator.com/powershell-automation-self-service/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme).

## Premier Services

au2mator is happy to support you with automation. More information: [au2mator.com/premier-services](https://au2mator.com/premier-services/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme)

## Contribute

Feel free to add features and find or fix bugs. [www.au2mator.com](https://au2mator.com/?utm_source=github&utm_medium=social&utm_campaign=AZURE_AppRegExpireNotification&utm_content=Readme)

## License

MIT, see [LICENSE](LICENSE).
