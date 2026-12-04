# One resolver adapter shared by task, backup and agent entrypoints.
# The installed launcher resolves its receipt; this helper never parses pointers.
$script:BackgroundTaskCoreRuntimeNames = @('Python','ArtifactResolver','InstalledRoot','RuntimeConfig','PrivateRoot','StateRoot','VaultRoot')
$script:BackgroundTaskCoreRuntimeVariables = @('BACKGROUND_TASK_CORE_PYTHON','BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER','BACKGROUND_TASK_CORE_INSTALLED_ROOT',
    'BACKGROUND_TASK_CORE_RUNTIME_CONFIG','BACKGROUND_TASK_CORE_PRIVATE_ROOT','BACKGROUND_TASK_CORE_STATE_ROOT','BACKGROUND_TASK_CORE_VAULT_ROOT')

function Test-BackgroundTaskCoreLauncherUsesBindingFile {
    param([hashtable]$Overrides = @{})
    if ($Overrides.Count) { return $false }
    foreach ($variable in $script:BackgroundTaskCoreRuntimeVariables) {
        if ([Environment]::GetEnvironmentVariable($variable, 'Process')) { return $false }
    }
    return $true
}

function Assert-BackgroundTaskCoreAbsolutePath {
    param($Value)
    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value) -or
        $Value -notmatch '^(?:[A-Za-z]:[\\/]|\\\\[^\\/]+[\\/][^\\/]+[\\/])' -or
        $Value -match '[\x00-\x1f"*?]') {
        throw 'Complete absolute reviewed background-task-core paths required'
    }
    $null = [IO.Path]::GetFullPath($Value)
}

function Get-BackgroundTaskCoreStartupMutexName {
    param([string]$BindingFile)
    Assert-BackgroundTaskCoreAbsolutePath $BindingFile
    $normalized = [IO.Path]::GetFullPath($BindingFile).Replace('/', '\').ToUpperInvariant()
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { $digest = $hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalized)) }
    finally { $hasher.Dispose() }
    return 'Global\BackgroundTaskCoreStartup_' + ([BitConverter]::ToString($digest).Replace('-', '').ToLowerInvariant())
}

# layout.json at the repository root decides where each companion file lives; scripts ask for an
# address through fleet_guards.layout_cli (pure path computation) and never join companion paths.
# The interpreter is the one fleet_guards is installed into (CLAUDE.md: pip install -e the fleet.guards
# checkout); an unavailable resolver is a refusal, never a guessed location.
function Get-BackgroundTaskCoreLayoutPath {
    param([Parameter(Mandatory)][string]$Address, [switch]$Write,
          [string]$Python = (Join-Path $env:ProgramData 'miniconda3\python.exe'))
    $repo = Split-Path -Parent $PSScriptRoot
    $arguments = @('-E', '-B', '-m', 'fleet_guards.layout_cli', 'path', $repo, $Address)
    if ($Write) { $arguments += '--write' }
    $value = & $Python @arguments
    if ($LASTEXITCODE -ne 0 -or -not $value) { throw "Companion layout address $Address could not be resolved" }
    return ($value -join '')
}

# config.schema.json at the repository root defines the machine document; each leaf's x-launcher-env names the
# variables the launcher exports for it. This helper reads that mapping from the schema, so the field list has
# one home. CONFIG.md is generated from the same schema.
$script:BackgroundTaskCoreConfigCli = 'python skills/automation-management/scripts/config_cli.py'

