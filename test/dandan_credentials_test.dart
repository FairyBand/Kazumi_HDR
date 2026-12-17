import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/request/clients/danmaku_client.dart';
import 'package:kazumi/utils/dandan_credentials.dart';

void main() {
  test(
    'unconfigured builds reject DanDanPlay requests before networking',
    () async {
      expect(dandanCredentials.values, everyElement(isEmpty));
      await expectLater(
        DanmakuClient.instance.get('https://example.invalid/'),
        throwsStateError,
      );
    },
    skip:
        const bool.hasEnvironment('DANDANAPI_KEY') ||
        const bool.hasEnvironment('DANDANAPI_APPID'),
  );
}
