import 'package:http/http.dart' as http;

import 'session_sse_client_io.dart'
    if (dart.library.js_interop) 'session_sse_client_web.dart' as impl;
import 'session_sse_watchdog.dart';
import 'shared_session_models.dart';

/// Opens an SSE event stream for `/rest/onzoku/sessions/events` (or guest events)
/// across both IO (streaming HTTP) and Web (browser `EventSource`).
Stream<SessionSseEvent> openSessionSseStream(
  Uri uri, {
  http.Client? httpClient,
  Map<String, String>? headers,
  Duration? inactivityTimeout = kDefaultSseInactivityTimeout,
}) => impl.openSessionSseStream(
  uri,
  httpClient: httpClient,
  headers: headers,
  inactivityTimeout: inactivityTimeout,
);
