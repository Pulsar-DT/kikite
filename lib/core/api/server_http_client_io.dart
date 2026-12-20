import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client createPlatformServerHttpClient({
  required bool allowSelfSignedCert,
  required Set<String> allowedHosts,
}) {
  if (!allowSelfSignedCert || allowedHosts.isEmpty) {
    return http.Client();
  }
  final ioClient = HttpClient()
    ..badCertificateCallback = (X509Certificate cert, String host, int port) {
      return allowedHosts.contains(host.trim().toLowerCase());
    };
  return IOClient(ioClient);
}