function Get-BackgroundTaskCoreConfigSchema {
    $path = Join-Path (Split-Path -Parent $PSScriptRoot) 'config.schema.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'config.schema.json is missing from the background-task-core checkout' }
    return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

# [ordered] group -> field -> @{Env=@(names); Required=$bool}, plus the group's own requiredness and optionality.
function Get-BackgroundTaskCoreMachineFields {
    param($Schema = (Get-BackgroundTaskCoreConfigSchema))
    # Callers may run under Set-StrictMode, so absent schema keys are read through PSObject.Properties.
    $member = { param($Object, [string]$Name) $p = $Object.PSObject.Properties[$Name]; if ($p) { $p.Value } else { $null } }
    $machine = $Schema.'$defs'.machine
    $groups = [ordered]@{}
    foreach ($group in $machine.properties.PSObject.Properties) {
        $node = $group.Value
        $fields = [ordered]@{}
        foreach ($field in $node.properties.PSObject.Properties) {
            $fields[$field.Name] = @{Env=@(& $member $field.Value 'x-launcher-env' | Where-Object { $_ });
                                     Required=(@(& $member $node 'required') -contains $field.Name)}
        }
        $groups[$group.Name] = @{Fields=$fields; Required=(@(& $member $machine 'required') -contains $group.Name);
                                 Optional=[bool](& $member $node 'x-optional')}
    }
    return $groups
}

# The private companion named by BACKGROUND_TASK_CORE_CONFIG holds one machine document per machine,
# config/machines/<CLAUDE_MACHINE_ID>.json, because every value in it is a path on that machine.
# The id is read from this process and then from HKCU\Environment, so a process started before it was
# set still finds it. An unset variable is a refusal, never a guessed location. The companion's stamp
# must name this skill and this release's schema version; a legacy or older companion is migrated first.
function Get-BackgroundTaskCoreDefaultBindingFile {
    if (-not $env:BACKGROUND_TASK_CORE_CONFIG) {
        throw 'BACKGROUND_TASK_CORE_CONFIG is not set; it names the private companion that holds config/machines/<CLAUDE_MACHINE_ID>.json'
    }
    $machine = $env:CLAUDE_MACHINE_ID
    if (-not $machine) { $machine = [Environment]::GetEnvironmentVariable('CLAUDE_MACHINE_ID', 'User') }
    if (-not $machine -or -not $machine.Trim()) {
        throw 'CLAUDE_MACHINE_ID is not set; set it once per machine as a user environment variable (there is no default machine)'
    }
    $stampFile = Join-Path $env:BACKGROUND_TASK_CORE_CONFIG '.skill-config.json'
    $version = (Get-BackgroundTaskCoreConfigSchema).'x-config'.schema_version
    $stamp = $null
    if (Test-Path -LiteralPath $stampFile -PathType Leaf) {
        try { $stamp = Get-Content -LiteralPath $stampFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $stamp = $null }
    }
    $skill = if ($stamp -is [pscustomobject] -and $stamp.PSObject.Properties['skill']) { $stamp.skill } else { $null }
    $stamped = if ($stamp -is [pscustomobject] -and $stamp.PSObject.Properties['schema_version']) { $stamp.schema_version } else { $null }
    if ($skill -cne 'background-task-core' -or $stamped -ne $version) {
        throw ("The companion's configuration is not at schema $version; run $($script:BackgroundTaskCoreConfigCli) migrate, " +
               'review the plan, then rerun it with --apply and commit in the companion')
    }
    return Join-Path $env:BACKGROUND_TASK_CORE_CONFIG ('config\machines\' + $machine.Trim() + '.json')
}

function Read-BackgroundTaskCoreLauncherBinding {
    param(
        [string]$BindingFile = '',
        [hashtable]$Overrides = @{}
    )
    $names = $script:BackgroundTaskCoreRuntimeNames
    $variables = $script:BackgroundTaskCoreRuntimeVariables
    $runtime = @{}
    $environment = @{}
    $uiFromBinding = $false
    $groups = Get-BackgroundTaskCoreMachineFields
    $allowed = @(foreach ($g in $groups.Values) { foreach ($f in $g.Fields.Values) { $f.Env } }) |
        Where-Object { $_ -cnotin $variables }
    if ($Overrides.Count) {
        if ($Overrides.Count -ne $names.Count) { throw 'Explicit runtime override must be a complete set' }
        foreach ($name in $names) { $runtime[$name] = $Overrides[$name] }
    } else {
        for ($i = 0; $i -lt $names.Count; $i++) {
            $value = [Environment]::GetEnvironmentVariable($variables[$i], 'Process')
            if ($value) { $runtime[$names[$i]] = $value }
        }
        if ($runtime.Count -and $runtime.Count -ne $names.Count) {
            throw 'Environment runtime override must be a complete set'
        }
        if (-not $runtime.Count) {
            if (-not $BindingFile) { $BindingFile = Get-BackgroundTaskCoreDefaultBindingFile }
            Assert-BackgroundTaskCoreAbsolutePath $BindingFile
            if (-not (Test-Path -LiteralPath $BindingFile -PathType Leaf)) {
                throw ('Machine document unavailable; write config/machines/<CLAUDE_MACHINE_ID>.json in the private background-task-core ' +
                       "companion ($($script:BackgroundTaskCoreConfigCli) set machines:<id> /runtime/python <path> and so on), or supply -BindingFile")
            }
            $raw = Get-Content -LiteralPath $BindingFile -Raw -Encoding UTF8
            # Consume whole string tokens so strings containing colons are not mistaken for keys.
            $keys = @{}
            foreach ($token in [regex]::Matches($raw, '"(?:[^"\\]|\\.)*"\s*:|"(?:[^"\\]|\\.)*"')) {
                if ($token.Value.EndsWith(':')) {
                    $key = ('[' + $token.Value.TrimEnd(':').TrimEnd() + ']') | ConvertFrom-Json
                    if ($keys.ContainsKey($key[0])) { throw 'Duplicate launcher binding key' }
                    $keys[$key[0]] = $true
                }
            }
            $document = $raw | ConvertFrom-Json
            if ($document -isnot [pscustomobject]) { throw 'Machine document must be a JSON object' }
            foreach ($key in $document.PSObject.Properties.Name) {
                if (-not $groups.Contains($key)) { throw "Unknown machine document group $key (config.schema.json)" }
            }
            foreach ($groupName in $groups.Keys) {
                $group = $groups[$groupName]
                $present = $document.PSObject.Properties[$groupName]
                if (-not $present) {
                    if ($group.Required -and @($group.Fields.Values | Where-Object { $_.Required }).Count) {
                        throw "Machine document requires the $groupName group"
                    }
                    continue
                }
                if ($present.Value -isnot [pscustomobject]) { throw "Machine document $groupName must be an object" }
                foreach ($key in $present.Value.PSObject.Properties.Name) {
                    if (-not $group.Fields.Contains($key)) { throw "Unknown machine document field $groupName/$key (config.schema.json)" }
                }
                foreach ($fieldName in $group.Fields.Keys) {
                    $field = $group.Fields[$fieldName]
                    $value = $present.Value.PSObject.Properties[$fieldName]
                    if (-not $value -or $null -eq $value.Value) {
                        if ($field.Required) { throw "Machine document requires $groupName/$fieldName" }
                        continue
                    }
                    if ($value.Value -isnot [string]) { throw "Machine document $groupName/$fieldName must be a string" }
                    foreach ($name in $field.Env) {
                        $index = [array]::IndexOf($variables, $name)
                        if ($index -ge 0) { $runtime[$names[$index]] = $value.Value }
                        else { $environment[$name] = $value.Value }
                    }
                }
            }
            if ($runtime.Count -ne $names.Count) { throw 'Complete runtime binding required' }
            $uiFromBinding = $true
        }
    }
    # Complete runtime overrides consume the existing UI environment as a set;
    # they never recover a missing DB path from the discarded JSON binding.
    if (-not $uiFromBinding) {
        foreach ($name in $allowed) {
            $value = [Environment]::GetEnvironmentVariable($name, 'Process')
            if ($value) { $environment[$name] = $value }
        }
    }
    foreach ($name in $environment.Keys) {
        $value = $environment[$name]
        if ($name -ceq 'BACKGROUND_TASK_CORE_AGENT_TASK_ID') {
            if ($value -isnot [string] -or $value -cnotmatch '\A[a-z0-9][a-z0-9-]*/[a-z0-9][a-z0-9-]*\z') {
                throw 'Agent task binding must be a registered repository/task ID'
            }
        } else { Assert-BackgroundTaskCoreAbsolutePath $value }
    }
    if (-not $environment.ContainsKey('BACKGROUND_TASK_CORE_DB') -or
        -not (Test-Path -LiteralPath $environment['BACKGROUND_TASK_CORE_DB'] -PathType Leaf)) {
        throw 'Binding must select the original existing BACKGROUND_TASK_CORE_DB; no database creation or migration'
    }
    foreach ($name in $names) { Assert-BackgroundTaskCoreAbsolutePath $runtime[$name] }
    $hasReader = $environment.ContainsKey('BACKGROUND_TASK_CORE_REMINDER_CLI')
    $hasWorkDb = $environment.ContainsKey('BACKGROUND_TASK_CORE_REMINDER_DB')
    if ($hasReader -ne $hasWorkDb) { throw 'Work view requires both reminder reader and database bindings' }
    if ($hasWorkDb -and -not (Test-Path -LiteralPath $environment['BACKGROUND_TASK_CORE_REMINDER_DB'] -PathType Leaf)) {
        throw 'Work database binding must select an existing database'
    }
    return @{Runtime=$runtime; Environment=$environment}
}

function Set-BackgroundTaskCoreWorkReader {
    # The binding's BACKGROUND_TASK_CORE_REMINDER_CLI is the work reader. Since the llmcall consolidation it
    # names the live schedule-reminder checkout's reminder.py, the same source the reminder ticks
    # run, so the console reads work through the code that writes it. It used to be overwritten here
    # with the installed generation's frozen reminder.py, which made the binding value inert.
    # A missing or non-file value fails loudly; it never falls back to a generation copy.
    param($Configuration, $Resolved)
    if (-not $Configuration.Environment.ContainsKey('BACKGROUND_TASK_CORE_REMINDER_CLI')) { return }
    $reader = $Configuration.Environment['BACKGROUND_TASK_CORE_REMINDER_CLI']
    Assert-BackgroundTaskCoreAbsolutePath $reader
    if (-not (Test-Path -LiteralPath $reader -PathType Leaf)) { throw 'Configured work reader is missing' }
    if ([IO.Path]::GetFileName($reader) -cne 'reminder.py') { throw 'Configured work reader must be reminder.py' }
}

function Assert-BackgroundTaskCoreWorkReady {
    param([string]$Url)
    $page = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 30
    $match = [regex]::Match($page.Content, '<meta name="console-token" content="([^"]+)">')
    if (-not $match.Success) { throw 'Console work readiness check: page token unavailable' }
    $headers = @{'X-Console-Token'=$match.Groups[1].Value}
    $work = Invoke-RestMethod -Uri ($Url.TrimEnd('/') + '/api/work') -Headers $headers -TimeoutSec 45
    if (-not $work -or -not $work.PSObject.Properties['available'] -or $work.available -ne $true) {
        throw 'Console work view is unavailable; inspect /api/work before treating startup as ready'
    }
}

# Compare only read-only OS metadata with the selected installed invocation.
function Get-BackgroundTaskCoreListenerIdentity {
    param([int]$Port, [string]$Python)
    try {
        $listeners = @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Stop)
    } catch {
        if ($_.FullyQualifiedErrorId -like 'CmdletizationQuery_NotFound*') { $listeners = @() }
        else { throw 'Listener inspection failed; refusing to start or reuse an unverified server' }
    }
    if (-not $listeners.Count) { return [pscustomobject]@{Status='absent'; ProcessId=$null} }
    $owners = @($listeners | Select-Object -ExpandProperty OwningProcess -Unique)
    $matched = $false
    if ($owners.Count -eq 1 -and $Python) {
        try {
            $process = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($owners[0])" -ErrorAction Stop
            $invocationMatches = {
                param($Candidate, [string]$Executable)
                $expected = '^\s*(?:"' + [regex]::Escape($Executable) + '"|' + [regex]::Escape($Executable) +
                    ')\s+-P\s+-u\s+-m\s+background_task_core\.server\s+--port\s+' + $Port + '\s+--no-browser\s*$'
                return ($Candidate -and $Candidate.ExecutablePath -and $Candidate.CommandLine -and
                    [string]::Equals($Candidate.ExecutablePath, $Executable, [StringComparison]::OrdinalIgnoreCase) -and
                    [regex]::IsMatch($Candidate.CommandLine, $expected))
            }
            $matched = & $invocationMatches $process $Python
            if (-not $matched -and $process -and $process.ParentProcessId -gt 0) {
                # Windows venv python.exe is a live redirector; the base Python
                # child owns the socket. Require the exact selected parent and
                # unchanged invocation, including creation order to reject PID reuse.
                $parent = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($process.ParentProcessId)" -ErrorAction Stop
                $matched = $parent -and $parent.ProcessId -eq $process.ParentProcessId -and
                    $parent.CreationDate -is [datetime] -and $process.CreationDate -is [datetime] -and
                    $parent.CreationDate -le $process.CreationDate -and
                    (& $invocationMatches $parent $Python) -and
                    (& $invocationMatches $process $process.ExecutablePath)
            }
        } catch { $matched = $false }
    }
    $state = if ($matched) { 'matched' } else { 'mismatch' }
    return [pscustomobject]@{Status=$state; ProcessId=($owners -join ',')}
}

function Resolve-BackgroundTaskCoreArtifacts {
    param(
        [string]$Python = $env:BACKGROUND_TASK_CORE_PYTHON,
        [string]$ArtifactResolver = $env:BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER,
        [string]$InstalledRoot = $env:BACKGROUND_TASK_CORE_INSTALLED_ROOT
    )
    foreach ($value in @($Python, $ArtifactResolver, $InstalledRoot)) {
        if (-not $value -or -not [IO.Path]::IsPathRooted($value)) { throw 'Complete absolute reviewed artifact binding required' }
    }
    foreach ($file in @($Python, $ArtifactResolver)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'Reviewed artifact binding file missing' }
    }
    $launcher = Join-Path $InstalledRoot 'launch.py'
    $raw = & $Python -I -B $launcher resolve
    if ($LASTEXITCODE -ne 0) { throw 'Installed artifacts could not be resolved' }
    $resolved = ($raw -join "`n") | ConvertFrom-Json
    $resolved.generation = $resolved.stage
    if (-not $resolved.python -or -not [IO.Path]::IsPathRooted($resolved.python) -or
        -not (Test-Path -LiteralPath $resolved.python -PathType Leaf) -or
        -not $resolved.packages -or -not $resolved.entrypoints) {
        throw 'Installed artifact closure missing'
    }
    return $resolved
}

