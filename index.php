<?php
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

$dataDir = __DIR__ . '/data';
$apiDir = __DIR__ . '/api';
$dataFile = $dataDir . '/store.json';
$backupFile = $apiDir . '/keys.json';

if (!is_dir($dataDir)) {
    @mkdir($dataDir, 0775, true);
}
if (!is_dir($apiDir)) {
    @mkdir($apiDir, 0775, true);
}

$defaultStore = [
    'records' => [],
    'banned' => [],
    'globalBannedDevices' => [],
    'devices' => [],
    'githubRepo' => '00lildark/aas',
    'githubBranch' => 'main',
    'files' => [],
    'updateVersion' => 1,
    'lastRestartSignalAt' => 0,
    'lastRestartReason' => '',
    'updateModeOn' => false,
    'themeMode' => 'black_red',
    'updatedAt' => 0
];

function darkiosNormKey(array $rec): string {
    $k = strtolower(trim((string)($rec['key'] ?? '')));
    if ($k !== '') return 'key:' . $k;
    $id = strtolower(trim((string)($rec['id'] ?? '')));
    return $id !== '' ? 'id:' . $id : '';
}

function darkiosMergeTwoRecordSets(array $baseList, array $extraList): array {
    $map = [];
    $order = [];

    foreach (array_merge($baseList, $extraList) as $r) {
        if (!is_array($r)) continue;
        $nk = darkiosNormKey($r);
        if ($nk === '') continue;

        if (!isset($map[$nk])) {
            $map[$nk] = $r;
            $order[] = $nk;
        } else {
            $cur = $map[$nk];
            $curTs = (int)($cur['updatedAt'] ?? 0);
            $newTs = (int)($r['updatedAt'] ?? 0);
            $winner = ($newTs >= $curTs) ? $r : $cur;
            $loser  = ($newTs >= $curTs) ? $cur : $r;

            foreach ($loser as $fld => $val) {
                if (!array_key_exists($fld, $winner) || $winner[$fld] === null || $winner[$fld] === '') {
                    $winner[$fld] = $val;
                }
            }
            if (empty($winner['startedAt']) && !empty($loser['startedAt'])) {
                $winner['startedAt'] = $loser['startedAt'];
            }
            if (($cur['status'] ?? '') === 'Expired' || ($r['status'] ?? '') === 'Expired') {
                $winner['status'] = 'Expired';
            }
            $map[$nk] = $winner;
        }
    }

    $out = [];
    foreach ($order as $nk) {
        $out[] = $map[$nk];
    }
    return $out;
}

function darkiosReadSingleFile(string $file): ?array {
    if (!file_exists($file)) {
        return null;
    }
    $fp = @fopen($file, 'rb');
    if (!$fp) {
        return null;
    }
    @flock($fp, LOCK_SH);
    $raw = stream_get_contents($fp);
    @flock($fp, LOCK_UN);
    @fclose($fp);

    if ($raw === false || trim((string)$raw) === '') {
        return null;
    }
    $decoded = json_decode((string)$raw, true);
    return is_array($decoded) ? $decoded : null;
}

function darkiosReadStore(string $primaryFile, string $backupFile, array $fallback): array {
    $primary = darkiosReadSingleFile($primaryFile);
    $backup = darkiosReadSingleFile($backupFile);

    if ($primary === null && $backup === null) {
        return $fallback;
    }
    if ($primary !== null && $backup === null) {
        $merged = array_merge($fallback, $primary);
        $merged['records'] = darkiosMergeTwoRecordSets([], is_array($merged['records'] ?? null) ? $merged['records'] : []);
        return $merged;
    }
    if ($primary === null && $backup !== null) {
        $merged = array_merge($fallback, $backup);
        $merged['records'] = darkiosMergeTwoRecordSets([], is_array($merged['records'] ?? null) ? $merged['records'] : []);
        return $merged;
    }

    $pTime = (int)($primary['updatedAt'] ?? 0);
    $bTime = (int)($backup['updatedAt'] ?? 0);
    $chosen = ($bTime > $pTime) ? array_merge($fallback, $backup) : array_merge($fallback, $primary);

    $pRecs = is_array($primary['records'] ?? null) ? $primary['records'] : [];
    $bRecs = is_array($backup['records'] ?? null) ? $backup['records'] : [];
    $chosen['records'] = darkiosMergeTwoRecordSets($pRecs, $bRecs);

    if (empty($chosen['banned']) && !empty($primary['banned'])) $chosen['banned'] = $primary['banned'];
    if (empty($chosen['banned']) && !empty($backup['banned'])) $chosen['banned'] = $backup['banned'];

    if (empty($chosen['globalBannedDevices']) && !empty($primary['globalBannedDevices'])) $chosen['globalBannedDevices'] = $primary['globalBannedDevices'];
    if (empty($chosen['globalBannedDevices']) && !empty($backup['globalBannedDevices'])) $chosen['globalBannedDevices'] = $backup['globalBannedDevices'];

    if (empty($chosen['devices']) && !empty($primary['devices'])) $chosen['devices'] = $primary['devices'];
    if (empty($chosen['devices']) && !empty($backup['devices'])) $chosen['devices'] = $backup['devices'];

    $chosen['updatedAt'] = max($pTime, $bTime, (int)($chosen['updatedAt'] ?? 0));
    return $chosen;
}

function darkiosWriteSingleFile(string $file, string $json): bool {
    $dir = dirname($file);
    if (!is_dir($dir)) {
        @mkdir($dir, 0775, true);
    }
    $tmp = $file . '.tmp.' . getmypid() . '.' . mt_rand(1000, 9999);
    $fp = @fopen($tmp, 'wb');
    if (!$fp) {
        return @file_put_contents($file, $json, LOCK_EX) !== false;
    }
    @flock($fp, LOCK_EX);
    $written = @fwrite($fp, $json);
    @fflush($fp);
    @flock($fp, LOCK_UN);
    @fclose($fp);

    if ($written === false || $written < strlen($json)) {
        @unlink($tmp);
        return false;
    }
    if (@rename($tmp, $file)) {
        return true;
    }
    if (@copy($tmp, $file)) {
        @unlink($tmp);
        return true;
    }
    @unlink($tmp);
    return @file_put_contents($file, $json, LOCK_EX) !== false;
}

function darkiosWriteStore(string $primaryFile, string $backupFile, array $store): bool {
    $json = json_encode($store, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE);
    if ($json === false) {
        return false;
    }
    $ok1 = darkiosWriteSingleFile($primaryFile, $json);
    $ok2 = darkiosWriteSingleFile($backupFile, $json);
    return ($ok1 || $ok2);
}

function darkiosMergeRecords(array $serverRecords, array $incomingRecords, array $deletedIds): array {
    $deletedMap = [];
    foreach ($deletedIds as $did) {
        $d = strtolower(trim((string)$did));
        if ($d !== '') {
            $deletedMap[$d] = true;
            $deletedMap['key:' . $d] = true;
            $deletedMap['id:' . $d] = true;
        }
    }

    $isDeleted = function(array $rec) use ($deletedMap): bool {
        $id = strtolower(trim((string)($rec['id'] ?? '')));
        $key = strtolower(trim((string)($rec['key'] ?? '')));
        return ($id !== '' && (isset($deletedMap[$id]) || isset($deletedMap['id:' . $id]))) ||
               ($key !== '' && (isset($deletedMap[$key]) || isset($deletedMap['key:' . $key])));
    };

    $filteredIncoming = [];
    foreach ($incomingRecords as $rec) {
        if (is_array($rec) && !$isDeleted($rec)) {
            $filteredIncoming[] = $rec;
        }
    }

    $filteredServer = [];
    foreach ($serverRecords as $sRec) {
        if (is_array($sRec) && !$isDeleted($sRec)) {
            $filteredServer[] = $sRec;
        }
    }

    return darkiosMergeTwoRecordSets($filteredServer, $filteredIncoming);
}

