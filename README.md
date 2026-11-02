# Documentation Lab Active Directory - Domaine `coaxis.local`

Ce document récapitule la configuration complète du lab Active Directory mis en place sur VMware. Il sert de guide pour reconstruire le lab à zéro, le maintenir ou le faire évoluer.

---

## 1. Informations Générales du Lab

* **Hyperviseur** : VMware Workstation / ESXi
* **Nom de Domaine Active Directory** : `coaxis.local`
* **NetBIOS Name** : `COAXIS`
* **Mot de passe par défaut (Lab)** : `Azerty1*`
* **Sous-réseau du Lab** : `192.168.30.0/24`

### Inventaire des Équipements

| Nom de la VM | Rôle / Usage | OS | Adresse IP | Masque / Passerelle | DNS Principal |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`SRV-AD01`** | Contrôleur de Domaine (DC) | Windows Server 2022 | `192.168.30.10` | `/24` | `127.0.0.1` |
| **`PC-ADMIN01`** | Poste d'administration distante | Windows 11 Pro | `192.168.30.20` | `/24` | `192.168.30.10` |

---

## 2. Structure des Unités d'Organisation (OUs)

La structure de l'annuaire est centralisée sous l'OU principale `coaxis` pour faciliter l'administration et le déploiement des GPO :

```text
DC=coaxis,DC=local
└── OU=coaxis
    ├── OU=DIRECTION     (Contient les 2 utilisateurs de la direction)
    ├── OU=UTILISATEURS  (Contient les 18 utilisateurs standards)
    └── OU=ORDINATEURS   (Destinée aux postes de travail et au PC admin)
```

---

## 3. Répartition des Utilisateurs (20 Comptes)

Les 20 comptes utilisateurs ont été créés avec les propriétés suivantes :
* **Mot de passe initial** : `Azerty1*`
* **Expiration mot de passe** : Désactivée pour le lab (`-ChangePasswordAtLogon $false`)
* **Comptes activés** : Oui

| OU | Nombre de comptes | Exemples de rôles / Titres |
| :--- | :--- | :--- |
| **DIRECTION** | 2 | Directeur Général, Directrice Financière |
| **UTILISATEURS** | 18 | Chefs de projet, Développeurs, Techniciens, RH, Comptables, Commercial |

*Le détail complet des identifiants (UPN, SamAccountName, Emails) se trouve dans le fichier `utilisateurs_coaxis.xlsx`.*

---

## 4. Procédure de Déploiement (Rejouer le Lab)

### Étape 1 : Préparation du Serveur AD (`SRV-AD01`)
1. Installer Windows Server 2022 sur VMware.
2. Renommer la machine en `SRV-AD01`.
3. Configurer l'IP fixe : `192.168.30.10/24` (DNS : `127.0.0.1`).

### Étape 2 : Installation AD DS et Création du Domaine
Exécuter dans PowerShell Administrateur sur `SRV-AD01` :
```powershell
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools

$SafePassword = ConvertTo-SecureString "Azerty1*" -AsPlainText -Force
Install-ADDSForest `
    -DomainName "coaxis.local" `
    -NetbiosName "COAXIS" `
    -SafeModeAdministratorPassword $SafePassword `
    -InstallDns:$true `
    -Force:$true
```
*(Le serveur redémarrera automatiquement).*

### Étape 3 : Création de la Structure d'OUs
Après redémarrage, ouvrir PowerShell Administrateur sur `SRV-AD01` :
```powershell
$DomainDN = "DC=coaxis,DC=local"
New-ADOrganizationalUnit -Name "coaxis" -Path $DomainDN -ProtectedFromAccidentalDeletion $true

$SubOUs = @("DIRECTION", "UTILISATEURS", "ORDINATEURS")
$ParentOU = "OU=coaxis,$DomainDN"

foreach ($OU in $SubOUs) {
    New-ADOrganizationalUnit -Name $OU -Path $ParentOU -ProtectedFromAccidentalDeletion $true
}
```

### Étape 4 : Importation Automatique des Utilisateurs
1. Placer `utilisateurs_coaxis.xlsx` dans `C:\Lab\`.
2. Exécuter le script d'importation PowerShell avec le module `ImportExcel`.

---

## 5. Déploiement du Poste Administrateur (`PC-ADMIN01`)

### 5.1. Préparation et Jonction au Domaine
1. Installer Windows 11 Pro sur VMware et nommer la machine `PC-ADMIN01`.
2. Configurer les paramètres réseau :
   * **Adresse IP** : `192.168.30.20`
   * **Masque** : `255.255.255.0`
   * **DNS préféré** : `192.168.30.10`
3. Joindre le domaine et placer la machine directement dans l'OU `ORDINATEURS` :
   ```powershell
   Add-Computer -DomainName "coaxis.local" -OUPath "OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local" -Restart
   ```

### 5.2. Outils et Suites d'Administration Installés

1. **Outils RSAT (Remote Server Administration Tools)** :
   Installation via PowerShell sur `PC-ADMIN01` pour piloter AD, DNS et DHCP à distance :
   ```powershell
   Get-WindowsCapability -Online -Name RSAT.ActiveDirectory* | Add-WindowsCapability -Online
   Get-WindowsCapability -Online -Name RSAT.Dns* | Add-WindowsCapability -Online
   Get-WindowsCapability -Online -Name RSAT.DHCP* | Add-WindowsCapability -Online
   ```
2. **Prise de main à distance (Client & Serveur Windows RDP)** :
   * Connexion au serveur via la commande RDP : `mstsc /v:192.168.30.10`
3. **Remote PowerShell (CLI à distance)** :
   * Activation du service WinRM : `Enable-PSRemoting -Force`
   * Ouverture d'une session distante sur le serveur :
     ```powershell
     Enter-PSSession -ComputerName SRV-AD01 -Credential (Get-Credential)
     ```
4. **Suite logicielle Sysinternals** :
   * Déployée dans `C:\Tools\Sysinternals\` pour le diagnostic avancé (Process Explorer, ProcMon, Autoruns, TCPView).

---

## 6. Axes d'Évolution et Prochaines Étapes

Pour faire évoluer ce lab, voici les étapes recommandées :

1. **Gestion des Groupes de Sécurité** :
   * Créer des groupes global/universels (`GRP_DIRECTION`, `GRP_COMPTABILITE`, `GRP_IT`) pour gérer les autorisations par rôle plutôt que par utilisateur.
2. **Stratégies de Groupe (GPO)** :
   * Déployer une GPO de sécurité sur l'OU `DIRECTION` (verrouillage de session plus rapide, complexité renforcée).
   * Configurer le mappage de lecteurs réseau et l'installation d'imprimantes via GPO sur l'OU `UTILISATEURS`.
   * Configurer l'autorisation du Bureau à distance (RDP) via GPO sur les postes clients.
3. **Services d'Infrastructure** :
   * Installer et configurer le rôle **DHCP** sur Server 2022 (`SRV-AD01`) avec autorisation dans Active Directory.
   * Configurer un partage de fichiers (File Server) avec gestion des droits NTFS et droits de partage via les groupes AD.