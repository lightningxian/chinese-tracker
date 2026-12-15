// Owner 2026-12-15: the in-app update reads the build number from the
// app's own version and from the server's version files.
import 'package:chinese_tracker/core/update/app_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('own build number comes from APP_VERSION', () {
    expect(AppUpdateController.parseBuild('0.1.88 (330)'), 330);
    expect(AppUpdateController.parseBuild(' 0.1.89 (331) '), 331);
    expect(AppUpdateController.parseBuild(''), isNull);
    expect(AppUpdateController.parseBuild('0.1.88'), isNull);
  });

  test('web reads version.json (build_number as text)', () {
    final info = AppUpdateController.parseInfo(
        {'version': '0.1.89', 'build_number': '331'},
        web: true);
    expect(info?.version, '0.1.89');
    expect(info?.build, 331);
    expect(AppUpdateController.parseInfo({'version': '0.1.89'}, web: true),
        isNull);
    expect(AppUpdateController.parseInfo('oops', web: true), isNull);
  });

  test('Android reads easy-study.json and needs the APK fingerprint', () {
    final sha = 'a' * 64;
    final info = AppUpdateController.parseInfo(
        {'version': '0.1.89', 'build': 331, 'sha256': sha},
        web: false);
    expect(info?.build, 331);
    expect(info?.sha256, sha);
    expect(
        AppUpdateController.parseInfo(
            {'version': '0.1.89', 'build': 331}, web: false),
        isNull,
        reason: 'no fingerprint, no update');
  });
}
