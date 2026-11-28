import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iyc/screens/ui/scrutiny/widgets/scrutiny_theme.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Loads the RO Complaints page for the RO's own state
/// (nComplaint.php?st=<STATE_CODE> from getRODetails.php).
class RoComplaintsWebview extends StatefulWidget {
  final String url;
  const RoComplaintsWebview({Key? key, required this.url}) : super(key: key);

  @override
  State<RoComplaintsWebview> createState() => _RoComplaintsWebviewState();
}

class _RoComplaintsWebviewState extends State<RoComplaintsWebview> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _isLoading = true),
          onPageFinished: (_) => setState(() => _isLoading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScrutinyTheme.appBar(
        context,
        'Complaints',
        actions: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: ScrutinyTheme.brand),
            onPressed: Get.back,
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(color: ScrutinyTheme.brand),
            ),
        ],
      ),
    );
  }
}
