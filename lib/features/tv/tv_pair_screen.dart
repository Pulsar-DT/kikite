import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/sessions/shared_session_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../settings/qr_code_widget.dart';
import 'tv_focus_widgets.dart';

/// Zero-typing QR & 6-digit code TV pairing screen for Onzoku servers.
class TvPairScreen extends ConsumerStatefulWidget {
  const TvPairScreen({
    super.key,
    this.startPair,
    this.pollPair,
    this.onPaired,
    this.onManualLogin,
    this.onCancel,
    this.initialServerUrl,
  });

  /// Optional custom hook for `POST /rest/onzoku/devicePair/start`.
  final Future<Map<String, dynamic>> Function(
    String baseUrl,
    String deviceName,
  )?
  startPair;

  /// Optional custom hook for `GET /rest/onzoku/devicePair/poll`.
  final Future<Map<String, dynamic>> Function(
    String baseUrl,
    String pollToken,
  )?
  pollPair;

  final VoidCallback? onPaired;
  final VoidCallback? onManualLogin;
  final VoidCallback? onCancel;
  final String? initialServerUrl;

  @override
  ConsumerState<TvPairScreen> createState() => _TvPairScreenState();
}

class _TvPairScreenState extends ConsumerState<TvPairScreen> {
  final TextEditingController _urlCtrl = TextEditingController();
  final http.Client _http = http.Client();

  Timer? _pollTimer;
  Timer? _countdownTimer;

  bool _starting = false;
  bool _savingServer = false;
  int _pairGeneration = 0;
  int? _pollInFlightGen;
  bool _expired = false;
  bool _approved = false;

