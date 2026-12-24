function Get-SelkieDigest($path) {
 $s=[IO.File]::OpenRead($path)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return [BitConverter]::ToString($sha.ComputeHash($s)).Replace('-','')}finally{$s.Dispose();$sha.Dispose()}
}
$ErrorActionPreference='Stop'
$base=[IO.Path]::GetDirectoryName($env:SELKIE_BAT)
$cfg=Join-Path $base 'override.cfg'
$dir=Join-Path $base 'Selkie-ZH'
$marker='; Selkie-ZH v1.0.2'
$stamp=[guid]::NewGuid().ToString('N').Substring(0,8)
$utf=[Text.UTF8Encoding]::new($false)
$exe=Join-Path $base 'Selkie.exe'
if(Get-Process -Name Selkie -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $exe}){throw '请先退出游戏。'}
$old=Test-Path -LiteralPath $cfg
if($old){
 $lines=[IO.File]::ReadAllLines($cfg)
 if($lines.Length -ne 3 -or $lines[0] -notin @($marker,'; Selkie-ZH v1.0.1','; Selkie-ZH v1.0.0') -or $lines[1] -ne '[autoload]' -or $lines[2] -notmatch '^SelkieChinese="\*[^"]+/Selkie-ZH/cn.gd"$'){throw '已有其他 override.cfg，未覆盖。请先备份并移走原配置。'}
}
if($env:SELKIE_MODE -eq 'off'){
 if(!$old){throw '未发现本补丁的配置。'}
 [IO.File]::Move($cfg,"$cfg.disabled-$stamp")
 Write-Host '已停用汉化。原版游戏和存档均未改动。'
 return
}
if(!(Test-Path -LiteralPath $exe -PathType Leaf)){throw '请将 BAT 放在 Selkie.exe 旁边。'}
if((Get-SelkieDigest (Join-Path $base 'Selkie.pck')) -ne 'B9C8DEC6109D3C222DB60575130D583F5C1802A5093273F5115D21B29AE01E84'){throw '游戏版本不匹配。本补丁适配 Steam Build 26396432。'}
if(Test-Path -LiteralPath $dir){
 if(!(Test-Path -LiteralPath "$dir\Selkie-ZH.version") -or [IO.File]::ReadAllText("$dir\Selkie-ZH.version") -notin @($marker,'; Selkie-ZH v1.0.1','; Selkie-ZH v1.0.0')){throw 'Selkie-ZH 已存在，无法确认来源。未改动。'}
}
$stage="$dir.new-$stamp"
[void][IO.Directory]::CreateDirectory($stage)
foreach($name in 'cn.gd','zh-CN.json','art.json','pixel.ttf','hand.ttf','OFL-Pixel.txt','OFL-ZCOOLKuaiLe.txt'){
 [IO.File]::Copy("$PSScriptRoot\$name","$stage\$name")
}
if(Test-Path -LiteralPath "$dir\disable-cues.txt"){[IO.File]::WriteAllText("$stage\disable-cues.txt",'')}
[IO.File]::WriteAllText("$stage\Selkie-ZH.version",$marker,$utf)
$config=@($marker,'[autoload]',('SelkieChinese="*'+$dir.Replace('\','/')+'/cn.gd"'))
[IO.File]::WriteAllLines("$stage\new.cfg",$config,$utf)
$backup="$dir.old-$stamp"
if(Test-Path -LiteralPath $dir){[IO.Directory]::Move($dir,$backup)}
try{
 [IO.Directory]::Move($stage,$dir)
 if($old){[IO.File]::Replace("$dir\new.cfg",$cfg,"$cfg.old-$stamp")}
 else{[IO.File]::Move("$dir\new.cfg",$cfg)}
}catch{
 if(Test-Path -LiteralPath $dir){[IO.Directory]::Move($dir,$stage)}
 if(Test-Path -LiteralPath $backup){[IO.Directory]::Move($backup,$dir)}
 throw
}
Write-Host '安装成功。照常启动 Selkie.exe 即可。'
Write-Host '卸载时可运行此 BAT 并选择 2，或移走本补丁生成的 override.cfg。'
