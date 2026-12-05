import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../app.dart';
import '../services/dashboard_controller.dart';
import '../widgets/paynux_brand.dart';

/// Hermes chat inside the app: the dashboard's own web chat in a WebView.
/// The dashboard is started automatically when it is off.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  WebViewController? _web;
  bool _wasOn = false;
  bool _failed = false;
  String? _failMessage;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = context.read<DashboardController>();
      if (!c.isOn && !c.isStarting && !c.busy) c.start();
    });
  }

  WebViewController _ensureWeb(String url) {
    final existing = _web;
    if (existing != null) return existing;
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.darkBg)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _failed = false);
          },
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame != false && mounted) {
              setState(() {
                _failed = true;
                _failMessage = e.description;
              });
            }
          },
          onNavigationRequest: _onNavigate,
        ),
      )
      ..loadRequest(Uri.parse(url));
    _web = controller;
    return controller;
  }

  NavigationDecision _onNavigate(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null || !request.isMainFrame) return NavigationDecision.navigate;
    final local = uri.host == '127.0.0.1' ||
        uri.host == 'localhost' ||
        uri.port == DashboardController.port ||
        uri.scheme == 'about' ||
        uri.scheme == 'data' ||
        uri.scheme == 'blob';
    if (local) return NavigationDecision.navigate;
    // Links to other sites open in the normal browser.
    launchUrl(uri, mode: LaunchMode.externalApplication);
    return NavigationDecision.prevent;
  }

  Future<void> _onBack() async {
    final web = _web;
    if (web != null && await web.canGoBack()) {
      await web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DashboardController>();
    final on = c.isOn;

    WebViewController? web;
    if (on) {
      web = _ensureWeb(c.url);
      if (!_wasOn && _failed) {
        // Dashboard came back: try the page again.
        web.loadRequest(Uri.parse(c.url));
      }
    }
    _wasOn = on;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: PayNuxBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: const PayNuxAppBarTitle('Chat'),
            bottom: const PayNuxAppBarLine(),
            actions: [
              IconButton(
                tooltip: 'Reload',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: web?.reload,
              ),
              IconButton(
                tooltip: 'Open in browser',
                icon: const Icon(Icons.open_in_new),
                onPressed: on
                    ? () => launchUrl(
                          Uri.parse(c.url),
                          mode: LaunchMode.externalApplication,
                        )
                    : null,
              ),
            ],
          ),
          body: on && web != null
              ? Stack(
                  children: [
                    WebViewWidget(controller: web),
                    if (_progress < 100 && !_failed)
                      LinearProgressIndicator(
                        value: _progress == 0 ? null : _progress / 100,
                        minHeight: 2,
                        color: AppColors.brandOrange,
                        backgroundColor: Colors.transparent,
                      ),
                    if (_failed)
                      _Panel(
                        icon: Icons.cloud_off_rounded,
                        title: 'Could not load the chat',
                        message: _failMessage ?? 'The dashboard did not answer.',
                        action: FilledButton.icon(
                          onPressed: () {
                            setState(() => _failed = false);
                            web?.loadRequest(Uri.parse(c.url));
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Try again'),
                        ),
                      ),
                  ],
                )
              : _startingPanel(c),
        ),
      ),
    );
  }

  Widget _startingPanel(DashboardController c) {
    if (c.isStarting) {
      return const _Panel(
        icon: null,
        title: 'Starting Hermes Dashboard...',
        message: 'The first start can take a minute or two.',
      );
    }
    return _Panel(
      icon: Icons.power_settings_new_rounded,
      title: 'Hermes Dashboard is off',
      message: c.error ?? 'The chat needs the dashboard. Turn it on to continue.',
      action: FilledButton.icon(
        onPressed: c.busy ? null : c.start,
        icon: const Icon(Icons.play_arrow_rounded, size: 20),
        label: const Text('Start dashboard'),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String message;
  final Widget? action;

  const _Panel({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon == null)
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: AppColors.brandOrange,
                ),
              )
            else
              Icon(icon, size: 44, color: AppColors.brandOrange),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFFB8C0CC)),
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
