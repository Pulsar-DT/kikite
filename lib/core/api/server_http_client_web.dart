import 'package:http/http.dart' as http;

http.Client createPlatformServerHttpClient({
  required bool allowSelfSignedCert,
  required Set<String> allowedHosts,
}) {
  // Browsers enforce TLS certificate validation at the platform level.
  return http.Client();
}
