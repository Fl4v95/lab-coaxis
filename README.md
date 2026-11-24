# Documentation Lab Active Directory - Domaine `coaxis.local`

Ce document récapitule la configuration complète du lab Active Directory, des services d'infrastructure, du serveur d'impression et du service de messagerie sécurisé mis en place sur VMware. Il sert de guide pour reconstruire le lab à zéro, le maintenir, l'administrer et résoudre les pannes courantes.

---

## 1. Informations Générales du Lab

* **Hyperviseur** : VMware Workstation / ESXi  
* **Nom de Domaine Active Directory** : `coaxis.local`  
* **NetBIOS Name** : `COAXIS`  
* **Mot de passe par défaut (Lab)** : `Azerty1*`  
* **Sous-réseau du Lab** : `192.168.30.0/24`

### Inventaire des Équipements

| Nom de la VM | Rôle / Usage | OS | Adresse IP | Masque / GW | DNS Principal |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **`SRV-AD01`** | Contrôleur de Domaine (DC), DNS & Serveur Mail (`hMailServer`) | Windows Server 2022 | `192.168.30.10` | `/24` | `127.0.0.1` |
| **`PC-ADMIN01`** | Administration distante & Client Mail (Thunderbird) | Windows 11 Pro | `192.168.30.20` | `/24` | `192.168.30.10` |
| **`SRV-PRINT01`** | Serveur d'impression Virtuel CUPS | Debian 12 (Bookworm) | `192.168.30.30` | `/24` | `192.168.30.10` |
| **`TEMPLATE-WIN11`** | Modèle Master Sysprep (Clones Liés - **Toujours éteinte**) | Windows 11 Pro | DHCP / Hors domaine | — | — |

---

## 2. Structure des Unités d'Organisation (OUs)

La structure de l'annuaire est centralisée sous l'OU principale `coaxis` pour faciliter l'administration et le déploiement des GPO :

```
DC=coaxis,DC=local
└── OU=coaxis
    ├── OU=ADMINISTRATION (Comptes Administrateurs & Groupe d'accès GRP_Acces_PC_Admin)
    ├── OU=DIRECTION      (Contient les 2 utilisateurs de la direction)
    ├── OU=UTILISATEURS   (Contient les 18 utilisateurs standards)
    └── OU=ORDINATEURS    (Destinée aux postes de travail et au PC admin PC-ADMIN01)
```

---

## 3. Répartition des Utilisateurs et Groupes

Les comptes utilisateurs ont été créés avec les propriétés suivantes :

* **Mot de passe initial** : `Azerty1*`  
* **Expiration mot de passe** : Désactivée pour le lab (`-ChangePasswordAtLogon $false`)  
* **Comptes activés** : Oui

| OU | Description / Contenu |
| :---- | :---- |
| **ADMINISTRATION** | Contient les comptes administrateurs et le groupe `GRP_Acces_PC_Admin`. |
| **DIRECTION** | 2 utilisateurs (Directeur Général, Directrice Financière). |
| **UTILISATEURS** | 18 utilisateurs standards (Chefs de projet, Développeurs, Techniciens, RH, Comptables, Commercial). |

*Le détail complet des identifiants (UPN, SamAccountName, Emails) se trouve dans le fichier `utilisateurs_coaxis.xlsx`.*

---

## 4. Procédure de Déploiement du Contrôleur de Domaine (`SRV-AD01`)

### Étape 1 : Préparation du Serveur AD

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

### Étape 3 : Création de la Structure d'OUs et des Groupes

Après redémarrage, ouvrir PowerShell Administrateur sur `SRV-AD01` :

```powershell
$DomainDN = "DC=coaxis,DC=local"
New-ADOrganizationalUnit -Name "coaxis" -Path $DomainDN -ProtectedFromAccidentalDeletion $true

$SubOUs = @("ADMINISTRATION", "DIRECTION", "UTILISATEURS", "ORDINATEURS")
$ParentOU = "OU=coaxis,$DomainDN"

foreach ($OU in $SubOUs) {
    New-ADOrganizationalUnit -Name $OU -Path $ParentOU -ProtectedFromAccidentalDeletion $true
}

# Création du groupe de sécurité dédié à l'accès au PC Admin
New-ADGroup -Name "GRP_Acces_PC_Admin" `
    -GroupScope Global `
    -GroupCategory Security `
    -Path "OU=ADMINISTRATION,$ParentOU" `
    -Description "Groupe autorisant l'accès local et RDP au poste PC-ADMIN01"
```

