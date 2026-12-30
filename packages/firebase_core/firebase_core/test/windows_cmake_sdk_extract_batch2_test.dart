// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _cmake314ForbiddenPatterns = <String>[
  'cmake_path(',
  'list(POP_BACK',
  'list(POP_FRONT',
  'list(PREPEND',
  'file(ARCHIVE_EXTRACT',
  'file(REAL_PATH',
  'file(GET_RUNTIME_DEPENDENCIES',
];

void main() {
  test('Windows Firebase C++ SDK Batch 2 CMake edge-case helpers', () async {
    final String? cmake = await _findCMake();
    if (cmake == null) {
      fail('cmake is required to run the Batch 2 extract helper tests');
    }
    final File script = File(
      'windows/cmake/firebase_cpp_sdk_batch2_test.cmake',
    );
    expect(
      script.existsSync(),
      isTrue,
      reason: 'Batch 2 CMake test script is missing',
    );
    final ProcessResult result = await Process.run(cmake, <String>[
      '-P',
      script.path,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test(
    'Windows Firebase C++ SDK CMake helpers stay compatible with CMake 3.14',
    () {
      final List<File> cmakeFiles = <File>[
        File('windows/CMakeLists.txt'),
        File('windows/cmake/firebase_cpp_sdk.cmake'),
        File('windows/cmake/firebase_cpp_sdk_test.cmake'),
        File('windows/cmake/firebase_cpp_sdk_batch2_test.cmake'),
      ];
      for (final File cmakeFile in cmakeFiles) {
        expect(
          cmakeFile.existsSync(),
          isTrue,
          reason: '${cmakeFile.path} is missing',
        );
        final String contents = cmakeFile.readAsStringSync();
        for (final String pattern in _cmake314ForbiddenPatterns) {
          expect(
            contents.contains(pattern),
            isFalse,
            reason: '${cmakeFile.path} uses CMake >=3.15 command $pattern',
          );
        }
      }
      final String cmakeLists = File(
        'windows/CMakeLists.txt',
      ).readAsStringSync();
      expect(
        cmakeLists.contains('cmake_minimum_required(VERSION 3.14)'),
        isTrue,
      );
    },
  );

  test('Windows CMakeLists keeps Profile, Release, and runtime mappings', () {
    final String cmakeLists = File('windows/CMakeLists.txt').readAsStringSync();
    expect(cmakeLists.contains('IMPORTED_LOCATION_DEBUG'), isTrue);
    expect(cmakeLists.contains('IMPORTED_LOCATION_RELEASE'), isTrue);
    expect(cmakeLists.contains('IMPORTED_LOCATION_PROFILE'), isTrue);
    expect(cmakeLists.contains('IMPORTED_LOCATION_RELWITHDEBINFO'), isTrue);
    expect(cmakeLists.contains('IMPORTED_LOCATION_MINSIZEREL'), isTrue);
    expect(cmakeLists.contains('MSVC_RUNTIME_MODE'), isTrue);
    expect(
      cmakeLists.contains('option(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT'),
      isTrue,
      reason: 'selective extract must stay a CMake option so -D wins',
    );
    expect(
      cmakeLists.contains(
        'firebase_cpp_sdk_download('
        r'"${firebase_sdk_url}" "${firebase_sdk_filename}")',
      ),
      isTrue,
      reason: 'download paths must stay quoted for Windows paths with spaces',
    );
    expect(
      cmakeLists.contains(
        'firebase_cpp_sdk_ensure_extracted('
        r'"${firebase_sdk_filename}" "${extracted_path}")',
      ),
      isTrue,
      reason:
          'extract paths must stay quoted for Windows directories with spaces',
    );
  });
}

Future<String?> _findCMake() async {
  final String command = Platform.isWindows ? 'where' : 'which';
  final ProcessResult result = await Process.run(command, <String>['cmake']);
  if (result.exitCode != 0) {
    return null;
  }
  final String output = result.stdout.toString().trim();
  if (output.isEmpty) {
    return null;
  }
  return output.split(RegExp(r'\r?\n')).first;
}
