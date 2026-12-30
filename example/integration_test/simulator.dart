import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test.dart';

import 'plugin_integration_test.dart' as suite;

// Launch without a Dart VM service connection on a CI simulator. Publish
// results only after integration_test has finished all the registered tests.
void main() {
  final path =
      Platform.environment['SDKADS_REPORT'] ??
      '${Directory.systemTemp.path}/sdk-ads-results.json';
  stderr.writeln('SDKAdsTest: starting simulator suite');
  final marker = File('$path.started');
  marker.writeAsStringSync('Dart started\n', flush: true);
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  suite.main();
  marker.writeAsStringSync('Tests registered\n', mode: FileMode.append);
  unawaited(
    binding.allTestsPassed.future.then((ok) {
      final results = binding.results.map(
        (name, result) => MapEntry(name, result.toString()),
      );
      File('$path.partial')
        ..writeAsStringSync(
          jsonEncode({'passed': ok, 'tests': results}),
          flush: true,
        )
        ..renameSync(path);
    }),
  );
}