### Étape 4 : Importation Automatique des Utilisateurs

1. Placer `utilisateurs_coaxis.xlsx` dans `C:\scripts\` (ou `C:\Lab\`).  
2. Exécuter le script d'importation PowerShell avec le module `ImportExcel` (renseigne automatiquement l'attribut `EmailAddress` de chaque utilisateur).

---

## 5. Stratégies de Groupe (GPO) Déployées

### 5.1. Restriction d'Accès au Poste Admin (`Securite-Restriction-Acces-PC-Admin`)

* **Cible** : `OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local` (ou lié au poste `PC-ADMIN01`)  
* **Description** : Restreint l'ouverture de session locale et RDP aux seuls membres de `COAXIS\GRP_Acces_PC_Admin` et à l'administrateur du domaine.  
* **Emplacement Paramètres** : `Configuration ordinateur > Paramètres Windows > Paramètres de sécurité > Stratégies locales > Attribution des droits utilisateur`  
  * *Autoriser l'ouverture de session locale* : `COAXIS\GRP_Acces_PC_Admin`, `Administrateur`  
  * *Autoriser l'ouverture de session via les services Bureau à distance* : `COAXIS\GRP_Acces_PC_Admin`, `Administrateur`

### 5.2. GPO Sécurité Renforcée Direction (`GPO_Securite_DIRECTION`)

* **Cible** : `OU=DIRECTION,OU=coaxis,DC=coaxis,DC=local`  
* **Description** : Applique un niveau de protection supérieur pour les comptes sensibles de la Direction Générale / Financière.

#### Paramètres Configurés :

1. **Verrouillage automatique de session** :  
   * `Configuration utilisateur > Stratégies > Modèles d'administration > Panneau de configuration > Personnalisation`  
     * *Activer l'écran de veille* : **Activé**  
     * *Protéger par mot de passe à la reprise* : **Activé**  
     * *Délai d'expiration de l'écran de veille* : **300 secondes (5 minutes)**  
2. **Restriction des périphériques de stockage amovibles (Clés USB)** :  
   * `Configuration utilisateur > Stratégies > Modèles d'administration > Système > Accès au stockage amovible`  
     * *Disques amovibles : Refuser l'accès en lecture* : **Activé**  
     * *Disques amovibles : Refuser l'accès en écriture* : **Activé**  
3. **Politique de mot de passe affinée (FGPP)** :  
   * Expiration des mots de passe fixée à 60 jours pour l'OU Direction.  
   * Longueur minimale du mot de passe : 14 caractères.

---

## 6. Configuration du Poste Administrateur (`PC-ADMIN01`)

### 6.1. Jonction au Domaine et Sécurisation d'Accès

1. Installer Windows 11 Pro sur VMware et nommer la machine `PC-ADMIN01`.  
2. Configurer la carte réseau :  
   * **Adresse IP** : `192.168.30.20/24`  
   * **DNS préféré** : `192.168.30.10`  
3. Joindre le domaine et placer la VM dans l'OU `ORDINATEURS` via PowerShell :

```powershell
Add-Computer -DomainName "coaxis.local" -OUPath "OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local" -Restart
```

### 6.2. Déploiement des Outils d'Administration

1. **Outils RSAT (Remote Server Administration Tools)** : Exécuter dans PowerShell Administrateur sur `PC-ADMIN01` :

```powershell
Get-WindowsCapability -Online -Name RSAT.ActiveDirectory* | Add-WindowsCapability -Online
Get-WindowsCapability -Online -Name RSAT.Dns* | Add-WindowsCapability -Online
Get-WindowsCapability -Online -Name RSAT.DHCP* | Add-WindowsCapability -Online
```

