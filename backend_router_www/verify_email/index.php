<?php
// public_html/verify-email/index.php
// Klik w email: https://niyomthai.pl/verify-email?token=...
// Ten plik wali do Twojego backendu (tplinkdns:5555) i aktywuje konto.

$BACKEND_VERIFY_URL = getenv('BACKEND_VERIFY_URL') ?: 'https://niyomthai.tplinkdns.com:5555/api/mobile/auth/activate-email';

$token = $_GET['token'] ?? '';
$token = is_string($token) ? trim($token) : '';

header('Content-Type: text/html; charset=utf-8');

if ($token === '' || strlen($token) < 20) {
  http_response_code(400);
  echo '<h2>Nieprawidłowy link</h2><p>Brak lub błędny token.</p>';
  exit;
}

$payload = json_encode(['token' => $token], JSON_UNESCAPED_SLASHES);

$ch = curl_init($BACKEND_VERIFY_URL);
curl_setopt_array($ch, [
  CURLOPT_POST            => true,
  CURLOPT_RETURNTRANSFER  => true,
  CURLOPT_HTTPHEADER      => [
    'Content-Type: application/json',
    'Accept: application/json',
  ],
  CURLOPT_POSTFIELDS      => $payload,
  CURLOPT_CONNECTTIMEOUT  => 10,
  CURLOPT_TIMEOUT         => 30,
  CURLOPT_SSL_VERIFYPEER  => true,
  CURLOPT_SSL_VERIFYHOST  => 2,
]);

$response = curl_exec($ch);
$curlErr  = curl_error($ch);
$httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
curl_close($ch);

if ($response === false) {
  http_response_code(502);
  echo '<h2>Błąd połączenia</h2><p>Nie udało się połączyć z backendem.</p>';
  echo '<pre>'.htmlspecialchars($curlErr).'</pre>';
  exit;
}

// Backend powinien zwrócić 200 + { ok: true } lub błąd.
if ($httpCode >= 200 && $httpCode < 300) {
  echo '<h2>Konto aktywowane ✅</h2><p>Możesz zamknąć tę kartę.</p>';
  exit;
}

// pokaż sensowny komunikat błędu
http_response_code(400);
echo '<h2>Nie udało się aktywować konta</h2>';
echo '<p>Link mógł wygasnąć albo był już użyty.</p>';
echo '<details><summary>Szczegóły</summary><pre>'.htmlspecialchars($response).'</pre></details>';
