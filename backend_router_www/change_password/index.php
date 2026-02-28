<?php
declare(strict_types=1);

session_start();
header('Content-Type: text/html; charset=utf-8');

// Example public URL:
// https://niyomthai.pl/change-password?token=...
//
// This page displays a safe form and forwards password reset
// directly to backend endpoint:
// POST /api/mobile/auth/password/reset/confirm

$BACKEND_RESET_CONFIRM_URL = getenv('BACKEND_RESET_CONFIRM_URL')
  ?: 'https://niyomthai.tplinkdns.com:5555/api/mobile/auth/password/reset/confirm';

if (empty($_SESSION['csrf_token'])) {
  $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}
$csrfToken = $_SESSION['csrf_token'];

$token = $_GET['token'] ?? '';
if (!is_string($token)) {
  $token = '';
}
$token = trim($token);

$error = '';
$success = '';
$statusCode = 200;

function h(string $value): string {
  return htmlspecialchars($value, ENT_QUOTES, 'UTF-8');
}

function validateStrongPassword(string $password): bool {
  if (strlen($password) < 8) return false;
  if (!preg_match('/[A-Z]/', $password)) return false;
  if (!preg_match('/[a-z]/', $password)) return false;
  if (!preg_match('/\d/', $password)) return false;
  if (!preg_match('/[!@#$%^&*(),.?":{}|<>_\-\[\]\/+=~`\\\\]/', $password)) return false;
  if (preg_match('/(.)\1\1/', $password)) return false;

  $weak = ['12345678', 'password', 'qwerty', '11111111', '00000000'];
  $lower = strtolower($password);
  foreach ($weak as $w) {
    if (strpos($lower, $w) !== false) return false;
  }
  return true;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  $postedCsrf = $_POST['csrf_token'] ?? '';
  if (!is_string($postedCsrf) || !hash_equals($csrfToken, $postedCsrf)) {
    $statusCode = 403;
    $error = 'Nieprawidlowy token CSRF. Odswiez strone i sprobuj ponownie.';
  } else {
    $token = $_POST['token'] ?? '';
    $password = $_POST['password'] ?? '';
    $confirmPassword = $_POST['confirm_password'] ?? '';

    $token = is_string($token) ? trim($token) : '';
    $password = is_string($password) ? $password : '';
    $confirmPassword = is_string($confirmPassword) ? $confirmPassword : '';

    if ($token === '' || strlen($token) < 20) {
      $statusCode = 400;
      $error = 'Token resetu jest nieprawidlowy lub pusty.';
    } elseif ($password !== $confirmPassword) {
      $statusCode = 400;
      $error = 'Hasla nie sa identyczne.';
    } elseif (!validateStrongPassword($password)) {
      $statusCode = 400;
      $error = 'Haslo nie spelnia wymagan bezpieczenstwa.';
    } else {
      $payload = json_encode(
        ['token' => $token, 'password' => $password],
        JSON_UNESCAPED_SLASHES
      );

      $ch = curl_init($BACKEND_RESET_CONFIRM_URL);
      curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => [
          'Content-Type: application/json',
          'Accept: application/json',
        ],
        CURLOPT_POSTFIELDS => $payload,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 30,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
      ]);

      $response = curl_exec($ch);
      $curlErr = curl_error($ch);
      $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
      curl_close($ch);

      if ($response === false) {
        $statusCode = 502;
        $error = 'Nie mozna polaczyc sie z backendem: ' . $curlErr;
      } elseif ($httpCode >= 200 && $httpCode < 300) {
        $success = 'Haslo zostalo zmienione. Mozesz wrocic do aplikacji i zalogowac sie nowym haslem.';
      } else {
        $statusCode = 400;
        $error = 'Nie udalo sie zmienic hasla. Token mogl wygasnac lub zostal juz uzyty.';
      }
    }
  }
}

http_response_code($statusCode);
?>
<!doctype html>
<html lang="pl">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Zmiana hasla - Niyomthai</title>
  <style>
    :root { font-family: Arial, sans-serif; }
    body { margin: 0; background: #f3f6f8; color: #1f2a33; }
    .wrap { max-width: 520px; margin: 40px auto; background: #fff; border-radius: 12px; padding: 24px; box-shadow: 0 8px 24px rgba(0,0,0,.08); }
    h1 { margin: 0 0 12px; font-size: 24px; }
    p { margin: 0 0 16px; line-height: 1.45; }
    label { display: block; margin: 12px 0 6px; font-weight: 600; }
    input[type="text"], input[type="password"] { width: 100%; padding: 10px 12px; border: 1px solid #c7d0d7; border-radius: 8px; box-sizing: border-box; }
    .msg-error { background: #fdecec; color: #8b1f1f; border: 1px solid #f5bcbc; border-radius: 8px; padding: 10px 12px; margin-bottom: 12px; }
    .msg-ok { background: #eaf9ee; color: #1f6b33; border: 1px solid #bde8c8; border-radius: 8px; padding: 10px 12px; margin-bottom: 12px; }
    .btn { margin-top: 16px; width: 100%; border: 0; border-radius: 10px; padding: 12px; background: #0ca0bf; color: #081821; font-weight: 700; cursor: pointer; }
    .hint { font-size: 13px; color: #52606d; }
    ul { margin: 8px 0 0 18px; padding: 0; }
  </style>
</head>
<body>
  <div class="wrap">
    <h1>Ustaw nowe haslo</h1>
    <p>Wpisz nowe haslo do swojego konta.</p>

    <?php if ($error !== ''): ?>
      <div class="msg-error"><?= h($error) ?></div>
    <?php endif; ?>

    <?php if ($success !== ''): ?>
      <div class="msg-ok"><?= h($success) ?></div>
    <?php endif; ?>

    <?php if ($success === ''): ?>
      <form method="post" action="">
        <input type="hidden" name="csrf_token" value="<?= h($csrfToken) ?>">

        <label for="token">Token resetu</label>
        <input id="token" name="token" type="text" required value="<?= h($token) ?>">

        <label for="password">Nowe haslo</label>
        <input id="password" name="password" type="password" required autocomplete="new-password">

        <label for="confirm_password">Potwierdz haslo</label>
        <input id="confirm_password" name="confirm_password" type="password" required autocomplete="new-password">

        <p class="hint">
          Wymagania hasla:
        </p>
        <ul class="hint">
          <li>min. 8 znakow</li>
          <li>co najmniej 1 wielka litera, 1 mala litera, 1 cyfra, 1 znak specjalny</li>
          <li>bez 3 identycznych znakow pod rzad</li>
        </ul>

        <button class="btn" type="submit">Zmien haslo</button>
      </form>
    <?php endif; ?>
  </div>
</body>
</html>