2. **Prise de main à distance (Windows RDP Client)** :  
   * Commande de connexion au serveur : `mstsc /v:192.168.30.10`  
3. **Remote PowerShell (CLI à distance)** :  
   * Activer WinRM si nécessaire : `Enable-PSRemoting -Force`  
   * Connexion à distance vers `SRV-AD01` :

```powershell
Enter-PSSession -ComputerName SRV-AD01 -Credential (Get-Credential)
```

4. **Suite d'outils Sysinternals** :  
   * Répertoire d'installation : `C:\Tools\Sysinternals\`  
   * Contient les outils d'analyse système avancés (*Process Explorer*, *Handle*, *TCPView*, *ProcMon*).

---

## 7. Déploiement d'un Master Windows 11 et Clones Liés (`TEMPLATE-WIN11`)

Pour déployer rapidement des postes clients Windows 11 légers sans dupliquer l'espace disque et sans conflit d'identifiant de sécurité (SID), une VM Master généralisée (`TEMPLATE-WIN11`) est utilisée pour générer des **clones liés (Linked Clones)** sous VMware Workstation.

> **Règle d'or :** Une fois le Sysprep exécuté et le snapshot pris, **ne démarrez plus jamais `TEMPLATE-WIN11`**. Elle sert uniquement de disque de base en lecture pour les clones liés.

### 7.1. Préparation et Généralisation Sysprep

