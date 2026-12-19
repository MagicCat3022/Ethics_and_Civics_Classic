# Installs Ethics and Civics Classic with MagicCat's multiplayer fixes as a local Stellaris mod and puts it in
# place of the Workshop Ethics and Civics Classic in the active launcher playset. It also installs the
# "MagicCat MP fix: Genetic Perfection" mod at the end of the load order. That mod replaces Gigastructural
# Engineering's copy of common/inline_scripts/pop_categories/social_classes_triggered_modifiers.txt.
#
# From PowerShell, newest version:
#   irm https://raw.githubusercontent.com/MagicCat3022/Ethics_and_Civics_Classic/magiccat-play/install.ps1 | iex
# From a downloaded copy: double-click install.cmd.
# With options:
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/MagicCat3022/Ethics_and_Civics_Classic/magiccat-play/install.ps1))) -Uninstall
#
# -UserDir    the Stellaris user folder (default Documents\Paradox Interactive\Stellaris)
# -Ref        the branch, tag or commit to install (default magiccat-play)
# -NoPlayset  install the mod files only; leave the launcher playset and dlc_load.json alone
# -Uninstall  remove both mods and put the Workshop Ethics and Civics Classic back in the playset
#
# Runs in Windows PowerShell 5.1 and PowerShell 7. Needs no administrator rights. Close the Paradox launcher and
# Stellaris first. Before it changes the launcher database, the installer copies it to
# launcher-v2.sqlite.eac-magiccat-<time>.bak in the Stellaris user folder.
#
# Every player in a multiplayer game needs the same commit. The installer prints it and writes it into the mod's
# version, which the launcher shows.
param(
  [string]$UserDir = "",
  [string]$Ref = "magiccat-play",
  [switch]$NoPlayset,
  [switch]$Uninstall
)
$Repo = "MagicCat3022/Ethics_and_Civics_Classic"
$ModKey = "eac_magiccat"
# The name matches the Workshop mod: the UI Overhaul patch depends on it by name, and saves list mods by name.
# Only one of the two copies is enabled in a playset. The version names the build.
$ModName = "Ethics and Civics Classic"
$WorkshopId = "1100284147"
$WorkshopRegistryId = "mod/ugc_$WorkshopId.mod"
$RegistryId = "mod/$ModKey.mod"
$ContentDirs = @("common", "events", "flags", "gfx", "interface", "localisation", "prescripted_countries")
# Extra local mods shipped in this branch. Each goes at the end of the playset's load order.
$Extras = @(
  [ordered]@{ Key = "eac_magiccat_purity"; Name = "MagicCat MP fix: Genetic Perfection"; Source = "magiccat_extras/purity_fix"; Tag = "Fixes" }
)

$SqliteSource = @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class EacSqlite {
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_open16([MarshalAs(UnmanagedType.LPWStr)] string path, out IntPtr db);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_close(IntPtr db);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_prepare16_v2(IntPtr db, [MarshalAs(UnmanagedType.LPWStr)] string sql, int bytes, out IntPtr stmt, IntPtr tail);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_bind_text16(IntPtr stmt, int index, [MarshalAs(UnmanagedType.LPWStr)] string value, int bytes, IntPtr destructor);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_bind_null(IntPtr stmt, int index);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_step(IntPtr stmt);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_column_count(IntPtr stmt);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_column_type(IntPtr stmt, int col);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern IntPtr sqlite3_column_text16(IntPtr stmt, int col);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern IntPtr sqlite3_column_name16(IntPtr stmt, int col);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_finalize(IntPtr stmt);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern IntPtr sqlite3_errmsg16(IntPtr db);
  [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.StdCall)]
  static extern int sqlite3_busy_timeout(IntPtr db, int ms);

  static readonly IntPtr Transient = new IntPtr(-1);

  public static IntPtr Open(string path) {
    IntPtr db;
    if (sqlite3_open16(path, out db) != 0) throw new Exception("Cannot open " + path);
    sqlite3_busy_timeout(db, 5000);
    return db;
  }
  public static void Close(IntPtr db) { sqlite3_close(db); }

  // Runs one statement. Parameters bind to ?1, ?2, ... in order; a null parameter binds SQL NULL.
  // Returns the result rows, each a dictionary from column name to text (null for SQL NULL).
  public static List<Dictionary<string, string>> Run(IntPtr db, string sql, object[] args) {
    IntPtr stmt;
    if (sqlite3_prepare16_v2(db, sql, -1, out stmt, IntPtr.Zero) != 0)
      throw new Exception(Marshal.PtrToStringUni(sqlite3_errmsg16(db)) + " in: " + sql);
    var rows = new List<Dictionary<string, string>>();
    try {
      for (int i = 0; args != null && i < args.Length; i++) {
        if (args[i] == null) sqlite3_bind_null(stmt, i + 1);
        else sqlite3_bind_text16(stmt, i + 1, Convert.ToString(args[i]), -1, Transient);
      }
      while (true) {
        int rc = sqlite3_step(stmt);
        if (rc == 101) break;
        if (rc != 100) throw new Exception(Marshal.PtrToStringUni(sqlite3_errmsg16(db)) + " in: " + sql);
        var row = new Dictionary<string, string>();
        int n = sqlite3_column_count(stmt);
        for (int c = 0; c < n; c++) {
          string name = Marshal.PtrToStringUni(sqlite3_column_name16(stmt, c));
          row[name] = sqlite3_column_type(stmt, c) == 5 ? null : Marshal.PtrToStringUni(sqlite3_column_text16(stmt, c));
        }
        rows.Add(row);
      }
    } finally {
      sqlite3_finalize(stmt);
    }
    return rows;
  }
}
"@

