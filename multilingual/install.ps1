param(
 [string]$GamePath,
 [string]$Locale,
 [switch]$Disable
)
$ErrorActionPreference='Stop'
$utf8=[Text.UTF8Encoding]::new($false)
$catalog=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'catalog.json'),$utf8)|ConvertFrom-Json
$options=@($catalog.locales)
if(!$Locale -and !$Disable) {
 Write-Host 'Selkie''s Salvage & Co. | Community language packs (experimental)'
 for($i=0;$i -lt $options.Count;$i++){Write-Host ('{0}. {1}' -f ($i+1),$options[$i].name)}
 Write-Host '0. Exit'
 Write-Host 'D. Disable this multilingual installer'
 $choice=(Read-Host 'Language number or D').Trim()
 if($choice -eq '0'){return}
 if($choice -ieq 'D'){$Disable=$true}
 else {
  [int]$n=0
  if(![int]::TryParse($choice,[ref]$n) -or $n -lt 1 -or $n -gt $options.Count){throw 'Invalid choice. No files were changed.'}
  $Locale=$options[$n-1].id
 }
}
if(!$GamePath) {
 try {
  Add-Type -AssemblyName System.Windows.Forms
  $dlg=New-Object System.Windows.Forms.FolderBrowserDialog
  try {
   $dlg.Description='Select the folder containing Selkie.exe and Selkie.pck'
   $dlg.ShowNewFolderButton=$false
   if($env:SELKIE_INSTALLER){$dlg.SelectedPath=[IO.Path]::GetDirectoryName($env:SELKIE_INSTALLER)}
   if($dlg.ShowDialog() -ne 'OK'){return}
   $GamePath=$dlg.SelectedPath
  } finally { $dlg.Dispose() }
 } catch {
  $GamePath=(Read-Host 'Folder containing Selkie.exe and Selkie.pck').Trim().Trim('"')
  if(!$GamePath){return}
 }
}
$base=(Resolve-Path -LiteralPath $GamePath).ProviderPath
if($base.Contains('"') -or $base -match '[\x00-\x1f]'){throw 'Unsupported folder name.'}
$exe=Join-Path $base 'Selkie.exe'
$pck=Join-Path $base 'Selkie.pck'
$cfg=Join-Path $base 'override.cfg'
$dir=Join-Path $base 'Selkie-Languages'
$stamp=[guid]::NewGuid().ToString('N')
$marker='; Selkie community languages v1'
function Stop-OnLink([string]$path) {
 if((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
  throw ('Unsafe link: '+$path)
 }
}
function Get-Config([string]$name) {
 return @($marker,'[autoload]',('SelkieCommunityLanguages="*'+$dir.Replace('\','/')+'/'+$name+'/locale.gd"'))
}
foreach($p in @($cfg,$dir,$exe,$pck)){Stop-OnLink $p}
if(!(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Selkie.exe was not found in the selected folder.'}
if(Get-Process -Name Selkie -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $exe}){throw 'Close the game before changing language.'}
$old=Test-Path -LiteralPath $cfg
if($old) {
 if(!(Test-Path -LiteralPath $cfg -PathType Leaf)){throw 'override.cfg is not an ordinary file.'}
 $current=[IO.File]::ReadAllLines($cfg)
 $owned=$false
 foreach($entry in $options){
  if(($current -join "`n") -ceq ((Get-Config $entry.id) -join "`n")){$owned=$true;break}
 }
 if(!$owned){throw 'Existing override.cfg belongs to another patch or moved installation. No changes made. Disable that patch with its own installer first.'}
}
if($Disable){
 if(!$old){Write-Host 'No active multilingual patch.';return}
 [IO.File]::Move($cfg,"$cfg.disabled-$stamp")
 Write-Host 'Multilingual patch disabled. The game, saved games and Chinese patch were not modified.'
 return
}
$selected=@($options | Where-Object {$_.id -ceq $Locale})
if($selected.Count -ne 1){throw 'Unsupported language. No files were changed.'}
if(!(Test-Path -LiteralPath $pck -PathType Leaf)){throw 'Selkie.pck was not found in the selected folder.'}
if((Get-FileHash -LiteralPath $pck -Algorithm SHA256).Hash -ine $catalog.game_sha256){
 throw ('Unsupported Selkie.pck. Expected Steam Windows Build '+$catalog.game_build+'. No files were changed.')
}
if((Test-Path -LiteralPath $dir) -and !(Test-Path -LiteralPath $dir -PathType Container)){throw 'Selkie-Languages is not a directory.'}
$target=Join-Path $dir $selected[0].id
Stop-OnLink $target
$version=Join-Path $target '.selkie-language-version'
Stop-OnLink $version
if((Test-Path -LiteralPath $target) -and (!(Test-Path -LiteralPath $version -PathType Leaf) -or [IO.File]::ReadAllText($version) -cne $marker)){
 throw 'Existing language directory is not owned by this patch. No changes made.'
}
$stage="$target.new-$stamp"
$backup="$target.old-$stamp"
$configStage="$cfg.new-$stamp"
$hadTarget=Test-Path -LiteralPath $target
$movedOld=$false
$movedNew=$false
try{
 [void][IO.Directory]::CreateDirectory($stage)
 $src=Join-Path (Join-Path $PSScriptRoot 'lang') $selected[0].id
 foreach($file in @('locale.gd','locale.json','art.json')){
  [IO.File]::Copy((Join-Path $src $file),(Join-Path $stage $file))
 }
 foreach($file in @('hand.ttf','pixel.ttf','OFL-Pixel.txt','OFL-ZCOOLKuaiLe.txt')){
  [IO.File]::Copy((Join-Path (Join-Path $PSScriptRoot 'fonts') $file),(Join-Path $stage $file))
 }
 if(Test-Path -LiteralPath (Join-Path $target 'disable-cues.txt') -PathType Leaf){
  [IO.File]::WriteAllText((Join-Path $stage 'disable-cues.txt'),'')
 }
 [IO.File]::WriteAllText((Join-Path $stage '.selkie-language-version'),$marker,$utf8)
 [IO.File]::WriteAllLines($configStage,(Get-Config $selected[0].id),$utf8)
 if($hadTarget){[IO.Directory]::Move($target,$backup);$movedOld=$true}
 [IO.Directory]::Move($stage,$target)
 $movedNew=$true
 if($old){[IO.File]::Replace($configStage,$cfg,"$cfg.old-$stamp")}
 else{[IO.File]::Move($configStage,$cfg)}
}catch {
 if($movedNew){Remove-Item -LiteralPath $target -Recurse -Force}
 if($movedOld){[IO.Directory]::Move($backup,$target)}
 throw
}finally{
 if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
 if(Test-Path -LiteralPath $configStage){Remove-Item -LiteralPath $configStage -Force}
}
Write-Host ('Installed: '+$selected[0].name+' (experimental). Launch Selkie normally.')
Write-Host 'To return to original English, run this installer and choose D.'