1. Installer Windows 11 Pro sur la VM `TEMPLATE-WIN11`, installer les **VMware Tools** et effectuer les mises à jour de base. Laisser impérativement la machine hors domaine (`WORKGROUP`).
2. Exécuter **Sysprep** depuis PowerShell Administrateur (avec le préfixe `.\` obligatoire) pour supprimer le SID et préparer l'écran de premier démarrage (OOBE) :

```powershell
cd C:\Windows\System32\Sysprep
.\sysprep.exe /generalize /oobe /shutdown
```

*(La VM s'éteint automatiquement à la fin du processus).*

### 7.2. Déblocage du Clonage Lié (Retrait TPM & Chiffrement VMware)

VMware Workstation chiffre automatiquement les VMs Windows 11 pour sécuriser leur puce TPM virtuelle, ce qui bloque la création de clones liés. Pour débloquer le clonage lié sur `TEMPLATE-WIN11` (strictement éteinte) :

1. **Supprimer tout snapshot existant** : Ouvrir **VM** > **Snapshot** > **Snapshot Manager**, supprimer tout instantané présent et fermer la fenêtre.
2. **Retirer la puce TPM virtuelle** :
   * Clic droit sur `TEMPLATE-WIN11` > **Settings** > onglet **Hardware**.
   * Sélectionner **Trusted Platform Module** et cliquer sur **Remove**.
3. **Désactiver le chiffrement VMware** :
   * Toujours dans **Settings**, aller dans l'onglet **Options** > **Access Control**.
   * Cliquer sur **Remove Encryption**, saisir le mot de passe de chiffrement si demandé, et valider par **OK** (*Not Encrypted*).
4. **Créer le Snapshot de référence** :
   * Clic droit sur `TEMPLATE-WIN11` > **Snapshot** > **Take Snapshot** et le nommer `Master-Sysprep-OK`.

### 7.3. Création et Intégration d'un Clone Lié au Domaine

1. **Clonage sous VMware** :
   * Clic droit sur `TEMPLATE-WIN11` > **Manage** > **Clone**.
   * Sélectionner le snapshot `Master-Sysprep-OK`, cocher **Create a linked clone**, et nommer le poste (ex. `PC-USER01`).
2. **Démarrage et Jonction au Domaine** :
   * Démarrer uniquement le clone (`PC-USER01`) et finaliser l'assistant initial Windows (OOBE).
   * Configurer le réseau et joindre le domaine `coaxis.local` dans l'OU `ORDINATEURS` via PowerShell Administrateur :

```powershell
# Configuration IP fixe
New-NetIPAddress -InterfaceAlias "Ethernet0" -IPAddress "192.168.30.51" -PrefixLength 24 -DefaultGateway "192.168.30.2"
Set-DnsClientServerAddress -InterfaceAlias "Ethernet0" -ServerAddresses "192.168.30.10"

# Renommage et jonction directe dans l'OU ORDINATEURS
Rename-Computer -NewName "PC-USER01"
Add-Computer -DomainName "coaxis.local" -OUPath "OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local" -Restart
```

---

## 8. Déploiement du Serveur d'Impression Linux CUPS (`SRV-PRINT01`)

### 8.1. Installation et Configuration de la VM Debian 12

1. Installer Debian 12 (Bookworm) sur VMware et fixer le nom d'hôte à `SRV-PRINT01`.  
2. Configuration réseau statique (`/etc/network/interfaces`) :  
   * **Adresse IP** : `192.168.30.30/24`  
   * **Passerelle** : `192.168.30.2`  
   * **DNS** : `192.168.30.10`  
3. Installation du service d'impression CUPS et du moteur virtuel PDF :

```sh
apt update && apt install cups cups-pdf -y
```

4. Attribution des droits d'administration de CUPS à l'utilisateur `wilder` :

```sh
usermod -aG lpadmin wilder
cupsctl --remote-admin --remote-any --share-printers
systemctl restart cups
```

### 8.2. Intégration Active Directory (`realmd` / `sssd`)

1. **Nettoyage des interfaces réseau** : Isolation de la machine sur la carte `ens33` (`192.168.30.30`) et désactivation des cartes NAT secondaires (`ens37`).  
2. **Purge des paquets LDAP parasites** :

```sh
apt purge -y nslcd nslcd-utils libpam-ldapd libnss-ldapd
```

3. **Installation des prérequis SSSD** :

```sh
apt update && apt install -y realmd sssd sssd-tools libnss-sss libpam-sss adcli
```

4. **Jonction au domaine (contournement PackageKit Debian 12)** :

```sh
realm join --install=/ -U Administrateur coaxis.local
```

5. **Activation des répertoires personnels et redémarrage du service** :

```sh
pam-auth-update --enable mkhomedir
systemctl restart sssd
```

### 8.3. Création de l'Imprimante Virtuelle et Connexion IPP Client

1. **Interface Web CUPS** : Accès depuis `PC-ADMIN01` via `https://192.168.30.30:631/admin`.  
2. **Création du spooler PDF** :  
   * Nom : `Virtual_PDF_Printer`.  
   * Marque : **Generic** > Modèle : **Generic CUPS-PDF Printer**.  
3. **Jonction depuis Windows 11 (`PC-ADMIN01`)** :  
   * Imprimante IPP : `http://192.168.30.30:631/printers/Virtual_PDF_Printer`  
   * Fichiers générés enregistrés dans `/var/spool/cups-pdf/ANONYMOUS/`.

---

## 9. Déploiement du Service de Messagerie & Sécurisation DNS

### 9.1. Architecture & Installation de Base

* **Moteur de messagerie** : `hMailServer` (SMTP/IMAP/POP3) installé sur `SRV-AD01` (`192.168.30.10`).
* **Base de données** : Microsoft SQL Server Compact (intégrée).
* **Ports TCP autorisés** :
  * **SMTP (Envoi)** : `25`
  * **POP3 (Récupération)** : `110`
  * **IMAP (Synchronisation)** : `143`
* **Domaine configuré** : Dans `hMailServer Administrator` > **Domains** > **Add** > `coaxis.local`.

### 9.2. Configuration des Enregistrements DNS (Aiguillage & Authentification)

Pour permettre l'acheminement des e-mails et prouver la légitimité du serveur afin d'éviter le classement en spam, quatre enregistrements ont été créés dans le Gestionnaire DNS (`dnsmgmt.msc`) de `SRV-AD01` (zone `coaxis.local`) :

#### 1. Enregistrement MX (Aiguillage du courrier)
* **Type** : `MX` (Mail Exchanger)
* **Hôte / Domaine enfant** : *(Laisser vide pour cibler la racine `coaxis.local`)*
* **FQDN du serveur mail** : `srv-ad01.coaxis.local`
* **Priorité** : `10`

#### 2. Enregistrement SPF (Autorisation IP émettrice)
* **Type** : `TXT`
* **Nom d'hôte** : *(Laisser vide pour cibler la racine `coaxis.local`)*
* **Valeur** : `v=spf1 ip4:192.168.30.10 a mx ~all`

#### 3. Enregistrement DKIM (Signature cryptographique)
* **Génération des clés** : Clé privée RSA 2048 bits (`dkim_private.pem`) générée via OpenSSL et enregistrée sous `C:\Program Files (x86)\hMailServer\DKIM\`.
* **Configuration hMailServer** :
  * **Domains** > `coaxis.local` > onglet **DKIM Signing**.
  * **Enabled** : Coché | **Private key file** : `C:\Program Files (x86)\hMailServer\DKIM\dkim_private.pem`
  * **Selector** : `mail2026` | **Header & Body method** : `Relaxed` | **Signing algorithm** : `SHA256`
* **Publication DNS** :
  * **Type** : `TXT`
  * **Nom d'hôte** : `mail2026._domainkey` (donne `mail2026._domainkey.coaxis.local`)
  * **Valeur** : `v=DKIM1; k=rsa; p=<CLE_PUBLIQUE_RSA_SANS_SAUTS_DE_LIGNE>`

#### 4. Enregistrement DMARC (Politique d'alignement & Rapports)
* **Type** : `TXT`
* **Nom d'hôte** : `_dmarc` (donne `_dmarc.coaxis.local`)
* **Valeur** : `v=DMARC1; p=quarantine; pct=100; rua=mailto:admin@coaxis.local`

---

### 9.3. Liaison Active Directory (Authentification Native)

Chaque boîte aux lettres est liée directement au compte Windows correspondant dans l'annuaire (unicité des identifiants / SSO) :

#### 1. Création manuelle (Test Direction)
* **General** : Adresse e-mail complète (ex. `jdupont@coaxis.local`), mot de passe laissé **vide**.
* **Active Directory** : Cocher **Active Directory account**, domaine NetBIOS `COAXIS`, `SamAccountName` exact (ex. `jdupont`).

#### 2. Importation automatisée (Script PowerShell COM)
```powershell
# Connexion à l'API COM de hMailServer
$hMail = New-Object -ComObject hMailServer.Application
$hMail.Authenticate("Administrator", "MotDePasseAdminHMail") | Out-Null
$Domain = $hMail.Domains.ItemByName("coaxis.local")

# Récupération des utilisateurs AD avec adresse mail renseignée
$ADUsers = Get-ADUser -SearchBase "OU=UTILISATEURS,OU=coaxis,DC=coaxis,DC=local" -Filter * -Properties EmailAddress

foreach ($User in $ADUsers) {
    if ($User.EmailAddress) {
        try {
            $Account = $Domain.Accounts.Add()
            $Account.Address = $User.EmailAddress
            $Account.Active = $true
            $Account.MaxSize = 1024 # 1 Go
            $Account.IsAD = $true
            $Account.ADDomain = "COAXIS"
            $Account.ADUsername = $User.SamAccountName
            $Account.Save()
            Write-Host "Boîte créée et liée à l'AD : $($User.EmailAddress)" -ForegroundColor Green
        } catch {
            Write-Host "Compte déjà existant ou erreur pour : $($User.EmailAddress)" -ForegroundColor Yellow
        }
    }
}
```

---

### 9.4. Configuration du Client Mail (`Mozilla Thunderbird`)

Installé sur `PC-ADMIN01` (`192.168.30.20`) ou sur n'importe quel poste client :

* **Serveur entrant (IMAP)** :
  * **Nom d'hôte** : `srv-ad01.coaxis.local` (ou `192.168.30.10`) | **Port** : `143`
  * **Sécurité** : `Aucune` | **Authentification** : `Mot de passe, transmission non sécurisée`
  * **Nom d'utilisateur** : Adresse e-mail complète (`prenom.nom@coaxis.local`)
* **Serveur sortant (SMTP)** :
  * **Nom d'hôte** : `srv-ad01.coaxis.local` (ou `192.168.30.10`) | **Port** : `25`
  * **Sécurité** : `Aucune` | **Authentification** : `Mot de passe, transmission non sécurisée`
  * **Nom d'utilisateur** : Adresse e-mail complète (`prenom.nom@coaxis.local`)

---

### 9.5. Commandes de Vérification & Audit DNS / Mail

Pour valider l'ensemble du dispositif depuis PowerShell (`SRV-AD01` ou `PC-ADMIN01`) :

```powershell
# 1. Vérification du MX
Resolve-DnsName -Name coaxis.local -Type MX -Server 192.168.30.10

# 2. Vérification du SPF
Resolve-DnsName -Name coaxis.local -Type TXT -Server 192.168.30.10

# 3. Vérification du DKIM
Resolve-DnsName -Name "mail2026._domainkey.coaxis.local" -Type TXT -Server 192.168.30.10

# 4. Vérification du DMARC
Resolve-DnsName -Name "_dmarc.coaxis.local" -Type TXT -Server 192.168.30.10
```

*Contrôle visuel dans Thunderbird :* Ouvrir le mail de test reçu > Clic droit > **Afficher la source** > Vérifier la présence de la ligne `DKIM-Signature: v=1; a=rsa-sha256; d=coaxis.local; s=mail2026; ...`.

---

## 10. Guide de Dépannage Support N1 / N2 (Incidents Courants)

### 10.1. Incidents Messagerie & DNS Mail

#### 1. Saisie de l'hôte à la racine dans le Gestionnaire DNS (`dnsmgmt.msc`)
* **Symptôme** : Incertitude sur la saisie lors de la création d'enregistrements MX ou SPF TXT ciblant la racine `coaxis.local`.
* **Résolution** : Laisser le champ **Hôte ou domaine enfant** *totalement vide*. Le serveur DNS associe automatiquement la valeur au domaine racine affiché en dessous (`coaxis.local`).

#### 2. hMailServer ne génère pas de clé DKIM automatiquement
* **Symptôme** : L'onglet *DKIM Signing* de hMailServer demande un fichier `.pem` sans proposer d'assistant de génération intégré.
* **Résolution** : Générer manuellement la paire de clés avec OpenSSL :
  ```cmd
  openssl genrsa -out dkim_private.pem 2048
  openssl rsa -in dkim_private.pem -pubout -out dkim_public.pem
  ```
  Pointer ensuite hMailServer vers `dkim_private.pem` et copier le contenu nettoyé de `dkim_public.pem` dans la clé `p=` de l'enregistrement TXT DNS.

#### 3. Limite native de hMailServer sur la validation SPF/DKIM entrante
* **Constat Lab** : `hMailServer` appose correctement la signature DKIM à l'envoi sortant, mais ne vérifie pas nativement les enregistrements SPF/DKIM des e-mails entrants.
* **Résolution** : En lab, la validation s'effectue en auditant la résolution DNS avec `Resolve-DnsName` et en vérifiant l'en-tête `DKIM-Signature:` dans la source du message reçu dans Thunderbird.

#### 4. Échec d'authentification IMAP ou SMTP dans Thunderbird
* **Symptôme** : Thunderbird demande le mot de passe en boucle.
* **Résolution** :
  1. Dans `hMailServer Administrator` > **Accounts** > **Active Directory**, vérifier que le domaine NetBIOS est `COAXIS` (sans `.local`) et que le `SamAccountName` correspond exactement au compte AD.
  2. Vérifier que l'identifiant de connexion dans le client est l'**adresse e-mail complète** (`prenom.nom@coaxis.local`).

#### 5. Conflit de double IP / DNS stale sur `SRV-AD01`
* **Symptôme** : `nslookup coaxis.local` renvoie une ancienne adresse IP de type NAT (`192.168.23.x`).
* **Résolution** : Supprimer la carte réseau NAT secondaire sous VMware, ouvrir `dnsmgmt.msc` sur `SRV-AD01` et supprimer les enregistrements A obsolètes.

---

### 10.2. Incidents Active Directory, Clonage & Réseau

#### 1. Rupture de la relation d'approbation ("Trust Relationship Failed")
* **Symptôme** : *"La relation d'approbation entre ce poste de travail et le domaine a échoué"*.
* **Résolution** (depuis le poste client avec compte admin local) :
  ```powershell
  Test-ComputerSecureChannel -Repair -Credential (Get-Credential "COAXIS\Administrateur")
  ```

#### 2. Erreur de clonage lié VMware ("Impossible de créer un clone lié d'une machine chiffrée")
* **Symptôme** : VMware refuse la création d'un *Linked Clone* à partir de `TEMPLATE-WIN11`.
* **Résolution** :
  1. Supprimer tous les snapshots existants de `TEMPLATE-WIN11` (VM éteinte).
  2. Dans **Settings** > **Hardware**, supprimer **Trusted Platform Module**.
  3. Dans **Settings** > **Options** > **Access Control**, cliquer sur **Remove Encryption**.
  4. Reprendre un snapshot propre (`Master-Sysprep-OK`) avant de relancer le clonage.

#### 3. Compte utilisateur verrouillé / Mot de passe expiré
* **Résolution** (depuis `PC-ADMIN01` via RSAT) :
  ```powershell
  Unlock-ADAccount -Identity "j.dupont"
  Set-ADAccountPassword -Identity "j.dupont" -NewPassword (ConvertTo-SecureString "NouveauMdp123*" -AsPlainText -Force)
  Set-ADUser -Identity "j.dupont" -ChangePasswordAtLogon $true
  ```

#### 4. Accès RDP bloqué
* **Diagnostic & Résolution** :
  ```powershell
  Test-NetConnection -ComputerName "192.168.30.10" -Port 3389
  Enter-PSSession -ComputerName "SRV-AD01" -Credential (Get-Credential)
  Start-Service -Name "TermService"
  Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name "fDenyTSConnections" -Value 0
  Enable-NetFirewallRule -DisplayGroup "Remote Desktop"
  ```

---

### 10.3. Incidents d'Impression

#### 1. Spouleur d'impression bloqué (Windows)
```powershell
Stop-Service -Name "Spooler" -Force
Remove-Item -Path "C:\Windows\System32\spool\PRINTERS\*" -Force
Start-Service -Name "Spooler"
```

#### 2. Pilote d'impression corrompu
Ouvrir `printmanagement.msc` > *Serveurs d'impression* > *Pilotes* > Supprimer le package défectueux et réinstaller un pilote officiel.

---

### 10.4. Incidents Système (Sysinternals)

#### 1. Fuite mémoire / Surcharge CPU (`svchost.exe`)
Lancer `procexp.exe` en administrateur > Identifier le `svchost.exe` > Inspecter l'onglet **Threads** pour isoler la DLL.

#### 2. Fichier verrouillé ("Fichier utilisé par un autre programme")
```powershell
C:\Tools\Sysinternals\handle.exe "nom_du_fichier.xlsx"
```
Ou via `Process Explorer` : `Ctrl + F` > Rechercher le fichier > Clic droit sur le handle > **Close Handle**.

---

## 11. Axes d'Évolution et Prochaines Étapes

1. **Messagerie & Webmail** :  
   * [x] Enregistrements DNS d'aiguillage (MX) et de légitimité anti-spam (SPF, DKIM, DMARC) configurés et validés.
   * [ ] Exécuter le script d'importation massif sur l'OU `UTILISATEURS` (18 comptes restants).  
   * [ ] Déployer une interface **Webmail (Roundcube)** sur un serveur web (IIS ou Linux Debian) pour permettre l'accès aux boîtes aux lettres via un navigateur sans client lourd.
2. **Publication d'Imprimantes sous Active Directory** :  
   * Déployer l'imprimante réseau CUPS Debian (`Virtual_PDF_Printer`) automatiquement sur l'OU `UTILISATEURS` via GPO d'imprimantes (GPO Preferences).  
3. **Services d'Infrastructure** :  
   * Configurer le rôle **DHCP** sur `SRV-AD01` (étendue `192.168.30.100` à `192.168.30.200`) et l'autoriser dans Active Directory.  
   * Déployer un serveur de fichiers (File Server) avec gestion fine des droits NTFS et partages Samba.