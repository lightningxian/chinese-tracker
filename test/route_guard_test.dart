import 'package:flutter_test/flutter_test.dart';

import 'package:chinese_tracker/core/router/route_guard.dart';
import 'package:chinese_tracker/models/app_user.dart';

AppUser _user(String role, {String? status}) => AppUser(
      uid: 'u1',
      email: 'u1@test',
      name: 'U',
      role: role,
      status: status,
    );

String? _go(
  String location, {
  AppUser? user,
  bool signedIn = true,
  bool mustChange = false,
  bool initializing = false,
  bool loading = false,
  String? from,
  bool preview = false,
}) =>
    routeGuard(
      location: location,
      fullUri: location,
      fromParam: from,
      initializing: initializing,
      signedIn: signedIn,
      user: user,
      profileLoading: loading,
      mustChangePassword: mustChange,
      preview: preview,
    );

void main() {
  group('routeGuard (review 2026-12-09)', () {
    test('signed out: public pages only', () {
      expect(_go('/', signedIn: false), isNull);
      expect(_go('/login', signedIn: false), isNull);
      expect(_go('/placement', signedIn: false), isNull);
      expect(_go('/privacy', signedIn: false), isNull);
      expect(_go('/admin', signedIn: false), '/');
      expect(_go('/student/exercises', signedIn: false), '/');
    });

    test('splash while loading, then back to where the person was going', () {
      expect(_go('/teacher', initializing: true), startsWith('/splash?from='));
      expect(_go('/splash', initializing: true), isNull);
      expect(_go('/splash', from: '/teacher/schedule'), '/teacher/schedule');
      expect(_go('/splash', from: '//evil.example'), '/');
      expect(_go('/splash', from: '/splash'), '/');
    });

    test('a preview (owner 2026-12-22) stays in the app of the person shown', () {
      for (final (role, home) in [('student', '/student'), ('teacher', '/teacher')]) {
        for (final to in ['/', '/login', '/register', '/placement', '/placement/test', '/admin/preview']) {
          expect(_go(to, user: _user(role), preview: true), home, reason: to);
        }
        expect(_go(home, user: _user(role), preview: true), isNull);
        expect(_go('/privacy', user: _user(role), preview: true), isNull);
      }
      // A real student may still sit the public placement test.
      expect(_go('/placement', user: _user('student')), isNull);
    });

    test('no profile yet: complete profile (unless still loading)', () {
      expect(_go('/student'), '/complete-profile');
      expect(_go('/student', loading: true), isNull);
      expect(_go('/complete-profile'), isNull);
    });

    test('starting password: choose one before anything else', () {
      final pending = _user('student', status: 'pending');
      expect(_go('/admin', user: _user('admin'), mustChange: true), '/change-password');
      expect(_go('/waiting', user: pending, mustChange: true), '/change-password');
      expect(_go('/change-password', user: _user('teacher'), mustChange: true), isNull);
      expect(_go('/change-password', user: _user('teacher')), '/teacher');
    });

    test('pending or rejected students see only the waiting page', () {
      expect(_go('/student', user: _user('student', status: 'pending')), '/waiting');
      expect(_go('/student', user: _user('student', status: 'rejected')), '/waiting');
      expect(_go('/waiting', user: _user('student', status: 'pending')), isNull);
      expect(_go('/waiting', user: _user('student')), '/student');
    });

    test('each role stays in its own section', () {
      expect(_go('/admin/users', user: _user('teacher')), '/teacher');
      expect(_go('/teacher', user: _user('student')), '/student');
      expect(_go('/admin', user: _user('parent')), '/parent');
      expect(_go('/parent', user: _user('admin')), '/admin');
      expect(_go('/teacher/schedule', user: _user('teacher')), isNull);
      expect(_go('/', user: _user('admin')), '/admin');
      expect(_go('/login', user: _user('student')), '/student');
    });
  });
}
