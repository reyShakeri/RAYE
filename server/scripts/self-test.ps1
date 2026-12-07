$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$classes = Join-Path (Get-Location) 'target\self-test-classes'
New-Item -ItemType Directory -Force -Path $classes | Out-Null
$main = Get-ChildItem 'src\main\java' -Recurse -Filter '*.java' | ForEach-Object FullName
$tests = Get-ChildItem 'src\test\java' -Recurse -Filter '*.java' | ForEach-Object FullName
javac --release 17 -encoding UTF-8 -d $classes ($main + $tests)
java -cp $classes com.raye.server.protocol.JsonSelfTest
java -cp $classes com.raye.server.repository.ProductRepositorySelfTest
java -cp $classes com.raye.server.repository.OrderRepositorySelfTest
java -cp $classes com.raye.server.repository.SubscriptionRepositorySelfTest
java -cp $classes com.raye.server.repository.UserFileRepositorySelfTest
java -cp $classes com.raye.server.service.AuthServiceSelfTest
