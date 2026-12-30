// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Windows Firebase C++ SDK CMake extract helpers', () async {
    final cmake = await _findCMake();
    if (cmake == null) {
      // The CMake suite is also run directly in CI images that ship CMake.
      return;
    }
    final script = File('windows/cmake/firebase_cpp_sdk_test.cmake');
    expect(script.existsSync(), isTrue, reason: 'CMake test script is missing');
    final result = await Process.run(cmake, <String>['-P', script.path]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
}

Future<String?> _findCMake() async {
  final command = Platform.isWindows ? 'where' : 'which';
  final result = await Process.run(command, <String>['cmake']);
  if (result.exitCode != 0) {
    return null;
  }
  final output = result.stdout.toString().trim();
  if (output.isEmpty) {
    return null;
  }
  return output.split(RegExp(r'\r?\n')).first;
}
