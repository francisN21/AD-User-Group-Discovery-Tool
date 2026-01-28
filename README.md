# AD User Group Discovery Tool (GUI)

A high-performance PowerShell GUI utility designed for multi-domain Active Directory forests. This tool resolves user identities (via ID or Email) and retrieves a clean, categorized list of all security and distribution group memberships.

---

## 🚀 Key Features

* **Multi-Domain Intelligence**: Scans across multiple configured domains to find users regardless of their home partition.
* **Terminal-Style Display**: Features a high-contrast, console-inspired UI for clear visibility of group lists.
* **Copy-Paste Optimized**: Output is rendered as plain text without bullets or hyphens, allowing for immediate bulk copying into other AD management tools.
* **Automatic Categorization**: Groups are automatically sorted into **Security (S_)**, **Distribution (D_)**, and **General** categories.
* **Admin-Safe Authentication**: Prompts for Domain Admin credentials at launch to ensure the script has necessary forest-wide read permissions.

---

## 🛠️ Configuration

To deploy this in your environment, ensure the following placeholders are updated within the `.ps1` script:

| Placeholder | Description |
| :--- | :--- |
| **`$Domains`** | An array of your domain FQDNs (e.g., `"your.domain1.corp", "your.domain2.corp"`). |
| **`$adminCreds`** | Update the `-UserName` parameter in the `Get-Credential` line with your admin prefix (e.g., `"domain1\adminuser1"`). |

---

## 🔐 Environment Setup (.env)

This tool uses a `.env` file for configuration. Create a file named `.env` in the root directory:

```ini
AD_ADMIN_USER=domain\username
AD_DOMAINS=domain1.com,domain2.com
```

---

## 📖 Usage Instructions

1.  **Launch**: Right-click the script and select **Run with PowerShell**.
2.  **Authenticate**: Enter your Admin credentials in the secure Windows prompt.
3.  **Identify User**: Enter a **SamAccountName** or an **Email Address** in the search bar.
4.  **Discover**: Click **Search** or press the **Enter** key.
5.  **Copy**: Highlight the desired group names in the black terminal box and use `Ctrl+C` to copy.
6.  **Reset**: Click **Clear All** to wipe the current results and start a new search.



---

## 🔍 Troubleshooting

| Issue | Potential Cause | Solution |
| :--- | :--- | :--- |
| **"User Not Found"** | User exists in a domain not listed in `$Domains`. | Add the missing FQDN to the `$Domains` array in the script. |
| **Empty Group List** | Insufficient permissions to read the `memberOf` attribute. | Ensure you are authenticating with an account that has at least Read-Only access to the target OUs. |
| **"â€¢" Characters** | Encoding mismatch between script and host. | The current version uses standard ASCII to avoid this; ensure you are using the "Clean Text" version of the script. |
| **Script won't run** | Execution Policy restriction. | Run `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser` in a PowerShell terminal. |

---

## 📋 System Requirements

* **OS**: Windows 10/11 or Windows Server 2016+.
* **PowerShell**: Version 5.1 (standard) or PowerShell 7.
* **Dependencies**: Requires the **RSAT (Remote Server Administration Tools)** for Active Directory to be installed.

---

*Developed for IT Infrastructure and User Access Management workflows.*
