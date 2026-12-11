import 'package:chinese_tracker/core/utils/shell_route_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 2026-12-11 (PLAN note 6): a sub-page highlights the sidebar item it
  // belongs to, not the tab that happened to be open.
  test('admin sub-pages pick their own sidebar item', () {
    int? at(String p) => ShellRouteUtils.adminTabIndexForLocation(p);
    expect(at('/admin/timetable'), 4);
    expect(at('/admin/session/abc'), 4);
    expect(at('/admin/settings'), ShellRouteUtils.adminAccountTab);
    expect(at('/admin/audit-logs'), ShellRouteUtils.adminAccountTab);
    expect(at('/admin/app-errors'), ShellRouteUtils.adminAccountTab);
    expect(at('/admin/materials'), ShellRouteUtils.adminAccountTab);
    expect(at('/admin/users/u1'), 1);
    expect(at('/admin/tests/codes'), ShellRouteUtils.adminTestsTab);
    expect(at('/admin'), isNull);
  });
}