function Resolve-BackgroundTaskCoreBinding {
    param(
        [string]$Python = $env:BACKGROUND_TASK_CORE_PYTHON,
        [string]$ArtifactResolver = $env:BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER,
        [string]$InstalledRoot = $env:BACKGROUND_TASK_CORE_INSTALLED_ROOT,
        [string]$RuntimeConfig = $env:BACKGROUND_TASK_CORE_RUNTIME_CONFIG,
        [string]$PrivateRoot = $env:BACKGROUND_TASK_CORE_PRIVATE_ROOT,
        [string]$StateRoot = $env:BACKGROUND_TASK_CORE_STATE_ROOT,
        [string]$VaultRoot = $env:BACKGROUND_TASK_CORE_VAULT_ROOT,
        [switch]$ReadOnly
    )
    $values = @($Python, $ArtifactResolver, $InstalledRoot, $RuntimeConfig, $PrivateRoot, $StateRoot, $VaultRoot)
    foreach ($value in $values) {
        if (-not $value -or -not [IO.Path]::IsPathRooted($value)) { throw 'Complete absolute reviewed background-task-core binding required' }
    }
    foreach ($file in @($Python, $ArtifactResolver, $RuntimeConfig)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'Reviewed background-task-core binding file missing' }
    }
    $resolved = Resolve-BackgroundTaskCoreArtifacts -Python $Python -ArtifactResolver $ArtifactResolver -InstalledRoot $InstalledRoot
    if (-not $resolved.packages.PSObject.Properties['background-task-core'] -or
        -not $resolved.entrypoints.PSObject.Properties['background-task-core'] -or
        -not $resolved.entrypoints.PSObject.Properties['background-task-core-status']) {
        throw 'Installed background-task-core closure or entrypoints missing'
    }
    if ($ReadOnly) { return $resolved }
    $env:BACKGROUND_TASK_CORE_PYTHON = $resolved.python
    $env:BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER = $ArtifactResolver
    $env:BACKGROUND_TASK_CORE_INSTALLED_ROOT = $InstalledRoot
    $env:BACKGROUND_TASK_CORE_RUNTIME_CONFIG = $RuntimeConfig
    $env:BACKGROUND_TASK_CORE_PRIVATE_ROOT = $PrivateRoot
    $env:BACKGROUND_TASK_CORE_STATE_ROOT = $StateRoot
    $env:BACKGROUND_TASK_CORE_VAULT_ROOT = $VaultRoot
    # Only installed import roots may supplement the artifact interpreter.
    $importRoots = @()
    if ($resolved.entrypoints.PSObject.Properties['reminder-linked-items']) {
        $entry = $resolved.entrypoints.'reminder-linked-items'
        if ($entry.import_root) { $importRoots += $entry.import_root }
    }
    $env:PYTHONPATH = $importRoots -join [IO.Path]::PathSeparator
    $env:PYTHONNOUSERSITE = '1'
    $env:PYTHONSAFEPATH = '1'
    return $resolved
}
