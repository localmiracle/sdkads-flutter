import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test.dart';

import 'plugin_integration_test.dart' as suite;

// Launch without a Dart VM service connection on a CI simulator. Publish
// results only after integration_test has finished all the registered tests.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  suite.main();
  unawaited(
    binding.allTestsPassed.future.then((ok) {
      final results = binding.results.map(
        (name, result) => MapEntry(name, result.toString()),
      );
      final path = '${Directory.systemTemp.path}/sdk-ads-results.json';
      File('$path.partial')
        ..writeAsStringSync(
          jsonEncode({'passed': ok, 'tests': results}),
          flush: true,
        )
        ..renameSync(path);
    }),
  );
}
