$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=Join-Path $env:TEMP ('Selkie-'+[guid]::NewGuid().ToString('N')+'.zip')
$out=Join-Path $PSScriptRoot 'Selkie-Salvage-ZH-CN.bat'
$z=[IO.Compression.ZipFile]::Open($zip,'Create')
try {
 foreach($name in 'cn.gd','zh-CN.json','art.json','pixel.ttf','hand.ttf','OFL-Pixel.txt','OFL-ZCOOLKuaiLe.txt'){
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,"$PSScriptRoot\src\$name",$name)
 }
 $entry=$z.CreateEntry('install.ps1')
 $w=[IO.StreamWriter]::new($entry.Open(),[Text.UTF8Encoding]::new($true))
 $w.Write([IO.File]::ReadAllText("$PSScriptRoot\install.ps1"))
 $w.Dispose()
}finally{$z.Dispose()}
$template=[IO.File]::ReadAllText("$PSScriptRoot\template.txt").Replace('ZIP_DIGEST',(Get-FileHash -LiteralPath $zip).Hash).TrimEnd() -replace '\r?\n',[Environment]::NewLine
[IO.File]::WriteAllText($out,$template+[Environment]::NewLine+[Convert]::ToBase64String([IO.File]::ReadAllBytes($zip)),[Text.UTF8Encoding]::new($false))
[IO.File]::Delete($zip)
Get-FileHash -LiteralPath $out