if (isset($_GET['verify']) || ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['key']))) {
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');

    $rawBody = file_get_contents('php://input');
    $jsonBody = json_decode((string)$rawBody, true);
    if (!is_array($jsonBody)) {
        $jsonBody = [];
    }

    $inputKey = trim((string)($_POST['key'] ?? ($jsonBody['key'] ?? ($_GET['key'] ?? ''))));
    $deviceName = trim((string)($_POST['device_name'] ?? ($jsonBody['device_name'] ?? 'iOS Device')));
    $deviceModel = trim((string)($_POST['device_model'] ?? ($jsonBody['device_model'] ?? 'Unknown iOS')));
    $iosVersion = trim((string)($_POST['ios_version'] ?? ($jsonBody['ios_version'] ?? 'iOS')));
    $systemName = trim((string)($_POST['system_name'] ?? ($jsonBody['system_name'] ?? 'iOS')));
    $batteryLevel = trim((string)($_POST['battery_level'] ?? ($jsonBody['battery_level'] ?? 'N/A')));
    $batteryState = trim((string)($_POST['battery_state'] ?? ($jsonBody['battery_state'] ?? 'Unknown')));
    $icloudStatus = trim((string)($_POST['icloud_status'] ?? ($jsonBody['icloud_status'] ?? 'Not Available')));
    $networkType = trim((string)($_POST['network_type'] ?? ($jsonBody['network_type'] ?? 'Network')));
    $screenRes = trim((string)($_POST['screen_res'] ?? ($jsonBody['screen_res'] ?? 'N/A')));
    $localeInfo = trim((string)($_POST['locale_info'] ?? ($jsonBody['locale_info'] ?? 'N/A')));
    $timezoneInfo = trim((string)($_POST['timezone_info'] ?? ($jsonBody['timezone_info'] ?? 'UTC')));
    $freeStorage = trim((string)($_POST['free_storage'] ?? ($jsonBody['free_storage'] ?? 'N/A')));
    $bundleId = trim((string)($_POST['bundle_id'] ?? ($jsonBody['bundle_id'] ?? 'com.tencent.ig')));
    $clientVersion = (int)($_POST['update_version'] ?? ($jsonBody['update_version'] ?? 0));

    $hwid = trim((string)($_POST['hwid'] ?? ($jsonBody['hwid'] ?? ($_POST['session_id'] ?? ($jsonBody['session_id'] ?? '')))));
    $clientIp = $_SERVER['HTTP_X_FORWARDED_FOR'] ?? ($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0');
    if (strpos($clientIp, ',') !== false) {
        $clientIp = trim(explode(',', $clientIp)[0]);
    }
    if ($hwid === '') {
        $hwid = strtoupper(md5($deviceName . '|' . $clientIp));
    }

    $store = darkiosReadStore($dataFile, $backupFile, $defaultStore);
    $nowMs = (int)round(microtime(true) * 1000);
    $nowSec = time();
    $serverUpdateVersion = (int)($store['updateVersion'] ?? 1);
    $shouldRestart = ($clientVersion > 0 && $clientVersion < $serverUpdateVersion);

    $deviceTelemetry = [
        'deviceName' => $deviceName,
        'deviceModel' => $deviceModel,
        'networkInfo' => $networkType . ' (' . $clientIp . ')',
        'ip' => $clientIp,
        'iosVersion' => $iosVersion,
        'systemName' => $systemName,
        'batteryLevel' => $batteryLevel,
        'batteryState' => $batteryState,
        'icloudName' => $icloudStatus,
        'hwid' => $hwid,
        'screenRes' => $screenRes,
        'localeInfo' => $localeInfo,
        'timezoneInfo' => $timezoneInfo,
        'freeStorage' => $freeStorage,
        'bundleId' => $bundleId,
        'updateVersion' => $clientVersion,
        'lastSeen' => date('Y-m-d H:i:s')
    ];

    if (!empty($store['updateModeOn'])) {
        echo json_encode([
            'status' => 'updating',
            'updating' => true,
            'update_version' => $serverUpdateVersion,
            'message' => 'Cheat is currently updating. Please try again later.'
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }

    foreach ($store['globalBannedDevices'] as $gb) {
        $gbHwid = (string)($gb['hwid'] ?? ($gb['sessionId'] ?? ''));
        if ($gbHwid !== '' && strcasecmp($gbHwid, $hwid) === 0) {
            echo json_encode([
                'status' => 'banned',
                'banned' => true,
                'message' => 'Your device HWID is globally banned from all keys.'
            ], JSON_UNESCAPED_UNICODE);
            exit;
        }
    }

    foreach ($store['banned'] as $bk) {
        if (strcasecmp((string)($bk['key'] ?? ''), $inputKey) === 0) {
            echo json_encode([
                'status' => 'banned',
                'banned' => true,
                'message' => 'This key has been banned by admin.'
            ], JSON_UNESCAPED_UNICODE);
            exit;
        }
    }

    $foundIndex = -1;
    foreach ($store['records'] as $idx => $rec) {
        if (strcasecmp((string)($rec['key'] ?? ''), $inputKey) === 0) {
            $foundIndex = $idx;
            break;
        }
    }

    if ($foundIndex === -1) {
        echo json_encode([
            'status' => 'invalid',
            'message' => 'Invalid or non-existent key.'
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }

    $rec = &$store['records'][$foundIndex];

    $keyBannedDevices = is_array($rec['bannedDevices'] ?? null) ? $rec['bannedDevices'] : [];
    foreach ($keyBannedDevices as $kbd) {
        $kbdHwid = (string)($kbd['hwid'] ?? ($kbd['sessionId'] ?? ''));
        if ($kbdHwid !== '' && strcasecmp($kbdHwid, $hwid) === 0) {
            echo json_encode([
                'status' => 'banned',
                'banned' => true,
                'message' => 'Your device HWID is banned from using this key.'
            ], JSON_UNESCAPED_UNICODE);
            exit;
        }
    }

    if (($rec['status'] ?? '') === 'Paused') {
        echo json_encode([
            'status' => 'paused',
            'paused' => true,
            'message' => 'Your key has been paused by admin.'
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }

    $durationMs = isset($rec['durationMs']) && $rec['durationMs'] !== null ? (int)$rec['durationMs'] : null;
    if (empty($rec['startedAt'])) {
        $rec['startedAt'] = $nowMs;
    }

    $isLifetime = ($durationMs === null);
    $expireEpoch = 0;
    if (!$isLifetime) {
        $expireMs = (int)$rec['startedAt'] + $durationMs;
        $expireEpoch = (int)floor($expireMs / 1000);
        if ($expireEpoch <= $nowSec) {
            $rec['status'] = 'Expired';
            $rec['updatedAt'] = $nowMs;
            $store['updatedAt'] = $nowMs;
            darkiosWriteStore($dataFile, $backupFile, $store);
            echo json_encode([
                'status' => 'expired',
                'message' => 'Your key has expired.'
            ], JSON_UNESCAPED_UNICODE);
            exit;
        }
    }

    $keyId = $rec['id'];
    $activeForThisKey = [];
    $existingSessionIdx = -1;

    foreach ($store['devices'] as $dIdx => $dev) {
        if (($dev['keyId'] ?? '') === $keyId && ($dev['status'] ?? '') === 'Active') {
            $activeForThisKey[] = $dev;
            $devHwid = (string)($dev['hwid'] ?? ($dev['sessionId'] ?? ''));
            if ($devHwid !== '' && strcasecmp($devHwid, $hwid) === 0) {
                $existingSessionIdx = $dIdx;
            }
        }
    }

    $limit = isset($rec['deviceLimit']) ? (int)$rec['deviceLimit'] : 1;
    if ($existingSessionIdx === -1) {
        if ($limit > 0 && count($activeForThisKey) >= $limit) {
            echo json_encode([
                'status' => 'error',
                'message' => 'Device HWID limit reached for this key (' . $limit . ').'
            ], JSON_UNESCAPED_UNICODE);
            exit;
        }
        array_unshift($store['devices'], [
            'id' => bin2hex(random_bytes(6)),
            'keyId' => $keyId,
            'hwid' => $hwid,
            'sessionId' => $hwid,
            'deviceName' => $deviceName,
            'ip' => $clientIp,
            'status' => 'Active',
            'at' => date('Y-m-d H:i:s'),
            'info' => $deviceTelemetry
        ]);
    } else {
        $store['devices'][$existingSessionIdx]['deviceName'] = $deviceName;
        $store['devices'][$existingSessionIdx]['ip'] = $clientIp;
        $store['devices'][$existingSessionIdx]['at'] = date('Y-m-d H:i:s');
        $store['devices'][$existingSessionIdx]['info'] = $deviceTelemetry;
    }

    $rec['updatedAt'] = $nowMs;
    $store['updatedAt'] = $nowMs;
    darkiosWriteStore($dataFile, $backupFile, $store);

    echo json_encode([
        'status' => 'success',
        'lifetime' => $isLifetime,
        'expire_epoch' => $expireEpoch,
        'expire_text' => $isLifetime ? 'Lifetime' : date('Y-m-d H:i', $expireEpoch),
        'update_version' => $serverUpdateVersion,
        'force_restart' => $shouldRestart,
        'countdown_sec' => 5,
        'restart_reason' => (string)($store['lastRestartReason'] ?? 'Yeniləmə gəldi! Oyun 5 saniyəyə yenidən başladılacaq.')
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

if (isset($_GET['sync'])) {
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');

    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        $payload = json_decode((string)file_get_contents('php://input'), true);
        if (!is_array($payload)) {
            http_response_code(400);
            echo json_encode(['status' => 'error', 'message' => 'Invalid JSON'], JSON_UNESCAPED_UNICODE);
            exit;
        }

        $current = darkiosReadStore($dataFile, $backupFile, $defaultStore);

        $incomingRecords = isset($payload['records']) && is_array($payload['records']) ? $payload['records'] : null;
        $incomingBanned = isset($payload['banned']) && is_array($payload['banned']) ? $payload['banned'] : null;
        $incomingGlobalBanned = isset($payload['globalBannedDevices']) && is_array($payload['globalBannedDevices']) ? $payload['globalBannedDevices'] : null;
        $incomingDevices = isset($payload['devices']) && is_array($payload['devices']) ? $payload['devices'] : null;
        $incomingFiles = isset($payload['files']) && is_array($payload['files']) ? $payload['files'] : null;
        $deletedIds = isset($payload['deletedIds']) && is_array($payload['deletedIds']) ? $payload['deletedIds'] : [];
        $allowClearAll = !empty($payload['clearAllConfirmed']);

        if ($allowClearAll) {
            $finalRecords = [];
        } elseif ($incomingRecords !== null) {
            $finalRecords = darkiosMergeRecords($current['records'], $incomingRecords, $deletedIds);
        } else {
            $deletedMap = [];
            foreach ($deletedIds as $did) {
                $d = strtolower(trim((string)$did));
                if ($d !== '') {
                    $deletedMap[$d] = true;
                    $deletedMap['key:' . $d] = true;
                    $deletedMap['id:' . $d] = true;
                }
            }
            $finalRecords = array_values(array_filter($current['records'], function($r) use ($deletedMap) {
                if (!is_array($r)) return false;
                $id = strtolower(trim((string)($r['id'] ?? '')));
                $key = strtolower(trim((string)($r['key'] ?? '')));
                return !($id !== '' && (isset($deletedMap[$id]) || isset($deletedMap['id:' . $id]))) &&
                       !($key !== '' && (isset($deletedMap[$key]) || isset($deletedMap['key:' . $key])));
            }));
        }

        $nextStore = [
            'records' => $finalRecords,
            'banned' => ($incomingBanned !== null && (count($incomingBanned) > 0 || !empty($payload['bannedExplicit']))) ? $incomingBanned : $current['banned'],
            'globalBannedDevices' => ($incomingGlobalBanned !== null && (count($incomingGlobalBanned) > 0 || !empty($payload['globalBannedExplicit']))) ? $incomingGlobalBanned : $current['globalBannedDevices'],
            'devices' => ($incomingDevices !== null && (count($incomingDevices) > 0 || $allowClearAll)) ? $incomingDevices : $current['devices'],
            'githubRepo' => isset($payload['githubRepo']) && (string)$payload['githubRepo'] !== '' ? (string)$payload['githubRepo'] : (string)($current['githubRepo'] ?? '00lildark/aas'),
            'githubBranch' => isset($payload['githubBranch']) && (string)$payload['githubBranch'] !== '' ? (string)$payload['githubBranch'] : (string)($current['githubBranch'] ?? 'main'),
            'files' => ($incomingFiles !== null && count($incomingFiles) > 0) ? $incomingFiles : ($current['files'] ?? []),
            'updateVersion' => max((int)($current['updateVersion'] ?? 1), isset($payload['updateVersion']) ? (int)$payload['updateVersion'] : 1),
            'lastRestartSignalAt' => max((int)($current['lastRestartSignalAt'] ?? 0), isset($payload['lastRestartSignalAt']) ? (int)$payload['lastRestartSignalAt'] : 0),
            'lastRestartReason' => isset($payload['lastRestartReason']) && (string)$payload['lastRestartReason'] !== '' ? (string)$payload['lastRestartReason'] : (string)($current['lastRestartReason'] ?? ''),
            'updateModeOn' => isset($payload['updateModeOn']) ? (bool)$payload['updateModeOn'] : (bool)$current['updateModeOn'],
            'themeMode' => isset($payload['themeMode']) && (string)$payload['themeMode'] !== '' ? (string)$payload['themeMode'] : (string)($current['themeMode'] ?? 'black_red'),
            'updatedAt' => (int)round(microtime(true) * 1000)
        ];

        if (!darkiosWriteStore($dataFile, $backupFile, $nextStore)) {
            http_response_code(500);
            echo json_encode(['status' => 'error', 'message' => 'Write failed'], JSON_UNESCAPED_UNICODE);
            exit;
        }

        echo json_encode(['status' => 'ok', 'data' => $nextStore], JSON_UNESCAPED_UNICODE);
        exit;
    }

    echo json_encode(['status' => 'ok', 'data' => darkiosReadStore($dataFile, $backupFile, $defaultStore)], JSON_UNESCAPED_UNICODE);
    exit;
}

$initialStore = darkiosReadStore($dataFile, $backupFile, $defaultStore);
?>
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DARKIOS • Admin Console</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=JetBrains+Mono:wght@600;700;800&family=Plus+Jakarta+Sans:wght@600;700;800&display=swap" rel="stylesheet">
<style>
:root{
  --bg:#060608;
  --rail:#09090c;
  --panel:#0e0e12;
  --panel2:#15151b;
  --line:#25252e;
  --text:#ffffff;
  --muted:#9595a3;
  --red:#e11d2e;
  --red-hover:#ff2639;
  --red-soft:rgba(225,29,46,.16);
  --red-border:rgba(225,29,46,.52);
  --row-hover:#131319;
  --topbar-bg:rgba(9,9,12,.92);
  --code-bg:#060608;
}
body.theme-white-red{
  --bg:#f7f7fa;
  --rail:#ffffff;
  --panel:#ffffff;
  --panel2:#efeff4;
  --line:#d5d5df;
  --text:#0b0b0f;
  --muted:#565666;
  --red:#e11d2e;
  --red-hover:#c81424;
  --red-soft:rgba(225,29,46,.12);
  --red-border:rgba(225,29,46,.48);
  --row-hover:#f2f2f7;
  --topbar-bg:rgba(255,255,255,.94);
  --code-bg:#f4f4f8;
}
*{box-sizing:border-box}
body{
  margin:0;
  background:var(--bg);
  color:var(--text);
  font-family:'Plus Jakarta Sans',system-ui,-apple-system,sans-serif;
  font-weight:700;
  font-size:13px;
  min-height:100vh;
  -webkit-font-smoothing:antialiased;
  transition:background-color .18s ease,color .18s ease;
}
.shell{display:flex;min-height:100vh}

.rail{
  width:54px;
  flex:0 0 54px;
  background:var(--rail);
  border-right:1px solid var(--line);
  display:flex;
  flex-direction:column;
  align-items:center;
  padding:14px 6px;
  gap:10px;
  position:fixed;
  inset:0 auto 0 0;
  z-index:8;
}
.rail .logo{
  height:38px;
  width:38px;
  border-radius:10px;
  background:var(--panel2);
  border:1px solid var(--red-border);
  display:grid;
  place-items:center;
  color:var(--red);
  margin-bottom:10px;
}
.rail svg{
  width:19px;
  height:19px;
  fill:none;
  stroke:currentColor;
  stroke-width:2.1;
  stroke-linecap:round;
  stroke-linejoin:round;
}
.rail button{
  width:38px;
  height:38px;
  border:1px solid transparent;
  border-radius:10px;
  background:transparent;
  color:var(--muted);
  display:grid;
  place-items:center;
  cursor:pointer;
  transition:all .18s ease;
}
.rail button:hover{background:var(--panel2);color:var(--text)}
.rail button.active{
  background:var(--red-soft);
  color:var(--red);
  border-color:var(--red-border);
}

.main{margin-left:54px;min-width:0;width:calc(100% - 54px)}

.topbar{
  height:52px;
  background:var(--topbar-bg);
  backdrop-filter:blur(10px);
  border-bottom:1px solid var(--line);
  display:flex;
  align-items:center;
  justify-content:space-between;
  padding:0 18px;
  position:sticky;
  top:0;
  z-index:5;
}
.top-left{display:flex;align-items:center;gap:10px;font-size:15px;font-weight:800;letter-spacing:.3px}
.top-left .dot{width:8px;height:8px;border-radius:50%;background:var(--red);box-shadow:0 0 10px var(--red)}
.top-right{display:flex;align-items:center;gap:8px}
.top-btn{
  border:1px solid var(--line);
  background:var(--panel);
  color:var(--text);
  padding:6px 11px;
  border-radius:7px;
  font-family:inherit;
  font-size:11px;
  font-weight:700;
  cursor:pointer;
  transition:.18s;
}
.top-btn:hover{border-color:var(--red-border);background:var(--panel2)}

.content{padding:22px 18px 36px;max-width:1520px;margin:auto}
.heading{display:flex;align-items:center;justify-content:space-between;gap:12px;margin:0 0 18px;flex-wrap:wrap}
.heading h1{font-size:21px;margin:0 0 4px;font-weight:800;letter-spacing:-.2px}
.heading p{margin:0;color:var(--muted);font-size:12px;font-weight:600}

.create{
  background:var(--red);
  color:#fff;
  border:0;
  border-radius:8px;
  padding:9px 15px;
  font-family:inherit;
  font-size:12px;
  font-weight:800;
  cursor:pointer;
  transition:.18s;
}
.create:hover{background:var(--red-hover)}

.cards{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;margin-bottom:18px}
.metric{
  border:1px solid var(--line);
  border-radius:10px;
  background:var(--panel);
  padding:14px 16px;
}
.metric.accent{border-color:var(--red-border)}
.metric .label{font-size:10px;letter-spacing:.6px;color:var(--muted);text-transform:uppercase;font-weight:800}
.metric strong{display:block;font-size:22px;margin-top:6px;font-weight:800;color:var(--text)}
.metric.accent strong{color:var(--red)}

.table-panel{border:1px solid var(--line);background:var(--panel);border-radius:10px;overflow:hidden}
.table-head{
  padding:12px 14px;
  display:flex;
  align-items:center;
  justify-content:space-between;
  gap:10px;
  border-bottom:1px solid var(--line);
  flex-wrap:wrap;
}
.table-title{font-size:13px;font-weight:800;display:flex;align-items:center;gap:8px}
.count{
  font-size:10px;
  color:var(--red);
  background:var(--red-soft);
  border:1px solid var(--red-border);
  padding:3px 7px;
  border-radius:5px;
  font-weight:800;
}
.filters{display:flex;align-items:center;gap:7px;flex-wrap:wrap}
.filters input,.filters select{
  height:30px;
  border:1px solid var(--line);
  border-radius:7px;
  background:var(--code-bg);
  color:var(--text);
  font-family:inherit;
  font-size:11px;
  font-weight:700;
  padding:0 10px;
}
.filters input{width:170px}
.reset{
  height:30px;
  border:1px solid var(--line);
  border-radius:7px;
  background:var(--panel2);
  color:var(--text);
  font-family:inherit;
  font-size:11px;
  font-weight:700;
  padding:0 11px;
  cursor:pointer;
}
.table-wrap{overflow-x:auto}
.table{width:100%;border-collapse:collapse;min-width:860px}
.table th{
  height:36px;
  background:var(--panel2);
  color:var(--muted);
  text-align:left;
  font-size:10px;
  font-weight:800;
  letter-spacing:.5px;
  padding:0 12px;
  border-bottom:1px solid var(--line);
}
.table td{
  height:48px;
  border-bottom:1px solid var(--line);
  padding:8px 12px;
  font-size:12px;
  font-weight:700;
  color:var(--text);
  white-space:nowrap;
}
.table tr:last-child td{border-bottom:0}
.table tbody tr:hover{background:var(--row-hover)}
.name{font-weight:800;color:var(--text);font-size:12px}
.desc{font-size:10px;color:var(--muted);margin-top:2px;font-weight:600}
.key-cell{display:inline-flex;align-items:center;gap:6px}
.copy-icon-btn{
  width:26px;
  height:26px;
  border:1px solid var(--line);
  background:var(--panel2);
  color:var(--muted);
  border-radius:6px;
  display:inline-grid;
  place-items:center;
  cursor:pointer;
  transition:.15s;
  padding:0;
}
.copy-icon-btn:hover{border-color:var(--red-border);color:var(--red)}
.copy-icon-btn svg{width:13px;height:13px;fill:none;stroke:currentColor;stroke-width:2.1;stroke-linecap:round;stroke-linejoin:round}
.keycode{
  font-family:'JetBrains Mono',monospace;
  font-size:11px;
  font-weight:700;
  background:var(--code-bg);
  border:1px solid var(--line);
  color:var(--text);
  border-radius:6px;
  padding:4px 8px;
}
.type{
  font-size:10px;
  font-weight:800;
  border:1px solid var(--line);
  background:var(--panel2);
  color:var(--text);
  border-radius:5px;
  padding:3px 7px;
}
.status{
  font-size:10px;
  font-weight:800;
  border:1px solid var(--line);
  color:var(--muted);
  border-radius:5px;
  padding:3px 7px;
}
.status.active{border-color:var(--line);color:var(--text);background:var(--panel2)}
.status.paused,.status.expired{border-color:var(--red-border);color:var(--red);background:var(--red-soft)}
.dots{
  border:1px solid var(--line);
  background:var(--panel2);
  color:var(--text);
  border-radius:6px;
  width:28px;
  height:28px;
  font-size:15px;
  cursor:pointer;
}
.dev-pill{
  display:inline-flex;
  align-items:center;
  gap:6px;
  background:var(--panel2);
  border:1px solid var(--line);
  color:var(--text);
  border-radius:6px;
  padding:4px 9px;
  font-size:11px;
  font-weight:800;
  cursor:pointer;
  transition:.15s;
}
.dev-pill:hover{border-color:var(--red-border);color:var(--red)}
.blank{padding:42px 16px;text-align:center;color:var(--muted);font-size:12px;font-weight:700}
.view{display:none}.view.active{display:block}

.gh-box{
  background:var(--panel);
  border:1px solid var(--line);
  border-radius:10px;
  overflow:hidden;
  margin-bottom:16px;
}
.gh-bar{
  display:flex;
  align-items:center;
  justify-content:space-between;
  gap:8px;
  padding:10px 14px;
  background:var(--panel2);
  border-bottom:1px solid var(--line);
  flex-wrap:wrap;
}
.gh-path{
  font-family:'JetBrains Mono',monospace;
  font-size:11px;
  color:var(--text);
  display:flex;
  align-items:center;
  gap:6px;
  flex-wrap:wrap;
}
.gh-crumb{
  background:var(--code-bg);
  border:1px solid var(--line);
  color:var(--text);
  border-radius:5px;
  padding:3px 7px;
  font-family:'JetBrains Mono',monospace;
  font-size:10px;
  cursor:pointer;
}
.gh-crumb:hover{border-color:var(--red-border);color:var(--red)}
.gh-list{
  display:flex;
  flex-direction:column;
  max-height:380px;
  overflow-y:auto;
}
.gh-item{
  display:flex;
  align-items:center;
  justify-content:space-between;
  gap:10px;
  padding:9px 14px;
  border-bottom:1px solid var(--line);
  background:transparent;
  border-left:0;
  border-right:0;
  border-top:0;
  color:var(--text);
  text-align:left;
  font-family:'JetBrains Mono',monospace;
  font-size:11px;
  cursor:pointer;
  width:100%;
}
.gh-item:last-child{border-bottom:0}
.gh-item:hover{background:var(--row-hover)}
.gh-item.dir{color:var(--red);font-weight:800}
.gh-item.selected{background:var(--red-soft);border-left:3px solid var(--red)}
.gh-item-left{display:flex;align-items:center;gap:8px;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.gh-badge{
  font-size:9px;
  color:var(--muted);
  background:var(--panel2);
  border:1px solid var(--line);
  border-radius:4px;
  padding:2px 6px;
  flex:0 0 auto;
}
.content-meta-bar{
  display:flex;
  align-items:center;
  justify-content:space-between;
  gap:8px;
  padding:7px 10px;
  background:var(--panel2);
  border:1px solid var(--line);
  border-radius:7px 7px 0 0;
  border-bottom:0;
  font-family:'JetBrains Mono',monospace;
  font-size:10px;
  color:var(--muted);
  flex-wrap:wrap;
}
.content-meta-bar strong{color:var(--red)}

.modal-bg{position:fixed;inset:0;background:rgba(0,0,0,.84);z-index:20;display:none;align-items:center;justify-content:center;padding:16px}
.modal-bg.open{display:flex}
.modal{width:min(620px,100%);background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:18px;max-height:90vh;overflow-y:auto}
.modal-top{display:flex;align-items:center;justify-content:space-between;margin-bottom:12px}
.modal-top h2{font-size:15px;margin:0;font-weight:800}
.x{border:0;background:none;color:var(--muted);font-size:22px;cursor:pointer;line-height:1}
.formgrid{display:grid;grid-template-columns:1fr 1fr;gap:11px}
.field{display:flex;flex-direction:column;gap:5px}
.field.full{grid-column:1/-1}
.field label{font-size:11px;color:var(--muted);font-weight:700}
.field input,.field select,.field textarea{
  background:var(--code-bg);
  border:1px solid var(--line);
  color:var(--text);
  border-radius:8px;
  padding:9px 10px;
  font-family:inherit;
  font-size:12px;
  font-weight:700;
}
.field textarea{
  min-height:320px;
  border-radius:0 0 8px 8px;
  font-family:'JetBrains Mono',monospace;
  font-size:11px;
  line-height:1.45;
  resize:vertical;
}

.clean-meta{
  background:var(--code-bg);
  border:1px solid var(--line);
  border-radius:10px;
  padding:10px 12px;
  margin-bottom:12px;
  font-size:11px;
  color:var(--muted);
  display:flex;
  flex-direction:column;
  gap:4px;
}
.clean-meta strong{color:var(--text);font-family:'JetBrains Mono',monospace;font-size:11px}
.clean-list{display:flex;flex-direction:column;gap:8px}
.clean-btn{
  width:100%;
  display:flex;
  align-items:center;
  justify-content:space-between;
  background:var(--panel2);
  border:1px solid var(--line);
  color:var(--text);
  border-radius:9px;
  padding:10px 12px;
  font-family:inherit;
  font-size:12px;
  font-weight:700;
  cursor:pointer;
  transition:.15s;
}
.clean-btn:hover{border-color:var(--red-border)}
.clean-btn.danger{border-color:var(--red-border);color:var(--red);background:var(--red-soft)}
.clean-row{display:grid;grid-template-columns:1fr auto;gap:7px;align-items:center}
.info-btn{
  width:36px;
  height:36px;
  border-radius:9px;
  border:1px solid var(--line);
  background:var(--code-bg);
  color:var(--text);
  font-family:'JetBrains Mono',monospace;
  font-size:13px;
  font-weight:800;
  cursor:pointer;
  transition:.15s;
}
.info-btn:hover{border-color:var(--red-border);color:var(--red)}

.dev-card{
  background:var(--code-bg);
  border:1px solid var(--line);
  border-radius:10px;
  padding:12px;
  display:flex;
  flex-direction:column;
  gap:10px;
}
.dev-card-head{display:flex;align-items:flex-start;justify-content:space-between;gap:8px}
.dev-card-name{font-size:13px;font-weight:800;color:var(--text)}
.dev-card-hwid{
  font-size:10px;
  color:var(--text);
  font-family:'JetBrains Mono',monospace;
  background:var(--panel2);
  border:1px solid var(--line);
  border-radius:5px;
  padding:4px 7px;
  margin-top:4px;
  word-break:break-all;
  display:inline-flex;
  align-items:center;
  gap:6px;
}
.info-grid{
  display:grid;
  grid-template-columns:repeat(2,minmax(0,1fr));
  gap:6px;
  background:var(--panel2);
  border:1px solid var(--line);
  border-radius:8px;
  padding:8px 10px;
}
.info-item{
  font-size:10px;
  font-family:'JetBrains Mono',monospace;
  color:var(--text);
  display:flex;
  justify-content:space-between;
  gap:6px;
}
.info-item span:first-child{color:var(--muted)}
.dev-card-actions{display:flex;gap:6px;flex-wrap:wrap}
.mini-btn{
  border:1px solid var(--line);
  background:var(--panel2);
  color:var(--text);
  border-radius:6px;
  padding:5px 9px;
  font-family:inherit;
  font-size:10px;
  font-weight:800;
  cursor:pointer;
  transition:.15s;
}
.mini-btn:hover{border-color:var(--red-border)}
.mini-btn.warn{border-color:rgba(255,165,2,.45);color:#e67e00;background:rgba(255,165,2,.12)}
.mini-btn.danger{border-color:var(--red-border);color:var(--red);background:var(--red-soft)}

.modal-actions{display:flex;justify-content:flex-end;gap:8px;margin-top:14px;flex-wrap:wrap}
.secondary{
  background:var(--panel2);
  color:var(--text);
  border:1px solid var(--line);
  border-radius:8px;
  padding:8px 12px;
  font-family:inherit;
  font-size:11px;
  font-weight:700;
  cursor:pointer;
  transition:.15s;
}
.secondary:hover{border-color:var(--red-border)}
.secondary.active-theme{
  border-color:var(--red);
  background:var(--red);
  color:#fff;
  font-weight:800;
}
.secondary.danger{border-color:var(--red-border);color:var(--red);background:var(--red-soft)}
.footnote{color:var(--muted);font-size:11px;margin-top:8px;font-weight:600;line-height:1.45}
.toast{
  position:fixed;right:18px;bottom:18px;
  background:var(--red);color:#fff;
  padding:10px 15px;border-radius:8px;
  font-weight:800;font-size:12px;
  z-index:40;display:none;
}
.toast.show{display:block}
.settings-grid{display:grid;grid-template-columns:repeat(2,1fr);gap:12px}
.setting-card{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:16px}
.setting-card h3{margin:0 0 6px;font-size:14px;font-weight:800}
.setting-card p{color:var(--muted);font-size:11px;margin:0 0 12px;font-weight:600;line-height:1.5}
.theme-btn-group{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:8px}

.switch-row{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-top:8px}
.switch{position:relative;display:inline-block;width:48px;height:26px}
.switch input{opacity:0;width:0;height:0}
.slider{position:absolute;cursor:pointer;inset:0;background:var(--panel2);border:1px solid var(--line);transition:.2s;border-radius:26px}
.slider:before{position:absolute;content:"";height:18px;width:18px;left:3px;bottom:3px;background:#fff;transition:.2s;border-radius:50%}
input:checked + .slider{background:var(--red);border-color:var(--red)}
input:checked + .slider:before{transform:translateX(22px)}
.update-badge{
  display:inline-block;
  margin-top:8px;
  font-family:'JetBrains Mono',monospace;
  font-size:10px;
  font-weight:800;
  padding:4px 8px;
  border-radius:5px;
  background:var(--red-soft);
  border:1px solid var(--red-border);
  color:var(--red);
}

.login-screen{min-height:100vh;display:grid;place-items:center;padding:20px;background:var(--bg)}
.login-card{width:min(380px,100%);padding:30px;background:var(--panel);border:1px solid var(--line);border-radius:14px}
.login-logo{
  width:46px;height:46px;border-radius:11px;
  background:var(--red-soft);border:1px solid var(--red-border);
  color:var(--red);display:grid;place-items:center;margin-bottom:16px;
}
.login-logo svg{width:24px;height:24px;fill:none;stroke:currentColor;stroke-width:2.2}
.login-card h1{font-size:22px;letter-spacing:1px;margin:0 0 4px;font-weight:800}
.login-card h1 span{color:var(--red)}
.login-card p{color:var(--muted);font-size:12px;margin:0 0 20px;font-weight:600}
.login-card .field{margin:12px 0}
.login-card .field input{height:42px}
.login-submit{width:100%;height:42px;margin-top:10px}
.login-error{color:var(--red);font-size:11px;min-height:15px;margin-top:6px;font-weight:700}

@media(max-width:720px){
  .cards{grid-template-columns:repeat(2,minmax(0,1fr))}
  .settings-grid{grid-template-columns:1fr}
  .formgrid{grid-template-columns:1fr}
  .info-grid{grid-template-columns:1fr}
  .theme-btn-group{grid-template-columns:1fr}
}
</style>
</head>
<body>

<div id="loginScreen" class="login-screen">
  <div class="login-card">
    <div class="login-logo">
      <svg viewBox="0 0 24 24"><path d="M12 2.8 20.5 7.4v9.2L12 21.2l-8.5-4.6V7.4L12 2.8Z"/><path d="m8 12 2.5 2.5L16.5 8.5"/></svg>
    </div>
    <h1>DARKIOS <span>ADMIN</span></h1>
    <p>Administrator Sign In</p>
    <form onsubmit="loginAdmin(event)">
      <div class="field"><label>Username</label><input id="loginUser" autocomplete="username" required placeholder="Username"></div>
      <div class="field"><label>Password</label><input id="loginPass" type="password" autocomplete="current-password" required placeholder="Password"></div>
      <div id="loginError" class="login-error"></div>
      <button class="create login-submit">Sign in</button>
    </form>
  </div>
</div>

<div class="shell" id="adminApp" style="display:none">
  <aside class="rail" id="rail">
    <div class="logo">
      <svg viewBox="0 0 24 24"><path d="M12 2.8 20.5 7.4v9.2L12 21.2l-8.5-4.6V7.4L12 2.8Z"/><path d="m8 12 2.5 2.5L16.5 8.5"/></svg>
    </div>
    <button class="active" title="API Keys" data-view="api">
      <svg viewBox="0 0 24 24"><circle cx="8" cy="15.5" r="3.5"/><path d="m10.5 13 8-8 2 2-2 2 1.5 1.5-2 2-1.5-1.5-3 3"/></svg>
    </button>
    <button title="Key Generator" data-view="generator">
      <svg viewBox="0 0 24 24"><path d="M12 5v14M5 12h14"/></svg>
    </button>
    <button title="GitHub File Manager" data-view="files">
      <svg viewBox="0 0 24 24"><path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7Z"/></svg>
    </button>
    <button title="Banned Keys & HWIDs" data-view="banned">
      <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9"/><path d="m5.6 5.6 12.8 12.8"/></svg>
    </button>
    <button title="Settings" data-view="settings">
      <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09a1.65 1.65 0 0 0-1-1.51 1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09a1.65 1.65 0 0 0 1.51-1 1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.6.77 1.02 1.4 1.14H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1Z"/></svg>
    </button>
  </aside>

  <div class="main">
    <header class="topbar">
      <div class="top-left"><span class="dot"></span><span id="topTitle">API Keys</span></div>
      <div class="top-right">
        <button class="top-btn" onclick="pullFromServer(true)">Refresh</button>
        <button class="top-btn" onclick="logoutAdmin()">Sign out</button>
      </div>
    </header>

    <main class="content">
      <section class="view active" id="view-api">
        <div class="heading">
          <div>
            <h1>API Keys</h1>
            <p>Manage and monitor generated keys, HWID bindings, and real device telemetry</p>
          </div>
          <button class="create" onclick="openCreate()">＋ Create API Key</button>
        </div>

        <div class="cards">
          <div class="metric"><div class="label">Total Keys</div><strong id="mTotal">0</strong></div>
          <div class="metric"><div class="label">Active</div><strong id="mActive">0</strong></div>
          <div class="metric"><div class="label">Update Build</div><strong id="mUpdateVer">v1</strong></div>
          <div class="metric accent"><div class="label">Banned Keys & HWIDs</div><strong id="mBanned">0</strong></div>
        </div>

        <div class="table-panel">
          <div class="table-head">
            <div class="table-title"><span>API Key List</span> <span class="count" id="rowCount">0 keys</span></div>
            <div class="filters">
              <input id="search" placeholder="Search name or key..." oninput="renderRows()">
              <select id="statusFilter" onchange="renderRows()">
                <option value="">Status</option>
                <option value="Active">Active</option>
                <option value="Paused">Paused</option>
                <option value="Expired">Expired</option>
              </select>
              <select id="typeFilter" onchange="renderRows()">
                <option value="">Type</option>
                <option value="NORMAL">NORMAL</option>
                <option value="TESTER">TESTER</option>
              </select>
              <button class="reset" onclick="resetFilters()">Reset</button>
            </div>
          </div>
          <div class="table-wrap">
            <table class="table">
              <thead>
                <tr>
                  <th>NAME</th>
                  <th>KEY</th>
                  <th>TYPE</th>
                  <th>STATUS</th>
                  <th>HWID / DEVICES</th>
                  <th>TIME LEFT</th>
                  <th>CREATED</th>
                  <th>ACTIONS</th>
                </tr>
              </thead>
              <tbody id="rows"></tbody>
            </table>
          </div>
        </div>
      </section>

      <section class="view" id="view-generator">
        <div class="heading">
          <div>
            <h1>Key Generator</h1>
            <p>Format: DARKIOS-1MONTH-XXXXXXXXXXXXXXXX / DARKIOS-TESTER-1MONTH-XXXXXXXXXXXXXXXX</p>
          </div>
        </div>
        <div class="table-panel" style="padding:18px">
          <div class="formgrid">
            <div class="field"><label>Name (optional)</label><input id="genName" placeholder="Optional"></div>
            <div class="field"><label>Key type</label><select id="genType"><option value="NORMAL">NORMAL</option><option value="TESTER">TESTER</option></select></div>
            <div class="field"><label>Max HWIDs (Devices)</label><select id="genDevices"><option value="1">1</option><option value="2">2</option><option value="3">3</option><option value="5">5</option><option value="0">Unlimited</option></select></div>
            <div class="field"><label>Validity unit</label><select id="genDurationUnit" onchange="toggleGenDuration()"><option value="HOUR">Hours (1HOUR)</option><option value="DAY" selected>Days (1DAY)</option><option value="WEEK">Weeks (1WEEK)</option><option value="MONTH">Months (1MONTH)</option><option value="YEAR">Years (1YEAR)</option><option value="LIFETIME">Lifetime</option></select></div>
            <div class="field"><label>Duration amount</label><input id="genDurationValue" type="number" min="1" value="1"></div>
            <div class="field"><label>Key prefix</label><input id="genPrefix" value="DARKIOS"></div>
            <div class="field"><label>Custom key (exact value)</label><input id="genCustomKey" placeholder="Optional exact key"></div>
            <div class="field"><label>How many keys</label><input id="genCount" type="number" min="1" max="100" value="1"></div>
            <div class="field full"><label>Description (optional)</label><input id="genDesc" placeholder="Optional"></div>
          </div>
          <button class="create" style="margin-top:16px" onclick="generateKeys()">Generate API Key(s)</button>
          <div id="generated" style="margin-top:14px"></div>
        </div>
      </section>

      <section class="view" id="view-files">
        <div class="gh-box">
          <div class="gh-bar">
            <div class="gh-path" id="ghBreadcrumbs"></div>
            <span class="count" id="ghAllCount">0 files</span>
            <button type="button" class="top-btn" onclick="fetchAllRepoFiles(true)">Reload All</button>
          </div>
          <div class="gh-list" id="ghFileList"></div>
        </div>

        <div class="table-panel" style="padding:16px">
          <div class="formgrid">
            <div class="field"><label>File Path</label><input id="fmPath" placeholder="AntiBan.mm"></div>
            <div class="field"><label>5s Restart Notice</label><input id="fmNote" placeholder="AntiBan yeniləndi! Oyun 5 saniyəyə yenidən başladılır."></div>
            <div class="field full">
              <label>Content</label>
              <div class="content-meta-bar">
                <span>Active File: <strong id="fmActiveLabel">None</strong></span>
                <span id="fmStatsLabel">0 lines · 0 chars</span>
              </div>
              <textarea id="fmContent" oninput="updateContentStats()" placeholder="Click a file above to load its full latest code..."></textarea>
            </div>
          </div>
          <div class="modal-actions" style="justify-content:flex-start">
            <button type="button" class="secondary" onclick="commitCurrentFile()">Commit to GitHub</button>
            <button type="button" class="create" onclick="saveAndPushRestart()">Save & Push 5s Restart</button>
          </div>
        </div>
      </section>

      <section class="view" id="view-banned">
        <div class="heading">
          <div>
            <h1>Banned Keys & HWIDs</h1>
            <p>Blocked keys and globally banned device HWIDs (blocked across all keys)</p>
          </div>
          <button class="create" onclick="openBan()">＋ Ban key</button>
        </div>

        <div class="table-panel" style="margin-bottom:18px">
          <div class="table-head">
            <div class="table-title"><span>Banned Keys</span></div>
          </div>
          <div class="table-wrap">
            <table class="table">
              <thead><tr><th>KEY</th><th>REASON</th><th>DATE</th><th>ACTION</th></tr></thead>
              <tbody id="bannedRows"></tbody>
            </table>
          </div>
        </div>

        <div class="table-panel">
          <div class="table-head">
            <div class="table-title"><span>Globally Banned Device HWIDs</span></div>
          </div>
          <div class="table-wrap">
            <table class="table">
              <thead><tr><th>DEVICE NAME</th><th>HWID</th><th>REASON</th><th>DATE</th><th>ACTION</th></tr></thead>
              <tbody id="globalBannedDeviceRows"></tbody>
            </table>
          </div>
        </div>
      </section>

      <section class="view" id="view-settings">
        <div class="heading">
          <div>
            <h1>Settings</h1>
            <p>Theme switcher (Black + Red / White + Red), UPDATE switch, saved token, and backup</p>
          </div>
        </div>
        <div class="settings-grid">
          <div class="setting-card" style="border-color:var(--red-border)">
            <h3>Theme (Qara / Ağ + Qırmızı)</h3>
            <p>Ana rəngi Qara və ya Ağ seç; Qırmızı vurğu rəngi hər ikisində aktiv qalır.</p>
            <div class="theme-btn-group">
              <button type="button" id="btnThemeBlackRed" class="secondary" onclick="setThemeMode('black_red')">Qara + Qırmızı</button>
              <button type="button" id="btnThemeWhiteRed" class="secondary" onclick="setThemeMode('white_red')">Ağ + Qırmızı</button>
            </div>
            <div id="themeActiveBadge" class="update-badge">ACTIVE: QARA + QIRMIZI</div>
          </div>

          <div class="setting-card" style="border-color:var(--red-border)">
            <h3>UPDATE!!!</h3>
            <p id="updateDesc">When ON, pauses all active keys. When OFF, restores only keys paused by UPDATE!!! (manually paused keys stay paused).</p>
            <div class="switch-row">
              <span id="updateStatusText" style="font-size:12px;font-weight:800">OFF</span>
              <label class="switch">
                <input type="checkbox" id="updateToggle" onchange="toggleUpdateMode(this.checked)">
                <span class="slider"></span>
              </label>
            </div>
            <div id="updateBadgeWrap"></div>
          </div>

          <div class="setting-card">
            <h3>GitHub Token (Saved Permanently)</h3>
            <p id="ghTokenStatusText">Token saxlandıqdan sonra hər dəfə avtomatik istifadə olunur.</p>
            <button type="button" class="secondary" onclick="openTokenPrompt()">Update Saved Token</button>
            <button type="button" class="secondary danger" onclick="clearSavedGhToken()">Clear Token</button>
          </div>

          <div class="setting-card">
            <h3>Verify API Endpoint</h3>
            <p>Active verification endpoint linked with KeySystem.mm:</p>
            <div class="key-cell" style="width:100%">
              <button type="button" class="copy-icon-btn" title="Copy URL" onclick="copyTextValue('https://darkios.onrender.com/index.php?verify=1')"><?php echo '<svg viewBox="0 0 24 24"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>'; ?></button>
              <span class="keycode" style="overflow:hidden;text-overflow:ellipsis">https://darkios.onrender.com/index.php?verify=1</span>
            </div>
          </div>

          <div class="setting-card" style="grid-column:1/-1">
            <h3>Backup, Export & Reset</h3>
            <p>Export keys to TXT/JSON, import keys, or clear all keys manually.</p>
            <button class="secondary" onclick="exportTxt()">Download keys.txt</button>
            <button class="secondary" onclick="backupJson()">Download JSON</button>
            <label class="secondary" style="display:inline-block">Import TXT<input type="file" accept=".txt,text/plain" hidden onchange="importTxt(this.files[0]);this.value=''"></label>
            <label class="secondary" style="display:inline-block">Restore JSON<input type="file" accept=".json" hidden onchange="restoreJson(this.files[0])"></label>
            <button class="secondary danger" onclick="clearAllKeys()">Clear all keys</button>
          </div>
        </div>
      </section>
    </main>
  </div>
</div>

<div class="modal-bg" id="modalBg">
  <div class="modal">
    <div class="modal-top"><h2 id="modalTitle">Action</h2><button class="x" onclick="closeModal()">×</button></div>
    <div id="modalBody"></div>
  </div>
</div>
<div class="toast" id="toast"></div>

<script>
const $=s=>document.querySelector(s),uid=()=>Math.random().toString(36).slice(2,10)+Date.now().toString(36).slice(-4);
const RANDOM_TOKEN_LEN = 16;
const SERVER_INITIAL = <?php echo json_encode($initialStore, JSON_UNESCAPED_UNICODE); ?>;

function loadCachedArray(key){
  try{
    const raw=localStorage.getItem(key);
    const parsed=raw?JSON.parse(raw):null;
    return Array.isArray(parsed)?parsed:[];
  }catch{return [];}
}

let pendingDeletedIds=new Set();
try{
  const savedDel=JSON.parse(localStorage.getItem('darkios_deleted_ids_v1')||'[]');
  if(Array.isArray(savedDel))savedDel.forEach(x=>pendingDeletedIds.add(String(x).trim().toLowerCase()));
}catch{}

function saveDeletedIds(){
  try{localStorage.setItem('darkios_deleted_ids_v1',JSON.stringify(Array.from(pendingDeletedIds)));}catch{}
}

function markDeletedRecord(r){
  if(!r)return;
  if(r.id)pendingDeletedIds.add(String(r.id).trim().toLowerCase());
  if(r.key)pendingDeletedIds.add(String(r.key).trim().toLowerCase());
  saveDeletedIds();
}

function unmarkDeletedKey(k){
  if(!k)return;
  pendingDeletedIds.delete(String(k).trim().toLowerCase());
  saveDeletedIds();
}

function isRecordMarkedDeleted(r){
  if(!r)return false;
  const id=String(r.id||'').trim().toLowerCase();
  const key=String(r.key||'').trim().toLowerCase();
  return (id && pendingDeletedIds.has(id)) || (key && pendingDeletedIds.has(key));
}

function normalizeRecObj(r){
  return {
    ...r,
    updatedAt: typeof r.updatedAt === 'number' ? r.updatedAt : Date.now()
  };
}

function mergeRecordArrays(listA, listB){
  const map = new Map();
  const order = [];
  for(const raw of [...(Array.isArray(listA)?listA:[]), ...(Array.isArray(listB)?listB:[])]){
    if(!raw || !raw.key || isRecordMarkedDeleted(raw))continue;
    const k = String(raw.key).trim().toLowerCase();
    const item = normalizeRecObj(raw);
    if(!map.has(k)){
      map.set(k, item);
      order.push(k);
    }else{
      const prev = map.get(k);
      const winner = (item.updatedAt >= prev.updatedAt) ? item : prev;
      const loser  = (item.updatedAt >= prev.updatedAt) ? prev : item;
      const merged = {...loser, ...winner};
      if(!merged.startedAt && loser.startedAt)merged.startedAt = loser.startedAt;
      if(prev.status === 'Expired' || item.status === 'Expired')merged.status = 'Expired';
      merged.updatedAt = Math.max(prev.updatedAt||0, item.updatedAt||0);
      map.set(k, merged);
    }
  }
  return order.map(k => map.get(k));
}

const initSrvRecs = Array.isArray(SERVER_INITIAL.records) ? SERVER_INITIAL.records : [];
const initLocRecs = loadCachedArray('darkios_keys_v4');
let records = mergeRecordArrays(initSrvRecs, initLocRecs);

let banned = Array.isArray(SERVER_INITIAL.banned) && SERVER_INITIAL.banned.length ? SERVER_INITIAL.banned : loadCachedArray('darkios_banned_v4');
let globalBannedDevices = Array.isArray(SERVER_INITIAL.globalBannedDevices) && SERVER_INITIAL.globalBannedDevices.length ? SERVER_INITIAL.globalBannedDevices : loadCachedArray('darkios_global_banned_v4');
let deviceSessions = Array.isArray(SERVER_INITIAL.devices) && SERVER_INITIAL.devices.length ? SERVER_INITIAL.devices : loadCachedArray('darkios_devices_v4');
let filesList = Array.isArray(SERVER_INITIAL.files) && SERVER_INITIAL.files.length ? SERVER_INITIAL.files : loadCachedArray('darkios_files_v4');
let githubRepo = SERVER_INITIAL.githubRepo || '00lildark/aas';
let githubBranch = SERVER_INITIAL.githubBranch || 'main';
let updateVersion = typeof SERVER_INITIAL.updateVersion === 'number' ? SERVER_INITIAL.updateVersion : 1;
let lastRestartSignalAt = typeof SERVER_INITIAL.lastRestartSignalAt === 'number' ? SERVER_INITIAL.lastRestartSignalAt : 0;
let lastRestartReason = typeof SERVER_INITIAL.lastRestartReason === 'string' ? SERVER_INITIAL.lastRestartReason : '';
let updateModeOn = typeof SERVER_INITIAL.updateModeOn === 'boolean' ? SERVER_INITIAL.updateModeOn : false;
let themeMode = (localStorage.getItem('darkios_theme_mode') || SERVER_INITIAL.themeMode || 'black_red');

function readSavedToken(){
  try{
    return (localStorage.getItem('darkios_gh_token_v1') || sessionStorage.getItem('darkios_gh_token') || '').trim();
  }catch{
    return '';
  }
}

function saveTokenEverywhere(tok){
  const clean=(tok||'').trim();
  try{
    if(clean){
      localStorage.setItem('darkios_gh_token_v1',clean);
      sessionStorage.setItem('darkios_gh_token',clean);
    }else{
      localStorage.removeItem('darkios_gh_token_v1');
      sessionStorage.removeItem('darkios_gh_token');
    }
  }catch{}
}

let ghTokenValue=readSavedToken();
let ghUnlocked=!!ghTokenValue;
let allRepoBlobs=[];
let currentFolder='';
let activeFilePath='';

let isSyncingFromServer=false;
let isPushingToServer=false;
let queuedPush=false;

const viewTitles={
  api:'API Keys',
  generator:'Key Generator',
  files:'00lildark/aas',
  banned:'Banned Keys & HWIDs',
  settings:'Settings'
};

function updateTokenStatusUI(){
  const el=$('#ghTokenStatusText');
  if(!el)return;
  if(ghTokenValue){
    const tail=ghTokenValue.length>6?ghTokenValue.slice(-6):ghTokenValue;
    el.textContent=`Token yadda saxlanılıb (••••${tail}) — hər dəfə avtomatik istifadə olunur.`;
  }else{
    el.textContent='Token hələ daxil edilməyib. Bir dəfə daxil etsəniz, yadda saxlanılacaq.';
  }
}

function clearSavedGhToken(){
  ghTokenValue='';
  ghUnlocked=false;
  saveTokenEverywhere('');
  updateTokenStatusUI();
  notify('Token silindi');
}

function applyThemeUI(){
  const isWhite=themeMode==='white_red';
  document.body.classList.toggle('theme-white-red',isWhite);
  const bBlack=$('#btnThemeBlackRed');
  const bWhite=$('#btnThemeWhiteRed');
  const badge=$('#themeActiveBadge');
  if(bBlack)bBlack.classList.toggle('active-theme',!isWhite);
  if(bWhite)bWhite.classList.toggle('active-theme',isWhite);
  if(badge)badge.textContent=isWhite?'ACTIVE: AĞ + QIRMIZI':'ACTIVE: QARA + QIRMIZI';
}

function setThemeMode(mode){
  themeMode=(mode==='white_red')?'white_red':'black_red';
  localStorage.setItem('darkios_theme_mode',themeMode);
  applyThemeUI();
  persist(false);
  notify(themeMode==='white_red'?'Ağ + Qırmızı tema aktivdir':'Qara + Qırmızı tema aktivdir');
}

function saveLocalCache(){
  try{
    localStorage.setItem('darkios_keys_v4',JSON.stringify(records));
    localStorage.setItem('darkios_banned_v4',JSON.stringify(banned));
    localStorage.setItem('darkios_global_banned_v4',JSON.stringify(globalBannedDevices));
    localStorage.setItem('darkios_devices_v4',JSON.stringify(deviceSessions));
    localStorage.setItem('darkios_files_v4',JSON.stringify(filesList));
    localStorage.setItem('darkios_update_mode_v4',JSON.stringify(updateModeOn));
    localStorage.setItem('darkios_theme_mode',themeMode);
  }catch{}
}

async function pushToServer(clearAllConfirmed=false){
  if(isPushingToServer){
    queuedPush=true;
    return;
  }
  isPushingToServer=true;
  const deletedSnapshot=Array.from(pendingDeletedIds);
  const payloadRecords = clearAllConfirmed ? [] : mergeRecordArrays(records, loadCachedArray('darkios_keys_v4'));
  if(!clearAllConfirmed && payloadRecords.length > records.length){
    records = payloadRecords;
    saveLocalCache();
  }
  try{
    const res=await fetch('?sync=1',{
      method:'POST',
      headers:{'Content-Type':'application/json'},
      body:JSON.stringify({
        records: payloadRecords,
        banned,
        bannedExplicit: true,
        globalBannedDevices,
        globalBannedExplicit: true,
        devices: deviceSessions,
        files: filesList,
        githubRepo,
        githubBranch,
        updateVersion,
        lastRestartSignalAt,
        lastRestartReason,
        updateModeOn: !!updateModeOn,
        themeMode,
        deletedIds: deletedSnapshot,
        clearAllConfirmed: !!clearAllConfirmed
      })
    });
    if(res.ok){
      const json=await res.json();
      if(json&&json.status==='ok'&&json.data){
        deletedSnapshot.forEach(id=>pendingDeletedIds.delete(id));
        saveDeletedIds();
        isSyncingFromServer=true;
        const srvRecs=Array.isArray(json.data.records)?json.data.records:[];
        records = clearAllConfirmed ? [] : mergeRecordArrays(srvRecs, records);
        if(Array.isArray(json.data.banned))banned=json.data.banned;
        if(Array.isArray(json.data.globalBannedDevices))globalBannedDevices=json.data.globalBannedDevices;
        if(Array.isArray(json.data.devices))deviceSessions=json.data.devices;
        if(Array.isArray(json.data.files))filesList=json.data.files;
        if(typeof json.data.githubRepo==='string'&&json.data.githubRepo)githubRepo=json.data.githubRepo;
        if(typeof json.data.githubBranch==='string'&&json.data.githubBranch)githubBranch=json.data.githubBranch;
        if(typeof json.data.updateVersion==='number')updateVersion=Math.max(updateVersion, json.data.updateVersion);
        if(typeof json.data.lastRestartSignalAt==='number')lastRestartSignalAt=Math.max(lastRestartSignalAt, json.data.lastRestartSignalAt);
        if(typeof json.data.lastRestartReason==='string'&&json.data.lastRestartReason)lastRestartReason=json.data.lastRestartReason;
        if(typeof json.data.updateModeOn==='boolean')updateModeOn=json.data.updateModeOn;
        saveLocalCache();
        renderAll();
        isSyncingFromServer=false;
      }
    }
  }catch{
    isSyncingFromServer=false;
  }finally{
    isPushingToServer=false;
    if(queuedPush){
      queuedPush=false;
      pushToServer(false);
    }
  }
}

function persist(clearAllConfirmed=false){
  saveLocalCache();
  pushToServer(clearAllConfirmed);
}

async function pullFromServer(showToast=false){
  if(isPushingToServer || isSyncingFromServer)return;
  try{
    const res=await fetch('?sync=1&_='+Date.now(),{cache:'no-store'});
    if(!res.ok)return;
    const json=await res.json();
    if(json&&json.status==='ok'&&json.data){
      const srvRecords=Array.isArray(json.data.records)?json.data.records:[];
      const merged=mergeRecordArrays(srvRecords, records);
      const changedCount = merged.length !== records.length || srvRecords.length !== records.length;
      isSyncingFromServer=true;
      records=merged;
      if(Array.isArray(json.data.banned)&&json.data.banned.length>0)banned=json.data.banned;
      if(Array.isArray(json.data.globalBannedDevices)&&json.data.globalBannedDevices.length>0)globalBannedDevices=json.data.globalBannedDevices;
      if(Array.isArray(json.data.devices)&&json.data.devices.length>0)deviceSessions=json.data.devices;
      if(Array.isArray(json.data.files)&&json.data.files.length>0)filesList=json.data.files;
      if(typeof json.data.githubRepo==='string'&&json.data.githubRepo)githubRepo=json.data.githubRepo;
      if(typeof json.data.githubBranch==='string'&&json.data.githubBranch)githubBranch=json.data.githubBranch;
      if(typeof json.data.updateVersion==='number')updateVersion=Math.max(updateVersion, json.data.updateVersion);
      if(typeof json.data.lastRestartSignalAt==='number')lastRestartSignalAt=Math.max(lastRestartSignalAt, json.data.lastRestartSignalAt);
      if(typeof json.data.lastRestartReason==='string'&&json.data.lastRestartReason)lastRestartReason=json.data.lastRestartReason;
      if(typeof json.data.updateModeOn==='boolean')updateModeOn=json.data.updateModeOn;
      saveLocalCache();
      renderAll();
      isSyncingFromServer=false;
      if(changedCount && records.length > 0){
        await pushToServer(false);
      }
      if(showToast)notify('Synced');
    }
  }catch{
    isSyncingFromServer=false;
  }
}

function openTokenPrompt(){
  const saved=readSavedToken();
  modal('GitHub Token',`<form onsubmit="submitTokenPrompt(event)">
    <div class="field">
      <label>GitHub Token (bir dəfə yazılır, hər dəfə yadda qalır)</label>
      <input id="promptGhToken" type="password" required placeholder="ghp_..." value="${esc(saved)}">
    </div>
    <div class="modal-actions">
      <button type="button" class="secondary" onclick="closeModal()">Cancel</button>
      <button class="create">Save & Open</button>
    </div>
  </form>`);
}

function submitTokenPrompt(e){
  e.preventDefault();
  const tok=($('#promptGhToken').value||'').trim();
  if(!tok)return;
  ghTokenValue=tok;
  ghUnlocked=true;
  saveTokenEverywhere(tok);
  updateTokenStatusUI();
  closeModal();
  activateView('files');
  fetchAllRepoFiles(true);
}

function updateContentStats(){
  const txt=$('#fmContent') ? $('#fmContent').value : '';
  const lines=txt.length ? txt.split('\n').length : 0;
  const statsEl=$('#fmStatsLabel');
  if(statsEl)statsEl.textContent=`${lines} lines · ${txt.length} chars`;
}

function renderBreadcrumbs(){
  const box=$('#ghBreadcrumbs');
  if(!box)return;
  const parts=currentFolder ? currentFolder.split('/').filter(Boolean) : [];
  let html=`<button type="button" class="gh-crumb" onclick="setFolder('')">${esc(githubRepo)}</button>`;
  let acc='';
  for(const p of parts){
    acc = acc ? `${acc}/${p}` : p;
    const target=acc;
    html+=`<span>/</span><button type="button" class="gh-crumb" data-folder="${esc(target)}">${esc(p)}</button>`;
  }
  box.innerHTML=html;
  box.querySelectorAll('[data-folder]').forEach(btn=>{
    btn.addEventListener('click',()=>setFolder(btn.dataset.folder));
  });
}

function setFolder(folder){
  currentFolder=folder||'';
  renderGithubBrowser();
}

function renderGithubBrowser(){
  renderBreadcrumbs();
  const listEl=$('#ghFileList');
  const countEl=$('#ghAllCount');
  if(countEl)countEl.textContent=`${allRepoBlobs.length} files`;
  if(!listEl)return;

  const prefix = currentFolder ? currentFolder + '/' : '';
  const dirs=new Set();
  const files=[];

  for(const fullPath of allRepoBlobs){
    if(currentFolder && !fullPath.startsWith(prefix))continue;
    const rest = currentFolder ? fullPath.slice(prefix.length) : fullPath;
    if(!rest)continue;
    const slashIdx=rest.indexOf('/');
    if(slashIdx !== -1){
      const dName=rest.slice(0,slashIdx);
      dirs.add(currentFolder ? `${currentFolder}/${dName}` : dName);
    }else{
      files.push({name:rest, path:fullPath});
    }
  }

  let html='';
  if(currentFolder){
    const parent=currentFolder.includes('/') ? currentFolder.slice(0,currentFolder.lastIndexOf('/')) : '';
    html+=`<button type="button" class="gh-item dir" onclick="setFolder('${esc(parent)}')"><span class="gh-item-left">..</span><span class="gh-badge">DIR</span></button>`;
  }

  Array.from(dirs).sort().forEach(dPath=>{
    const label=dPath.split('/').pop();
    html+=`<button type="button" class="gh-item dir" data-dir="${esc(dPath)}"><span class="gh-item-left">${esc(label)}/</span><span class="gh-badge">FOLDER</span></button>`;
  });

  files.sort((a,b)=>a.name.localeCompare(b.name)).forEach(f=>{
    const selClass = (activeFilePath === f.path) ? ' selected' : '';
    html+=`<button type="button" class="gh-item${selClass}" data-file="${esc(f.path)}"><span class="gh-item-left">${esc(f.name)}</span><span class="gh-badge">FILE</span></button>`;
  });

  listEl.innerHTML = html || `<div class="blank">Empty</div>`;
  listEl.querySelectorAll('[data-dir]').forEach(btn=>{
    btn.addEventListener('click',()=>setFolder(btn.dataset.dir));
  });
  listEl.querySelectorAll('[data-file]').forEach(btn=>{
    btn.addEventListener('click',()=>openRepoFile(btn.dataset.file));
  });
}

async function fetchAllRepoFiles(showToast=false){
  try{
    ghTokenValue=readSavedToken();
    const headers={'Accept':'application/vnd.github+json'};
    if(ghTokenValue)headers['Authorization']=`Bearer ${ghTokenValue}`;
    const branchUrl=`https://api.github.com/repos/${githubRepo}/branches/${encodeURIComponent(githubBranch)}`;
    let treeSha=githubBranch;
    const brRes=await fetch(branchUrl,{headers,cache:'no-store'});
    if(brRes.ok){
      const brJson=await brRes.json();
      if(brJson&&brJson.commit&&brJson.commit.commit&&brJson.commit.commit.tree&&brJson.commit.commit.tree.sha){
        treeSha=brJson.commit.commit.tree.sha;
      }
    }
    const apiUrl=`https://api.github.com/repos/${githubRepo}/git/trees/${encodeURIComponent(treeSha)}?recursive=1`;
    const res=await fetch(apiUrl,{headers,cache:'no-store'});
    if(!res.ok){notify('Repo yüklənmədi');return;}
    const data=await res.json();
    allRepoBlobs=Array.isArray(data.tree)?data.tree.filter(x=>x.type==='blob').map(x=>x.path):[];
    renderGithubBrowser();
    if(showToast)notify(`${allRepoBlobs.length} fayl`);
  }catch{
    notify('Xəta');
  }
}

async function openRepoFile(path){
  activeFilePath=path;
  $('#fmPath').value=path;
  const activeLbl=$('#fmActiveLabel');
  if(activeLbl)activeLbl.textContent=path;
  renderGithubBrowser();

  try{
    ghTokenValue=readSavedToken();
    const headers={'Accept':'application/vnd.github+json'};
    if(ghTokenValue)headers['Authorization']=`Bearer ${ghTokenValue}`;
    const url=`https://api.github.com/repos/${githubRepo}/contents/${encodeURIComponent(path)}?ref=${encodeURIComponent(githubBranch)}&_=${Date.now()}`;
    const res=await fetch(url,{headers,cache:'no-store'});
    if(res.ok){
      const j=await res.json();
      if(typeof j.content==='string'){
        const bin=atob(j.content.replace(/\n/g,''));
        const bytes=new Uint8Array(bin.length);
        for(let i=0;i<bin.length;i++)bytes[i]=bin.charCodeAt(i);
        $('#fmContent').value=new TextDecoder().decode(bytes);
        updateContentStats();
        notify(path);
        return;
      }
      if(j.download_url){
        const dlRes=await fetch(`${j.download_url}?_=${Date.now()}`,{cache:'no-store'});
        if(dlRes.ok){
          $('#fmContent').value=await dlRes.text();
          updateContentStats();
          notify(path);
          return;
        }
      }
    }
    const rawRes=await fetch(`https://raw.githubusercontent.com/${githubRepo}/${encodeURIComponent(githubBranch)}/${path}?_=${Date.now()}`,{cache:'no-store'});
    if(rawRes.ok){
      $('#fmContent').value=await rawRes.text();
      updateContentStats();
      notify(path);
    }else{
      notify('Oxunmadı');
    }
  }catch{
    notify('Oxunmadı');
  }
}

async function commitCurrentFile(){
  const path=($('#fmPath').value||'').trim().replace(/^\/+/,'');
  if(!path){notify('Fayl seç');return;}
  ghTokenValue=readSavedToken();
  if(!ghTokenValue){openTokenPrompt();return;}
  const contentStr=$('#fmContent').value||'';
  try{
    const headers={
      'Authorization':`Bearer ${ghTokenValue}`,
      'Accept':'application/vnd.github+json',
      'Content-Type':'application/json'
    };
    const metaUrl=`https://api.github.com/repos/${githubRepo}/contents/${encodeURIComponent(path)}?ref=${encodeURIComponent(githubBranch)}`;
    let sha='';
    const headRes=await fetch(metaUrl,{headers,cache:'no-store'});
    if(headRes.ok){
      const headJson=await headRes.json();
      sha=headJson.sha||'';
    }
    const utf8Bytes=new TextEncoder().encode(contentStr);
    let bin='';
    for(let i=0;i<utf8Bytes.length;i++)bin+=String.fromCharCode(utf8Bytes[i]);
    const body={message:`Update ${path}`,content:btoa(bin),branch:githubBranch};
    if(sha)body.sha=sha;

    const putRes=await fetch(`https://api.github.com/repos/${githubRepo}/contents/${encodeURIComponent(path)}`,{
      method:'PUT',
      headers,
      body:JSON.stringify(body)
    });
    if(putRes.ok){
      activeFilePath=path;
      const activeLbl=$('#fmActiveLabel');
      if(activeLbl)activeLbl.textContent=path;
      updateContentStats();
      notify('Commit edildi');
      await fetchAllRepoFiles(false);
    }else{
      notify('Commit xətası');
    }
  }catch{
    notify('Commit xətası');
  }
}

function saveAndPushRestart(){
  const filePath=($('#fmPath').value||'AntiBan.mm').trim()||'AntiBan.mm';
  const note=($('#fmNote').value||'').trim()||'AntiBan yeniləndi! Oyun 5 saniyəyə yenidən başladılır.';
  const content=$('#fmContent').value||'';

  updateVersion = (Number(updateVersion)||1) + 1;
  lastRestartSignalAt = Math.floor(Date.now()/1000);
  lastRestartReason = note;

  filesList.unshift({
    id:uid(),
    name:filePath.split('/').pop()||filePath,
    path:filePath,
    version:updateVersion,
    note,
    content,
    updatedAt:new Date().toISOString().slice(0,16).replace('T',' ')
  });

  persist(false);
  renderRows();
  notify(`5s restart göndərildi (v${updateVersion})`);
}

function notify(msg){
  let el=$('#toast');el.textContent=msg;el.classList.add('show');
  setTimeout(()=>el.classList.remove('show'),2200);
}
function esc(s){return String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))}
const COPY_ICON_SVG='<svg viewBox="0 0 24 24"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>';
function copyTextValue(val){
  const text=String(val??'');
  if(!text)return;
  if(navigator.clipboard&&window.isSecureContext){
    navigator.clipboard.writeText(text).then(()=>notify('Copied')).catch(()=>fallbackCopyText(text));
  }else{
    fallbackCopyText(text);
  }
}
function fallbackCopyText(text){
  const ta=document.createElement('textarea');
  ta.value=text;
  ta.style.position='fixed';
  ta.style.opacity='0';
  document.body.appendChild(ta);
  ta.focus();
  ta.select();
  try{document.execCommand('copy');notify('Copied')}catch{}
  document.body.removeChild(ta);
}

function activateView(v){
  document.querySelectorAll('.view').forEach(x=>x.classList.remove('active'));
  $('#view-'+v).classList.add('active');
  document.querySelectorAll('.rail button').forEach(x=>x.classList.toggle('active',x.dataset.view===v));
  $('#topTitle').textContent=viewTitles[v]||'API Keys';
  renderAll();
}

function go(v){
  ghTokenValue=readSavedToken();
  ghUnlocked=!!ghTokenValue;
  if(v==='files' && !ghUnlocked){
    openTokenPrompt();
    return;
  }
  activateView(v);
  if(v==='files'){
    fetchAllRepoFiles(false);
  }
}
$('#rail').addEventListener('click',e=>{let b=e.target.closest('button[data-view]');if(b)go(b.dataset.view)});

function loginAdmin(e){
  e.preventDefault();
  if($('#loginUser').value==='dark'&&$('#loginPass').value==='wear5555'){
    sessionStorage.setItem('darkios_auth','1');
    localStorage.setItem('darkios_auth_v1','1');
    $('#loginScreen').style.display='none';
    $('#adminApp').style.display='flex';
    $('#loginError').textContent='';
    pullFromServer(false);
    notify('Signed in');
  }else{
    $('#loginError').textContent='Invalid username or password';
  }
}
function logoutAdmin(){
  sessionStorage.removeItem('darkios_auth');
  localStorage.removeItem('darkios_auth_v1');
  $('#adminApp').style.display='none';
  $('#loginScreen').style.display='grid';
  $('#loginPass').value='';
}

function durationToMs(unit,val){
  if(unit==='LIFETIME')return null;
  let n=Math.max(1,+val||1);
  if(unit==='HOUR')return n*3600000;
  if(unit==='DAY')return n*86400000;
  if(unit==='WEEK')return n*604800000;
  if(unit==='MONTH')return n*2592000000;
  if(unit==='YEAR')return n*31536000000;
  return n*86400000;
}

function buildDurationSegment(unit,val){
  if(unit==='LIFETIME')return 'LIFETIME';
  const n=Math.max(1,+val||1);
  const singular={HOUR:'HOUR',DAY:'DAY',WEEK:'WEEK',MONTH:'MONTH',YEAR:'YEAR'}[unit]||'DAY';
  const plural={HOUR:'HOURS',DAY:'DAYS',WEEK:'WEEKS',MONTH:'MONTHS',YEAR:'YEARS'}[unit]||'DAYS';
  return `${n}${n===1?singular:plural}`;
}

function randomAlphaNum(len=RANDOM_TOKEN_LEN){
  const chars='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  let out='';
  const bytes=new Uint8Array(len);
  crypto.getRandomValues(bytes);
  for(let i=0;i<len;i++)out+=chars[bytes[i]%chars.length];
  return out;
}

function buildKeyValue({type,prefix,unit,val,customKey}){
  const ck=(customKey||'').trim();
  if(ck)return ck;
  const p=((prefix||'DARKIOS').trim()||'DARKIOS').toUpperCase();
  const dur=buildDurationSegment(unit,val);
  const token=randomAlphaNum(RANDOM_TOKEN_LEN);
  return type==='TESTER'
    ? `${p}-TESTER-${dur}-${token}`
    : `${p}-${dur}-${token}`;
}

function checkStates(){
  let changed=false;
  const now=Date.now();
  records.forEach(r=>{
    if(!r || !r.key)return;
    if(r.pauseType==='temp' && r.pauseUntil && r.pauseUntil<=now){
      r.pauseType=null;
      r.pauseUntil=null;
      r.status='Active';
      r.updatedAt=now;
      changed=true;
    }
    if(r.startedAt && r.durationMs && r.status==='Active'){
      if((r.startedAt+r.durationMs)<=now){
        r.status='Expired';
        r.updatedAt=now;
        changed=true;
      }
    }
  });
  if(changed)saveLocalCache();
}

function timeLeftText(r){
  if(!r.durationMs)return 'LIFETIME';
  if(!r.startedAt)return 'Waiting Device';
  const rem=(r.startedAt+r.durationMs)-Date.now();
  if(rem<=0)return 'Expired';
  let s=Math.floor(rem/1000);
  let d=Math.floor(s/86400);s%=86400;
  let h=Math.floor(s/3600);s%=3600;
  let m=Math.floor(s/60);s%=60;
  return `${d}d ${h}h ${m}m ${s}s`;
}

function statusBadgeText(r){
  if(r.status==='Paused'){
    if(r.pauseType==='update')return 'Paused (UPDATE!!!)';
    if(r.pauseType==='temp')return 'Paused (Temp)';
    return 'Paused (Manual)';
  }
  if(r.status==='Expired')return 'Expired';
  return 'Active';
}

function renderRows(){
  checkStates();
  let q=$('#search').value.toLowerCase(),st=$('#statusFilter').value,ty=$('#typeFilter').value;
  let arr=records.filter(r=>r&&r.key&&(!q||(r.name||'').toLowerCase().includes(q)||r.key.toLowerCase().includes(q))&&(!st||r.status===st)&&(!ty||r.type===ty));
  $('#rowCount').textContent=arr.length+' keys';
  $('#rows').innerHTML=arr.map(r=>{
    let active=deviceSessions.filter(d=>d.keyId===r.id&&d.status==='Active').length;
    let limit=r.deviceLimit===0?'∞':(r.deviceLimit||1);
    let cls=r.status==='Active'?'active':(r.status==='Paused'||r.status==='Expired'?'paused':'');
    return `<tr>
      <td><div class="name">${esc(r.name||'Key')}</div><div class="desc">${esc(r.description||'—')}</div></td>
      <td><div class="key-cell"><button type="button" class="copy-icon-btn" title="Copy" onclick="copyKey('${r.id}')">${COPY_ICON_SVG}</button><span class="keycode">${esc(r.key)}</span></div></td>
      <td><span class="type">${esc(r.type||'NORMAL')}</span></td>
      <td><span class="status ${cls}">${esc(statusBadgeText(r))}</span></td>
      <td><button type="button" class="dev-pill" onclick="openDevicesInfoModal('${r.id}')">${active} / ${limit} · HWID & Info</button></td>
      <td>${esc(timeLeftText(r))}</td>
      <td>${esc(r.created||'')}</td>
      <td><button class="dots" onclick="rowMenu('${r.id}')">⋮</button></td>
    </tr>`;
  }).join('')||`<tr><td colspan="8" class="blank">No keys yet. Click "+ Create API Key" to create one.</td></tr>`;

  $('#mTotal').textContent=records.length;
  $('#mActive').textContent=records.filter(r=>r.status==='Active').length;
  $('#mUpdateVer').textContent='v'+(updateVersion||1);
  $('#mBanned').textContent=(banned.length + globalBannedDevices.length);
}

function renderUpdateUI(){
  $('#updateToggle').checked=!!updateModeOn;
  $('#updateStatusText').textContent=updateModeOn?'ON':'OFF';
  $('#updateStatusText').style.color=updateModeOn?'var(--red)':'var(--text)';
  $('#updateDesc').textContent=updateModeOn
    ?'UPDATE!!! is ON: active keys are paused with reason UPDATE!!!'
    :'When ON, pauses all active keys. When OFF, restores only keys paused by UPDATE!!! (manually paused keys stay paused).';
  const countUpdatePaused=records.filter(r=>r.status==='Paused'&&r.pauseType==='update').length;
  $('#updateBadgeWrap').innerHTML=updateModeOn
    ?`<div class="update-badge">UPDATE!!! ACTIVE · ${countUpdatePaused} key(s) paused</div>`
    :'';
}

function toggleUpdateMode(checked){
  const now=Date.now();
  if(checked){
    updateModeOn=true;
    let pausedCount=0;
    records.forEach(r=>{
      if(r.status==='Active'){
        r.status='Paused';
        r.pauseType='update';
        r.pauseUntil=null;
        r.updatedAt=now;
        pausedCount++;
      }
    });
    persist(false);renderAll();
    notify(`UPDATE!!! ON (${pausedCount} paused)`);
  }else{
    updateModeOn=false;
    let restoredCount=0;
    records.forEach(r=>{
      if(r.status==='Paused'&&r.pauseType==='update'){
        r.pauseType=null;
        r.pauseUntil=null;
        r.status=(r.startedAt&&r.durationMs&&(r.startedAt+r.durationMs<=now))?'Expired':'Active';
        r.updatedAt=now;
        restoredCount++;
      }
    });
    persist(false);renderAll();
    notify(`UPDATE!!! OFF (${restoredCount} restored)`);
  }
}

function resetFilters(){$('#search').value='';$('#statusFilter').value='';$('#typeFilter').value='';renderRows()}
function modal(title,body){$('#modalTitle').textContent=title;$('#modalBody').innerHTML=body;$('#modalBg').classList.add('open')}
function closeModal(){$('#modalBg').classList.remove('open')}

function showActionInfo(topic){
  const infos={
    addTime:{
      title:'Add Custom Time (+)',
      text:'Adds the specified minutes, hours, or days to the selected key duration. If the key is expired, adding time reactivates it.'
    },
    subTime:{
      title:'Remove Custom Time (-)',
      text:'Subtracts the specified minutes, hours, or days from the key duration. If remaining time reaches zero, the key switches to Expired.'
    },
    addDevice:{
      title:'Add HWID / Device Limit (+)',
      text:'Increases the maximum number of unique device HWIDs allowed to connect to this key.'
    },
    subDevice:{
      title:'Remove HWID / Device Limit (-)',
      text:'Decreases the maximum device HWID limit for this key (minimum limit is 1).'
    }
  };
  const info=infos[topic]||{title:'Info',text:'Action details.'};
  modal(info.title,`<p class="footnote" style="font-size:12px;color:var(--text);margin-top:0">${esc(info.text)}</p>
    <div class="modal-actions"><button class="create" onclick="closeModal()">OK</button></div>`);
}

function openCreate(){
  modal('Create API Key',`<form onsubmit="createRecord(event)">
    <div class="formgrid">
      <div class="field"><label>Name (optional)</label><input id="newName" placeholder="Optional"></div>
      <div class="field"><label>Key type</label><select id="newType"><option value="NORMAL">NORMAL</option><option value="TESTER">TESTER</option></select></div>
      <div class="field"><label>Max HWIDs (Devices)</label><select id="newDeviceLimit"><option value="1">1</option><option value="2">2</option><option value="3">3</option><option value="5">5</option><option value="0">Unlimited</option></select></div>
      <div class="field"><label>Validity unit</label><select id="newDurationUnit" onchange="toggleModalDuration()"><option value="HOUR">Hours (1HOUR)</option><option value="DAY" selected>Days (1DAY)</option><option value="WEEK">Weeks (1WEEK)</option><option value="MONTH">Months (1MONTH)</option><option value="YEAR">Years (1YEAR)</option><option value="LIFETIME">Lifetime</option></select></div>
      <div class="field"><label>Duration amount</label><input id="newDurationValue" type="number" min="1" value="1"></div>
      <div class="field"><label>Key prefix</label><input id="newPrefix" value="DARKIOS"></div>
      <div class="field full"><label>Custom key (exact value)</label><input id="newCustomKey" placeholder="Optional exact key"></div>
      <div class="field full"><label>Description (optional)</label><input id="newDesc" placeholder="Optional"></div>
    </div>
    <p class="footnote">Countdown starts only when the first device HWID connects.</p>
    <div class="modal-actions">
      <button type="button" class="secondary" onclick="closeModal()">Cancel</button>
      <button class="create">Create API Key</button>
    </div>
  </form>`);
}
function toggleModalDuration(){
  const life=$('#newDurationUnit').value==='LIFETIME';
  $('#newDurationValue').disabled=life;$('#newDurationValue').style.opacity=life?'.4':'1';
}
function toggleGenDuration(){
  const life=$('#genDurationUnit').value==='LIFETIME';
  $('#genDurationValue').disabled=life;$('#genDurationValue').style.opacity=life?'.4':'1';
}

function createRecord(e){
  e.preventDefault();
  const type=$('#newType').value;
  const unit=$('#newDurationUnit').value;
  const val=$('#newDurationValue').value;
  const prefix=$('#newPrefix').value;
  const customKey=$('#newCustomKey').value;
  const name=($('#newName').value||'').trim()||'Key';
  const desc=($('#newDesc').value||'').trim()||'—';
  const durationMs=durationToMs(unit,val);
  const keyVal=buildKeyValue({type,prefix,unit,val,customKey});
  unmarkDeletedKey(keyVal);

  const r={
    id:uid(),
    name,
    description:desc,
    type,
    status:updateModeOn?'Paused':'Active',
    pauseType:updateModeOn?'update':null,
    pauseUntil:null,
    deviceLimit:+($('#newDeviceLimit').value||1),
    created:new Date().toISOString().slice(0,16).replace('T',' '),
    key:keyVal,
    durationMs,
    startedAt:null,
    bannedDevices:[],
    updatedAt:Date.now()
  };
  records.unshift(r);persist(false);closeModal();renderAll();notify('Key created');
  modal('Key Created',`<div class="key-cell" style="width:100%"><button type="button" class="copy-icon-btn" style="width:36px;height:36px;flex:0 0 36px" title="Copy" onclick="copyTextValue($('#createdKey').value)">${COPY_ICON_SVG}</button><input style="width:100%;background:var(--code-bg);color:var(--text);border:1px solid var(--line);padding:10px;border-radius:7px;font-family:'JetBrains Mono',monospace" id="createdKey" value="${esc(r.key)}" readonly></div>
    <div class="modal-actions">
      <button class="secondary" onclick="copyTextValue($('#createdKey').value)">Copy</button>
      <button class="create" onclick="closeModal()">Done</button>
    </div>`);
}

function buildDeviceTelemetryGrid(d){
  const info = (d && typeof d.info === 'object' && d.info) ? d.info : {};
  const rows = [
    ['1. Cihaz Adı', info.deviceName || d.deviceName || 'iOS Device'],
    ['2. Cihaz Modeli', info.deviceModel || 'Unknown iOS'],
    ['3. İnternet Bilgisi', info.networkInfo || 'Network'],
    ['4. IP Ünvanı', info.ip || d.ip || '—'],
    ['5. iOS Sürümü', info.iosVersion || 'iOS'],
    ['6. Sistem Adı', info.systemName || 'iOS'],
    ['7. Batareya Səviyyəsi', info.batteryLevel || 'N/A'],
    ['8. Batareya Halı', info.batteryState || 'Unknown'],
    ['9. iCloud Halı/Adı', info.icloudName || 'Not Available'],
    ['10. HWID / Session', d.hwid || d.sessionId || 'N/A'],
    ['11. Ekran / Scale', info.screenRes || 'N/A'],
    ['12. Dil / Region', info.localeInfo || 'N/A'],
    ['13. Saat Qurşağı', info.timezoneInfo || 'N/A'],
    ['14. Boş Yaddaş', info.freeStorage || 'N/A'],
    ['15. Bundle ID', info.bundleId || 'com.tencent.ig'],
    ['16. Son Aktivlik', info.lastSeen || d.at || '—']
  ];
  return `<div class="info-grid">${rows.map(([k,v])=>`
    <div class="info-item"><span>${esc(k)}:</span><span>${esc(v)}</span></div>
  `).join('')}</div>`;
}

function openDevicesInfoModal(keyId){
  const r=records.find(x=>x.id===keyId);if(!r)return;
  const devs=deviceSessions.filter(d=>d.keyId===keyId&&d.status==='Active');
  const keyBans=Array.isArray(r.bannedDevices)?r.bannedDevices:[];

  const devHtml=devs.length
    ? devs.map(d=>{
      const devHwid=d.hwid||d.sessionId||'N/A';
      return `
      <div class="dev-card">
        <div class="dev-card-head">
          <div>
            <div class="dev-card-name">${esc(d.deviceName||'iOS Device')}</div>
            <div class="dev-card-hwid">
              <span>HWID: ${esc(devHwid)}</span>
              <button type="button" class="copy-icon-btn" style="width:20px;height:20px" title="Copy HWID" onclick="copyTextValue(${JSON.stringify(devHwid)})">${COPY_ICON_SVG}</button>
            </div>
          </div>
        </div>
        ${buildDeviceTelemetryGrid(d)}
        <div class="dev-card-actions">
          <button type="button" class="mini-btn" onclick="kickDeviceFromKey('${keyId}','${d.id}')">Kick Device</button>
          <button type="button" class="mini-btn warn" onclick="banDeviceFromThisKey('${keyId}','${d.id}')">Ban HWID (This Key)</button>
          <button type="button" class="mini-btn danger" onclick="banDeviceGlobally('${keyId}','${d.id}')">Global HWID Ban</button>
        </div>
      </div>`;
    }).join('')
    : `<div class="blank" style="padding:20px">No devices connected to this key yet.</div>`;

  const keyBansHtml=keyBans.length
    ? `<div style="margin-top:14px">
        <div style="font-size:11px;color:var(--muted);margin-bottom:6px">Banned HWIDs for this key:</div>
        ${keyBans.map((kb,idx)=>`
          <div class="dev-card" style="margin-bottom:6px">
            <div class="dev-card-head">
              <div>
                <div class="dev-card-name" style="color:var(--red)">${esc(kb.deviceName||'iOS Device')}</div>
                <div class="dev-card-hwid"><span>HWID: ${esc(kb.hwid||kb.sessionId||'N/A')}</span></div>
              </div>
              <button type="button" class="mini-btn" onclick="unbanDeviceFromThisKey('${keyId}',${idx})">Unban HWID</button>
            </div>
          </div>`).join('')}
       </div>`
    : '';

  modal('Key Reset · Connected Devices & 16 Device Infos',`
    <div class="clean-meta">
      <div><strong>${esc(r.key)}</strong></div>
      <div>Active HWIDs: <span>${devs.length} / ${r.deviceLimit===0?'Unlimited':(r.deviceLimit||1)}</span></div>
    </div>
    <div class="clean-list">${devHtml}</div>
    ${keyBansHtml}
    <div class="modal-actions">
      <button type="button" class="secondary danger" onclick="resetKeyDevices('${keyId}')">Reset Key (Unbind All HWIDs)</button>
      <button type="button" class="create" onclick="closeModal()">Close</button>
    </div>
  `);
}

function kickDeviceFromKey(keyId,devId){
  deviceSessions=deviceSessions.filter(d=>d.id!==devId);
  persist(false);renderAll();openDevicesInfoModal(keyId);notify('Device kicked from key');
}

function banDeviceFromThisKey(keyId,devId){
  const r=records.find(x=>x.id===keyId);
  const d=deviceSessions.find(x=>x.id===devId);
  if(!r||!d)return;
  if(!Array.isArray(r.bannedDevices))r.bannedDevices=[];
  const hwidVal=d.hwid||d.sessionId||'';
  r.bannedDevices.unshift({
    hwid:hwidVal,
    sessionId:hwidVal,
    deviceName:d.deviceName||'iOS Device',
    date:new Date().toLocaleString()
  });
  r.updatedAt=Date.now();
  deviceSessions=deviceSessions.filter(x=>x.id!==devId);
  persist(false);renderAll();openDevicesInfoModal(keyId);notify('HWID banned from this key');
}

function unbanDeviceFromThisKey(keyId,idx){
  const r=records.find(x=>x.id===keyId);
  if(!r||!Array.isArray(r.bannedDevices))return;
  r.bannedDevices.splice(idx,1);
  r.updatedAt=Date.now();
  persist(false);renderAll();openDevicesInfoModal(keyId);notify('Key HWID ban removed');
}

function banDeviceGlobally(keyId,devId){
  const d=deviceSessions.find(x=>x.id===devId);
  if(!d)return;
  const hwidVal=d.hwid||d.sessionId||'';
  globalBannedDevices.unshift({
    id:uid(),
    hwid:hwidVal,
    sessionId:hwidVal,
    deviceName:d.deviceName||'iOS Device',
    reason:'Global HWID Ban (All Keys)',
    date:new Date().toLocaleString()
  });
  deviceSessions=deviceSessions.filter(x=>(x.hwid||x.sessionId)!==hwidVal);
  persist(false);renderAll();openDevicesInfoModal(keyId);notify('HWID globally banned');
}

function resetKeyDevices(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  deviceSessions=deviceSessions.filter(d=>d.keyId!==id);
  r.startedAt=null;
  if(r.status==='Expired')r.status='Active';
  r.updatedAt=Date.now();
  persist(false);renderAll();closeModal();notify('Key reset & all HWIDs unbound');
}

function rowMenu(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  const limitText=r.deviceLimit===0?'Unlimited':(r.deviceLimit||1);
  const devCount=deviceSessions.filter(d=>d.keyId===r.id&&d.status==='Active').length;
  modal('Key Actions',`
    <div class="clean-meta">
      <div><strong>${esc(r.key)}</strong></div>
      <div>Status: <span>${esc(statusBadgeText(r))}</span> · HWIDs: <span>${devCount}/${esc(limitText)}</span> · Time: <span>${esc(timeLeftText(r))}</span></div>
    </div>

    <div class="clean-list">
      <button class="clean-btn" onclick="copyKey('${id}')"><span>Copy Key</span><span>Copy</span></button>
      <button class="clean-btn" onclick="openDevicesInfoModal('${id}')"><span>Reset Key · Devices & 16 Device Infos</span><span>${devCount}</span></button>
      <button class="clean-btn" onclick="resetKeyDevices('${id}')"><span>Reset Key (Unbind All HWIDs)</span><span>Reset</span></button>

      <div class="clean-row">
        <button class="clean-btn" onclick="customTimeModal('${id}','add')"><span>+ Add Custom Time</span><span>Custom</span></button>
        <button class="info-btn" title="Info" onclick="showActionInfo('addTime')">i</button>
      </div>

      <div class="clean-row">
        <button class="clean-btn" onclick="customTimeModal('${id}','sub')"><span>- Remove Custom Time</span><span>Custom</span></button>
        <button class="info-btn" title="Info" onclick="showActionInfo('subTime')">i</button>
      </div>

      <div class="clean-row">
        <button class="clean-btn" onclick="customDeviceModal('${id}','add')"><span>+ Add Custom HWID Limit</span><span>Custom</span></button>
        <button class="info-btn" title="Info" onclick="showActionInfo('addDevice')">i</button>
      </div>

      <div class="clean-row">
        <button class="clean-btn" onclick="customDeviceModal('${id}','sub')"><span>- Remove Custom HWID Limit</span><span>Custom</span></button>
        <button class="info-btn" title="Info" onclick="showActionInfo('subDevice')">i</button>
      </div>

      ${r.status==='Paused'
        ? `<button class="clean-btn" onclick="resumeKey('${id}')"><span>Resume Key</span><span>Active</span></button>`
        : `<button class="clean-btn" onclick="pauseIndefinite('${id}')"><span>Pause Key (Manual)</span><span>Stop</span></button>
           <button class="clean-btn" onclick="pauseTimedModal('${id}')"><span>Pause Key (Timed)</span><span>Timer</span></button>`
      }

      <button class="clean-btn danger" onclick="banRecord('${id}')"><span>Ban Key</span><span>Ban</span></button>
      <button class="clean-btn danger" onclick="deleteRecord('${id}')"><span>Delete Key</span><span>Delete</span></button>
    </div>
  `);
}

function copyKey(id){const r=records.find(x=>x.id===id);if(r)copyTextValue(r.key)}
function copyBannedKey(id){const b=banned.find(x=>x.id===id);if(b)copyTextValue(b.key)}

function customDeviceModal(id,mode){
  const r=records.find(x=>x.id===id);if(!r)return;
  modal(mode==='add'?'+ Add Custom HWID Limit':'- Remove Custom HWID Limit',`
    <div class="field">
      <label>Custom HWID count</label>
      <input id="customDevAmt" type="number" min="1" value="1">
    </div>
    <div class="modal-actions">
      <button class="secondary" onclick="rowMenu('${id}')">Back</button>
      <button class="create" onclick="applyCustomDevice('${id}','${mode}')">Apply</button>
    </div>
  `);
}

function applyCustomDevice(id,mode){
  const r=records.find(x=>x.id===id);if(!r)return;
  const amt=Math.max(1,+$('#customDevAmt').value||1);
  const cur=r.deviceLimit===0?1:(r.deviceLimit||1);
  r.deviceLimit=mode==='add'?(cur+amt):Math.max(1,cur-amt);
  r.updatedAt=Date.now();
  persist(false);renderAll();rowMenu(id);notify(`HWID Limit: ${r.deviceLimit}`);
}

function customTimeModal(id,mode){
  const r=records.find(x=>x.id===id);if(!r)return;
  modal(mode==='add'?'+ Add Custom Time':'- Remove Custom Time',`
    <div class="formgrid">
      <div class="field"><label>Custom amount</label><input id="adjAmt" type="number" min="1" value="1"></div>
      <div class="field"><label>Unit</label><select id="adjUnit"><option value="m">Minutes</option><option value="h" selected>Hours</option><option value="D">Days</option></select></div>
    </div>
    <div class="modal-actions">
      <button class="secondary" onclick="rowMenu('${id}')">Back</button>
      <button class="create" onclick="applyTimeAdjust('${id}','${mode}')">Apply</button>
    </div>
  `);
}

function applyTimeAdjust(id,mode){
  const r=records.find(x=>x.id===id);if(!r)return;
  const amt=Math.max(1,+$('#adjAmt').value||1);
  const unit=$('#adjUnit').value;
  const delta=amt*(unit==='m'?60000:unit==='h'?3600000:86400000);
  if(!r.durationMs){
    if(mode==='add'){
      r.startedAt=r.startedAt||Date.now();
      r.durationMs=delta;
    }
  }else{
    if(mode==='add'){
      r.durationMs+=delta;
      if(r.status==='Expired'&&(r.startedAt||Date.now())+r.durationMs>Date.now()){
        r.status='Active';
      }
    }else{
      r.durationMs=Math.max(0,r.durationMs-delta);
      if(r.startedAt&&(r.startedAt+r.durationMs)<=Date.now()){
        r.status='Expired';
      }
    }
  }
  r.updatedAt=Date.now();
  persist(false);renderAll();rowMenu(id);notify('Time updated');
}

function pauseIndefinite(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  r.status='Paused';
  r.pauseType='manual';
  r.pauseUntil=null;
  r.updatedAt=Date.now();
  persist(false);renderAll();closeModal();notify('Key paused');
}

function pauseTimedModal(id){
  modal('Pause Key (Timed)',`
    <div class="formgrid">
      <div class="field"><label>Amount</label><input id="pAmt" type="number" min="1" value="1"></div>
      <div class="field"><label>Unit</label><select id="pUnit"><option value="m">Minutes</option><option value="h" selected>Hours</option><option value="D">Days</option></select></div>
    </div>
    <div class="modal-actions">
      <button class="secondary" onclick="rowMenu('${id}')">Back</button>
      <button class="create" onclick="applyTimedPause('${id}')">Pause</button>
    </div>
  `);
}

function applyTimedPause(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  const amt=Math.max(1,+$('#pAmt').value||1);
  const unit=$('#pUnit').value;
  const ms=amt*(unit==='m'?60000:unit==='h'?3600000:86400000);
  r.status='Paused';
  r.pauseType='temp';
  r.pauseUntil=Date.now()+ms;
  r.updatedAt=Date.now();
  persist(false);renderAll();closeModal();notify('Key paused temporarily');
}

function resumeKey(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  r.pauseType=null;
  r.pauseUntil=null;
  r.status=(r.startedAt&&r.durationMs&&(r.startedAt+r.durationMs<=Date.now()))?'Expired':'Active';
  r.updatedAt=Date.now();
  persist(false);renderAll();closeModal();notify('Key resumed');
}

function banRecord(id){
  const r=records.find(x=>x.id===id);if(!r)return;
  markDeletedRecord(r);
  banned.unshift({id:uid(),key:r.key,reason:'Banned by admin',date:new Date().toLocaleString()});
  deviceSessions=deviceSessions.filter(d=>d.keyId!==id);
  records=records.filter(x=>x.id!==id);
  persist(false);renderAll();closeModal();notify('Key banned');
}

function deleteRecord(id){
  const r=records.find(x=>x.id===id);
  if(r)markDeletedRecord(r);
  deviceSessions=deviceSessions.filter(d=>d.keyId!==id);
  records=records.filter(x=>x.id!==id);
  persist(false);renderAll();closeModal();notify('Key deleted');
}

function generateKeys(){
  const n=Math.max(1,Math.min(100,+$('#genCount').value||1));
  const name=($('#genName').value||'').trim()||'Key';
  const desc=($('#genDesc').value||'').trim()||'—';
  const type=$('#genType').value;
  const unit=$('#genDurationUnit').value;
  const val=$('#genDurationValue').value;
  const prefix=$('#genPrefix').value;
  const customKey=$('#genCustomKey').value;
  const durationMs=durationToMs(unit,val);
  const out=[];
  const now=Date.now();

  for(let i=0;i<n;i++){
    const keyVal=buildKeyValue({
      type,
      prefix,
      unit,
      val,
      customKey:(n===1&&customKey.trim())?customKey:''
    });
    unmarkDeletedKey(keyVal);
    const r={
      id:uid(),
      name,
      description:desc,
      type,
      status:updateModeOn?'Paused':'Active',
      pauseType:updateModeOn?'update':null,
      pauseUntil:null,
      deviceLimit:+$('#genDevices').value,
      created:new Date().toISOString().slice(0,16).replace('T',' '),
      key:keyVal,
      durationMs,
      startedAt:null,
      bannedDevices:[],
      updatedAt:now
    };
    records.unshift(r);out.push(r.key);
  }
  persist(false);
  $('#generated').innerHTML=`<div style="display:flex;flex-direction:column;gap:6px;background:var(--code-bg);border:1px solid var(--line);padding:10px;border-radius:7px">${out.map((k,idx)=>`<div class="key-cell"><button type="button" class="copy-icon-btn" title="Copy" data-gen-copy="${idx}">${COPY_ICON_SVG}</button><span class="keycode">${esc(k)}</span></div>`).join('')}</div>
    <button class="secondary" style="margin-top:8px" onclick="copyTextValue(${JSON.stringify(out.join('\n'))})">Copy all</button>`;
  $('#generated').querySelectorAll('[data-gen-copy]').forEach(btn=>{
    btn.addEventListener('click',()=>copyTextValue(out[+btn.dataset.genCopy]));
  });
  renderAll();
}

function openBan(){
  modal('Ban API Key',`<form onsubmit="banManual(event)">
    <div class="field"><label>API Key</label><input id="banValue" required></div>
    <div class="field" style="margin-top:10px"><label>Reason</label><input id="banReason" placeholder="Reason"></div>
    <div class="modal-actions"><button class="create">Ban key</button></div>
  </form>`);
}
function banManual(e){
  e.preventDefault();
  const targetKey=$('#banValue').value.trim();
  records.filter(r=>r.key&&r.key.trim().toLowerCase()===targetKey.toLowerCase()).forEach(r=>markDeletedRecord(r));
  pendingDeletedIds.add(targetKey.toLowerCase());
  saveDeletedIds();
  banned.unshift({id:uid(),key:targetKey,reason:($('#banReason').value||'').trim()||'Banned',date:new Date().toLocaleString()});
  records=records.filter(r=>!(r.key&&r.key.trim().toLowerCase()===targetKey.toLowerCase()));
  persist(false);renderAll();closeModal();notify('Key banned');
}
function renderBanned(){
  $('#bannedRows').innerHTML=banned.map(b=>`<tr>
    <td><div class="key-cell"><button type="button" class="copy-icon-btn" title="Copy" onclick="copyBannedKey('${b.id}')">${COPY_ICON_SVG}</button><span class="keycode">${esc(b.key)}</span></div></td>
    <td>${esc(b.reason)}</td>
    <td>${esc(b.date)}</td>
    <td><button class="secondary" onclick="unban('${b.id}')">Unban</button></td>
  </tr>`).join('')||`<tr><td colspan="4" class="blank">—</td></tr>`;

  $('#globalBannedDeviceRows').innerHTML=globalBannedDevices.map(d=>`<tr>
    <td><span class="name">${esc(d.deviceName||'iOS Device')}</span></td>
    <td><span class="keycode">${esc(d.hwid||d.sessionId||'N/A')}</span></td>
    <td>${esc(d.reason||'Global HWID Ban')}</td>
    <td>${esc(d.date||'')}</td>
    <td><button class="secondary" onclick="unbanGlobalDevice('${d.id}')">Unban HWID</button></td>
  </tr>`).join('')||`<tr><td colspan="5" class="blank">—</td></tr>`;
}
function unban(id){banned=banned.filter(x=>x.id!==id);persist(false);renderAll();notify('Key unbanned')}
function unbanGlobalDevice(id){globalBannedDevices=globalBannedDevices.filter(x=>x.id!==id);persist(false);renderAll();notify('HWID unbanned')}
function clearAllKeys(){
  records.forEach(r=>markDeletedRecord(r));
  records=[];deviceSessions=[];updateModeOn=false;
  persist(true);renderAll();notify('All keys cleared');
}

function exportTxt(){const lines=records.map(r=>r.key);download('api-keys.txt',lines.join('\n')+(lines.length?'\n':''),'text/plain')}
function importTxt(file){
  if(!file)return;const reader=new FileReader();
  reader.onload=()=>{
    const lines=String(reader.result).split(/\r?\n/).map(x=>x.trim()).filter(Boolean);
    let added=0;
    const now=Date.now();
    for(const key of lines){
      const lk=key.toLowerCase();
      pendingDeletedIds.delete(lk);
      if(records.some(r=>r.key&&r.key.trim().toLowerCase()===lk))continue;
      records.unshift({id:uid(),name:'Key',description:'—',type:'NORMAL',status:updateModeOn?'Paused':'Active',pauseType:updateModeOn?'update':null,pauseUntil:null,deviceLimit:1,created:new Date().toISOString().slice(0,16).replace('T',' '),key,durationMs:null,startedAt:null,bannedDevices:[],updatedAt:now});
      added++;
    }
    saveDeletedIds();
    persist(false);renderAll();notify(`+${added} imported`);
  };reader.readAsText(file);
}
function backupJson(){download('darkios-backup.json',JSON.stringify({records,banned,globalBannedDevices,files:filesList,updateVersion,updateModeOn,themeMode},null,2),'application/json')}
function restoreJson(file){
  if(!file)return;const r=new FileReader();
  r.onload=()=>{try{const d=JSON.parse(r.result);records=Array.isArray(d.records)?d.records:records;banned=Array.isArray(d.banned)?d.banned:banned;globalBannedDevices=Array.isArray(d.globalBannedDevices)?d.globalBannedDevices:globalBannedDevices;if(Array.isArray(d.files))filesList=d.files;if(typeof d.updateVersion==='number')updateVersion=d.updateVersion;if(typeof d.updateModeOn==='boolean')updateModeOn=d.updateModeOn;if(d.themeMode){themeMode=d.themeMode;localStorage.setItem('darkios_theme_mode',themeMode);}persist(false);renderAll();notify('Restored')}catch{notify('Invalid JSON')}};
  r.readAsText(file);
}
function download(name,data,type){const a=document.createElement('a'),u=URL.createObjectURL(new Blob([data],{type}));a.href=u;a.download=name;a.click();URL.revokeObjectURL(u)}

function renderAll(){applyThemeUI();renderRows();renderBanned();renderGithubBrowser();renderUpdateUI();updateContentStats();updateTokenStatusUI()}
saveLocalCache();
renderAll();
setInterval(()=>{if($('#adminApp').style.display!=='none'){renderRows();renderUpdateUI()}},1000);
setInterval(()=>{if($('#adminApp').style.display!=='none'&&!$('#modalBg').classList.contains('open')){pullFromServer(false)}},4000);
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&$('#adminApp').style.display!=='none'){pullFromServer(false)}});
window.addEventListener('focus',()=>{if($('#adminApp').style.display!=='none'){pullFromServer(false)}});
if(sessionStorage.getItem('darkios_auth')==='1'||localStorage.getItem('darkios_auth_v1')==='1'){$('#loginScreen').style.display='none';$('#adminApp').style.display='flex';pullFromServer(false)}
</script>
</body>
</html>
