// Build 10 (2026-12-10): the placement pages, loaded on demand by the router
// (`deferred as placement` in app_router.dart) so the first download stays small.

export '../../../features/placement/placement_pages.dart';

import 'package:flutter/widgets.dart';
import '../../../features/placement/placement_pages.dart';

/// The test page with the start data the home page passed (a deferred
/// type cannot be checked in the router itself).
Widget placementTestPage(Object? extra) =>
    PlacementTestPage(start: extra is PlacementStart ? extra : null);
