import 'package:material_ui/material_ui.dart';

/// Route observer kept for navigation-ad bookkeeping.
final RouteObserver<PageRoute<dynamic>> adRouteObserver =
    RouteObserver<PageRoute<dynamic>>();

/// 1.6.26: banner removed entirely (Karim's request) — no
/// banner on any page, no slot, no white line, no reserved
/// space. Pages render their content directly. Navigation
/// interstitial video and the rewarded "support the app" ad
/// are unchanged.
class PageWithBanner extends StatelessWidget {
  const PageWithBanner({super.key, required this.child, this.active = true});
  final Widget child;

  /// Kept for call-site compatibility; no banner exists.
  final bool active;

  @override
  Widget build(BuildContext context) => child;
}