  String? _error;
  String _activeBaseUrl = '';
  String _pairingCode = '';
  String _pollToken = '';
  String _approveUrl = '';
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    final activeSrv = ref.read(activeServerProvider);
    final servers = ref.read(serversProvider).servers;
    final prefill = widget.initialServerUrl?.trim().isNotEmpty == true
        ? widget.initialServerUrl!.trim()
        : (activeSrv?.baseUrl ??
              (servers.isNotEmpty ? servers.first.baseUrl : ''));
    _urlCtrl.text = prefill;
    if (prefill.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_startPairing());
        }
      });
    }
  }

  @override
  void dispose() {
    _pairGeneration++;
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    _urlCtrl.dispose();
    _http.close();
    super.dispose();
  }

  Map<String, dynamic> _unwrapResponse(http.Response resp) {
    Map<String, dynamic> decoded = const {};
    if (resp.bodyBytes.isNotEmpty) {
      final parsed = jsonDecode(utf8.decode(resp.bodyBytes));
      if (parsed is Map<String, dynamic>) {
        decoded = parsed;
      }
    }
    final sub = decoded['subsonic-response'];
    if (sub is Map<String, dynamic>) {
      if (sub['status'] != null && sub['status'] != 'ok') {
        final err = sub['error'] as Map<String, dynamic>?;
        final fallback =
            mounted ? context.l10n.miscRequestFailed : 'Request failed';
        final msg = err?['message']?.toString() ?? fallback;
        throw Exception(msg);
      }
      return sub;
    }
    if (resp.statusCode >= 400) {
      final err = decoded['error'];
      final msg = err is Map<String, dynamic>
          ? (err['message']?.toString() ?? 'HTTP ${resp.statusCode}')
          : (decoded['message']?.toString() ?? 'HTTP ${resp.statusCode}');
      throw Exception(msg);
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _defaultStartPair(
    String baseUrl,
    String deviceName,
  ) async {
    final normalized = normalizeServerUrl(baseUrl);
    final baseUri = Uri.tryParse(normalized);
    if (baseUri == null || baseUri.host.isEmpty) {
      throw Exception(
        mounted
            ? context.l10n.miscEnterValidServerUrl
            : 'Enter a valid server URL (e.g. https://music.example.com)',
      );
    }
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/onzoku/devicePair/start',
    );
    final resp = await _http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({'deviceName': deviceName}),
        )
        .timeout(const Duration(seconds: 15));
    return _unwrapResponse(resp);
  }

  Future<Map<String, dynamic>> _defaultPollPair(
    String baseUrl,
    String pollToken,
  ) async {
    final normalized = normalizeServerUrl(baseUrl);
    final baseUri = Uri.tryParse(normalized);
    if (baseUri == null || baseUri.host.isEmpty) {
      throw Exception(
        mounted ? context.l10n.miscInvalidServerUrl : 'Invalid server URL',
      );
    }
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/onzoku/devicePair/poll',
      queryParameters: {'pollToken': pollToken},
    );
    final resp = await _http.get(uri).timeout(const Duration(seconds: 10));
    return _unwrapResponse(resp);
  }

  Future<void> _startPairing() async {
    if (_starting || _savingServer) return;
    final l10n = context.l10n;
    final rawUrl = _urlCtrl.text.trim();
    final normalized = normalizeServerUrl(rawUrl);
    if (normalized.isEmpty) {
      _pairGeneration++;
      _pollTimer?.cancel();
      _countdownTimer?.cancel();
      setState(() {
        _pairingCode = '';
        _pollToken = '';
        _approveUrl = '';
        _activeBaseUrl = '';
        _remainingSeconds = 0;
        _expired = false;
        _approved = false;
        _error = l10n.miscEnterOnzokuServerUrl;
      });
      return;
    }

    final gen = ++_pairGeneration;
    _pollTimer?.cancel();
    _countdownTimer?.cancel();

    setState(() {
      _starting = true;
      _error = null;
      _expired = false;
      _approved = false;
      _activeBaseUrl = normalized;
      _pairingCode = '';
      _pollToken = '';
      _approveUrl = '';
      _remainingSeconds = 0;
    });

    try {
      final deviceName = '${defaultSessionDeviceName()} TV';
      final fn = widget.startPair ?? _defaultStartPair;
      final data = await fn(normalized, deviceName);
      if (!mounted || gen != _pairGeneration) return;

      final code =
          (data['code'] ?? data['userCode'] ?? data['user_code'] ?? '')
              .toString()
              .trim();
      final pollToken =
          (data['pollToken'] ??
                  data['poll_token'] ??
                  data['deviceCode'] ??
                  data['device_code'] ??
                  code)
              .toString()
              .trim();
      final approveUrlRaw =
          (data['approveUrl'] ??
                  data['approve_url'] ??
                  data['verificationUriComplete'] ??
                  data['verificationUrl'] ??
                  '')
              .toString()
              .trim();
      final approveUrl = approveUrlRaw.isNotEmpty
          ? approveUrlRaw
          : '$normalized/pair/$code';

      var remainingSec = 300;
      final expiresAtRaw = data['expiresAt'] ?? data['expires_at'];
      final expiresInRaw = data['expiresIn'] ?? data['expires_in'];
      if (expiresAtRaw is num && expiresAtRaw > 0) {
        final diffMs =
            expiresAtRaw.toInt() - DateTime.now().millisecondsSinceEpoch;
        remainingSec = (diffMs / 1000).ceil().clamp(1, 3600);
      } else if (expiresInRaw is num && expiresInRaw > 0) {
        remainingSec = expiresInRaw.toInt().clamp(1, 3600);
      }

      if (code.isEmpty || pollToken.isEmpty) {
        throw Exception(l10n.miscInvalidPairingPayload);
      }

      setState(() {
        _starting = false;
        _pairingCode = code;
        _pollToken = pollToken;
        _approveUrl = approveUrl;
        _remainingSeconds = remainingSec;
      });

      _startTimers();
    } catch (e) {
      if (!mounted || gen != _pairGeneration) return;
      setState(() {
        _starting = false;
        _error = l10n.miscCouldNotStartTvPairing(e.toString());
      });
    }
  }

  void _startTimers() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        setState(() {
          _remainingSeconds = 0;
          _expired = true;
        });
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_pollOnce());
    });
  }

  Future<void> _pollOnce() async {
    final gen = _pairGeneration;
    if (_pollInFlightGen == gen || _expired || _approved || _savingServer) {
      return;
    }
    final baseUrl = _activeBaseUrl;
    final token = _pollToken;
    if (token.isEmpty || baseUrl.isEmpty) return;

    _pollInFlightGen = gen;
    try {
      final fn = widget.pollPair ?? _defaultPollPair;
      final data = await fn(baseUrl, token);
      if (!mounted || gen != _pairGeneration) return;

      final status = (data['status'] ?? '').toString().trim().toLowerCase();
      if (status == 'expired') {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        setState(() {
          _expired = true;
          _remainingSeconds = 0;
        });
        return;
      }
      if (status == 'approved') {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        await _completePairing(data, baseUrl: baseUrl, generation: gen);
      }
    } catch (_) {
      // Transient poll errors retry automatically on the next 2-second tick.
    } finally {
      if (_pollInFlightGen == gen) {
        _pollInFlightGen = null;
      }
    }
  }

  Future<void> _completePairing(
    Map<String, dynamic> data, {
    required String baseUrl,
    required int generation,
  }) async {
    if (!mounted || generation != _pairGeneration) return;
    final l10n = context.l10n;
    final apiKey =
        (data['apiKey'] ?? data['api_key'] ?? data['token'] ?? '').toString().trim();
    final username =
        (data['username'] ?? data['user'] ?? '').toString().trim();
    final serverNameRaw =
        (data['serverName'] ?? data['server_name'] ?? '').toString().trim();
    if (apiKey.isEmpty) {
      setState(() {
        _pairingCode = '';
        _pollToken = '';
        _approveUrl = '';
        _remainingSeconds = 0;
        _expired = false;
        _error = l10n.miscPairingMissingApiKey;
      });
      return;
    }

    setState(() {
      _approved = true;
      _savingServer = true;
      _error = null;
    });

    final host = Uri.tryParse(baseUrl)?.host ?? '';
    final serverName = serverNameRaw.isNotEmpty
        ? serverNameRaw
        : (host.isNotEmpty ? host : 'Onzoku TV');

    final draft = ServerConfig(
      id: _generateServerId(),
      name: serverName,
      baseUrl: baseUrl,
      authMode: AuthMode.apiKey,
      username: username,
      credential: apiKey,
      isActive: true,
    );

    try {
      await ref.read(serversProvider.notifier).saveAndConnect(draft);
      if (!mounted || generation != _pairGeneration) return;
      setState(() => _savingServer = false);
      widget.onPaired?.call();
    } catch (e) {
      if (!mounted || generation != _pairGeneration) return;
      setState(() {
        _savingServer = false;
        _approved = false;
        _pairingCode = '';
        _pollToken = '';
        _approveUrl = '';
        _remainingSeconds = 0;
        _expired = false;
        _error = l10n.miscFailedToConnectPairedKey(e.toString());
      });
    }
  }

  static String _generateServerId() {
    final rng = Random.secure();
    return List.generate(
      12,
      (_) => rng.nextInt(36).toRadixString(36),
    ).join();
  }

  static String _formatPairingCode(String raw) {
    final clean = raw.replaceAll('-', '').toUpperCase();
    if (clean.length == 6) {
      return '${clean.substring(0, 3)}-${clean.substring(3)}';
    }
    return raw.toUpperCase();
  }

  static String _formatCountdown(int seconds) {
    final s = seconds.clamp(0, 3600);
    final mins = s ~/ 60;
    final rem = (s % 60).toString().padLeft(2, '0');
    return '$mins:$rem';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 620;
            final outerPadH = compact ? AppTokens.spaceXl : AppTokens.space2xl;
            final outerPadV = compact ? 14.0 : AppTokens.space2xl;
            final sectionGap = compact ? 12.0 : AppTokens.spaceXl;
            final qrSize = compact ? 156.0 : 220.0;
            final qrCardPad = compact ? 18.0 : AppTokens.space2xl;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: outerPadH,
                    vertical: outerPadV,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (widget.onCancel != null) ...[
                            TvFocusableButton(
                              icon: LucideIcons.arrowLeft,
                              label: l10n.commonBack,
                              onPressed: widget.onCancel,
                            ),
                            const SizedBox(width: AppTokens.spaceLg),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.miscPairTvWithOnzoku,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 24 : 30,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.miscPairTvSubtitle,
                                  maxLines: compact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 13.5 : 15,
                                    color: c.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.onManualLogin != null) ...[
                            const SizedBox(width: AppTokens.spaceMd),
                            TvFocusableButton(
                              icon: LucideIcons.keyboard,
                              label: l10n.miscManualLogin,
                              onPressed: widget.onManualLogin,
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: sectionGap),
                      // Server URL input + Connect button
                      Container(
                        padding: compact
                            ? const EdgeInsets.symmetric(
                                horizontal: AppTokens.spaceLg,
                                vertical: 8,
                              )
                            : const EdgeInsets.all(AppTokens.spaceLg),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXl,
                          ),
                          border: Border.all(color: c.line),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.server, size: 22, color: c.accent),
                            const SizedBox(width: AppTokens.spaceMd),
                            Expanded(
                              child: TextField(
                                controller: _urlCtrl,
                                keyboardType: TextInputType.url,
                                textInputAction: TextInputAction.done,
                                style: TextStyle(
                                  fontSize: compact ? 15.5 : 17,
                                  color: c.text,
                                ),
                                decoration: InputDecoration(
                                  isDense: compact,
                                  labelText: l10n.miscOnzokuServerUrl,
                                  hintText: 'https://music.example.com',
                                  border: InputBorder.none,
                                  labelStyle: TextStyle(color: c.dim),
                                  hintStyle: TextStyle(color: c.faint),
                                ),
                                onSubmitted: (_) {
                                  if (_starting || _savingServer) return;
                                  unawaited(_startPairing());
                                },
                              ),
                            ),
                            const SizedBox(width: AppTokens.spaceMd),
                            TvFocusableButton(
                              autofocus: _pairingCode.isEmpty,
                              isPrimary: true,
                              icon: LucideIcons.qrCode,
                              label: _starting
                                  ? l10n.miscGeneratingEllipsis
                                  : l10n.miscGenerateCode,
                              onPressed: (_starting || _savingServer)
                                  ? null
                                  : () => unawaited(_startPairing()),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) ...[
                        SizedBox(height: compact ? 10 : AppTokens.spaceLg),
                        Container(
                          padding: const EdgeInsets.all(AppTokens.spaceMd),
                          decoration: BoxDecoration(
                            color: c.err.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusLg,
                            ),
                            border: Border.all(
                              color: c.err.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.circleAlert,
                                size: 20,
                                color: c.err,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: sectionGap),
                      if (_starting)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: compact ? 28 : 48,
                          ),
                          child: Column(
                            children: [
                              CircularProgressIndicator(color: c.accent),
                              const SizedBox(height: AppTokens.spaceMd),
                              Text(
                                l10n.miscRequestingPairingCode,
                                style: TextStyle(fontSize: 16, color: c.dim),
                              ),
                            ],
                          ),
                        )
                      else if (_savingServer || _approved)
                        Container(
                          padding: EdgeInsets.all(qrCardPad),
                          decoration: BoxDecoration(
                            color: c.ok.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusXl,
                            ),
                            border: Border.all(
                              color: c.ok.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.circleCheck,
                                size: 32,
                                color: c.ok,
                              ),
                              const SizedBox(width: AppTokens.spaceMd),
                              Text(
                                l10n.miscPairingApprovedConnecting,
                                style: TextStyle(
                                  fontSize: compact ? 19 : 22,
                                  fontWeight: FontWeight.w700,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (_pairingCode.isNotEmpty)
                        Container(
                          padding: EdgeInsets.all(qrCardPad),
                          decoration: BoxDecoration(
                            color: c.elevated,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusXl,
                            ),
                            border: Border.all(color: c.line),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Large QR code
                              Container(
                                padding: EdgeInsets.all(compact ? 10 : 14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radiusLg,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 20,
                                    ),
                                  ],
                                ),
                                child: QrCodeWidget(
                                  data: _approveUrl,
                                  size: qrSize,
                                ),
                              ),
                              SizedBox(
                                width: compact
                                    ? AppTokens.spaceXl
                                    : AppTokens.space2xl,
                              ),
                              // Giant pairing code + countdown + refresh
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _expired
                                          ? l10n.miscCodeExpiredUpper
                                          : l10n.miscEnterCodeToApproveUpper,
                                      style: TextStyle(
                                        fontSize: compact ? 12 : 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.6,
                                        color: _expired ? c.err : c.accent,
                                      ),
                                    ),
                                    SizedBox(
                                      height: compact ? 4 : AppTokens.spaceSm,
                                    ),
                                    Text(
                                      _formatPairingCode(_pairingCode),
                                      style: TextStyle(
                                        fontSize: compact ? 42 : 56,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: compact ? 4 : 6,
                                        fontFamily: 'monospace',
                                        color: _expired ? c.faint : c.text,
                                      ),
                                    ),
                                    SizedBox(
                                      height: compact ? 6 : AppTokens.spaceMd,
                                    ),
                                    Text(
                                      _approveUrl,
                                      maxLines: compact ? 1 : 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: compact ? 13 : 14,
                                        color: c.dim,
                                      ),
                                    ),
                                    SizedBox(
                                      height: compact ? 12 : AppTokens.spaceLg,
                                    ),
                                    Wrap(
                                      spacing: AppTokens.spaceMd,
                                      runSpacing: AppTokens.spaceSm,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.card,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: _expired
                                                  ? c.err.withValues(alpha: 0.5)
                                                  : c.line,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.clock,
                                                size: 16,
                                                color: _expired
                                                    ? c.err
                                                    : c.accent,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _expired
                                                    ? l10n.miscExpired
                                                    : l10n.miscExpiresIn(
                                                        _formatCountdown(
                                                          _remainingSeconds,
                                                        ),
                                                      ),
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w600,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                  color: _expired
                                                      ? c.err
                                                      : c.text,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        TvFocusableButton(
                                          autofocus: true,
                                          icon: LucideIcons.refreshCw,
                                          label: l10n.miscGenerateNewCode,
                                          isPrimary: _expired,
                                          onPressed: () =>
                                              unawaited(_startPairing()),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
