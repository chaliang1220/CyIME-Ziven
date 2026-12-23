/// Builds the same `zime://lan-sync` payload the former native macOS settings
/// page encoded into the pairing QR code, so Android ZIME can scan it directly.
String? buildLanSyncQrPayload({required String url, required String code}) {
  final endpoint = url.trim().replaceFirst(RegExp(r'/+$'), '');
  final pairingCode = code.trim();
  if (!(endpoint.startsWith('http://') || endpoint.startsWith('https://'))) {
    return null;
  }
  if (pairingCode.length < 16 || pairingCode.length > 128) return null;
  for (final unit in pairingCode.codeUnits) {
    if (unit <= 0x20 || unit == 0x7f) return null;
  }
  final encodedUrl = Uri.encodeQueryComponent(endpoint);
  final encodedCode = Uri.encodeQueryComponent(pairingCode);
  return 'zime://lan-sync?v=1&url=$encodedUrl&code=$encodedCode';
}
