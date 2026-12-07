
$ErrorActionPreference = 'Stop'

$client = [System.Net.Sockets.TcpClient]::new('127.0.0.1', 5050)

try {
    $stream = $client.GetStream()

    # UTF-8 without BOM
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)

    $writer = [System.IO.StreamWriter]::new(
        $stream,
        $utf8NoBom
    )

    $reader = [System.IO.StreamReader]::new(
        $stream,
        $utf8NoBom
    )

    $writer.AutoFlush = $true

    $request = @{
        requestId = 'powershell-ping'
        action = 'health.ping'
        payload = @{}
    } | ConvertTo-Json -Compress -Depth 10

    $writer.WriteLine($request)

    $response = $reader.ReadLine()

    Write-Output $response

    if ($response -notmatch '"success":true') {
        throw 'RAYE server health check failed.'
    }

    Write-Host "`nRAYE server health check passed." -ForegroundColor Green
}
finally {
    $client.Close()
}