function Get-Sql([IntPtr]$Db, [string]$Sql, [object[]]$Arguments = @()) {
  return ,([EacSqlite]::Run($Db, $Sql, $Arguments))
}

function Assert-GameClosed {
  $running = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
      $_.ProcessName -in @("Paradox Launcher", "dowser", "stellaris") })
  if ($running.Count -gt 0) {
    throw ("Close the Paradox launcher and Stellaris first (running: " +
      (($running | ForEach-Object { $_.ProcessName } | Sort-Object -Unique) -join ", ") + "), then run the installer again.")
  }
}

function Backup-LauncherDb([string]$DbPath) {
  $backup = "$DbPath.eac-magiccat-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".bak"
  Copy-Item -LiteralPath $DbPath -Destination $backup
  return $backup
}

function Set-DlcLoadEntry([string]$Path, [string]$From, [string]$To) {
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  $json = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
  $mods = @($json.enabled_mods)
  if ($mods -notcontains $From) { return $false }
  $json.enabled_mods = @($mods | ForEach-Object { if ($_ -eq $From) { $To } else { $_ } })
  [IO.File]::WriteAllText($Path, ($json | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
  return $true
}

function Write-Descriptors([string]$ModRoot, [string]$Key, [string]$Name, [string]$Version, [string]$Tag, [bool]$Picture) {
  $lines = @("version=`"$Version`"", "name=`"$Name`"", "tags={", "`t`"$Tag`"", "}")
  if ($Picture) { $lines += "picture=`"thumbnail.png`"" }
  $lines += "supported_version=`"v4.6.*`""
  $descriptor = $lines -join "`n"
  $dir = Join-Path $ModRoot $Key
  $utf8 = New-Object Text.UTF8Encoding($false)
  [IO.File]::WriteAllText((Join-Path $dir "descriptor.mod"), $descriptor + "`n", $utf8)
  [IO.File]::WriteAllText((Join-Path $ModRoot "$Key.mod"), $descriptor + "`npath=`"" + ($dir -replace "\\", "/") + "`"`n", $utf8)
}

function Get-DirSize([string]$Dir) {
  $sum = (Get-ChildItem -LiteralPath $Dir -Recurse -File | Measure-Object -Property Length -Sum).Sum
  if ($sum) { return [string][int64]$sum } else { return "0" }
}

# Finds or creates the launcher's mods row for a local mod, in the shape the launcher writes for local mods.
function Set-LocalModRow([IntPtr]$Db, [string]$RegistryKey, [string]$Name, [string]$Version, [string]$Tag, [string]$Dir) {
  $tags = "[`"$Tag`"]"
  $size = Get-DirSize $Dir
  $row = (Get-Sql $Db "SELECT id FROM mods WHERE gameRegistryId = ?1" @($RegistryKey)) | Select-Object -First 1
  if ($row) {
    [void](Get-Sql $Db "UPDATE mods SET displayName = ?2, version = ?3, tags = ?4, dirPath = ?5, size = ?6, status = 'ready_to_play', source = 'local' WHERE id = ?1" @($row["id"], $Name, $Version, $tags, $Dir, $size))
    return $row["id"]
  }
  $id = [Guid]::NewGuid().ToString()
  [void](Get-Sql $Db ("INSERT INTO mods (id, gameRegistryId, displayName, version, tags, requiredVersion, dirPath, status, source, " +
      "createdDate, size, isMetadataApplied, metadataStatus, keepLatest) " +
      "VALUES (?1, ?2, ?3, ?4, ?5, 'v4.6.*', ?6, 'ready_to_play', 'local', ?7, ?8, 0, 'not_applied', 1)") `
      @($id, $RegistryKey, $Name, $Version, $tags, $Dir, [string][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), $size))
  return $id
}

function Add-PlaysetEnd([IntPtr]$Db, [string]$PlaysetId, [string]$ModId) {
  if ((Get-Sql $Db "SELECT 1 AS x FROM playsets_mods WHERE playsetId = ?1 AND modId = ?2" @($PlaysetId, $ModId)).Count -gt 0) { return }
  $max = (Get-Sql $Db "SELECT COALESCE(MAX(position), -1) AS p FROM playsets_mods WHERE playsetId = ?1" @($PlaysetId)) | Select-Object -First 1
  [void](Get-Sql $Db "INSERT INTO playsets_mods (playsetId, modId, enabled, position) VALUES (?1, ?2, 1, ?3)" @($PlaysetId, $ModId, ([int]$max["p"] + 1)))
}

function Add-DlcLoadEnd([string]$Path, [string]$Entry) {
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $json = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
  $mods = @($json.enabled_mods)
  if ($mods -contains $Entry) { return }
  $json.enabled_mods = @($mods + $Entry)
  [IO.File]::WriteAllText($Path, ($json | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
}

function Remove-DlcLoadEntry([string]$Path, [string]$Entry) {
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $json = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
  $mods = @($json.enabled_mods)
  if ($mods -notcontains $Entry) { return }
  $json.enabled_mods = @($mods | Where-Object { $_ -ne $Entry })
  [IO.File]::WriteAllText($Path, ($json | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
}

function Install-Mod {
  $modRoot = Join-Path $UserDir "mod"
  $modDir = Join-Path $modRoot $ModKey
  $manifestPath = Join-Path $modRoot "$ModKey.install.json"
  if (-not (Test-Path -LiteralPath $modRoot)) { New-Item -ItemType Directory -Path $modRoot | Out-Null }

  Write-Host "Looking up $Repo@$Ref ..."
  $commit = Invoke-RestMethod -UseBasicParsing -Headers @{ "User-Agent" = "eac-magiccat-installer" } `
    -Uri "https://api.github.com/repos/$Repo/commits/$Ref"
  $sha = [string]$commit.sha
  $short = $sha.Substring(0, 8)
  $version = "MagicCat fixes $short"

  $temp = Join-Path ([IO.Path]::GetTempPath()) ("eac-magiccat-" + [Guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $temp | Out-Null
  try {
    $zip = Join-Path $temp "eac.zip"
    Write-Host "Downloading commit $short ..."
    Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$Repo/zip/$sha" -OutFile $zip
    # .NET directly: Expand-Archive fails in Windows PowerShell when PSModulePath also lists PowerShell 7's modules.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $temp)
    $source = Get-ChildItem -LiteralPath $temp -Directory | Select-Object -First 1
    foreach ($dir in $ContentDirs) {
      if (-not (Test-Path -LiteralPath (Join-Path $source.FullName $dir))) { throw "The download has no $dir folder." }
    }
    foreach ($extra in $Extras) {
      if (-not (Test-Path -LiteralPath (Join-Path $source.FullName $extra.Source))) { throw "The download has no $($extra.Source) folder." }
    }
    if (Test-Path -LiteralPath $modDir) { Remove-Item -LiteralPath $modDir -Recurse -Force }
    New-Item -ItemType Directory -Path $modDir | Out-Null
    foreach ($dir in $ContentDirs) { Copy-Item -LiteralPath (Join-Path $source.FullName $dir) -Destination $modDir -Recurse }
    $thumb = Join-Path $source.FullName "thumbnail.png"
    if (Test-Path -LiteralPath $thumb) { Copy-Item -LiteralPath $thumb -Destination $modDir }
    foreach ($extra in $Extras) {
      $extraDir = Join-Path $modRoot $extra.Key
      if (Test-Path -LiteralPath $extraDir) { Remove-Item -LiteralPath $extraDir -Recurse -Force }
      New-Item -ItemType Directory -Path $extraDir | Out-Null
      Get-ChildItem -LiteralPath (Join-Path $source.FullName $extra.Source) |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $extraDir -Recurse }
    }
  } finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
  }

  Write-Descriptors $modRoot $ModKey $ModName $version "Overhaul" (Test-Path -LiteralPath (Join-Path $modDir "thumbnail.png"))
  foreach ($extra in $Extras) { Write-Descriptors $modRoot $extra.Key $extra.Name $version $extra.Tag $false }

  $manifest = [ordered]@{ commit = $sha; ref = $Ref; installed = (Get-Date).ToString("o"); playset = $null; dlcLoad = $false }
  if (Test-Path -LiteralPath $manifestPath) {
    $old = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($old.playset) { $manifest.playset = $old.playset }
    if ($old.dlcLoad) { $manifest.dlcLoad = $true }
  }

  if (-not $NoPlayset) {
    $dbPath = Join-Path $UserDir "launcher-v2.sqlite"
    if (-not (Test-Path -LiteralPath $dbPath)) {
      Write-Host "No launcher database at $dbPath. Start the Paradox launcher once, close it, and run the installer again." -ForegroundColor Yellow
    } else {
      $backup = Backup-LauncherDb $dbPath
      Write-Host "Launcher database backed up to $backup"
      $db = [EacSqlite]::Open($dbPath)
      try {
        [void](Get-Sql $db "BEGIN IMMEDIATE")
        $playset = (Get-Sql $db "SELECT id, name FROM playsets WHERE isActive = 1 AND isRemoved = 0 LIMIT 1") | Select-Object -First 1
        if (-not $playset) { throw "The launcher has no active playset. Create one with your mods, close the launcher, and run the installer again." }
        $playsetId = $playset["id"]
        $workshop = (Get-Sql $db "SELECT id FROM mods WHERE steamId = ?1" @($WorkshopId)) | Select-Object -First 1
        $ourId = Set-LocalModRow $db $RegistryId $ModName $version "Overhaul" $modDir
        $hasOurs = (Get-Sql $db "SELECT 1 AS x FROM playsets_mods WHERE playsetId = ?1 AND modId = ?2" @($playsetId, $ourId)).Count -gt 0
        $swapped = $false
        if (-not $hasOurs -and $workshop) {
          $row = (Get-Sql $db "SELECT position FROM playsets_mods WHERE playsetId = ?1 AND modId = ?2" @($playsetId, $workshop["id"])) | Select-Object -First 1
          if ($row) {
            [void](Get-Sql $db "UPDATE playsets_mods SET modId = ?3, enabled = 1 WHERE playsetId = ?1 AND modId = ?2" @($playsetId, $workshop["id"], $ourId))
            $swapped = $true
          }
        }
        if (-not $hasOurs -and -not $swapped) {
          Add-PlaysetEnd $db $playsetId $ourId
          Write-Host "The Workshop Ethics and Civics Classic is not in playset '$($playset["name"])'. The fixed mod went to the end of the load order: move it above the UI Overhaul Dynamic + Ethics and Civics Classic patch in the launcher." -ForegroundColor Yellow
        }
        foreach ($extra in $Extras) {
          $extraId = Set-LocalModRow $db "mod/$($extra.Key).mod" $extra.Name $version $extra.Tag (Join-Path $modRoot $extra.Key)
          Add-PlaysetEnd $db $playsetId $extraId
        }
        [void](Get-Sql $db "COMMIT")
        if ($swapped -or -not $manifest.playset) {
          $manifest.playset = [ordered]@{ id = $playsetId; name = $playset["name"]; replacedModId = $(if ($swapped) { $workshop["id"] } else { $null }); modId = $ourId; backup = $backup }
        }
        Write-Host "Playset '$($playset["name"])' uses the MagicCat fixes build in place of the Workshop Ethics and Civics Classic."
      } catch {
        try { [void](Get-Sql $db "ROLLBACK") } catch { }
        throw
      } finally {
        [EacSqlite]::Close($db)
      }
    }
    $dlcLoad = Join-Path $UserDir "dlc_load.json"
    if (Set-DlcLoadEntry $dlcLoad $WorkshopRegistryId $RegistryId) { $manifest.dlcLoad = $true }
    foreach ($extra in $Extras) { Add-DlcLoadEnd $dlcLoad "mod/$($extra.Key).mod" }
  }

  [IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
  Write-Host ""
  Write-Host "Installed $ModName (MagicCat fixes) and $(($Extras | ForEach-Object { $_.Name }) -join ', '), commit $short." -ForegroundColor Green
  Write-Host "Every player needs this same commit ($short). The launcher shows it as the mods' version, '$version'."
  Write-Host "Keep your Steam subscription to the Workshop Ethics and Civics Classic: -Uninstall switches the playset back to it."
}

function Uninstall-Mod {
  $modRoot = Join-Path $UserDir "mod"
  $manifestPath = Join-Path $modRoot "$ModKey.install.json"
  $dbPath = Join-Path $UserDir "launcher-v2.sqlite"
  if (Test-Path -LiteralPath $dbPath) {
    $backup = Backup-LauncherDb $dbPath
    Write-Host "Launcher database backed up to $backup"
    $db = [EacSqlite]::Open($dbPath)
    try {
      [void](Get-Sql $db "BEGIN IMMEDIATE")
      $ours = (Get-Sql $db "SELECT id FROM mods WHERE gameRegistryId = ?1" @($RegistryId)) | Select-Object -First 1
      if ($ours) {
        $ourId = $ours["id"]
        $workshop = (Get-Sql $db "SELECT id FROM mods WHERE steamId = ?1" @($WorkshopId)) | Select-Object -First 1
        foreach ($row in (Get-Sql $db "SELECT playsetId FROM playsets_mods WHERE modId = ?1" @($ourId))) {
          $workshopIn = $workshop -and ((Get-Sql $db "SELECT 1 AS x FROM playsets_mods WHERE playsetId = ?1 AND modId = ?2" @($row["playsetId"], $workshop["id"])).Count -gt 0)
          if ($workshop -and -not $workshopIn) {
            [void](Get-Sql $db "UPDATE playsets_mods SET modId = ?3 WHERE playsetId = ?1 AND modId = ?2" @($row["playsetId"], $ourId, $workshop["id"]))
          } else {
            [void](Get-Sql $db "DELETE FROM playsets_mods WHERE playsetId = ?1 AND modId = ?2" @($row["playsetId"], $ourId))
          }
        }
        [void](Get-Sql $db "DELETE FROM mods WHERE id = ?1" @($ourId))
      }
      foreach ($extra in $Extras) {
        $row = (Get-Sql $db "SELECT id FROM mods WHERE gameRegistryId = ?1" @("mod/$($extra.Key).mod")) | Select-Object -First 1
        if ($row) {
          [void](Get-Sql $db "DELETE FROM playsets_mods WHERE modId = ?1" @($row["id"]))
          [void](Get-Sql $db "DELETE FROM mods WHERE id = ?1" @($row["id"]))
        }
      }
      [void](Get-Sql $db "COMMIT")
    } catch {
      try { [void](Get-Sql $db "ROLLBACK") } catch { }
      throw
    } finally {
      [EacSqlite]::Close($db)
    }
  }
  $dlcLoad = Join-Path $UserDir "dlc_load.json"
  [void](Set-DlcLoadEntry $dlcLoad $RegistryId $WorkshopRegistryId)
  $paths = @((Join-Path $modRoot $ModKey), (Join-Path $modRoot "$ModKey.mod"), $manifestPath)
  foreach ($extra in $Extras) {
    Remove-DlcLoadEntry $dlcLoad "mod/$($extra.Key).mod"
    $paths += @((Join-Path $modRoot $extra.Key), (Join-Path $modRoot "$($extra.Key).mod"))
  }
  foreach ($path in $paths) {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
  }
  Write-Host "Removed the MagicCat fixes mods. The playset uses the Workshop Ethics and Civics Classic again." -ForegroundColor Green
}

& {
  $ErrorActionPreference = "Stop"
  $ProgressPreference = "SilentlyContinue"
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    if (-not $UserDir) { $UserDir = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Paradox Interactive\Stellaris" }
    if (-not (Test-Path -LiteralPath $UserDir)) { throw "The Stellaris user folder $UserDir does not exist. Start Stellaris once, or pass -UserDir." }
    if (-not ("EacSqlite" -as [type])) { Add-Type -TypeDefinition $SqliteSource -Language CSharp }
    Assert-GameClosed
    if ($Uninstall) { Uninstall-Mod } else { Install-Mod }
  } catch {
    Write-Host ""
    Write-Host $_.Exception.Message -ForegroundColor Red
    # No exit when run through "irm | iex": it would close the PowerShell window.
    if ($PSCommandPath) { exit 1 }
  }
}
